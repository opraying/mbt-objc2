// Numbers.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "number: basic" {
  assert_eq(need(@Foundation.NSNumber::new_u32(13U), "13").as_u32(), 13U)
}

///|
test "number: i8 and u8 lanes" {
  for v in [-128, -1, 0, 1, 127] {
    let n = need(@Foundation.NSNumber::number_with_char(v), "i8")
    assert_eq(n.char_value(), v)
  }
  for v in [0, 1, 128, 255] {
    let n = need(@Foundation.NSNumber::number_with_unsigned_char(v), "u8")
    assert_eq(n.unsigned_char_value(), v)
  }
  // NSNumber truncates to the 8-bit lane: 200 as i8 is -56.
  assert_eq(need(@Foundation.NSNumber::number_with_char(200), "wrap").char_value(), -56)
}

///|
test "number: roundtrip" {
  assert_true(need(@Foundation.NSNumber::new_bool(true), "t").as_bool())
  assert_false(need(@Foundation.NSNumber::new_bool(false), "f").as_bool())
  let signed : Array[Int64] = [
    -9223372036854775808L, -2147483648L, -32768L, -128L, -1L, 0L, 1L, 127L, 32767L,
    2147483647L, 9223372036854775807L,
  ]
  for v in signed {
    let v8 = (v.to_int() << 24) >> 24
    assert_eq(need(@Foundation.NSNumber::new_i8(v8), "i8").as_i8(), v8)
    let v16 = (v.to_int() << 16) >> 16
    assert_eq(need(@Foundation.NSNumber::new_i16(v16), "i16").as_i16(), v16)
    let v32 = v.to_int()
    assert_eq(need(@Foundation.NSNumber::new_i32(v32), "i32").as_i32(), v32)
    assert_eq(need(@Foundation.NSNumber::new_i64(v), "i64").as_i64(), v)
    assert_eq(need(@Foundation.NSNumber::new_isize(v), "isize").as_isize(), v)
  }
  let unsigned : Array[UInt64] = [
    0UL, 1UL, 255UL, 65535UL, 4294967295UL, 18446744073709551615UL,
  ]
  for v in unsigned {
    let low = v.reinterpret_as_int64().to_int()
    let v8 = low & 0xFF
    assert_eq(need(@Foundation.NSNumber::new_u8(v8), "u8").as_u8(), v8)
    let v16 = (low & 0xFFFF).to_uint16()
    assert_eq(need(@Foundation.NSNumber::new_u16(v16), "u16").as_u16(), v16)
    let v32 = low.reinterpret_as_uint()
    assert_eq(need(@Foundation.NSNumber::new_u32(v32), "u32").as_u32(), v32)
    assert_eq(need(@Foundation.NSNumber::new_u64(v), "u64").as_u64(), v)
    assert_eq(need(@Foundation.NSNumber::new_usize(v), "usize").as_usize(), v)
  }
  let inf = 1.0 / 0.0
  // Values exactly representable as f32 round-trip through both lanes.
  for f in [0.0, -1.0, 1.0, 0.5, inf, -inf] {
    assert_true(need(@Foundation.NSNumber::new_f32(f), "f32").as_f32() == f)
  }
  for f in [0.0, -1.0, 1.0, inf, -inf, 1.7976931348623157e308, -1.7976931348623157e308, 2.2250738585072014e-308] {
    assert_true(need(@Foundation.NSNumber::new_f64(f), "f64").as_f64() == f)
  }
  let nan = 0.0 / 0.0
  assert_true(need(@Foundation.NSNumber::new_f32(nan), "nan32").as_f32().is_nan())
  assert_true(need(@Foundation.NSNumber::new_f64(nan), "nan64").as_f64().is_nan())
  assert_true(need(@Foundation.NSNumber::new_f32(-nan), "-nan32").as_f32().is_nan())
  assert_true(need(@Foundation.NSNumber::new_f64(-nan), "-nan64").as_f64().is_nan())
}

///|
test "number: cast_between_types" {
  assert_eq(need(@Foundation.NSNumber::new_bool(true), "t").as_i8(), 1)
  assert_eq(
    need(@Foundation.NSNumber::new_i32(2147483647), "max").as_u32(),
    2147483647U,
  )
  assert_eq(need(@Foundation.NSNumber::new_f32(1.0), "1.0").as_u32(), 1U)
}

///|
test "number: equality" {
  let val1 = need(@Foundation.NSNumber::new_u32(123U), "1")
  let val2 = need(@Foundation.NSNumber::new_u32(123U), "2")
  let val3 = need(@Foundation.NSNumber::new_u8(123), "3")
  assert_true(val1 == val1)
  assert_true(val1 == val2)
  assert_true(val1 == val3)
  assert_true(val1 != need(@Foundation.NSNumber::new_u32(456U), "4"))
}

///|
test "number: nan_equality" {
  let nan = 0.0 / 0.0
  let a = need(@Foundation.NSNumber::new_f32(nan), "nan")
  let b = need(@Foundation.NSNumber::new_f32(nan), "nan2")
  let neg = need(@Foundation.NSNumber::new_f32(-nan), "-nan")
  assert_true(a == a)
  assert_true(a == b)
  assert_true(neg == neg)
  assert_true(a == neg)
}

///|
test "number: float_int_equality" {
  let val1 = need(@Foundation.NSNumber::new_f32(1.0), "1.0")
  let val2 = need(@Foundation.NSNumber::new_u32(1U), "1")
  // 1.0f32.to_bits() == 0x3F800000
  let val3 = need(@Foundation.NSNumber::new_u32(0x3F800000U), "bits")
  assert_true(val1 == val2)
  assert_true(val1 != val3)
}

///|
test "number: display_debug" {
  assert_eq(need(@Foundation.NSNumber::new_u8(171), "171").to_str(), "171")
  assert_eq(need(@Foundation.NSNumber::new_i8(-12), "-12").to_str(), "-12")
  assert_eq(
    need(@Foundation.NSNumber::new_u32(0xDEADBEEFU), "u32").to_str(),
    "3735928559",
  )
  assert_eq(need(@Foundation.NSNumber::new_f32(1.1), "1.1").to_str(), "1.1")
  assert_eq(need(@Foundation.NSNumber::new_f32(1.0), "1.0").to_str(), "1")
  assert_eq(need(@Foundation.NSNumber::new_bool(true), "t").to_str(), "1")
  assert_eq(need(@Foundation.NSNumber::new_bool(false), "f").to_str(), "0")
}

// ---------------------------------------------------------------- value.rs

///|
test "decimal_number: zero" {
  let zero = need(@Foundation.NSDecimalNumber::zero(), "zero")
  let obj = need(
    @Foundation.NSDecimalNumber::decimal_number_with_mantissa(
      0UL,
      exponent=0,
      is_negative=false,
    ),
    "0e0",
  )
  assert_true(zero == obj)
  let one = need(@Foundation.NSDecimalNumber::one(), "one")
  assert_true(zero != one)
}

///|
test "NSNumber multi-type round-trip and equality" {
  let b = need(@Foundation.NSNumber::new_bool(true), "new_bool(true)")
  assert_eq(b.as_bool(), true)
  let i = need(@Foundation.NSNumber::new_i64(42L), "new_i64(42L)")
  assert_eq(i.as_i64(), 42L)
  let f = need(@Foundation.NSNumber::new_f64(3.14), "new_f64(3.14)")
  assert_eq(f.as_f64(), 3.14)
  let i_dup = need(@Foundation.NSNumber::new_i32(42), "new_i32(42)")
  assert_true(i == i_dup)
  assert_true(i.is_equal_to_number(i_dup))
  assert_true(i != f)

  let u32n = need(@Foundation.NSNumber::new_u32(0xDEADBEEFU), "new_u32")
  assert_eq(u32n.as_u32(), 0xDEADBEEFU)
  assert_eq(u32n.to_str(), "3735928559")
  let u64n = need(
    @Foundation.NSNumber::new_u64(18446744073709551615UL),
    "new_u64",
  )
  assert_eq(u64n.as_u64(), 18446744073709551615UL)
  let cgf = need(@Foundation.NSNumber::new_cgfloat(2.5), "new_cgfloat")
  assert_eq(cgf.as_cgfloat(), 2.5)
}