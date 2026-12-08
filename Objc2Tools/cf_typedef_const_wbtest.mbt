///|
test "const CF typedef constants resolve through the @encode tag" {
  let ty : TypeIr = {
    spelling: "const CFCalendarIdentifier",
    encode: "r^{__CFString=}",
    nullability: None,
  }
  assert_true(named_opaque_bare(ty) is None)
  assert_eq(cf_struct_tag_type(ty).unwrap_or("-"), "CFString")
}
