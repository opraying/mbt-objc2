///|
/// Ergonomic covers for Apple's `Network` framework (`nw_*` objects).
///
/// Under Objective-C / ARC interop, all `nw_*` objects (`nw_endpoint_t`,
/// `nw_parameters_t`, `nw_path_monitor_t`, …) are Objective-C `OS_nw_*`
/// instances managed by MoonBit GC as `@Objc2Runtime.Object`.
/// Translator-generated `nw_*_create*` / `nw_*_copy*` / `nw_*_get_*`
/// functions automatically wrap `+1` `OS_OBJECT_RETURNS_RETAINED` objects
/// and C strings; `nw_stub.c` provides NUL-terminated `Bytes` input helpers
/// and `NW_PARAMETERS_DEFAULT_CONFIGURATION` / `DISABLE_PROTOCOL` presets.

///|
#borrow(host, port)
extern "C" fn objc2_nw_cover_endpoint_create_host(
  host : Bytes,
  port : Bytes,
) -> NullableObject = "objc2_nw_cover_endpoint_create_host"

///|
#borrow(url)
extern "C" fn objc2_nw_cover_endpoint_create_url(url : Bytes) -> NullableObject = "objc2_nw_cover_endpoint_create_url"

///|
#borrow(name, type_, domain)
extern "C" fn objc2_nw_cover_endpoint_create_bonjour(
  name : Bytes,
  type_ : Bytes,
  domain : Bytes,
) -> NullableObject = "objc2_nw_cover_endpoint_create_bonjour"

///|
extern "C" fn objc2_nw_cover_parameters_tcp_tls() -> NullableObject = "objc2_nw_cover_parameters_tcp_tls"

///|
extern "C" fn objc2_nw_cover_parameters_tcp_plain() -> NullableObject = "objc2_nw_cover_parameters_tcp_plain"

///|
extern "C" fn objc2_nw_cover_parameters_udp_dtls() -> NullableObject = "objc2_nw_cover_parameters_udp_dtls"

///|
extern "C" fn objc2_nw_cover_parameters_udp_plain() -> NullableObject = "objc2_nw_cover_parameters_udp_plain"

///|
fn nw_string_to_utf8(s : String) -> Bytes {
  let buf : Array[Byte] = []
  for ch in s {
    let cp = ch.to_int()
    if cp <= 0x7F {
      buf.push(cp.to_byte())
    } else if cp <= 0x7FF {
      buf.push((0xC0 | (cp >> 6)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else if cp <= 0xFFFF {
      buf.push((0xE0 | (cp >> 12)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else {
      buf.push((0xF0 | (cp >> 18)).to_byte())
      buf.push((0x80 | ((cp >> 12) & 0x3F)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    }
  }
  Bytes::from_array(buf[:])
}

///|
fn nw_utf8_to_string(bytes : Bytes) -> String {
  if bytes.length() == 0 {
    ""
  } else {
    @Objc2Runtime.nsstring_to_string(@Objc2Runtime.nsstring_from_utf8(bytes))
  }
}

///|
/// Create a host network endpoint (`nw_endpoint_create_host`) from UTF-8 `Bytes`.
pub fn nw_endpoint_host(host : Bytes, port : Bytes) -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_endpoint_create_host(host, port))
}

///|
/// Create a host network endpoint (`nw_endpoint_create_host`) from MoonBit `String`s.
pub fn nw_endpoint_host_str(host : String, port : String) -> Object? {
  nw_endpoint_host(nw_string_to_utf8(host), nw_string_to_utf8(port))
}

///|
/// Create a URL network endpoint (`nw_endpoint_create_url`) from UTF-8 `Bytes`.
pub fn nw_endpoint_url_of(url : Bytes) -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_endpoint_create_url(url))
}

///|
/// Create a URL network endpoint (`nw_endpoint_create_url`) from a MoonBit `String`.
pub fn nw_endpoint_url_str(url : String) -> Object? {
  nw_endpoint_url_of(nw_string_to_utf8(url))
}

///|
/// Create a Bonjour service endpoint (`nw_endpoint_create_bonjour_service`).
pub fn nw_endpoint_bonjour(
  name : Bytes,
  service_type : Bytes,
  domain : Bytes,
) -> Object? {
  @Objc2Runtime.adopt_object(
    objc2_nw_cover_endpoint_create_bonjour(name, service_type, domain),
  )
}

///|
/// Copy the endpoint's hostname (`nw_endpoint_get_hostname`) as MoonBit `Bytes`.
pub fn nw_endpoint_hostname(endpoint : Object) -> Bytes {
  nw_endpoint_get_hostname(endpoint)
}

///|
/// Copy the endpoint's hostname (`nw_endpoint_get_hostname`) as a MoonBit `String`.
pub fn nw_endpoint_hostname_str(endpoint : Object) -> String {
  nw_utf8_to_string(nw_endpoint_get_hostname(endpoint))
}

///|
/// Copy the endpoint's port string (`nw_endpoint_copy_port_string`) as MoonBit `Bytes`.
pub fn nw_endpoint_port_bytes(endpoint : Object) -> Bytes {
  nw_endpoint_copy_port_string(endpoint)
}

///|
/// Copy the endpoint's port string (`nw_endpoint_copy_port_string`) as a MoonBit `String`.
pub fn nw_endpoint_port_str(endpoint : Object) -> String {
  nw_utf8_to_string(nw_endpoint_copy_port_string(endpoint))
}

///|
/// Copy the endpoint's formatted IP address string (`nw_endpoint_copy_address_string`).
pub fn nw_endpoint_address_bytes(endpoint : Object) -> Bytes {
  nw_endpoint_copy_address_string(endpoint)
}

///|
/// Copy the endpoint's URL (`nw_endpoint_get_url`) as MoonBit `Bytes`.
pub fn nw_endpoint_url_bytes(endpoint : Object) -> Bytes {
  nw_endpoint_get_url(endpoint)
}

///|
/// Copy the endpoint's URL (`nw_endpoint_get_url`) as a MoonBit `String`.
pub fn nw_endpoint_url_string(endpoint : Object) -> String {
  nw_utf8_to_string(nw_endpoint_get_url(endpoint))
}

///|
/// Copy a Bonjour endpoint's service name (`nw_endpoint_get_bonjour_service_name`).
pub fn nw_endpoint_bonjour_name(endpoint : Object) -> Bytes {
  nw_endpoint_get_bonjour_service_name(endpoint)
}

///|
/// Copy a Bonjour endpoint's service type (`nw_endpoint_get_bonjour_service_type`).
pub fn nw_endpoint_bonjour_type(endpoint : Object) -> Bytes {
  nw_endpoint_get_bonjour_service_type(endpoint)
}

///|
/// Copy a Bonjour endpoint's domain (`nw_endpoint_get_bonjour_service_domain`).
pub fn nw_endpoint_bonjour_domain(endpoint : Object) -> Bytes {
  nw_endpoint_get_bonjour_service_domain(endpoint)
}

///|
/// Create default TLS-over-TCP `nw_parameters_t`
/// (`nw_parameters_create_secure_tcp(NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION)`).
pub fn nw_tcp_tls_parameters() -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_parameters_tcp_tls())
}

///|
/// Create plain TCP `nw_parameters_t` with TLS disabled
/// (`nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION)`).
pub fn nw_tcp_plain_parameters() -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_parameters_tcp_plain())
}

///|
/// Create default DTLS-over-UDP `nw_parameters_t`
/// (`nw_parameters_create_secure_udp(NW_PARAMETERS_DEFAULT_CONFIGURATION, NW_PARAMETERS_DEFAULT_CONFIGURATION)`).
pub fn nw_udp_dtls_parameters() -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_parameters_udp_dtls())
}

///|
/// Create plain UDP `nw_parameters_t` with DTLS disabled
/// (`nw_parameters_create_secure_udp(NW_PARAMETERS_DISABLE_PROTOCOL, NW_PARAMETERS_DEFAULT_CONFIGURATION)`).
pub fn nw_udp_plain_parameters() -> Object? {
  @Objc2Runtime.adopt_object(objc2_nw_cover_parameters_udp_plain())
}

///|
/// Create empty `nw_parameters_t` (`nw_parameters_create`) with `+1` ownership.
pub fn nw_default_parameters() -> Object? {
  nw_parameters_create().map(fn(o) { o.as_object() })
}

///|
/// Create an offline `nw_path_monitor_t` (`nw_path_monitor_create`) with `+1` ownership.
pub fn nw_path_monitor() -> Object? {
  nw_path_monitor_create().map(fn(o) { o.as_object() })
}

///|
/// Create an offline `nw_path_monitor_t` restricted to `interface_type`
/// (`nw_path_monitor_create_with_type`).
pub fn nw_path_monitor_for_interface(interface_type : Int) -> Object? {
  nw_path_monitor_create_with_type(interface_type).map(fn(o) { o.as_object() })
}
///|
extern "C" fn objc2_nw_cover_main_queue() -> NullableObject = "objc2_nw_cover_main_queue"

///|
extern "C" fn objc2_nw_cover_context(which : Int) -> NullableObject = "objc2_nw_cover_context"

///|
#borrow(bytes)
extern "C" fn objc2_nw_cover_data_create(bytes : Bytes) -> NullableObject = "objc2_nw_cover_data_create"

///|
#borrow(data)
extern "C" fn objc2_nw_cover_data_size(data : Object) -> Int = "objc2_nw_cover_data_size"

///|
#borrow(data, out)
extern "C" fn objc2_nw_cover_data_copy(data : Object, out : FixedArray[Byte]) -> Unit = "objc2_nw_cover_data_copy"

///|
/// The main dispatch queue, for `set_queue`: the typed handlers
/// (`NWConnection::set_state_changed_handler`, `receive`, `send`, …) then run
/// on the main thread while it runs its loop (`NSApplication::run`,
/// `@Objc2Runtime.pump_main_run_loop_ms`). MoonBit closures must not run on
/// a background queue.
pub fn main_queue() -> Object {
  @Objc2Runtime.adopt_object(objc2_nw_cover_main_queue()).unwrap()
}

///|
/// `NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT`: one complete message per send.
pub fn NWContentContext::default_message() -> NWContentContext {
  NWContentContext(@Objc2Runtime.adopt_object(objc2_nw_cover_context(0)).unwrap())
}

///|
/// `NW_CONNECTION_FINAL_MESSAGE_CONTEXT`: the last message (closes the write side).
pub fn NWContentContext::final_message() -> NWContentContext {
  NWContentContext(@Objc2Runtime.adopt_object(objc2_nw_cover_context(1)).unwrap())
}

///|
/// `NW_CONNECTION_DEFAULT_STREAM_CONTEXT`: stream bytes without message boundaries.
pub fn NWContentContext::default_stream() -> NWContentContext {
  NWContentContext(@Objc2Runtime.adopt_object(objc2_nw_cover_context(2)).unwrap())
}

///|
/// A `dispatch_data_t` holding a copy of `bytes` (the `content` of
/// `NWConnection::send`).
pub fn nw_data_of_bytes(bytes : Bytes) -> Object {
  @Objc2Runtime.adopt_object(objc2_nw_cover_data_create(bytes)).unwrap()
}

///|
/// The bytes of a `dispatch_data_t` (the `content` of an
/// `NWConnection::receive` completion).
pub fn nw_data_to_bytes(data : Object) -> Bytes {
  let n = objc2_nw_cover_data_size(data)
  if n <= 0 {
    return b""
  }
  let buf = FixedArray::make(n, b'\x00')
  objc2_nw_cover_data_copy(data, buf)
  Bytes::from_array(buf[:])
}
