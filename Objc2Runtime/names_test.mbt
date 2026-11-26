///|
test "Sel String APIs: from_string, Show, null" {
  let s = @Objc2Runtime.Sel::from_string("isEqual:")
  assert_true(s == @Objc2Runtime.sel_register(b"isEqual:"))
  assert_true(@Objc2Runtime.sel_from_string("isEqual:") == s)
  assert_eq(s.to_string(), "isEqual:")
  assert_eq("\{s}", "isEqual:")
  assert_eq(@Objc2Runtime.sel_name_str(s), "isEqual:")
  assert_false(s.is_null())
  let n = @Objc2Runtime.Sel::null()
  assert_true(n.is_null())
  assert_true(@Objc2Runtime.sel_is_null(@Objc2Runtime.sel_null()))
  assert_eq(n.to_string(), "")
  assert_true(n != s)
  // Non-ASCII names survive the UTF-8 round trip.
  assert_eq(
    @Objc2Runtime.Sel::from_string("caf\u{e9}:").to_string(),
    "caf\u{e9}:",
  )
  assert_eq(
    @Objc2Runtime.Sel::from_string("ping:\u{4e2d}\u{1F600}:").to_string(),
    "ping:\u{4e2d}\u{1F600}:",
  )
}

///|
test "Class / Protocol String lookups" {
  let cls = @Objc2Runtime.Class::lookup_str("NSString").unwrap()
  assert_true(cls == @Objc2Runtime.class_get(b"NSString"))
  assert_eq(cls.name_str(), "NSString")
  assert_true(@Objc2Runtime.class_get_str("NSString") == cls)
  assert_true(@Objc2Runtime.Class::lookup_str("NoSuchClass_objc2_xyz") is None)
  let p = @Objc2Runtime.protocol_get_str("NSCopying").unwrap()
  assert_true(@Objc2Runtime.protocol_get(b"NSCopying").unwrap() == p)
  assert_true(@Objc2Runtime.Protocol::lookup_str("NSCopying").unwrap() == p)
  assert_true(
    @Objc2Runtime.protocol_get_str("NoSuchProtocol_objc2_xyz") is None,
  )
}

///|
test "Methods add_protocol_*_exn chains fluently" {
  // NSPortDelegate is only registered where Foundation references it
  // (macOS); the iOS simulator has no such protocol object.
  guard @Objc2Runtime.protocol_get_str("NSPortDelegate") is Some(port) else {
    return
  }
  let copying = @Objc2Runtime.protocol_get_str("NSCopying").unwrap()
  let methods = @Objc2Runtime.Methods::new()
    .add_void_id("ping:", fn(_me, _x) { () })
    .add_protocol_void_id_exn(port, "handlePortMessage:", fn(_me, _m) { () })
    .add_void("pong", fn(_me) { () })
  // The non-exn form still reports a mismatch as a value (the exn form
  // would abort with the same message).
  assert_true(
    methods.add_protocol_void_id(copying, "copyWithZone:", fn(_me, _x) { () })
    is Err(_),
  )
}
