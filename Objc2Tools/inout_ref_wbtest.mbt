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
