///|
/// - **Overlay**: raii-async
///
/// Native `async` TCP/UDP networking (`NWAsyncListener` + `NWAsyncConnection`) over
/// Apple's `Network.framework`, bridged to MoonBit coroutines via
/// `@Objc2Runtime.AsyncBox` and `@Objc2Runtime.AsyncStream` with zero MoonBit
/// RC operations on background GCD worker queues.

///|
extern "C" fn objc2_nw_listener_create_loopback(
  port : Int32,
  is_udp : Int32,
) -> NullableObject = "objc2_nw_listener_create_loopback"

///|
#borrow(listener, ready_box, accept_stream)
extern "C" fn objc2_nw_listener_start_async(
  listener : Object,
  ready_box : @Objc2Runtime.AsyncBox,
  accept_stream : @Objc2Runtime.AsyncStream,
) -> Unit = "objc2_nw_listener_start_async"

///|
#borrow(listener)
extern "C" fn objc2_nw_listener_get_port_u16(listener : Object) -> Int32 = "objc2_nw_listener_get_port_u16"

///|
#borrow(listener)
extern "C" fn objc2_nw_listener_cancel_sync(listener : Object) -> Unit = "objc2_nw_listener_cancel_sync"

///|
#borrow(host)
extern "C" fn objc2_nw_connection_create_endpoint(
  host : Bytes,
  port : Int32,
  is_udp : Int32,
) -> NullableObject = "objc2_nw_connection_create_endpoint"

///|
#borrow(conn, ready_box, waiting_stream)
extern "C" fn objc2_nw_connection_start_async_ex(
  conn : Object,
  ready_box : @Objc2Runtime.AsyncBox,
  fail_on_waiting : Int32,
  waiting_stream : @Objc2Runtime.AsyncStream,
) -> Unit = "objc2_nw_connection_start_async_ex"

///|
#borrow(conn, data, done_box)
extern "C" fn objc2_nw_connection_send_async(
  conn : Object,
  data : Bytes,
  is_complete : Int32,
  is_datagram : Int32,
  done_box : @Objc2Runtime.AsyncBox,
) -> Unit = "objc2_nw_connection_send_async"

///|
#borrow(conn, recv_box)
extern "C" fn objc2_nw_connection_receive_async(
  conn : Object,
  min_len : Int32,
  max_len : Int32,
  message_mode : Int32,
  recv_box : @Objc2Runtime.AsyncBox,
) -> Unit = "objc2_nw_connection_receive_async"

///|
#borrow(conn)
extern "C" fn objc2_nw_connection_cancel_sync(conn : Object) -> Unit = "objc2_nw_connection_cancel_sync"

///|
#borrow(box)
extern "C" fn objc2_nw_async_box_get_i0(box : @Objc2Runtime.AsyncBox) -> Int64 = "objc2_async_box_get_i0"

///|
#borrow(box)
extern "C" fn objc2_nw_async_box_get_i1(box : @Objc2Runtime.AsyncBox) -> Int64 = "objc2_async_box_get_i1"

///|
#borrow(obj)
extern "C" fn objc2_nw_keep_alive(obj : Object) -> Unit = "objc2_keep_alive"

///|
fn nw_extract_nsdata_bytes(nsdata : Object) -> Bytes {
  let len = @Objc2Runtime.msg_send_i64(
    nsdata,
    @Objc2Runtime.sel_register(b"length"),
  ).to_int()
  if len <= 0 {
    return b""
  }
  let ptr = @Objc2Runtime.msg_send_ptr(
    nsdata,
    @Objc2Runtime.sel_register(b"bytes"),
  )
  let out = @Objc2Runtime.ptr_read_bytes(ptr, len)
  objc2_nw_keep_alive(nsdata)
  out
}

///|
/// Asynchronous TCP/UDP network listener wrapping `nw_listener_t`.
pub struct NWAsyncListener {
  priv raw : Object
  priv accept_stream : @Objc2Runtime.AsyncStream
  priv is_datagram : Bool
  priv mut started : Bool
  priv mut start_result : Result[Int32, Int32]?
  priv mut cancelled : Bool
}

///|
/// Create a plain TCP listener bound strictly to `127.0.0.1` (`lo0`).
/// Passing `port = 0` (the default) lets the kernel assign an ephemeral port
/// once `start_async()` reaches `nw_listener_state_ready`.
pub fn NWAsyncListener::tcp_loopback(port~ : Int32 = 0) -> NWAsyncListener? {
  match @Objc2Runtime.adopt_object(objc2_nw_listener_create_loopback(port, 0)) {
    Some(raw) =>
      Some({
        raw,
        accept_stream: @Objc2Runtime.AsyncStream::new(),
        is_datagram: false,
        started: false,
        start_result: None,
        cancelled: false,
      })
    None => None
  }
}

///|
/// Create a plain UDP listener bound strictly to `127.0.0.1` (`lo0`).
pub fn NWAsyncListener::udp_loopback(port~ : Int32 = 0) -> NWAsyncListener? {
  match @Objc2Runtime.adopt_object(objc2_nw_listener_create_loopback(port, 1)) {
    Some(raw) =>
      Some({
        raw,
        accept_stream: @Objc2Runtime.AsyncStream::new(),
        is_datagram: true,
        started: false,
        start_result: None,
        cancelled: false,
      })
    None => None
  }
}

///|
/// Create an `NWAsyncListener` from custom `nw_parameters_t`.
pub fn NWAsyncListener::from_parameters(
  parameters : NWParameters,
  is_datagram~ : Bool = false,
) -> NWAsyncListener? {
  match nw_listener_create(parameters.0).map(fn(o) { o.as_object() }) {
    Some(raw) =>
      Some({
        raw,
        accept_stream: @Objc2Runtime.AsyncStream::new(),
        is_datagram,
        started: false,
        start_result: None,
        cancelled: false,
      })
    None => None
  }
}

///|
/// Underlying `nw_listener_t` Objective-C object.
pub fn NWAsyncListener::as_object(self : NWAsyncListener) -> Object {
  self.raw
}

///|
/// The underlying `nw_listener_t` handle.
pub fn NWAsyncListener::listener(self : NWAsyncListener) -> NWListener {
  NWListener(self.raw)
}

///|
/// Bound local port (`0` before `nw_listener_state_ready` when created with `port = 0`).
pub fn NWAsyncListener::port(self : NWAsyncListener) -> Int32 {
  objc2_nw_listener_get_port_u16(self.raw)
}

///|
/// Start the listener on a serial GCD queue and suspend until it reaches
/// `nw_listener_state_ready`, returning `Ok(bound_port)` or `Err(error_code)`.
pub async fn NWAsyncListener::start_async(
  self : NWAsyncListener,
) -> Result[Int32, Int32] {
  if self.started {
    return match self.start_result {
      Some(Ok(_)) => Ok(self.port())
      Some(Err(e)) => Err(e)
      None => Ok(self.port())
    }
  }
  if self.cancelled {
    return Err(89)
  }
  self.started = true
  let ready_box = @Objc2Runtime.AsyncBox::new()
  errdefer {
    self.started = false
    self.cancel()
  }
  objc2_nw_listener_start_async(self.raw, ready_box, self.accept_stream)
  let code = ready_box.wait_i64().to_int()
  let res = if code == 0 { Ok(self.port()) } else { Err(code) }
  self.start_result = Some(res)
  res
}

///|
/// Suspend until an inbound `NWAsyncConnection` is accepted, returning `None` once
/// the listener is cancelled or failed and all queued connections are drained.
pub async fn NWAsyncListener::accept_async(
  self : NWAsyncListener,
) -> NWAsyncConnection? {
  if !self.started {
    match self.start_async() {
      Ok(_) => ()
      Err(_) => return None
    }
  }
  errdefer self.cancel()
  while true {
    match self.accept_stream.next_id() {
      None => return None
      Some(Some(conn_obj)) =>
        return Some({
          raw: conn_obj,
          waiting_stream: @Objc2Runtime.AsyncStream::new(),
          is_datagram: self.is_datagram,
          started: false,
          start_result: None,
          cancelled: false,
        })
      Some(None) => continue
    }
  }
  None
}

///|
/// Cancel the listener and close its incoming connection stream.
pub fn NWAsyncListener::cancel(self : NWAsyncListener) -> Unit {
  self.cancelled = true
  self.accept_stream.close()
  objc2_nw_listener_cancel_sync(self.raw)
}

///|
/// Asynchronous TCP/UDP network connection wrapping `nw_connection_t`.
pub struct NWAsyncConnection {
  priv raw : Object
  priv waiting_stream : @Objc2Runtime.AsyncStream
  priv is_datagram : Bool
  priv mut started : Bool
  priv mut start_result : Result[Unit, Int32]?
  priv mut cancelled : Bool
}

///|
/// Create an outbound plain TCP `NWAsyncConnection` targeting `host:port`.
pub fn NWAsyncConnection::connect_tcp(
  host : String,
  port : Int32,
) -> NWAsyncConnection? {
  let host_utf8 = nw_string_to_utf8(host)
  match
    @Objc2Runtime.adopt_object(
      objc2_nw_connection_create_endpoint(host_utf8, port, 0),
    ) {
    Some(raw) =>
      Some({
        raw,
        waiting_stream: @Objc2Runtime.AsyncStream::new(),
        is_datagram: false,
        started: false,
        start_result: None,
        cancelled: false,
      })
    None => None
  }
}

///|
/// Create an outbound plain UDP `NWAsyncConnection` targeting `host:port`.
pub fn NWAsyncConnection::connect_udp(
  host : String,
  port : Int32,
) -> NWAsyncConnection? {
  let host_utf8 = nw_string_to_utf8(host)
  match
    @Objc2Runtime.adopt_object(
      objc2_nw_connection_create_endpoint(host_utf8, port, 1),
    ) {
    Some(raw) =>
      Some({
        raw,
        waiting_stream: @Objc2Runtime.AsyncStream::new(),
        is_datagram: true,
        started: false,
        start_result: None,
        cancelled: false,
      })
    None => None
  }
}

///|
/// Create an `NWAsyncConnection` from custom `nw_endpoint_t` and `nw_parameters_t`.
pub fn NWAsyncConnection::from_endpoint(
  endpoint : NWEndpoint,
  parameters : NWParameters,
  is_datagram~ : Bool = false,
) -> NWAsyncConnection? {
  let raw = nw_connection_create(endpoint.0, parameters.0).as_object()
  Some({
    raw,
    waiting_stream: @Objc2Runtime.AsyncStream::new(),
    is_datagram,
    started: false,
    start_result: None,
    cancelled: false,
  })
}

///|
/// Underlying `nw_connection_t` Objective-C object.
pub fn NWAsyncConnection::as_object(self : NWAsyncConnection) -> Object {
  self.raw
}

///|
/// The underlying `nw_connection_t` handle.
pub fn NWAsyncConnection::connection(self : NWAsyncConnection) -> NWConnection {
  NWConnection(self.raw)
}

///|
/// Start the connection on a serial GCD queue and suspend until it reaches
/// `nw_connection_state_ready`, returning `Ok(())` or `Err(error_code)`.
///
/// Pass `fail_on_waiting = true` on iOS/mobile targets to fail fast (and cancel
/// the connection) if the path enters `nw_connection_state_waiting` (e.g.
/// airplane mode, network handoff, or denied Local Network permission) instead
/// of suspending indefinitely. When `fail_on_waiting = false` (default),
/// waiting error codes can be observed asynchronously via
/// `next_waiting_error_async()`.
pub async fn NWAsyncConnection::start_async(
  self : NWAsyncConnection,
  fail_on_waiting~ : Bool = false,
) -> Result[Unit, Int32] {
  if self.started {
    return match self.start_result {
      Some(res) => res
      None => Ok(())
    }
  }
  if self.cancelled {
    return Err(89)
  }
  self.started = true
  let ready_box = @Objc2Runtime.AsyncBox::new()
  errdefer {
    self.started = false
    self.cancel()
  }
  objc2_nw_connection_start_async_ex(
    self.raw,
    ready_box,
    if fail_on_waiting {
      1
    } else {
      0
    },
    self.waiting_stream,
  )
  let code = ready_box.wait_i64().to_int()
  let res = if code == 0 { Ok(()) } else { Err(code) }
  self.start_result = Some(res)
  res
}

///|
/// Suspend until the connection emits a `nw_connection_state_waiting` error
/// code (POSIX / DNS / TLS), or return `None` once the connection is failed or
/// cancelled. Useful for surfacing offline / Local Network permission UI while
/// `start_async()` waits for connectivity.
pub async fn NWAsyncConnection::next_waiting_error_async(
  self : NWAsyncConnection,
) -> Int32? {
  match self.waiting_stream.next_i64() {
    Some(code) => Some(code.to_int())
    None => None
  }
}

///|
/// Send `data` over the connection asynchronously.
/// For TCP streams, setting `is_complete = true` sends a write-close (FIN)
/// after `data`. For UDP connections, each call sends an atomic datagram.
pub async fn NWAsyncConnection::send_async(
  self : NWAsyncConnection,
  data : Bytes,
  is_complete~ : Bool = false,
) -> Result[Unit, Int32] {
  if !self.started {
    match self.start_async() {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
  }
  let done_box = @Objc2Runtime.AsyncBox::new()
  errdefer self.cancel()
  objc2_nw_connection_send_async(
    self.raw,
    data,
    if is_complete {
      1
    } else {
      0
    },
    if self.is_datagram {
      1
    } else {
      0
    },
    done_box,
  )
  let code = done_box.wait_i64().to_int()
  if code == 0 {
    Ok(())
  } else {
    Err(code)
  }
}

///|
async fn NWAsyncConnection::receive_internal_async(
  self : NWAsyncConnection,
  min_len : Int32,
  max_len : Int32,
  message_mode : Int32,
) -> Result[(Bytes, Bool), Int32] {
  if !self.started {
    match self.start_async() {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
  }
  let recv_box = @Objc2Runtime.AsyncBox::new()
  errdefer self.cancel()
  objc2_nw_connection_receive_async(
    self.raw,
    min_len,
    max_len,
    message_mode,
    recv_box,
  )
  let data_opt = recv_box.wait_id()
  let err_code = objc2_nw_async_box_get_i0(recv_box).to_int()
  let is_complete = objc2_nw_async_box_get_i1(recv_box) != 0L
  if err_code != 0 {
    Err(err_code)
  } else {
    let bytes = match data_opt {
      Some(nsdata) => nw_extract_nsdata_bytes(nsdata)
      None => b""
    }
    Ok((bytes, is_complete))
  }
}

///|
/// Receive between `min_len` and `max_len` bytes asynchronously, returning
/// `Ok((bytes, is_complete))` (`(b"", true)` on clean EOF) or `Err(error_code)`.
pub async fn NWAsyncConnection::receive_async(
  self : NWAsyncConnection,
  min_len~ : Int32 = 1,
  max_len~ : Int32 = 65536,
) -> Result[(Bytes, Bool), Int32] {
  self.receive_internal_async(min_len, max_len, 0)
}

///|
/// Receive a single complete datagram / logical message asynchronously
/// (`nw_connection_receive_message`), returning `Ok((bytes, is_complete))`
/// or `Err(error_code)`.
pub async fn NWAsyncConnection::receive_message_async(
  self : NWAsyncConnection,
) -> Result[(Bytes, Bool), Int32] {
  self.receive_internal_async(1, 65536, 1)
}

///|
/// Cancel the connection and release its network resources.
pub fn NWAsyncConnection::cancel(self : NWAsyncConnection) -> Unit {
  self.cancelled = true
  self.waiting_stream.close()
  objc2_nw_connection_cancel_sync(self.raw)
}

///|
/// Error raised by `NWConnectionStream` I/O operations on non-zero
/// `Network.framework` error codes.
pub(all) suberror NWAsyncError {
  NWAsyncError(code~ : Int32)
}

///|
pub impl Show for NWAsyncError with fn output(self, logger) {
  let NWAsyncError(code~) = self
  logger.write_string("NWAsyncError(code=\{code})")
}

///|
pub extend NWAsyncError with Show::{output, to_string}

///|
/// Buffered `@io.BinaryReader` / `@io.BinaryWriter` adapter over an
/// `NWAsyncConnection`.
pub struct NWConnectionStream {
  priv conn : NWAsyncConnection
  priv reader_ctrl : @io.BinaryReaderController
  priv writer_ctrl : @io.BinaryWriterController
  priv mut eof : Bool
}

///|
/// Wrap `self` in an `NWConnectionStream` implementing `@io.BinaryReader` and
/// `@io.BinaryWriter`.
pub fn NWAsyncConnection::stream(
  self : NWAsyncConnection,
) -> NWConnectionStream {
  {
    conn: self,
    reader_ctrl: @io.BinaryReaderController(),
    writer_ctrl: @io.BinaryWriterController(),
    eof: false,
  }
}

///|
/// Return the underlying `NWAsyncConnection`.
pub fn NWConnectionStream::connection(
  self : NWConnectionStream,
) -> NWAsyncConnection {
  self.conn
}

///|
pub impl @io.BinaryReader for NWConnectionStream

///|
impl @io.BinaryReaderImpl for NWConnectionStream with fn name(_self) {
  "@Network.NWConnectionStream"
}

///|
impl @io.BinaryReaderImpl for NWConnectionStream with fn get_controller(self) {
  self.reader_ctrl
}

///|
impl @io.BinaryReaderImpl for NWConnectionStream with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  if self.eof || max_len <= 0 {
    return 0
  }
  while true {
    match self.conn.receive_async(min_len=1, max_len~) {
      Err(code) => raise NWAsyncError(code~)
      Ok((bytes, is_complete)) => {
        let n = bytes.length()
        if n > 0 {
          buf.blit_from_bytes(offset, bytes, 0, n)
          if is_complete {
            self.eof = true
          }
          return n
        }
        if is_complete {
          self.eof = true
          return 0
        }
      }
    }
  }
  0
}

///|
pub extend NWConnectionStream with @io.BinaryReader::{
  read_into,
  read,
  read_at_least,
  peek,
  peek_at_least,
  read_exactly,
  drop_exactly,
  peek_exactly,
  read_all,
  drop_all,
  read_until,
  peek_until,
}

///|
pub impl @io.BinaryWriter for NWConnectionStream

///|
impl @io.BinaryWriterImpl for NWConnectionStream with fn name(_self) {
  "@Network.NWConnectionStream"
}

///|
impl @io.BinaryWriterImpl for NWConnectionStream with fn get_controller(self) {
  self.writer_ctrl
}

///|
impl @io.BinaryWriterImpl for NWConnectionStream with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if len <= 0 {
    return 0
  }
  let chunk = if offset == 0 && len == buf.length() {
    buf
  } else {
    buf[offset:offset + len].to_owned()
  }
  match self.conn.send_async(chunk) {
    Ok(_) => len
    Err(code) => raise NWAsyncError(code~)
  }
}

///|
impl @io.BinaryWriterImpl for NWConnectionStream with fn flush_partial_data(
  self,
) {
  ignore(self)
}

///|
pub extend NWConnectionStream with @io.BinaryWriter::{
  write,
  write_reader,
  flush_partial_data,
}
