///|
test "a COM interface ** is the object, *** the out-param" {
  let two : TypeIr = {
    spelling: "IOCFPlugInInterface **",
    encode: "^^{IOCFPlugInInterfaceStruct}",
    nullability: None,
  }
  assert_true(!is_out_param(two))
  let three : TypeIr = {
    spelling: "IOCFPlugInInterface ***",
    encode: "^^^{IOCFPlugInInterfaceStruct}",
    nullability: None,
  }
  assert_true(is_out_param(three))
}

///|
test "out-slots over elided structs and Handles are Ptr, not CFType" {
  let item_set : TypeIr = {
    spelling: "AuthorizationItemSet * _Nullable * _Nonnull",
    encode: "^^{?}",
    nullability: None,
  }
  assert_eq(out_slot_mbt_type(item_set), "@Objc2Runtime.Ptr")
  let handle_ty : TypeIr = {
    spelling: "AliasHandle *",
    encode: "^^^{AliasRecord}",
    nullability: None,
  }
  assert_eq(out_slot_mbt_type(handle_ty), "@Objc2Runtime.Ptr")
  let ctx : TypeIr = {
    spelling: "CFTypeRef *",
    encode: "^r^v",
    nullability: None,
  }
  assert_eq(out_slot_mbt_type(ctx), "CFType")
}
