///|
/// Robustness of the hand-written runtime: nil / NULL inputs, empty and
/// negative lengths, invalid UTF-8, and out-of-range indices must give the
/// documented neutral value instead of crashing.

///|
test "robust: nsstring_from_utf8 decodes invalid UTF-8 lossily (was NULL Object)" {
  let a = @Objc2Runtime.nsstring_from_utf8(b"\xff\xfeok")
  assert_eq(@Objc2Runtime.nsstring_to_string(a), "\u{FFFD}\u{FFFD}ok")
  let truncated = @Objc2Runtime.nsstring_from_utf8(b"abc\xe6\x97")
  assert_eq(@Objc2Runtime.nsstring_to_string(truncated), "abc\u{FFFD}")
  // An encoded surrogate (ED A0 80) is three maximal invalid subsequences.
  let surrogate = @Objc2Runtime.nsstring_from_utf8(b"\xed\xa0\x80")
  assert_eq(
    @Objc2Runtime.nsstring_to_string(surrogate),
    "\u{FFFD}\u{FFFD}\u{FFFD}",
  )
  // Overlong encodings are rejected byte by byte.
  let overlong = @Objc2Runtime.nsstring_from_utf8(b"\xc0\xafx")
  assert_eq(@Objc2Runtime.nsstring_to_string(overlong), "\u{FFFD}\u{FFFD}x")
  // Valid input next to invalid input keeps its 4-byte sequence.
  let mixed = @Objc2Runtime.nsstring_from_utf8(b"\xf0\x9f\x98\x80\x80")
  assert_eq(@Objc2Runtime.nsstring_to_string(mixed), "\u{1F600}\u{FFFD}")
  assert_eq(@Objc2Runtime.nsstring_length(mixed), 3)
  // Valid UTF-8 still takes the fast path.
  let ok = @Objc2Runtime.nsstring_from_utf8(b"h\xc3\xa9llo")
  assert_eq(@Objc2Runtime.nsstring_to_string(ok), "h\u{e9}llo")
}

///|
test "robust: nil receivers and NULL classes give neutral results" {
  let nil_obj = @Objc2Runtime.object_or_none(None)
  let hash = @Objc2Runtime.sel_register(b"hash")
  assert_eq(@Objc2Runtime.msg_send_i64(nil_obj, hash), 0L)
  assert_false(@Objc2Runtime.msg_send_bool(nil_obj, hash))
  assert_eq(@Objc2Runtime.msg_send_f64(nil_obj, hash), 0.0)
  @Objc2Runtime.msg_send_void(nil_obj, hash)
  assert_true(
    @Objc2Runtime.msg_send_id_object(nil_obj, hash, @Objc2Runtime.Other) is None,
  )
  assert_true(
    @Objc2Runtime.msg_send_id_object(
      nil_obj,
      @Objc2Runtime.sel_register(b"init"),
      @Objc2Runtime.Init,
    )
    is None,
  )
  let missing = @Objc2Runtime.class_get(b"Objc2NoSuchClassAnywhere")
  assert_true(@Objc2Runtime.adopt_class(missing) is None)
  assert_eq(@Objc2Runtime.class_name(missing), b"")
  assert_true(
    @Objc2Runtime.msg_send_id(
      missing,
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    )
    is None,
  )
  assert_true(@Objc2Runtime.class_get(b"") == missing)
  assert_true(@Objc2Runtime.Class::lookup(b"Objc2NoSuchClassAnywhere") is None)
  assert_true(@Objc2Runtime.Class::lookup(b"NSObject") is Some(_))
  assert_eq(@Objc2Runtime.class_get(b"NSObject").name(), b"NSObject")
  assert_eq(@Objc2Runtime.Sel::register(b"count").name(), b"count")
}

///|
test "robust: Ptr helpers accept NULL, empty and negative lengths" {
  let null = @Objc2Runtime.null_ptr()
  assert_eq(@Objc2Runtime.ptr_read_bytes(null, 16).length(), 0)
  @Objc2Runtime.ptr_write_bytes(null, b"abc")
  assert_true(@Objc2Runtime.ptr_is_null(@Objc2Runtime.ptr_read_ptr(null, 3L)))
  assert_true(@Objc2Runtime.ptr_is_null(@Objc2Runtime.ptr_offset(null, 64L)))
  let alloc = need(
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"NSMutableData"),
      @Objc2Runtime.sel_register(b"alloc"),
      @Objc2Runtime.Alloc,
    ),
    "alloc",
  )
  let data = need(
    @Objc2Runtime.msg_send_id_u64(
      alloc,
      @Objc2Runtime.sel_register(b"initWithLength:"),
      8L,
      @Objc2Runtime.Init,
    ),
    "NSMutableData",
  )
  let p = @Objc2Runtime.msg_send_ptr(
    data,
    @Objc2Runtime.sel_register(b"mutableBytes"),
  )
  assert_eq(@Objc2Runtime.ptr_read_bytes(p, -3).length(), 0)
  assert_eq(@Objc2Runtime.ptr_read_bytes(p, 0).length(), 0)
  @Objc2Runtime.ptr_write_bytes(p, b"")
  @Objc2Runtime.ptr_write_bytes(p, b"\x01\x02")
  assert_eq(@Objc2Runtime.ptr_read_bytes(p, 3), b"\x01\x02\x00")
  // Method-style aliases.
  assert_eq(p.read_bytes(2), b"\x01\x02")
  p.write_bytes(b"\x07")
  assert_eq(p.offset(0L).read_bytes(1), b"\x07")
  assert_false(p.is_null())
  assert_true(null.is_null())
  // Keep `data` alive past the last use of its interior pointer: Perceus
  // would otherwise free it right after `mutableBytes`.
  assert_eq(
    @Objc2Runtime.msg_send_i64(data, @Objc2Runtime.sel_register(b"length")),
    8L,
  )
}

///|
test "robust: empty C strings and selectors" {
  let s = need(
    @Objc2Runtime.msg_send_id_cstr(
      @Objc2Runtime.class_get(b"NSString"),
      @Objc2Runtime.sel_register(b"stringWithUTF8String:"),
      b"",
      @Objc2Runtime.Other,
    ),
    "empty",
  )
  assert_eq(@Objc2Runtime.nsstring_length(s), 0)
  assert_eq(
    @Objc2Runtime.sel_name(@Objc2Runtime.sel_register(b"length")),
    b"length",
  )
  assert_eq(
    @Objc2Runtime.nsstring_to_string(@Objc2Runtime.nsstring_from_string("")),
    "",
  )
}

///|
/// One literal site, so both calls pass the same static `b"..."` object.
fn robust_late_class() -> @Objc2Runtime.Class {
  @Objc2Runtime.class_get(b"Objc2RobustLateClass")
}

///|
test "robust: class_get cache never pins a miss; sel cache matches dynamic Bytes" {
  // A miss must not be cached: the class can be registered afterwards.
  assert_true(@Objc2Runtime.adopt_class(robust_late_class()) is None)
  let cls = need(
    @Objc2Runtime.define_class(
      b"Objc2RobustLateClass",
      @Objc2Runtime.class_get(b"NSObject"),
    ),
    "define",
  )
  @Objc2Runtime.register_class_pair(cls)
  assert_true(robust_late_class() == cls)
  assert_true(robust_late_class() == cls)
  // Heap (non-literal) Bytes take the uncached path and agree with literals.
  for i in 0..<200 {
    let dynamic = Bytes::from_array(
      [b'l', b'e', b'n', b'g', b't', b'h'] +
      (if i % 2 == 0 { [] } else { [b':'] }),
    )
    let expect = if i % 2 == 0 {
      @Objc2Runtime.sel_register(b"length")
    } else {
      @Objc2Runtime.sel_register(b"length:")
    }
    assert_true(@Objc2Runtime.sel_register(dynamic) == expect)
  }
  let dyn_cls = Bytes::from_array([
    b'N', b'S', b'S', b't', b'r', b'i', b'n', b'g',
  ])
  assert_true(
    @Objc2Runtime.class_get(dyn_cls) == @Objc2Runtime.class_get(b"NSString"),
  )
  // Long names (> stack buffer) still resolve.
  let long_name = Bytes::makei(300, _ => b'x')
  assert_eq(
    @Objc2Runtime.sel_name(@Objc2Runtime.sel_register(long_name)),
    long_name,
  )
}

///|
test "robust: cstring encodes UTF-8 with a NUL, pairs and lone surrogates" {
  assert_eq(@Objc2Runtime.cstring(""), b"\x00")
  assert_eq(
    @Objc2Runtime.cstring("a\u{e9}\u{65e5}\u{1F600}"),
    b"a\xc3\xa9\xe6\x97\xa5\xf0\x9f\x98\x80\x00",
  )
  let lone = String::from_array([(0xD800).unsafe_to_char(), 'z'])
  assert_eq(@Objc2Runtime.cstring(lone), b"\xed\xa0\x80z\x00")
}
