///|
test "string #defines and static const floats are constants" {
  let out = sp_out()
  let has = fn(s : String) { out.mbt.contains(s) }
  inspect(
    has("pub let kSPNameKey : String = \"Current Capacity\""),
    content="true",
  )
  inspect(has("kSPEscaped"), content="false")
  inspect(has("pub const SPVariableLength : Double = -1.0"), content="true")
  inspect(has("pub const SPHalf : Double = 0.5"), content="true")
}

///|
test "void * arguments: buffers are Bytes, contexts are Ptr" {
  let out = sp_out()
  let line = fn(n : String) {
    out.mbt
    .split("\n")
    .find_first(l => l.contains("fn \{n}("))
    .unwrap()
    .to_owned()
  }
  inspect(
    line("sp_number_get_value").contains("value_ptr : Bytes"),
    content="true",
  )
  inspect(
    line("sp_set_context").contains("ref_con : @Objc2Runtime.Ptr"),
    content="true",
  )
  inspect(line("sp_set_context").contains("key : CFType"), content="true")
}

///|
test "C function-pointer parameters are a raw Ptr, not CFType" {
  let f = sp_ir().function("SPStreamCreate").unwrap()
  inspect(f.args[0].ty.encode, content="^?")
  let out = sp_out()
  let line = out.mbt
    .split("\n")
    .find_first(l => l.contains("fn sp_stream_create("))
    .unwrap()
    .to_owned()
  inspect(
    line,
    content="pub extern \"C\" fn sp_stream_create(callback : @Objc2Runtime.Ptr, context : @Objc2Runtime.Ptr, raw : @Objc2Runtime.Ptr, flags : Int32) -> @Objc2Runtime.Ptr = \"SPStreamCreate\"",
  )
}
