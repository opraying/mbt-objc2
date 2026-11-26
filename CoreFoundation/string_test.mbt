// Strings and attributed strings.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "string: basic_conversion" {
  let s = port_utf8_cf(b"abc")
  assert_eq(port_to_string(s.raw()), "abc")
  let s = port_utf8_cf(b"a\xe2\x99\xa5\xf0\x9f\x98\x80")
  assert_eq(port_to_string(s.raw()), "a\u{2665}\u{1F600}")
  assert_eq(@CoreFoundation.cf_string_get_length(s.raw()), 4L)
}

///|
test "string: cstr_conversion" {
  let s = need(
    @CoreFoundation.cf_string_create_with_c_string(
      @CoreFoundation.cf_null(),
      b"abc\xf8xyz\x00",
      @CoreFoundation.kCFStringEncodingISOLatin1,
    ),
    "latin1",
  )
  assert_eq(port_to_string(s.raw()), "abc\u{f8}xyz")
}

///|
test "string: byte_conversion" {
  let table : Array[(Bytes, UInt32, String)] = [
    (b"\xf8", @CoreFoundation.kCFStringEncodingISOLatin1, "\u{f8}"),
    (b"\x26\x65", @CoreFoundation.kCFStringEncodingUTF16BE, "\u{2665}"),
    (b"\x65\x26", @CoreFoundation.kCFStringEncodingUTF16LE, "\u{2665}"),
    // Native endian (little on arm64 / x86_64).
    (b"\x65\x26", @CoreFoundation.kCFStringEncodingUTF16, "\u{2665}"),
  ]
  for row in table {
    let (bytes, encoding, expected) = row
    let s = need(
      @CoreFoundation.cf_string_create_with_bytes(
        @CoreFoundation.cf_null(),
        bytes,
        bytes.length().to_int64(),
        encoding,
        false,
      ),
      expected,
    )
    assert_eq(port_to_string(s.raw()), expected)
    s.release()
  }
}

///|
test "string: from_incomplete" {
  let s = need(
    @CoreFoundation.cf_string_create_with_bytes(
      @CoreFoundation.cf_null(),
      b"\xd8\x3d\xde",
      3L,
      @CoreFoundation.kCFStringEncodingUTF16BE,
      false,
    ),
    "incomplete",
  )
  // macOS CF substitutes U+FFFD for the dangling high surrogate; the
  // iOS Simulator CF keeps the lone surrogate (0xD83D). Either way one unit.
  let got = port_to_string(s.raw())
  assert_eq(got.length(), 1)
  let unit = got.code_unit_at(0).to_int()
  assert_true(unit == 0xFFFD || unit == 0xD83D, msg="code unit \{unit}")
  assert_eq(@CoreFoundation.cf_string_get_length(s.raw()), 1L)
}

///|
test "string: internal_nul_byte" {
  let utf8 = @CoreFoundation.kCFStringEncodingUTF8
  let s = port_utf8_cf(b"a\x00b\x00c\x00d")
  assert_eq(port_to_string(s.raw()), "a\u{0}b\u{0}c\u{0}d")
  // CFStringGetCStringPtr is NULL for short (inline) strings on 64-bit.
  assert_eq(@CoreFoundation.cf_string_get_c_string_ptr(s.raw(), utf8), b"")
  // CFStringGetCString copies everything, including interior NULs.
  let buf = Bytes::make(10, b'\xff')
  assert_true(@CoreFoundation.cf_string_get_c_string(s.raw(), buf, 10L, utf8))
  assert_eq(buf, b"a\x00b\x00c\x00d\x00\xff\xff")
  // ...but as a C string it stops at the first NUL.
  assert_eq(port_until_nul(buf), b"a")
  // Longer, heap-allocated string: CFStringGetCStringPtr is non-NULL. The
  // emitted const char* -> Bytes wrapper stops at the first NUL.
  let s = port_utf8_cf(b"a\x00aaaaaaaaaaaaaaa")
  assert_eq(port_to_string(s.raw()), "a\u{0}aaaaaaaaaaaaaaa")
  assert_eq(@CoreFoundation.cf_string_get_c_string_ptr(s.raw(), utf8), b"a")
}

///|
test "string: as_str_correct_on_unicode" {
  let utf8 = @CoreFoundation.kCFStringEncodingUTF8
  let s = port_str("\u{1F600}")
  assert_eq(@CoreFoundation.cf_string_get_c_string_ptr(s.raw(), utf8), b"")
  let s = port_str("\u{2665}")
  assert_eq(@CoreFoundation.cf_string_get_c_string_ptr(s.raw(), utf8), b"")
}

///|
test "string: utf8_on_boundary" {
  for n in [29, 30, 31] {
    let bytes : Array[Byte] = []
    let sb = StringBuilder()
    for _ in 0..<n {
      bytes.push(b'a')
      sb.write_char('a')
    }
    bytes.push(b'\xf0')
    bytes.push(b'\x9f')
    bytes.push(b'\x98')
    bytes.push(b'\x80')
    sb.write_char('\u{1F600}')
    let s = port_utf8_cf(Bytes::from_array(bytes))
    assert_eq(port_to_string(s.raw()), sb.to_string())
    s.release()
  }
}

///|
test "string: eq" {
  assert_true(port_str("abc") == port_str("abc"))
  assert_true(port_str("abc") != port_str("xyz"))
  // Cross-type comparison (kCFAllocatorNull is not emitted; use the default
  // CFAllocator, which is also a CFAllocatorRef).
  assert_false(
    @CoreFoundation.cf_equal(
      port_str("abc").raw(),
      @CoreFoundation.cf_allocator_get_default(),
    ),
  )
}

// ------------------------------------------------------------ timezone.rs
