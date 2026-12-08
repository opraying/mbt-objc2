///|
/// - **Overlay**: c-procedural
///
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
/// The endpoint's URL (`nw_endpoint_get_url`); `""` for non-URL endpoints.
pub fn NWEndpoint::url_string(self : NWEndpoint) -> String {
  nw_endpoint_get_url(self.0)
}

///|
/// TCP parameters (`nw_parameters_create_secure_tcp`): TLS with the default
/// configuration when `tls`, else plain TCP.
pub fn NWParameters::tcp(tls~ : Bool = false) -> NWParameters {
  let o = if tls {
    objc2_nw_cover_parameters_tcp_tls()
  } else {
    objc2_nw_cover_parameters_tcp_plain()
  }
  NWParameters(@Objc2Runtime.adopt_object(o).unwrap())
}

///|
/// UDP parameters (`nw_parameters_create_secure_udp`): DTLS with the
/// default configuration when `dtls`, else plain UDP.
pub fn NWParameters::udp(dtls~ : Bool = false) -> NWParameters {
  let o = if dtls {
    objc2_nw_cover_parameters_udp_dtls()
  } else {
    objc2_nw_cover_parameters_udp_plain()
  }
  NWParameters(@Objc2Runtime.adopt_object(o).unwrap())
}

///|
extern "C" fn objc2_nw_cover_context(which : Int32) -> NullableObject = "objc2_nw_cover_context"

///|
/// `NW_CONNECTION_DEFAULT_MESSAGE_CONTEXT`: one complete message per send.
pub fn NWContentContext::default_message() -> NWContentContext {
  NWContentContext(
    @Objc2Runtime.adopt_object(objc2_nw_cover_context(0)).unwrap(),
  )
}

///|
/// `NW_CONNECTION_FINAL_MESSAGE_CONTEXT`: the last message (closes the write side).
pub fn NWContentContext::final_message() -> NWContentContext {
  NWContentContext(
    @Objc2Runtime.adopt_object(objc2_nw_cover_context(1)).unwrap(),
  )
}

///|
/// `NW_CONNECTION_DEFAULT_STREAM_CONTEXT`: stream bytes without message boundaries.
pub fn NWContentContext::default_stream() -> NWContentContext {
  NWContentContext(
    @Objc2Runtime.adopt_object(objc2_nw_cover_context(2)).unwrap(),
  )
}
