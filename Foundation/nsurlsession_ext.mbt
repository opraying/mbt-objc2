///|
/// Ergonomic `NSURLSession` HTTP and WebSocket helpers built on
/// `NSURLSession::shared_session()` and `@Objc2Runtime.AsyncBox`.

///|
fn url_cocoa_error(code : Int64) -> @Objc2Runtime.CocoaError {
  let err = NSError::new(code, "NSURLErrorDomain")
  @Objc2Runtime.CocoaError::from_object(Some(err.as_object())).unwrap()
}

///|
fn parse_url_or_raise(url : String) -> NSURL raise @Objc2Runtime.CocoaError {
  if url == "" {
    raise url_cocoa_error(-1000L) // NSURLErrorBadURL
  }
  match NSURL::parse(url) {
    Some(u) => u
    None => raise url_cocoa_error(-1000L)
  }
}

///|
/// Perform an asynchronous HTTP/HTTPS request via `NSURLSession.sharedSession`,
/// returning `(status_code, response_headers, body_bytes)`.
/// Raises `@Objc2Runtime.CocoaError` on invalid URL or transport failure.
pub async fn fetch_bytes_async(
  url : String,
  method_? : String = "GET",
  headers? : Array[(String, String)] = [],
  body? : Bytes? = None,
) -> (Int, Array[(String, String)], Bytes) raise @Objc2Runtime.CocoaError {
  let ns_url = parse_url_or_raise(url)
  let req = NSMutableURLRequest::request_with_url(ns_url)
  req.set_http_method(method_)
  for pair in headers {
    let (k, v) = pair
    req.set_value(Some(NSString::of(v)), for_http_header_field=k)
  }
  match body {
    Some(b) => req.set_http_body(Some(NSData::from_bytes(b)))
    None => ()
  }
  let session = NSURLSession::shared_session()
  let box = @Objc2Runtime.AsyncBox::new()
  let task = session.data_task_with_request_completion_handler_raw(
    req.as_nsurlrequest(),
    box.block_id_id_error(),
  )
  box.raise_if_thrown()
  box.cancel_with(task.as_object())
  defer task.as_nsurlsessiontask().cancel()
  task.as_nsurlsessiontask().resume_()
  let (data_opt, resp_opt) = box.wait_id_id_error()
  let (status, out_headers) : (Int, Array[(String, String)]) = match resp_opt {
    Some(resp_obj) =>
      match NSHTTPURLResponse::cast(resp_obj) {
        Some(http) => {
          let pairs : Array[(String, String)] = []
          for k, v in http.all_header_fields().iter2() {
            let ks = match NSString::cast(k) {
              Some(s) => s.to_string()
              None => k.description().unwrap_or("")
            }
            let vs = match NSString::cast(v) {
              Some(s) => s.to_string()
              None => v.description().unwrap_or("")
            }
            pairs.push((ks, vs))
          }
          (http.status_code().to_int(), pairs)
        }
        None => (200, [])
      }
    None => (0, [])
  }
  let out_bytes = match data_opt {
    Some(obj) => NSData::from_object(obj).to_bytes()
    None => b""
  }
  (status, out_headers, out_bytes)
}

///|
/// Decoded WebSocket message received from `ws_receive_async`.
#derive(Eq, Debug)
pub(all) enum WsMessage {
  Text(String)
  Binary(Bytes)
}

///|
pub extend WsMessage with Eq::{equal, not_equal}

///|
pub extend WsMessage with @debug.Debug::{to_repr}

///|
pub impl Show for WsMessage with output(self, logger) {
  match self {
    Text(s) => logger.write_string("Text(\{s})")
    Binary(b) => logger.write_string("Binary(\{b.length()} bytes)")
  }
}

///|
pub extend WsMessage with Show::{output, to_string}

///|
/// Open and resume an `NSURLSessionWebSocketTask` for `url` (`ws://` or `wss://`)
/// on `NSURLSession.sharedSession`.
pub fn connect_websocket(
  url : String,
  protocols? : Array[String] = [],
  headers? : Array[(String, String)] = [],
) -> NSURLSessionWebSocketTask raise @Objc2Runtime.CocoaError {
  let ns_url = parse_url_or_raise(url)
  let scheme = ns_url.scheme().unwrap_or("").to_lower()
  if scheme != "ws" && scheme != "wss" {
    raise url_cocoa_error(-1002L) // NSURLErrorUnsupportedURL
  }
  let session = NSURLSession::shared_session()
  let task = if headers.length() > 0 {
    let req = NSMutableURLRequest::request_with_url(ns_url)
    for pair in headers {
      let (k, v) = pair
      req.set_value(Some(NSString::of(v)), for_http_header_field=k)
    }
    if protocols.length() > 0 {
      req.set_value(
        Some(NSString::of(protocols.join(", "))),
        for_http_header_field="Sec-WebSocket-Protocol",
      )
    }
    session.web_socket_task_with_request(req.as_nsurlrequest())
  } else if protocols.length() > 0 {
    let ns_protos = NSArrayOf::from_array(protocols.map(NSString::of))
    session.web_socket_task_with_url_protocols(ns_url, ns_protos)
  } else {
    session.web_socket_task_with_url(ns_url)
  }
  task.as_nsurlsessiontask().resume_()
  task
}

///|
/// Send a UTF-8 text frame over `task` asynchronously.
pub async fn ws_send_text_async(
  task : NSURLSessionWebSocketTask,
  text : String,
) -> Unit raise @Objc2Runtime.CocoaError {
  task.send_message_async(NSURLSessionWebSocketMessage::new_with_string(text))
}

///|
/// Send a binary frame over `task` asynchronously.
pub async fn ws_send_bytes_async(
  task : NSURLSessionWebSocketTask,
  data : Bytes,
) -> Unit raise @Objc2Runtime.CocoaError {
  task.send_message_async(
    NSURLSessionWebSocketMessage::new_with_data(NSData::from_bytes(data)),
  )
}

///|
/// Receive the next text or binary message from `task` asynchronously.
pub async fn ws_receive_async(
  task : NSURLSessionWebSocketTask,
) -> WsMessage raise @Objc2Runtime.CocoaError {
  match task.receive_message_async() {
    None => raise url_cocoa_error(-1011L) // NSURLErrorBadServerResponse
    Some(msg) =>
      if msg.type_() == NSURLSessionWebSocketMessageType::string() {
        WsMessage::Text(msg.string().unwrap_or(""))
      } else {
        let bytes = match msg.data() {
          Some(d) => d.to_bytes()
          None => b""
        }
        WsMessage::Binary(bytes)
      }
  }
}

///|
/// Close `task` with a WebSocket close `code` (default `1000` normal closure)
/// and optional `reason` bytes.
pub fn ws_close(
  task : NSURLSessionWebSocketTask,
  code? : Int = 1000,
  reason? : Bytes = b"",
) -> Unit {
  let close_code = NSURLSessionWebSocketCloseCode::from_raw(code.to_int64())
  if reason.length() == 0 {
    task.cancel_with_close_code(close_code)
  } else {
    task.cancel_with_close_code(close_code, reason=NSData::from_bytes(reason))
  }
}
