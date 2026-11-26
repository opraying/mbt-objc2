///|
/// Black-box CFNetwork. No objc2 `src/tests` (lib.rs only); offline
/// round-trips: CFHost create/copy and blocking `localhost` resolution
/// (`CFStreamError *` out as a tuple), CFHTTPMessage request / response
/// build + serialize + parse, CFHTTPAuthentication validity from a 401
/// (CFStreamError out tuple) + CFHTTPMessageAddAuthentication Basic, CFStream pair to a CFHost (not opened),
/// CFNetService accessors and TXT record dictionary round-trip,
/// CFNetworkCopyProxiesForURL with explicit (empty) settings, error enum
/// values against `CFNetworkErrors.h`. No `/* skip */` in generated.
/// Client callbacks / `CFNetServiceClientContext *` stay `CFType`
/// (function-pointer: Cannot), so async scheduling is not exercised.
/// `Boolean *hasBeenResolved` is typed `Bytes` (1-byte out buffer).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn cfstr(s : String) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFString] {
  need(@CoreFoundation.cfstring_from_string(s), "cfstring")
}

///|
test "CFHost create copy type id" {
  let hostname = need(
    @CoreFoundation.cf_string_from_utf8(b"localhost"),
    "hostname",
  )
  let host = need(
    @CFNetwork.cf_host_create_with_name(
      @CoreFoundation.cf_null(),
      hostname.raw(),
    ),
    "CFHostCreateWithName",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(host.raw()),
    @CFNetwork.cf_host_get_type_id(),
  )
  let copy = need(
    @CFNetwork.cf_host_create_copy(@CoreFoundation.cf_null(), host.raw()),
    "CFHostCreateCopy",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(copy.raw()),
    @CFNetwork.cf_host_get_type_id(),
  )
}

///|
test "CFHTTPMessage request build, serialize, and parse back" {
  let url = need(
    @CoreFoundation.cf_url_from_string("https://example.com/path?q=1"),
    "CFURL",
  )
  let version = need(@CFNetwork.k_cfhttp_version1_1(), "kCFHTTPVersion1_1")
  assert_eq(@CoreFoundation.cfstring_to_string(version), "HTTP/1.1")
  let req = need(
    @CFNetwork.cfhttp_message_create_request(
      @CoreFoundation.cf_null(),
      cfstr("POST").raw(),
      url.raw(),
      version,
    ),
    "CFHTTPMessageCreateRequest",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(req.raw()),
    @CFNetwork.cfhttp_message_get_type_id(),
  )
  assert_true(@CFNetwork.cfhttp_message_is_request(req.raw()))
  @CFNetwork.cfhttp_message_set_header_field_value(
    req.raw(),
    cfstr("X-Moon").raw(),
    Some(cfstr("bit").raw()),
  )
  let body = need(@CoreFoundation.cf_data_from_bytes(b"hello"), "body")
  @CFNetwork.cfhttp_message_set_body(req.raw(), body.raw())

  let req_method = need(
    @CFNetwork.cfhttp_message_copy_request_method(req.raw()),
    "method",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(req_method.raw()), "POST")
  let got_url = need(
    @CFNetwork.cfhttp_message_copy_request_url(req.raw()),
    "request url",
  )
  assert_eq(
    @CoreFoundation.cf_url_string(got_url.raw()),
    "https://example.com/path?q=1",
  )
  let hv = need(
    @CFNetwork.cfhttp_message_copy_header_field_value(
      req.raw(),
      cfstr("x-moon").raw(),
    ),
    "header value",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(hv.raw()), "bit")

  let wire = need(
    @CFNetwork.cfhttp_message_copy_serialized_message(req.raw()),
    "serialized",
  )
  let wire_bytes = @CoreFoundation.cf_data_to_bytes(wire.raw())
  let text_cf = need(
    @CoreFoundation.cf_string_create_with_bytes(
      @CoreFoundation.cf_null(),
      wire_bytes,
      wire_bytes.length().to_int64(),
      0x08000100, // kCFStringEncodingUTF8
      false,
    ),
    "wire as CFString",
  )
  let text = @CoreFoundation.cfstring_to_string(text_cf.raw())
  assert_true(text.has_prefix("POST /path?q=1 HTTP/1.1\r\n"))
  assert_true(text.contains("X-Moon: bit"))
  assert_true(text.has_suffix("\r\n\r\nhello"))

  // Parse the wire form back into an empty request.
  let parsed = need(
    @CFNetwork.cfhttp_message_create_empty(@CoreFoundation.cf_null(), true),
    "CFHTTPMessageCreateEmpty",
  )
  assert_false(@CFNetwork.cfhttp_message_is_header_complete(parsed.raw()))
  assert_true(
    @CFNetwork.cfhttp_message_append_bytes(
      parsed.raw(),
      wire_bytes,
      wire_bytes.length().to_int64(),
    ),
  )
  assert_true(@CFNetwork.cfhttp_message_is_header_complete(parsed.raw()))
  let pm = need(
    @CFNetwork.cfhttp_message_copy_request_method(parsed.raw()),
    "parsed method",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(pm.raw()), "POST")
  let headers = need(
    @CFNetwork.cfhttp_message_copy_all_header_fields(parsed.raw()),
    "all headers",
  )
  let x = need(
    @CoreFoundation.cf_dictionary_get(headers.raw(), cfstr("X-Moon").raw()),
    "X-Moon",
  )
  assert_eq(@Objc2Runtime.cfstring_to_string(x), "bit")
  let pbody = need(
    @CFNetwork.cfhttp_message_copy_body(parsed.raw()),
    "parsed body",
  )
  assert_eq(@CoreFoundation.cf_data_to_bytes(pbody.raw()), b"hello")
  let copy = need(
    @CFNetwork.cfhttp_message_create_copy(
      @CoreFoundation.cf_null(),
      parsed.raw(),
    ),
    "CFHTTPMessageCreateCopy",
  )
  assert_true(@CFNetwork.cfhttp_message_is_request(copy.raw()))
}

///|
test "CFHTTPMessage response status code and status line" {
  let version = need(@CFNetwork.k_cfhttp_version1_0(), "kCFHTTPVersion1_0")
  let resp = need(
    @CFNetwork.cfhttp_message_create_response(
      @CoreFoundation.cf_null(),
      404L,
      Some(cfstr("Not Found").raw()),
      version,
    ),
    "CFHTTPMessageCreateResponse",
  )
  assert_false(@CFNetwork.cfhttp_message_is_request(resp.raw()))
  assert_eq(
    @CFNetwork.cfhttp_message_get_response_status_code(resp.raw()),
    404L,
  )
  let line = need(
    @CFNetwork.cfhttp_message_copy_response_status_line(resp.raw()),
    "status line",
  )
  assert_eq(
    @CoreFoundation.cfstring_to_string(line.raw()),
    "HTTP/1.0 404 Not Found",
  )
  let ver = need(@CFNetwork.cfhttp_message_copy_version(resp.raw()), "version")
  assert_eq(@CoreFoundation.cfstring_to_string(ver.raw()), "HTTP/1.0")
}

///|
test "CFNetService accessors and TXT record round-trip" {
  let svc = need(
    @CFNetwork.cf_net_service_create(
      @CoreFoundation.cf_null(),
      cfstr("local.").raw(),
      cfstr("_http._tcp.").raw(),
      cfstr("MoonBit Test").raw(),
      8080,
    ),
    "CFNetServiceCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(svc.raw()),
    @CFNetwork.cf_net_service_get_type_id(),
  )
  assert_eq(
    @CoreFoundation.cfstring_to_string(
      @CFNetwork.cf_net_service_get_domain(svc.raw()),
    ),
    "local.",
  )
  assert_eq(
    @CoreFoundation.cfstring_to_string(
      @CFNetwork.cf_net_service_get_type(svc.raw()),
    ),
    "_http._tcp.",
  )
  assert_eq(
    @CoreFoundation.cfstring_to_string(
      @CFNetwork.cf_net_service_get_name(svc.raw()),
    ),
    "MoonBit Test",
  )

  let value = need(@CoreFoundation.cf_data_from_bytes(b"/index.html"), "value")
  let dict = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (cfstr("path").raw(), value.raw()),
    ]),
    "dict",
  )
  let txt = need(
    @CFNetwork.cf_net_service_create_txt_data_with_dictionary(
      @CoreFoundation.cf_null(),
      dict.raw(),
    ),
    "CFNetServiceCreateTXTDataWithDictionary",
  )
  // One length-prefixed "path=/index.html" entry.
  let raw = @CoreFoundation.cf_data_to_bytes(txt.raw())
  assert_eq(raw.length(), 1 + "path=/index.html".length())
  assert_eq(raw[0].to_int(), "path=/index.html".length())
  assert_true(@CFNetwork.cf_net_service_set_txt_data(svc.raw(), txt.raw()))
  let stored = @CFNetwork.cf_net_service_get_txt_data(svc.raw()).unwrap()
  assert_eq(@CoreFoundation.cf_data_to_bytes(stored), raw)

  let back = need(
    @CFNetwork.cf_net_service_create_dictionary_with_txt_data(
      @CoreFoundation.cf_null(),
      txt.raw(),
    ),
    "CFNetServiceCreateDictionaryWithTXTData",
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(back.raw()), 1L)
  let v = need(
    @CoreFoundation.cf_dictionary_get(back.raw(), cfstr("path").raw()),
    "path",
  )
  assert_eq(
    @CoreFoundation.cf_data_to_bytes(@CoreFoundation.CFData::from_cftype(v)),
    b"/index.html",
  )
}

///|
test "CFNetworkCopyProxiesForURL with empty settings is direct" {
  let url = need(
    @CoreFoundation.cf_url_from_string("http://example.com/"),
    "url",
  )
  let settings = need(@CoreFoundation.cf_mutable_dictionary(), "settings")
  let proxies = need(
    @CFNetwork.cf_network_copy_proxies_for_url(url.raw(), settings.raw()),
    "CFNetworkCopyProxiesForURL",
  )
  assert_eq(@CoreFoundation.cf_array_count(proxies.raw()), 1L)
  let first = need(
    @CoreFoundation.cf_array_get_value(proxies.raw(), 0L),
    "proxy[0]",
  )
  let ty = need(
    @CoreFoundation.cf_dictionary_get(
      @CoreFoundation.CFDictionary::from_cftype(first),
      need(@CFNetwork.k_cf_proxy_type_key(), "kCFProxyTypeKey"),
    ),
    "type",
  )
  assert_true(
    @CoreFoundation.cf_equal(
      ty,
      need(@CFNetwork.k_cf_proxy_type_none(), "kCFProxyTypeNone"),
    ),
  )
}

///|
test "CFNetwork error enum values and domain" {
  assert_eq(@CFNetwork.kCFHostErrorHostNotFound, 1)
  assert_eq(@CFNetwork.kCFURLErrorCancelled, -999)
  assert_eq(@CFNetwork.kCFURLErrorTimedOut, -1001)
  assert_eq(@CFNetwork.kCFURLErrorNotConnectedToInternet, -1009)
  assert_eq(@CFNetwork.kCFNetServiceErrorCollision, -72001)
  assert_eq(@CFNetwork.kCFHostNames, 1)
  assert_eq(
    @CoreFoundation.cfstring_to_string(
      need(@CFNetwork.k_cf_error_domain_cf_network(), "kCFErrorDomainCFNetwork"),
    ),
    "kCFErrorDomainCFNetwork",
  )
}

///|
test "CFHost blocking resolution of localhost yields loopback addresses" {
  let hostname = need(
    @CoreFoundation.cf_string_from_utf8(b"localhost"),
    "hostname",
  )
  let host = need(
    @CFNetwork.cf_host_create_with_name(
      @CoreFoundation.cf_null(),
      hostname.raw(),
    ),
    "CFHostCreateWithName",
  )
  // Not started yet: no addressing, hasBeenResolved = false.
  let (none, resolved) = @CFNetwork.cf_host_get_addressing(host.raw())
  assert_true(@Objc2Runtime.cftype_is_null(none))
  assert_false(resolved)
  // No client set: CFHostStartInfoResolution blocks until done (/etc/hosts).
  let (ok, (domain, code)) = @CFNetwork.cf_host_start_info_resolution(
    host.raw(),
    @CFNetwork.kCFHostAddresses,
  )
  assert_true(ok)
  assert_eq(domain, 0L)
  assert_eq(code, 0)
  let (addrs, resolved) = @CFNetwork.cf_host_get_addressing(host.raw())
  assert_true(resolved)
  assert_false(@Objc2Runtime.cftype_is_null(addrs))
  let n = @CoreFoundation.cf_array_count(addrs)
  assert_true(n >= 1L)
  // Each entry is a CFData sockaddr: AF_INET 127.0.0.1 or AF_INET6 ::1.
  let mut loopback = false
  for i in 0L..<n {
    let sa = @CoreFoundation.cf_data_to_bytes(
      @CoreFoundation.CFData::from_cftype(
        need(@CoreFoundation.cf_array_get_value(addrs, i), "addr"),
      ),
    )
    let family = sa[1].to_int()
    if family == 2 && sa.length() >= 8 {
      // sockaddr_in: len, family, port(2), addr(4)
      if sa[4].to_int() == 127 && sa[7].to_int() == 1 {
        loopback = true
      }
    } else if family == 30 && sa.length() >= 24 {
      // sockaddr_in6: len, family, port(2), flowinfo(4), addr(16)
      if sa[23].to_int() == 1 {
        loopback = true
      }
    }
  }
  assert_true(loopback)
}

///|
test "CFHTTPAuthentication from a 401 reports CFStreamError; AddAuthentication sets Basic" {
  let url = need(
    @CoreFoundation.cf_url_from_string("http://example.com/secret"),
    "url",
  )
  let version = need(@CFNetwork.k_cfhttp_version1_1(), "kCFHTTPVersion1_1")
  let resp = need(
    @CFNetwork.cfhttp_message_create_response(
      @CoreFoundation.cf_null(),
      401L,
      Some(cfstr("Unauthorized").raw()),
      version,
    ),
    "401 response",
  )
  @CFNetwork.cfhttp_message_set_header_field_value(
    resp.raw(),
    cfstr("WWW-Authenticate").raw(),
    Some(cfstr("Basic realm=\"moon\"").raw()),
  )
  let auth = need(
    @CFNetwork.cfhttp_authentication_create_from_response(
      @CoreFoundation.cf_null(),
      resp.raw(),
    ),
    "CFHTTPAuthenticationCreateFromResponse",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(auth.raw()),
    @CFNetwork.cfhttp_authentication_get_type_id(),
  )
  // Current CFNetwork refuses a challenge on a response with no originating
  // request: the CFStreamError out-param comes back filled in (same result
  // as a plain C caller): domain kCFStreamErrorDomainHTTP (4),
  // kCFStreamErrorHTTPAuthenticationTypeUnsupported.
  let (valid, (edomain, ecode)) = @CFNetwork.cfhttp_authentication_is_valid(
    auth.raw(),
  )
  assert_eq(
    (valid, edomain, ecode.to_int64()),
    (
      false,
      @CFNetwork.k_cf_stream_error_domain_http().to_int64(),
      @CFNetwork.kCFStreamErrorHTTPAuthenticationTypeUnsupported.to_int64(),
    ),
  )

  let req = need(
    @CFNetwork.cfhttp_message_create_request(
      @CoreFoundation.cf_null(),
      cfstr("GET").raw(),
      url.raw(),
      version,
    ),
    "request",
  )
  assert_true(
    @CFNetwork.cfhttp_message_add_authentication(
      req.raw(),
      None,
      cfstr("ada").raw(),
      cfstr("lovelace").raw(),
      @CFNetwork.k_cfhttp_authentication_scheme_basic(),
      false,
    ),
  )
  let hv = need(
    @CFNetwork.cfhttp_message_copy_header_field_value(
      req.raw(),
      cfstr("Authorization").raw(),
    ),
    "Authorization",
  )
  // base64("ada:lovelace")
  assert_eq(
    @CoreFoundation.cfstring_to_string(hv.raw()),
    "Basic YWRhOmxvdmVsYWNl",
  )
}

///|
test "CFStreamCreatePairWithSocketToCFHost returns unopened streams" {
  let hostname = need(
    @CoreFoundation.cf_string_from_utf8(b"localhost"),
    "hostname",
  )
  let host = need(
    @CFNetwork.cf_host_create_with_name(
      @CoreFoundation.cf_null(),
      hostname.raw(),
    ),
    "CFHostCreateWithName",
  )
  let (rs, ws) = @CFNetwork.cf_stream_create_pair_with_socket_to_cf_host(
    @CoreFoundation.cf_null(),
    host.raw(),
    9,
  )
  let rs = need(rs, "read stream")
  let ws = need(ws, "write stream")
  assert_eq(
    @CoreFoundation.cf_get_type_id(rs.raw()),
    @CoreFoundation.cf_read_stream_get_type_id(),
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(ws.raw()),
    @CoreFoundation.cf_write_stream_get_type_id(),
  )
  // kCFStreamStatusNotOpen
  assert_eq(@CoreFoundation.cf_read_stream_get_status(rs.raw()), 0L)
  ws.release()
  rs.release()
}
