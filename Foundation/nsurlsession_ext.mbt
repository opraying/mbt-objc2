///|
/// - **Overlay**: raii-async
///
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
fn extract_response_info(
  resp_opt : @Objc2Runtime.Object?,
) -> (Int32, String?, Array[(String, String)]) {
  match resp_opt {
    Some(resp_obj) => {
      let mime = match NSURLResponse::cast(resp_obj) {
        Some(r) => r.mime_type()
        None => None
      }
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
          (http.status_code().to_int(), mime, pairs)
        }
        None => (200, mime, [])
      }
    }
    None => (0, None, [])
  }
}

///|
/// Perform an asynchronous HTTP/HTTPS request via `NSURLSession.sharedSession`,
/// returning `(status_code, response_headers, body_bytes)`.
/// Raises `@Objc2Runtime.CocoaError` on invalid URL or transport failure.
pub async fn fetch_bytes_async(
  url : String,
  method_~ : String = "GET",
  headers~ : Array[(String, String)] = [],
  body~ : Bytes? = None,
) -> (Int32, Array[(String, String)], Bytes) raise @Objc2Runtime.CocoaError {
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
  let (status, _mime, out_headers) = extract_response_info(resp_opt)
  let out_bytes = match data_opt {
    Some(obj) => NSData::from_object(obj).to_bytes()
    None => b""
  }
  (status, out_headers, out_bytes)
}

///|
/// Check whether a MIME type / `Content-Type` header denotes Server-Sent Events
/// (`"text/event-stream"`, case-insensitive, ignoring optional `;parameters`).
pub fn is_sse_mime_type(mime_type : String?) -> Bool {
  match mime_type {
    None => false
    Some(raw) => {
      let base = match raw.split(";").next() {
        Some(part) => part.to_owned()
        None => raw
      }
      base.trim().to_lower() == "text/event-stream"
    }
  }
}

///|
priv enum HttpStreamEvent {
  Response(Int32, String?, Array[(String, String)])
  Chunk(Bytes)
  Complete(@Objc2Runtime.CocoaError?)
}

///|
/// Incremental HTTP/SSE response stream backed by an ephemeral `NSURLSession`
/// (`HTTPCookieStorage = nil`, `URLCache = nil`, `HTTPShouldSetCookies = false`)
/// with backpressure (`suspend()` / `resume_()`).
pub struct HttpStream {
  priv session : NSURLSession
  priv task : NSURLSessionDataTask
  priv queue : @Objc2Runtime.AsyncQueue[HttpStreamEvent]
  priv status : Int32
  priv mime : String?
  priv resp_headers : Array[(String, String)]
  priv pending_chunks : Ref[Int32]
  priv auto_paused : Ref[Bool]
  priv user_paused : Ref[Bool]
  priv closed : Ref[Bool]
  priv mut eof : Bool
}

///|
/// Open a streaming HTTP/HTTPS request on a strictly ephemeral `NSURLSession`
/// (`HTTPCookieStorage = nil`, `URLCache = nil`, `HTTPShouldSetCookies = false`,
/// `reload_ignoring_local_cache_data`) and await the initial response headers.
pub async fn open_http_stream(
  url : String,
  method_~ : String = "GET",
  headers~ : Array[(String, String)] = [],
  body~ : Bytes? = None,
  request_timeout_sec~ : Double = 30.0,
  resource_timeout_sec~ : Double = 86400.0,
) -> HttpStream raise @Objc2Runtime.CocoaError {
  let ns_url = parse_url_or_raise(url)
  let req = NSMutableURLRequest::request_with_url(ns_url)
  req.set_http_method(method_)
  req.set_timeout_interval(request_timeout_sec)
  req.set_cache_policy(
    NSURLRequestCachePolicy::reload_ignoring_local_cache_data(),
  )
  for pair in headers {
    let (k, v) = pair
    req.set_value(Some(NSString::of(v)), for_http_header_field=k)
  }
  match body {
    Some(b) => req.set_http_body(Some(NSData::from_bytes(b)))
    None => ()
  }
  let config = NSURLSessionConfiguration::ephemeral_session_configuration()
  config.set_http_cookie_storage(None)
  config.set_http_should_set_cookies(false)
  config.set_url_cache(None)
  config.set_request_cache_policy(
    NSURLRequestCachePolicy::reload_ignoring_local_cache_data(),
  )
  config.set_timeout_interval_for_request(request_timeout_sec)
  config.set_timeout_interval_for_resource(resource_timeout_sec)

  let queue : @Objc2Runtime.AsyncQueue[HttpStreamEvent] = @Objc2Runtime.AsyncQueue::unbounded()
  let pending_chunks = Ref(0)
  let auto_paused = Ref(false)
  let user_paused = Ref(false)
  let closed = Ref(false)

  let decl = @Objc2Runtime.ClassDecl::new(
      "Objc2FoundationHttpStreamDelegate_\{@Objc2Runtime.image_id()}",
    )
    .conform("NSURLSessionDataDelegate")
    .conform("NSURLSessionTaskDelegate")
    |> NSURLSessionDataDelegate::on_data_task_did_receive_response((
      _me,
      _sess,
      _data_task,
      response,
      complete,
    ) => {
      if closed.val {
        complete(NSURLSessionResponseDisposition::cancel())
        return
      }
      let (status, mime, resp_headers) = extract_response_info(
        Some(response.as_object()),
      )
      try
        queue.try_put(HttpStreamEvent::Response(status, mime, resp_headers))
      catch {
        _ => ()
      } noraise {
        _ => ()
      }
      complete(NSURLSessionResponseDisposition::allow())
    })
    |> NSURLSessionDataDelegate::on_data_task_did_receive_data((
      _me,
      _sess,
      data_task,
      data,
    ) => {
      if closed.val || data.len() <= 0L {
        return
      }
      let bytes = data.to_bytes()
      let enqueued = try queue.try_put(HttpStreamEvent::Chunk(bytes)) catch {
        _ => false
      } noraise {
        ok => ok
      }
      if enqueued {
        pending_chunks.val = pending_chunks.val + 1
        if !auto_paused.val && pending_chunks.val >= 16 {
          auto_paused.val = true
          data_task.as_nsurlsessiontask().suspend()
        }
      }
    })
    |> NSURLSessionTaskDelegate::on_task_did_complete_with_error((
      _me,
      sess,
      _task,
      err_opt,
    ) => {
      let cocoa_err = match err_opt {
        Some(e) => @Objc2Runtime.CocoaError::from_object(Some(e.as_object()))
        None => None
      }
      try queue.try_put(HttpStreamEvent::Complete(cocoa_err)) catch {
        _ => ()
      } noraise {
        _ => ()
      }
      sess.finish_tasks_and_invalidate()
    })

  let delegate_obj = decl.instance().unwrap()
  let session = NSURLSession::session_with_configuration_delegate(
    config,
    delegate=NSURLSessionDelegate::from_object(delegate_obj),
    delegate_queue=NSOperationQueue::main_queue(),
  )
  let task = session.data_task_with_request(req.as_nsurlrequest())
  task.as_nsurlsessiontask().resume_()

  let mut status = 0
  let mut mime : String? = None
  let mut resp_headers : Array[(String, String)] = []
  let mut eof = false
  let mut got_response = false
  while !got_response {
    let ev = queue.get() catch {
      e => {
        closed.val = true
        task.as_nsurlsessiontask().cancel()
        session.invalidate_and_cancel()
        queue.close()
        raise match @Objc2Runtime.CocoaError::from_error(e) {
          Some(ce) => ce
          None => url_cocoa_error(-999L)
        }
      }
    }
    match ev {
      Response(s, m, h) => {
        status = s
        mime = m
        resp_headers = h
        got_response = true
      }
      Complete(Some(err)) => {
        closed.val = true
        task.as_nsurlsessiontask().cancel()
        session.invalidate_and_cancel()
        queue.close()
        raise err
      }
      Complete(None) => {
        status = 200
        eof = true
        got_response = true
      }
      Chunk(_) => ()
    }
  }
  {
    session,
    task,
    queue,
    status,
    mime,
    resp_headers,
    pending_chunks,
    auto_paused,
    user_paused,
    closed,
    eof,
  }
}

///|
/// HTTP status code received for this stream (`200` for non-HTTP responses).
pub fn HttpStream::status_code(self : HttpStream) -> Int32 {
  self.status
}

///|
/// Response MIME type reported by `NSURLResponse.MIMEType`, if present.
pub fn HttpStream::mime_type(self : HttpStream) -> String? {
  self.mime
}

///|
/// Response headers received for this stream.
pub fn HttpStream::headers(self : HttpStream) -> Array[(String, String)] {
  self.resp_headers
}

///|
/// `true` when `status_code() == 200` and `is_sse_mime_type(mime_type())`.
pub fn HttpStream::is_sse_response(self : HttpStream) -> Bool {
  self.status == 200 && is_sse_mime_type(self.mime)
}

///|
/// Apply backpressure by suspending the underlying `NSURLSessionDataTask`.
pub fn HttpStream::suspend(self : HttpStream) -> Unit {
  if !self.closed.val {
    self.user_paused.val = true
    self.task.as_nsurlsessiontask().suspend()
  }
}

///|
/// Resume the underlying `NSURLSessionDataTask` after `suspend()`.
pub fn HttpStream::resume_(self : HttpStream) -> Unit {
  if !self.closed.val {
    self.user_paused.val = false
    self.auto_paused.val = false
    self.task.as_nsurlsessiontask().resume_()
  }
}

///|
/// `true` if the underlying `NSURLSessionDataTask` is currently suspended.
pub fn HttpStream::is_suspended(self : HttpStream) -> Bool {
  self.task.as_nsurlsessiontask().state().to_raw() ==
  NSURLSessionTaskStateSuspended
}

///|
/// Read the next response body chunk, returning `None` on clean EOF or `close()`.
/// Raises `@Objc2Runtime.CocoaError` on transport failure.
pub async fn HttpStream::next_chunk(
  self : HttpStream,
) -> Bytes? raise @Objc2Runtime.CocoaError {
  if self.eof || self.closed.val {
    return None
  }
  while true {
    let ev = try self.queue.get() catch {
      _ => {
        self.eof = true
        return None
      }
    } noraise {
      e => e
    }
    match ev {
      Chunk(bytes) => {
        if self.pending_chunks.val > 0 {
          self.pending_chunks.val = self.pending_chunks.val - 1
        }
        if self.auto_paused.val &&
          !self.user_paused.val &&
          !self.closed.val &&
          self.pending_chunks.val < 8 {
          self.auto_paused.val = false
          self.task.as_nsurlsessiontask().resume_()
        }
        return Some(bytes)
      }
      Complete(err_opt) => {
        self.eof = true
        let was_closed = self.closed.val
        self.close()
        match err_opt {
          Some(err) => if !was_closed && !err.is_cancelled() { raise err }
          None => ()
        }
        return None
      }
      Response(_) => continue
    }
  }
  None
}

///|
/// Idempotently cancel the task, invalidate the ephemeral `NSURLSession`,
/// and close the internal chunk queue.
pub fn HttpStream::close(self : HttpStream) -> Unit {
  if !self.closed.val {
    self.closed.val = true
    self.task.as_nsurlsessiontask().cancel()
    self.session.invalidate_and_cancel()
    self.queue.close()
  }
}

///|
/// `true` after `close()` has been called.
pub fn HttpStream::is_closed(self : HttpStream) -> Bool {
  self.closed.val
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
pub impl Show for WsMessage with fn output(self, logger) {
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
  protocols~ : Array[String] = [],
  headers~ : Array[(String, String)] = [],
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
fn truncate_utf8_bytes(bytes : Bytes, max_len : Int32) -> Bytes {
  if bytes.length() <= max_len {
    return bytes
  }
  let mut end = max_len
  while end > 0 && (bytes[end].to_int() & 0xC0) == 0x80 && max_len - end < 4 {
    end = end - 1
  }
  bytes[:end].to_owned()
}

///|
/// Close `task` with a WebSocket close `code` (default `1000` normal closure;
/// RFC 6455 `1005` `NoStatusReceived` maps to `1000` `NormalClosure`)
/// and optional `reason` bytes (truncated on a UTF-8 boundary to `<= 123` bytes).
pub fn ws_close(
  task : NSURLSessionWebSocketTask,
  code~ : Int32 = 1000,
  reason~ : Bytes = b"",
) -> Unit {
  let mapped = if code == 1005 { 1000 } else { code }
  let close_code = NSURLSessionWebSocketCloseCode::from_raw(mapped.to_int64())
  let trimmed = truncate_utf8_bytes(reason, 123)
  if trimmed.length() == 0 {
    task.cancel_with_close_code(close_code)
  } else {
    task.cancel_with_close_code(close_code, reason=NSData::from_bytes(trimmed))
  }
}
