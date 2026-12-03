// Handwritten CFRetained covers and out-param shapes. The Rust #[test] port is in the subject files.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "CFEqual and UniChar" {
  let a = need(@CoreFoundation.cf_string_from_utf8(b"ab"), "a")
  let b = need(@CoreFoundation.cf_string_from_utf8(b"ab"), "b")
  let c = need(@CoreFoundation.cf_string_from_utf8(b"c"), "c")
  assert_true(@CoreFoundation.cf_equal(a.raw(), b.raw()))
  assert_false(@CoreFoundation.cf_equal(a.raw(), c.raw()))
  assert_eq(@CoreFoundation.cf_string_get_character_at_index(a.raw(), 0L), 97)
}

///|
test "CFString compare find substring prefix" {
  let hello = need(@CoreFoundation.cf_string_from_utf8(b"hello"), "hello")
  let ell = need(@CoreFoundation.cf_string_from_utf8(b"ell"), "ell")
  let world = need(@CoreFoundation.cf_string_from_utf8(b"world"), "world")
  let he = need(@CoreFoundation.cf_string_from_utf8(b"he"), "he")
  let lo = need(@CoreFoundation.cf_string_from_utf8(b"lo"), "lo")
  let missing = need(@CoreFoundation.cf_string_from_utf8(b"xyz"), "xyz")
  let no_flags : @Objc2Runtime.Bitflags[@CoreFoundation.CFStringCompareFlags] = @Objc2Runtime.Bitflags::new(
    0L,
  )
  assert_eq(
    @CoreFoundation.cf_string_compare(hello.raw(), hello.raw(), no_flags),
    0L,
  )
  assert_true(
    @CoreFoundation.cf_string_compare(hello.raw(), world.raw(), no_flags).0 < 0L,
  )
  assert_eq(
    @CoreFoundation.cf_string_find(hello.raw(), ell.raw(), no_flags),
    @CoreFoundation.CFRange::new(1L, 3L),
  )
  assert_eq(
    @CoreFoundation.cf_string_find(hello.raw(), missing.raw(), no_flags).location,
    -1L,
  )
  let sub = need(
    @CoreFoundation.cf_string_create_with_substring(
      hello.raw(),
      @CoreFoundation.CFRange::new(1L, 3L),
    ),
    "sub",
  )
  assert_true(sub == ell)
  assert_true(@CoreFoundation.cf_string_has_prefix(hello.raw(), he.raw()))
  assert_true(@CoreFoundation.cf_string_has_suffix(hello.raw(), lo.raw()))
  assert_false(@CoreFoundation.cf_string_has_prefix(hello.raw(), ell.raw()))
}

///|
test "CFArray countOfValue takes CFRange" {
  let s = need(@CoreFoundation.cf_string_from_utf8(b"x"), "s")
  let arr = need(
    @CoreFoundation.cf_array_create_mutable(0L, @Objc2Runtime.Ptr::null()),
    "arr",
  )
  @CoreFoundation.cf_array_append_value(arr.raw(), s.raw())
  assert_eq(@CoreFoundation.cf_array_get_count(arr.raw()), 1L)
  let all = @CoreFoundation.CFRange::new(0L, 1L)
  assert_eq(
    @CoreFoundation.cf_array_get_count_of_value(arr.raw(), all, s.raw()),
    1L,
  )
  assert_true(@CoreFoundation.cf_array_contains_value(arr.raw(), all, s.raw()))
  // NULL callbacks: the array does not retain `s`; release the array first.
  arr.release()
  s.release()
}

///|
test "CFData from_bytes length find" {
  let data = need(@CoreFoundation.cf_data_from_bytes(b"hello"), "data")
  let needle = need(@CoreFoundation.cf_data_from_bytes(b"ell"), "needle")
  let miss = need(@CoreFoundation.cf_data_from_bytes(b"xyz"), "miss")
  assert_eq(@CoreFoundation.cf_data_get_length(data.raw()), 5L)
  let whole = @CoreFoundation.CFRange::new(0L, 5L)
  assert_eq(
    @CoreFoundation.cf_data_find(
      data.raw(),
      needle.raw(),
      whole,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    @CoreFoundation.CFRange::new(1L, 3L),
  )
  assert_eq(
    @CoreFoundation.cf_data_find(
      data.raw(),
      miss.raw(),
      whole,
      @Objc2Runtime.Bitflags::new(0L),
    ).location,
    -1L,
  )
}

///|
test "CFDictionary mutable set get" {
  let key = need(@CoreFoundation.cf_string_from_utf8(b"k"), "k")
  let val = need(@CoreFoundation.cf_string_from_utf8(b"v"), "v")
  let other = need(@CoreFoundation.cf_string_from_utf8(b"x"), "x")
  let dict = need(
    @CoreFoundation.cf_dictionary_create_mutable(
      0L,
      @Objc2Runtime.Ptr::null(),
      @Objc2Runtime.Ptr::null(),
    ),
    "dict",
  )
  @CoreFoundation.cf_dictionary_set_value(dict.raw(), key.raw(), val.raw())
  assert_eq(@CoreFoundation.cf_dictionary_get_count(dict.raw()), 1L)
  assert_true(@CoreFoundation.cf_dictionary_contains_key(dict.raw(), key.raw()))
  assert_false(
    @CoreFoundation.cf_dictionary_contains_key(dict.raw(), other.raw()),
  )
  let got = @CoreFoundation.cf_dictionary_get_value(dict.raw(), key.raw())
  assert_true(@CoreFoundation.cf_equal(got, val.raw()))
  // NULL callbacks: the dictionary does not retain its entries.
  dict.release()
  key.release()
  val.release()
}

///|
test "CFDate create compare" {
  let now = need(
    @CoreFoundation.cf_date_create(
      @CoreFoundation.cf_absolute_time_get_current(),
    ),
    "now",
  )
  let past = need(
    @CoreFoundation.cf_date_create(
      @CoreFoundation.cf_date_get_absolute_time(now.raw()) - 1.0,
    ),
    "past",
  )
  let no_ctx = @Objc2Runtime.Ptr::null()
  assert_eq(@CoreFoundation.cf_date_compare(now.raw(), now.raw(), no_ctx), 0L)
  assert_true(
    @CoreFoundation.cf_date_compare(now.raw(), past.raw(), no_ctx).0 > 0L,
  )
  assert_true(
    @CoreFoundation.cf_date_compare(past.raw(), now.raw(), no_ctx).0 < 0L,
  )
}

///|
test "CFNumber i64 and CFBoolean" {
  let n = need(@CoreFoundation.cf_number_i64(442L), "442")
  let m = need(@CoreFoundation.cf_number_i64(442L), "442b")
  let p = need(@CoreFoundation.cf_number_i64(443L), "443")
  assert_eq(@CoreFoundation.cfnumber_as_i64(n.raw()), 442L)
  assert_true(n == m)
  assert_false(n == p)
  assert_true(
    @CoreFoundation.cf_number_compare(
      n.raw(),
      p.raw(),
      @Objc2Runtime.Ptr::null(),
    ).0 <
    0L,
  )
  let t = @CoreFoundation.cf_boolean(true)
  let f = @CoreFoundation.cf_boolean(false)
  assert_true(@CoreFoundation.cf_boolean_get_value(t))
  assert_false(@CoreFoundation.cf_boolean_get_value(f))
  assert_false(@CoreFoundation.cf_equal(t, f))
}

///|
test "CFData from_bytes" {
  let data = need(@CoreFoundation.cf_data_from_bytes(b"hello"), "data")
  assert_eq(@CoreFoundation.cfdata_len(data.raw()), 5L)
}

///|
test "CFURL from_file_path" {
  let url = need(
    @CoreFoundation.cf_url_from_file_path(b"/tmp/objc2-cf.txt"),
    "url",
  )
  let s = @CoreFoundation.cfurl_get_string(url.raw())
  assert_true(@CoreFoundation.cf_string_get_length(s) > 0L)
}

///|
test "CFAttributedString from_str" {
  let a = need(@CoreFoundation.cf_attributed_string_from_str(b"foo"), "attr")
  assert_eq(@CoreFoundation.cf_attributed_string_get_length(a.raw()), 3L)
}

///|
test "CFNumber from_i32" {
  let n = need(@CoreFoundation.cf_number_i32(42), "i32")
  assert_eq(@CoreFoundation.cfnumber_as_i64(n.raw()), 42L)
}

///|
test "CFDate from_unix" {
  let d = need(@CoreFoundation.cf_date_from_unix(978307200.0), "date")
  let at = @CoreFoundation.cf_date_get_absolute_time(d.raw())
  assert_true(at >= -1.0 && at <= 1.0)
}

///|
test "CFError new" {
  let domain = need(@CoreFoundation.cf_string_from_utf8(b"MyDomain"), "domain")
  let err = need(@CoreFoundation.cf_error_new(domain.raw(), 7L), "err")
  assert_eq(@CoreFoundation.cf_error_get_code(err.raw()), 7L)
}

///|
test "CFUUID create string roundtrip" {
  let uuid = need(@CoreFoundation.cfuuid_create(), "uuid")
  let s = need(@CoreFoundation.cfuuid_create_string(uuid.raw()), "s")
  let again = need(@CoreFoundation.cfuuid_create_from_string(s.raw()), "again")
  assert_true(uuid == again)
  let other = need(@CoreFoundation.cfuuid_create(), "other")
  assert_false(uuid == other)
}

///|
test "CFRetained CFNumber i64 i32 f64 roundtrip and equality" {
  let n_i64 = need(@CoreFoundation.cf_number_i64(442L), "cf_number_i64")
  let n_i32 = need(@CoreFoundation.cf_number_i32(442), "cf_number_i32")
  let n_f64 = need(@CoreFoundation.cf_number_f64(442.0), "cf_number_f64")
  let pi = need(@CoreFoundation.cf_number_f64(3.1415926535), "pi")
  assert_eq(@CoreFoundation.cf_number_get_i64(n_i64.raw()), 442L)
  assert_eq(@CoreFoundation.cf_number_get_f64(n_i64.raw()), 442.0)
  assert_eq(@CoreFoundation.cf_number_get_i64(n_f64.raw()), 442L)
  assert_eq(@CoreFoundation.cf_number_get_f64(n_f64.raw()), 442.0)
  assert_true(
    (@CoreFoundation.cf_number_get_f64(pi.raw()) - 3.1415926535).abs() < 1.0e-9,
  )
  assert_true(n_i64 == n_i32)
  assert_true(n_i64 == n_f64)
  assert_true(n_i64 != pi)
  n_i64.release()
  n_i32.release()
  n_f64.release()
  pi.release()
}

///|
test "CFRetained CFData from_bytes length and to_bytes" {
  let payload = b"\x01\x02\x00hello\xff"
  let data = need(@CoreFoundation.cf_data_from_bytes(payload), "cf_data")
  assert_eq(@CoreFoundation.cf_data_length(data.raw()), 9L)
  assert_eq(@CoreFoundation.cf_data_to_bytes(data.raw()), payload)
  let empty = need(@CoreFoundation.cf_data_from_bytes(b""), "empty_data")
  assert_eq(@CoreFoundation.cf_data_length(empty.raw()), 0L)
  assert_eq(@CoreFoundation.cf_data_to_bytes(empty.raw()), b"")
  data.release()
  empty.release()
}

///|
test "CFRetained CFArray count get_value get_retained" {
  let a = need(@CoreFoundation.cfstring_from_string("alpha"), "alpha")
  let b = need(@CoreFoundation.cfstring_from_string("beta"), "beta")
  let arr = need(
    @CoreFoundation.cf_array_from_values([a.raw(), b.raw()]),
    "cf_array",
  )
  assert_eq(@CoreFoundation.cf_array_count(arr.raw()), 2L)
  let v0 = need(@CoreFoundation.cf_array_get_value(arr.raw(), 0L), "v0")
  assert_eq(@Objc2Runtime.cfstring_to_string(v0), "alpha")
  let v1 = need(@CoreFoundation.cf_array_get_retained(arr.raw(), 1L), "v1")
  assert_eq(@Objc2Runtime.cfstring_to_string(v1.raw()), "beta")
  assert_true(@CoreFoundation.cf_array_get_value(arr.raw(), -1L) is None)
  assert_true(@CoreFoundation.cf_array_get_value(arr.raw(), 2L) is None)
  v1.release()
  arr.release()
  a.release()
  b.release()
}

///|
test "CFRetained CFDictionary count get get_retained with value equality" {
  let k1 = need(@CoreFoundation.cfstring_from_string("host"), "k1")
  let v1 = need(@CoreFoundation.cfstring_from_string("localhost"), "v1")
  let k2 = need(@CoreFoundation.cf_number_i64(8080L), "k2")
  let v2 = need(@CoreFoundation.cfstring_from_string("http"), "v2")
  let dict = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (k1.raw().as_cftype(), v1.raw().as_cftype()),
      (k2.raw().as_cftype(), v2.raw().as_cftype()),
    ]),
    "cf_dict",
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(dict.raw()), 2L)
  let lookup_k1 = need(
    @CoreFoundation.cfstring_from_string("host"),
    "lookup_k1",
  )
  let got1 = need(
    @CoreFoundation.cf_dictionary_get(dict.raw(), lookup_k1.raw()),
    "got1",
  )
  assert_eq(@Objc2Runtime.cfstring_to_string(got1), "localhost")
  let got2 = need(
    @CoreFoundation.cf_dictionary_get_retained(dict.raw(), k2.raw()),
    "got2",
  )
  assert_eq(@Objc2Runtime.cfstring_to_string(got2.raw()), "http")
  let missing = need(@CoreFoundation.cfstring_from_string("missing"), "missing")
  assert_true(
    @CoreFoundation.cf_dictionary_get(dict.raw(), missing.raw()) is None,
  )
  got2.release()
  missing.release()
  lookup_k1.release()
  dict.release()
  k1.release()
  v1.release()
  k2.release()
  v2.release()
}

///|
test "CFRetained CFURL string and path roundtrip" {
  let web = need(
    @CoreFoundation.cf_url_from_string("https://example.com/foo/bar"),
    "web_url",
  )
  assert_eq(
    @CoreFoundation.cf_url_string(web.raw()),
    "https://example.com/foo/bar",
  )
  assert_eq(@CoreFoundation.cf_url_path_str(web.raw()), Some("/foo/bar"))
  let file = need(
    @CoreFoundation.cf_url_from_path_str("/tmp/objc2-cf-url.txt"),
    "file_url",
  )
  assert_eq(
    @CoreFoundation.cf_url_path_str(file.raw()),
    Some("/tmp/objc2-cf-url.txt"),
  )
  let dir = need(
    @CoreFoundation.cf_url_from_file_path(b"/Library", is_directory=true),
    "dir_url",
  )
  assert_true(@CoreFoundation.cfurl_has_directory_path(dir.raw()))
  web.release()
  file.release()
  dir.release()
}

///|
test "CFDataGetBytePtr returns Ptr and CFStringGetCStringPtr safely wraps const char*" {
  let payload = b"objc2-raw-bytes"
  let data = need(@CoreFoundation.cf_data_from_bytes(payload), "cf_data")
  let ptr = @CoreFoundation.cf_data_get_byte_ptr(data.raw())
  assert_false(@Objc2Runtime.ptr_is_null(ptr))
  assert_eq(@Objc2Runtime.ptr_read_bytes(ptr, payload.length()), payload)

  let ascii = need(@CoreFoundation.cf_string_from_utf8(b"hello-cstr"), "ascii")
  let cstr_bytes = @CoreFoundation.cf_string_get_c_string_ptr(
    ascii.raw(),
    @CoreFoundation.kCFStringEncodingUTF8,
  )
  if cstr_bytes.length() > 0 {
    assert_eq(cstr_bytes, b"hello-cstr")
  }
}

///|
test "CFStreamCreateBoundPair: two out-params as a tuple, bytes round-trip" {
  let (rd_opt, wr_opt) = @CoreFoundation.cf_stream_create_bound_pair(64L)
  let rd = need(rd_opt, "read stream")
  let wr = need(wr_opt, "write stream")
  assert_eq(
    @CoreFoundation.cf_get_type_id(rd.raw()),
    @CoreFoundation.cf_read_stream_get_type_id(),
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(wr.raw()),
    @CoreFoundation.cf_write_stream_get_type_id(),
  )
  assert_true(@CoreFoundation.cf_read_stream_open(rd.raw()))
  assert_true(@CoreFoundation.cf_write_stream_open(wr.raw()))
  assert_eq(@CoreFoundation.cf_write_stream_write(wr.raw(), b"objc2", 5L), 5L)
  let buf = Bytes::make(8, b'\x00')
  assert_eq(@CoreFoundation.cf_read_stream_read(rd.raw(), buf, 8L), 5L)
  assert_eq(buf[0:5].to_owned(), b"objc2")
  rd.release()
  wr.release()
}

///|
test "cf_data_to_bytes single-copy helper handles empty, binary, and large payloads" {
  let empty = need(@CoreFoundation.cf_data_from_bytes(b""), "empty cf_data")
  assert_eq(@CoreFoundation.cf_data_to_bytes(empty.raw()), b"")
  empty.release()

  let payload = Bytes::makei(4096, fn(i) { ((i * 17 + 3) & 0xFF).to_byte() })
  let data = need(@CoreFoundation.cf_data_from_bytes(payload), "large cf_data")
  let copied = @CoreFoundation.cf_data_to_bytes(data.raw())
  data.release()
  assert_eq(copied, payload)
}
