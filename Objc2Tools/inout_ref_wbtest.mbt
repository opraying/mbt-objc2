///|
fn inout_arg(name : String, encode : String, spelling : String) -> ArgIr {
  { name, ty: { encode, spelling, nullability: None, }, }
}

///|
test "io scalar pointers are Ref[T]; buffers stay Bytes" {
  let size = inout_arg("ioDataSize", "^I", "UInt32 *")
  let data = inout_arg("outData", "^v", "void *")
  inspect(
    inout_ref_param([size, data], 0, "io_data_size", true)
    .map(fn(t) { t.0 })
    .unwrap_or("-"),
    content="io_data_size : Ref[UInt]",
  )
  let glyphs = inout_arg("glyphs", "^S", "CGGlyph *")
  inspect(inout_ref_param([glyphs], 0, "glyphs", true) is None, content="true")
  let vals = inout_arg("value", "^f", "float *")
  let n = inout_arg("count", "Q", "NSUInteger")
  inspect(inout_ref_param([vals, n], 0, "value", true) is None, content="true")
  let c = inout_arg("value", "^d", "const double *")
  inspect(inout_ref_param([c], 0, "value", true) is None, content="true")
  let name = inout_arg("displayName", "^S", "UniChar *")
  inspect(
    inout_ref_param([name], 0, "display_name", true) is None,
    content="true",
  )
  let key = inout_arg("collationKey", "^I", "UCCollationValue *")
  let max = inout_arg("maxKeySize", "Q", "ItemCount")
  inspect(
    inout_ref_param([max, key], 1, "collation_key", true) is None,
    content="true",
  )
  let len = inout_arg("actualNameLen", "^Q", "UniCharCount *")
  inspect(
    inout_ref_param([len], 0, "actual_name_len", true) is Some(_),
    content="true",
  )
  let arr = inout_arg("numErrsArray", "^i", "int *")
  inspect(inout_ref_param([arr], 0, "a", true) is None, content="true")
  let nb = inout_arg("ioNumBytes", "^I", "UInt32 *")
  inspect(
    inout_ref_param([nb], 0, "io_num_bytes", true) is Some(_),
    content="true",
  )
  let opt = { ..size, ty: { ..size.ty, nullability: Some("nullable"), }, }
  inspect(
    inout_ref_param([opt], 0, "x", true).map(fn(t) { t.0 }).unwrap_or("-"),
    content="x : Ref[UInt]?",
  )
  inspect(
    inout_ref_param([opt], 0, "x", false).map(fn(t) { t.0 }).unwrap_or("-"),
    content="x : Ref[UInt]",
  )
}

///|
test "P0-14: LP64 ^l and ^L inout pointers map to 64-bit Int64/UInt64" {
  let slong = inout_arg("ioCount", "^l", "long *")
  let ulong = inout_arg("ioSize", "^L", "unsigned long *")
  assert_eq(inout_ref_kind(slong.ty), Some(("i64", "Int64")))
  assert_eq(inout_ref_kind(ulong.ty), Some(("u64", "UInt64")))
  inspect(
    inout_ref_param([slong], 0, "io_count", true)
    .map(fn(t) { t.0 })
    .unwrap_or("-"),
    content="io_count : Ref[Int64]",
  )
  inspect(
    inout_ref_param([ulong], 0, "io_size", true)
    .map(fn(t) { t.0 })
    .unwrap_or("-"),
    content="io_size : Ref[UInt64]",
  )
}

///|
test "P1-19: id_array_c_param uses 64-slot stack fast path + heap cleanup fallback" {
  let (_, pack, ids) = id_array_c_param("objects")
  inspect(ids, content="objects_ids")
  inspect(pack.contains("void *objects_stack[64];"), content="true")
  inspect(pack.contains("objc2_id_array_alloc(objects_n)"), content="true")
  inspect(pack.contains("cleanup(objc2_id_array_free_ptr)"), content="true")
  let with_decls = with_runtime_decls(
    "#ifndef MOONBIT_FFI_EXPORT\n#define MOONBIT_FFI_EXPORT\n#endif\n" + pack,
  )
  inspect(
    with_decls.contains("void *objc2_id_array_alloc(int64_t n);"),
    content="true",
  )
  inspect(
    with_decls.contains("void objc2_id_array_free_ptr(void ***p);"),
    content="true",
  )
}

///|
test "P2-12: multi_out_ok enforces 15-slot cap when primary non-status return is present" {
  let outs15 : Array[ArgIr] = []
  let outs16 : Array[ArgIr] = []
  for i in 0..<16 {
    let a : ArgIr = {
      name: "out\{i}",
      ty: { encode: "^^v", spelling: "void **", nullability: None, },
    }
    if i < 15 {
      outs15.push(a)
    }
    outs16.push(a)
  }
  let f_primary : FnIr = {
    name: "MakeDeferred",
    framework: "",
    return_ty: { encode: "^v", spelling: "void *", nullability: None, },
    args: outs16,
    returns_retained: false,
    returns_not_retained: false,
  }
  let f_status : FnIr = {
    name: "MakeStatus",
    framework: "",
    return_ty: { encode: "i", spelling: "OSStatus", nullability: None, },
    args: outs16,
    returns_retained: false,
    returns_not_retained: false,
  }
  assert_true(multi_out_ok(f_primary, outs15) is Ok(_))
  assert_true(multi_out_ok(f_primary, outs16) is Err(_))
  assert_true(multi_out_ok(f_status, outs16) is Ok(_))
}
