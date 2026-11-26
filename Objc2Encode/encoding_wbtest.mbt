///|
fn roundtrip(s : String) -> String {
  Encoding::parse(s).unwrap().to_encode()
}

///|
test "primitive encodings" {
  assert_true(Encoding::parse("c") == Ok(Char))
  assert_true(Encoding::parse("s") == Ok(Short))
  assert_true(Encoding::parse("i") == Ok(Int))
  assert_true(Encoding::parse("l") == Ok(Long))
  assert_true(Encoding::parse("q") == Ok(LongLong))
  assert_true(Encoding::parse("C") == Ok(UChar))
  assert_true(Encoding::parse("S") == Ok(UShort))
  assert_true(Encoding::parse("I") == Ok(UInt))
  assert_true(Encoding::parse("L") == Ok(ULong))
  assert_true(Encoding::parse("Q") == Ok(ULongLong))
  assert_true(Encoding::parse("f") == Ok(Float))
  assert_true(Encoding::parse("d") == Ok(Double))
  assert_true(Encoding::parse("B") == Ok(Bool))
  assert_true(Encoding::parse("v") == Ok(Void))
  assert_true(Encoding::parse("*") == Ok(CString))
  assert_true(Encoding::parse("@") == Ok(Object))
  assert_true(Encoding::parse("#") == Ok(Class))
  assert_true(Encoding::parse(":") == Ok(Sel))
}

///|
test "round-trip fixtures" {
  let cases = [
    "c", "s", "i", "l", "q", "C", "S", "I", "L", "Q", "f", "d", "B", "v", "*", "@",
    "#", ":", "{example=@*i}", "[12c]", "{CGPoint=dd}", "{CGRect={CGPoint=dd}{CGSize=dd}}",
    "[2{CGPoint=dd}]", "{Empty=}", "{?=i}", "{NSObject=#}", "{_NSRange=QQ}",
  ]
  for s in cases {
    assert_true(roundtrip(s) == s)
  }
}

///|
test "struct and array values" {
  assert_true(
    Encoding::parse("{example=@*i}") ==
    Ok(Struct("example", [Object, CString, Int])),
  )
  assert_true(Encoding::parse("[12c]") == Ok(Array(12UL, Char)))
  assert_true(
    Encoding::parse("{CGPoint=dd}") == Ok(Struct("CGPoint", [Double, Double])),
  )
}

///|
test "parse errors" {
  inspect(Encoding::parse("").unwrap_err(), content="unexpected end")
  inspect(
    Encoding::parse("ij").unwrap_err(),
    content="remaining contents after parsing",
  )
  inspect(
    Encoding::parse("!i").unwrap_err(),
    content="unknown encoding character !",
  )
  assert_true(Encoding::parse("^i") == Ok(Pointer(Int)))
  assert_true(
    Encoding::parse("(?=QQ)") == Ok(Union("?", [ULongLong, ULongLong])),
  )
  inspect(
    Encoding::parse("(abc").unwrap_err(),
    content="expected struct to be closed",
  )
  inspect(Encoding::parse("[c]").unwrap_err(), content="expected integer")
  inspect(
    Encoding::parse("[12c").unwrap_err(),
    content="expected array to be closed",
  )
  inspect(
    Encoding::parse("{abc").unwrap_err(),
    content="expected struct to be closed",
  )
  inspect(
    Encoding::parse("{abc}").unwrap_err(),
    content="expected '=' after struct name",
  )
  inspect(
    Encoding::parse("{.=i}").unwrap_err(),
    content="got invalid identifier in struct",
  )
  inspect(
    Encoding::parse("{=i}").unwrap_err(),
    content="got invalid identifier in struct",
  )
}

///|
test "objc2 Metal encodings (acceleration_structure_types::test_packed_float, types::encoding)" {
  // MTLPackedFloat4x3: nested union-of-struct inside an array inside a struct.
  let packed = "{_MTLPackedFloat4x3=[4{_MTLPackedFloat3=(?={?=fff}[3f])}]}"
  assert_true(roundtrip(packed) == packed)
  // MTLResourceID differs per slice: device `{=Q}`, simulator `{=(?=QQ)}`.
  assert_true(roundtrip("{MTLResourceID=Q}") == "{MTLResourceID=Q}")
  assert_true(roundtrip("{MTLResourceID=(?=QQ)}") == "{MTLResourceID=(?=QQ)}")
}
