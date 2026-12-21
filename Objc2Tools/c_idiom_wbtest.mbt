///|
test "snake C enum typedefs get PascalCase newtype names" {
  assert_eq(
    snake_group_pascal("nw_connection_state_t"),
    Some("NwConnectionState"),
  )
  assert_eq(snake_group_pascal("es_return_t"), Some("EsReturn"))
  assert_eq(snake_group_pascal("NSWindowStyleMask"), None)
  assert_eq(snake_group_pascal("int"), None)
}

///|
test "snake enum cases drop the shared prefix" {
  renamed_enum_groups.val.insert("NwConnectionState")
  renamed_enum_groups.val.insert("EsReturn")
  renamed_enum_groups.val.insert("CompressionAlgorithm")
  assert_eq(
    options_case_rest("nw_connection_state_ready", "NwConnectionState"),
    "ready",
  )
  assert_eq(options_case_rest("ES_RETURN_SUCCESS", "EsReturn"), "success")
  assert_eq(
    options_case_rest("COMPRESSION_LZFSE", "CompressionAlgorithm"),
    "lzfse",
  )
}

///|
test "pointer to an incomplete snake struct is a named opaque" {
  assert_eq(
    snake_struct_typedef_ptr("es_client_t * _Nonnull"),
    Some("es_client_t"),
  )
  assert_eq(typedef_opaque_name("es_client_t *_Nullable"), Some("EsClient"))
  assert_eq(snake_struct_typedef_ptr("es_client_t **"), None)
  assert_eq(snake_struct_typedef_ptr("CGRect *"), None)
}

///|
test "release-style handle slots take the handle, not an out-param" {
  let slot : ArgIr = {
    name: "set",
    ty: {
      spelling: "gss_OID_set *",
      encode: "^^{gss_OID_set_desc_struct}",
      nullability: None,
    },
  }
  match release_slot_pointee("gss_release_oid_set", slot) {
    Some(ty) => {
      assert_eq(ty.spelling, "gss_OID_set")
      assert_eq(ty.encode, "^{gss_OID_set_desc_struct}")
    }
    None => fail("expected a handle slot")
  }
  // Not a release function: a real out-param.
  assert_true(release_slot_pointee("gss_create_empty_oid_set", slot) is None)
  // The CFError out of a delete call stays an (error) out-param.
  let err : ArgIr = {
    name: "error",
    ty: {
      spelling: "CFErrorRef *",
      encode: "^^{__CFError}",
      nullability: None,
    },
  }
  assert_true(release_slot_pointee("ODRecordDelete", err) is None)
  // A pointer-to-interface-pointer handle (IOCFPlugInInterface **) is not
  // narrowed to its pointee.
  let plugin : ArgIr = {
    name: "interface",
    ty: {
      spelling: "IOCFPlugInInterface **",
      encode: "^^{IOCFPlugInInterfaceStruct}",
      nullability: None,
    },
  }
  assert_true(release_slot_pointee("IODestroyPlugInInterface", plugin) is None)
}

///|
fn pp_ty(s : String) -> TypeIr {
  { spelling: s, encode: "^^{X}", nullability: None, }
}

///|
test "caller-filled pointer arrays are not out-params" {
  assert_true(
    is_input_ptr_array_name({
      name: "in_delta",
      ty: pp_ty("BNNSNDArrayDescriptor *_Nonnull *_Nonnull"),
    }),
  )
  assert_true(
    is_input_ptr_array_name({
      name: "ioOutputBufferLists",
      ty: pp_ty("AudioBufferList * _Nonnull * _Nonnull"),
    }),
  )
  assert_false(
    is_input_ptr_array_name({
      name: "client",
      ty: pp_ty("es_client_t *_Nullable *_Nonnull"),
    }),
  )
  let cfg = TranslationConfig::empty()
  cfg.fn_arg_in.set("BNNSClipByGlobalNorm\t0", true)
  let f : FnIr = {
    name: "BNNSClipByGlobalNorm",
    framework: "Accelerate",
    return_ty: { spelling: "int", encode: "i", nullability: None, },
    args: [
      {
        name: "dest",
        ty: pp_ty("BNNSNDArrayDescriptor * _Nonnull * _Nonnull"),
      },
    ],
    returns_retained: false,
    returns_not_retained: false,
  }
  assert_true(is_out_param(f.args[0].ty))
  assert_false(is_out_param(cfg.mark_input_ptr_arrays(f).args[0].ty))
}
