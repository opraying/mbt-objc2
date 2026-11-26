// Numbers.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "number: basic" {
  assert_eq(@Foundation.NSNumber::new_u32(13U).as_u32(), 13U)
}

///|
test "number: i8 and u8 lanes" {
  for v in [-128, -1, 0, 1, 127] {
    let n = @Foundation.NSNumber::number_with_char(v)
    assert_eq(n.char_value(), v)
  }
  for v in [0, 1, 128, 255] {
    let n = @Foundation.NSNumber::number_with_unsigned_char(v)
    assert_eq(n.unsigned_char_value(), v)
  }
  // NSNumber truncates to the 8-bit lane: 200 as i8 is -56.
  assert_eq(@Foundation.NSNumber::number_with_char(200).char_value(), -56)
}

///|
test "number: roundtrip" {
  assert_true(@Foundation.NSNumber::new_bool(true).as_bool())
  assert_false(@Foundation.NSNumber::new_bool(false).as_bool())
  let signed : Array[Int64] = [
    -9223372036854775808L, -2147483648L, -32768L, -128L, -1L, 0L, 1L, 127L, 32767L,
    2147483647L, 9223372036854775807L,
  ]
  for v in signed {
    let v8 = v.to_int() << 24 >> 24
    assert_eq(@Foundation.NSNumber::new_i8(v8).as_i8(), v8)
    let v16 = v.to_int() << 16 >> 16
    assert_eq(@Foundation.NSNumber::new_i16(v16).as_i16(), v16)
    let v32 = v.to_int()
    assert_eq(@Foundation.NSNumber::new_i32(v32).as_i32(), v32)
    assert_eq(@Foundation.NSNumber::new_i64(v).as_i64(), v)
    assert_eq(@Foundation.NSNumber::new_isize(v).as_isize(), v)
  }
  let unsigned : Array[UInt64] = [
    0UL, 1UL, 255UL, 65535UL, 4294967295UL, 18446744073709551615UL,
  ]
  for v in unsigned {
    let low = v.reinterpret_as_int64().to_int()
    let v8 = low & 0xFF
    assert_eq(@Foundation.NSNumber::new_u8(v8).as_u8(), v8)
    let v16 = (low & 0xFFFF).to_uint16()
    assert_eq(@Foundation.NSNumber::new_u16(v16).as_u16(), v16)
    let v32 = low.reinterpret_as_uint()
    assert_eq(@Foundation.NSNumber::new_u32(v32).as_u32(), v32)
    assert_eq(@Foundation.NSNumber::new_u64(v).as_u64(), v)
    assert_eq(@Foundation.NSNumber::new_usize(v).as_usize(), v)
  }
  let inf = 1.0 / 0.0
  // Values exactly representable as f32 round-trip through both lanes.
  for f in [0.0, -1.0, 1.0, 0.5, inf, -inf] {
    assert_true(@Foundation.NSNumber::new_f32(f).as_f32() == f)
  }
  for
    f in [
      0.0,
      -1.0,
      1.0,
      inf,
      -inf,
      1.7976931348623157e308,
      -1.7976931348623157e308,
      2.2250738585072014e-308,
    ] {
    assert_true(@Foundation.NSNumber::new_f64(f).as_f64() == f)
  }
  let nan = 0.0 / 0.0
  assert_true(@Foundation.NSNumber::new_f32(nan).as_f32().is_nan())
  assert_true(@Foundation.NSNumber::new_f64(nan).as_f64().is_nan())
  assert_true(@Foundation.NSNumber::new_f32(-nan).as_f32().is_nan())
  assert_true(@Foundation.NSNumber::new_f64(-nan).as_f64().is_nan())
}

///|
test "number: cast_between_types" {
  assert_eq(@Foundation.NSNumber::new_bool(true).as_i8(), 1)
  assert_eq(@Foundation.NSNumber::new_i32(2147483647).as_u32(), 2147483647U)
  assert_eq(@Foundation.NSNumber::new_f32(1.0).as_u32(), 1U)
}

///|
test "number: equality" {
  let val1 = @Foundation.NSNumber::new_u32(123U)
  let val2 = @Foundation.NSNumber::new_u32(123U)
  let val3 = @Foundation.NSNumber::new_u8(123)
  assert_true(val1 == val1)
  assert_true(val1 == val2)
  assert_true(val1 == val3)
  assert_true(val1 != @Foundation.NSNumber::new_u32(456U))
}

///|
test "number: nan_equality" {
  let nan = 0.0 / 0.0
  let a = @Foundation.NSNumber::new_f32(nan)
  let b = @Foundation.NSNumber::new_f32(nan)
  let neg = @Foundation.NSNumber::new_f32(-nan)
  assert_true(a == a)
  assert_true(a == b)
  assert_true(neg == neg)
  assert_true(a == neg)
}

///|
test "number: float_int_equality" {
  let val1 = @Foundation.NSNumber::new_f32(1.0)
  let val2 = @Foundation.NSNumber::new_u32(1U)
  // 1.0f32.to_bits() == 0x3F800000
  let val3 = @Foundation.NSNumber::new_u32(0x3F800000U)
  assert_true(val1 == val2)
  assert_true(val1 != val3)
}

///|
test "number: display_debug" {
  assert_eq(@Foundation.NSNumber::new_u8(171).to_str(), "171")
  assert_eq(@Foundation.NSNumber::new_i8(-12).to_str(), "-12")
  assert_eq(@Foundation.NSNumber::new_u32(0xDEADBEEFU).to_str(), "3735928559")
  assert_eq(@Foundation.NSNumber::new_f32(1.1).to_str(), "1.1")
  assert_eq(@Foundation.NSNumber::new_f32(1.0).to_str(), "1")
  assert_eq(@Foundation.NSNumber::new_bool(true).to_str(), "1")
  assert_eq(@Foundation.NSNumber::new_bool(false).to_str(), "0")
}

// ---------------------------------------------------------------- value.rs

///|
test "decimal_number: zero" {
  let zero = @Foundation.NSDecimalNumber::zero()
  let obj = @Foundation.NSDecimalNumber::decimal_number_with_mantissa(
    0UL,
    exponent=0,
    is_negative=false,
  )
  assert_true(zero == obj)
  let one = @Foundation.NSDecimalNumber::one()
  assert_true(zero != one)
}

///|
test "NSNumber multi-type round-trip and equality" {
  let b = @Foundation.NSNumber::new_bool(true)
  assert_eq(b.as_bool(), true)
  let i = @Foundation.NSNumber::new_i64(42L)
  assert_eq(i.as_i64(), 42L)
  let f = @Foundation.NSNumber::new_f64(3.14)
  assert_eq(f.as_f64(), 3.14)
  let i_dup = @Foundation.NSNumber::new_i32(42)
  assert_true(i == i_dup)
  assert_true(i.is_equal_to_number(i_dup))
  assert_true(i != f)

  let u32n = @Foundation.NSNumber::new_u32(0xDEADBEEFU)
  assert_eq(u32n.as_u32(), 0xDEADBEEFU)
  assert_eq(u32n.to_str(), "3735928559")
  let u64n = @Foundation.NSNumber::new_u64(18446744073709551615UL)
  assert_eq(u64n.as_u64(), 18446744073709551615UL)
  let cgf = @Foundation.NSNumber::new_cgfloat(2.5)
  assert_eq(cgf.as_cgfloat(), 2.5)
}
