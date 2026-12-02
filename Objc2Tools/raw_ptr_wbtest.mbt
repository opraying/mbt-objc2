///|
/// Raw C pointers on ObjC methods, pointer / enum struct fields, wide mixed
/// struct arguments (`testdata/RawPtr.h`; no SDK needed).
fn rp_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/testdata/RawPtr.h").unwrap()
}

///|
fn rp_out() -> Emitted {
  emit(rp_ir(), "rp.generated.m").unwrap()
}

///|
test "IR: structs with an enum field carry field spellings" {
  let ir = rp_ir()
  let thing = ir.class("RPThing").unwrap()
  let tone = thing.methods
    .iter()
    .find_first(fn(m) { m.selector == "toneMappingInfo" })
    .unwrap()
  inspect(
    tone.return_ty.encode,
    content="{?=I^{__CFDictionary}}\tRPToneMapping|method\tCFDictionaryRef|options",
  )
  // No enum field: the plain encode.
  let en = thing.methods
    .iter()
    .find_first(fn(m) { m.selector == "enumerator" })
    .unwrap()
  inspect(en.return_ty.encode, content="{?=QQ^v}")
}

///|
test "^? function pointers are Ptr arguments and returns" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn NSObject::method_for_selector(self : NSObject, a_selector : Sel) -> @Objc2Runtime.Ptr {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn RPThing::sort_using_function_context(self : RPThing, compare : @Objc2Runtime.Ptr, context : Bytes) -> Unit {",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "void *objc2_NSObject_methodForSelector_(void *obj, void *a_selector) {",
    ),
    content="true",
  )
  inspect(out.c.contains("skip"), content="false")
}

///|
test "pointer-to-pointer arguments: Ref[Ptr] slots, char ** tables stay Bytes" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn RPThing::get_buffer_length(self : RPThing, buffer : Ref[@Objc2Runtime.Ptr], len : Ref[UInt64]) -> Bool {\n  let objc2_buffer_buf = @Objc2Runtime.ref_ptr_buf(buffer)\n  defer @Objc2Runtime.ref_ptr_back(objc2_buffer_buf, buffer)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn RPThing::get_rects_being_drawn_count(self : RPThing, rects : Ref[@Objc2Runtime.Ptr], count : Ref[Int64]) -> Unit {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn RPThing::get_planes(self : RPThing, planes : Bytes) -> Unit {",
    ),
    content="true",
  )
  // Empty `Bytes` is NULL (`initWithBitmapDataPlanes:` allocates then).
  inspect(
    out.c.contains("OBJC2_SEL(\"getPlanes:\", getPlanes:);") &&
    out.c.contains("objc2_s_, objc2_bytes_or_null(planes));"),
    content="true",
  )
}

///|
test "pointer struct fields: address lanes, Ptr publicly" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn RPThing::enumerator(self : RPThing) -> (UInt64, UInt64, @Objc2Runtime.Ptr) {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("@Objc2Runtime.ptr_from_addr(@Objc2Runtime.lane_i64(2)))"),
    content="true",
  )
  inspect(
    out.c.contains("  void * f2;\n} objc2_struct_anon_QQp;"),
    content="true",
  )
  inspect(
    out.c.contains("objc2_set_lane_i64(2, (int64_t)((int64_t)(intptr_t)s.f2));"),
    content="true",
  )
  inspect(out.c.contains("s.f2 = (void *)(intptr_t)f2;"), content="true")
}

///|
test "enum / option-set struct fields use the newtype and Bitflags" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn RPThing::tone_mapping_info(self : RPThing) -> (RPToneMapping, @Objc2Runtime.Ptr) {",
    ),
    content="true",
  )
  // `uint32_t` lane: zero-extended before `enum_from_i64`.
  inspect(
    out.mbt.contains(
      "((@Objc2Runtime.enum_from_i64((objc2_v0).reinterpret_as_uint().to_uint64().reinterpret_as_int64()) : RPToneMapping), @Objc2Runtime.ptr_from_addr(@Objc2Runtime.lane_i64(1)))",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "rpthing_setToneMappingInfo_(self.as_object(), (@Objc2Runtime.enum_to_i64(info.0)).to_int(), @Objc2Runtime.ptr_addr(info.1))",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "format : (UInt, @Objc2Runtime.Ptr, @Objc2Runtime.Bitflags[RPBitmapInfo], UInt64, UInt64, RPIntent, @Objc2Runtime.Ptr)",
    ),
    content="true",
  )
  inspect(out.mbt.contains("(format.2.bits()).to_int()"), content="true")
  // C functions returning such a struct are typed the same way.
  inspect(
    out.mbt.contains(
      "pub fn rp_get_tone_mapping_info() -> (RPToneMapping, @Objc2Runtime.Ptr) {",
    ),
    content="true",
  )
}

///|
test "17-leaf mixed struct argument flattens" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "time_stamp : (UInt, Int32, Int64, UInt64, Double, Int64, Int32, Int32, UInt, UInt, UInt, Int32, Int32, Int32, Int32, UInt64, UInt64)",
    ),
    content="true",
  )
  inspect(out.c.contains("time_stamp.f16 = time_stamp_f16;"), content="true")
}

///|
test "pointer result next to several outs: (result, out, out)" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn rp_make_deferred(ctx : @Objc2Runtime.RPObject) -> (@Objc2Runtime.RPObject, @Objc2Runtime.RPObject, @Objc2Runtime.RPObject) {",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "void *objc2_ret = (void *)RPMakeDeferred(ctx, &resolve, &reject);",
    ),
    content="true",
  )
  inspect(
    out.c.contains("objc2_set_lane_i64(2, (int64_t)(intptr_t)reject);"),
    content="true",
  )
}

///|
test "scalar outs next to several pointer outs: lanes after the slots" {
  let out = rp_out()
  inspect(
    out.mbt.contains(
      "pub fn rp_copy_status(op : @Objc2Runtime.RPObject) -> (@Objc2Runtime.CFRetained[@Objc2Runtime.CFDictionary]?, @Objc2Runtime.Ptr, UInt, Int32) {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "(@Objc2Runtime.lane_i32(2)).reinterpret_as_uint(), @Objc2Runtime.lane_i32(3))",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "int32_t os_status = RPCopyStatus(op, (void *)&stage, (void *)&error, &status_dictionary, &info);\n  objc2_set_lane_i64(2, (int64_t)(int32_t)(stage.value));",
    ),
    content="true",
  )
}

///|
test "struct_layout_encode reduces pointer fields" {
  inspect(
    struct_layout_encode("{?=I^{__CFDictionary}}\tA|a\tB|b"),
    content="{?=I^v}",
  )
  inspect(struct_layout_encode("{?=^?^{A={B=ii}}q}"), content="{?=^v^vq}")
  inspect(struct_layout_encode("{?=qiIq}"), content="{?=qiIq}")
}
