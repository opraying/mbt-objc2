// Numbers.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "number: to_from_bool" {
  let cffalse = @CoreFoundation.cf_boolean(false)
  let cftrue = @CoreFoundation.cf_boolean(true)
  assert_false(@CoreFoundation.cf_equal(cffalse, cftrue))
  assert_true(
    @CoreFoundation.cf_equal(cftrue, @CoreFoundation.cf_boolean(true)),
  )
  assert_true(
    @CoreFoundation.cf_equal(cffalse, @CoreFoundation.cf_boolean(false)),
  )
  // CFBoolean::new returns the kCFBoolean* singletons.
  assert_true(
    @Objc2Runtime.cftype_as_ptr(cftrue) ==
    @Objc2Runtime.cftype_as_ptr(@CoreFoundation.cf_boolean(true)),
  )
  assert_false(@CoreFoundation.cf_boolean_get_value(cffalse))
  assert_true(@CoreFoundation.cf_boolean_get_value(cftrue))
}

///|
test "number: new" {
  let n = need(@CoreFoundation.cf_number_i32(442), "n")
  let eq = fn(ty : Int64, raw : Bytes) {
    let m = port_number(ty, raw)
    let r = @CoreFoundation.cf_equal(n.raw(), m.raw())
    m.release()
    r
  }
  // new_i8(442 as i8) / new_u8(442 as u8): both truncate to 0xBA.
  assert_false(eq(@CoreFoundation.kCFNumberSInt8Type, port_le(442L, 1)))
  assert_false(eq(@CoreFoundation.kCFNumberSInt8Type, port_le(186L, 1)))
  assert_true(eq(@CoreFoundation.kCFNumberSInt16Type, port_le(442L, 2)))
  assert_true(eq(@CoreFoundation.kCFNumberSInt32Type, port_le(442L, 4)))
  assert_true(eq(@CoreFoundation.kCFNumberSInt64Type, port_le(442L, 8)))
  assert_true(eq(@CoreFoundation.kCFNumberCFIndexType, port_le(442L, 8)))
  assert_true(
    eq(@CoreFoundation.kCFNumberFloat32Type, port_le(PORT_F32_442, 4)),
  )
  assert_true(
    eq(@CoreFoundation.kCFNumberFloat64Type, port_le(PORT_F64_442, 8)),
  )
  assert_true(n == need(@CoreFoundation.cf_number_i64(442L), "i64"))
  assert_true(n == need(@CoreFoundation.cf_number_f64(442.0), "f64"))
  n.release()
}

///|
test "number: value" {
  let n = need(@CoreFoundation.cf_number_i32(442), "n").raw()
  // as_i8 / as_u8: 442 truncated (arm64 / x86_64 runtime returns Some).
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberSInt8Type, 1),
    Some(b"\xba"),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberSInt16Type, 2),
    Some(port_le(442L, 2)),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberSInt32Type, 4),
    Some(port_le(442L, 4)),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberSInt64Type, 8),
    Some(port_le(442L, 8)),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberCFIndexType, 8),
    Some(port_le(442L, 8)),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberFloat32Type, 4),
    Some(port_le(PORT_F32_442, 4)),
  )
  assert_eq(
    port_number_value(n, @CoreFoundation.kCFNumberFloat64Type, 8),
    Some(port_le(PORT_F64_442, 8)),
  )
  assert_eq(@CoreFoundation.cf_number_get_f64(n), 442.0)
}

///|
test "number: cmp_number" {
  let i = fn(v : Int32) { need(@CoreFoundation.cf_number_i32(v), "n").raw() }
  assert_true(
    @CoreFoundation.cf_number_compare(i(2), i(3), @Objc2Runtime.Ptr::null()).0 <
    0L,
  )
  assert_eq(
    @CoreFoundation.cf_number_compare(i(3), i(3), @Objc2Runtime.Ptr::null()),
    0L,
  )
  assert_true(
    @CoreFoundation.cf_number_compare(i(4), i(3), @Objc2Runtime.Ptr::null()).0 >
    0L,
  )
}

///|
test "number: signed_to_unsigned" {
  // new_u32(u32::MAX - 2) stores SInt32 bits 0xFFFFFFFD; as_i32 gives -3.
  let n = port_number(
    @CoreFoundation.kCFNumberSInt32Type,
    port_le(0xFFFFFFFDL, 4),
  )
  assert_eq(
    port_number_value(n.raw(), @CoreFoundation.kCFNumberSInt32Type, 4),
    Some(port_le(-3L, 4)),
  )
  assert_eq(@CoreFoundation.cf_number_get_i64(n.raw()), -3L)
  n.release()
}

///|
test "number: weird_floats" {
  // (+inf, -inf, saturated SInt32). objc2 expects as_i32() == None; the
  // macOS 27 CF instead reports success with a saturated value.
  for row in [(0x7F800000L, 0x7FFFFFFFL), (0xFF800000L, 0x80000000L)] {
    let (bits, saturated) = row
    let n = port_number(@CoreFoundation.kCFNumberFloat32Type, port_le(bits, 4))
    let as_i32 = port_number_value(
      n.raw(),
      @CoreFoundation.kCFNumberSInt32Type,
      4,
    )
    assert_true(as_i32 is None || as_i32 == Some(port_le(saturated, 4)))
    assert_eq(
      port_number_value(n.raw(), @CoreFoundation.kCFNumberFloat32Type, 4),
      Some(port_le(bits, 4)),
    )
    n.release()
  }
}

// ------------------------------------------------------------ string.rs
