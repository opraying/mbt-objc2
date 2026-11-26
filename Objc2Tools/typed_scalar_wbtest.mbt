///|
/// Typed enums / option sets beyond the declaring package's by-value
/// arguments (`emit_typed_scalar.mbt`, `testdata/TypedEnum.h`).

///|
test "option groups from another package resolve to the declaring package" {
  let decl = te_out()
  // Phantom `pub enum DemoMask {}` → `options:DemoMask` in the known map.
  inspect(
    generated_owned_classes(decl.mbt).contains("options:DemoMask"),
    content="true",
  )
  inspect(
    generated_owned_classes(decl.mbt).contains("DemoMask"),
    content="false",
  )
  let ir = te_ir()
  let owned = TranslationConfig::empty().own_emitted_classes(ir)
  inspect(owned.contains("options:DemoMask"), content="true")
  let user : HeaderIr = { ..ir, constants: [], }
  let cfg = TranslationConfig::empty()
  cfg.add_external("options:DemoMask", "Foundation")
  let out = emit_with_config(user, "u.generated.m", cfg).unwrap()
  inspect(out.mbt.contains("pub enum DemoMask"), content="false")
  inspect(
    out.mbt.contains(
      "pub fn NSApp::mask_with(self : NSApp, mask : @Objc2Runtime.Bitflags[@Foundation.DemoMask]) -> Unit",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "handler : (@Objc2Runtime.Bitflags[@Foundation.DemoMask]) -> Unit",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("mask : Ref[@Objc2Runtime.Bitflags[@Foundation.DemoMask]]"),
    content="true",
  )
  // The `options:` key is not an enum newtype.
  inspect(out.mbt.contains("@Foundation.options:"), content="false")
  // Without the owner: a plain integer.
  let bare = emit_with_config(user, "u.generated.m", TranslationConfig::empty()).unwrap()
  inspect(
    bare.mbt.contains("mask_with(self : NSApp, mask : UInt64)"),
    content="true",
  )
}

///|
test "Block closure parameters use enum newtypes and option sets" {
  let out = te_out()
  inspect(
    out.mbt.contains(
      "pub fn NSApp::on_policy(self : NSApp, handler : (NSAppPolicy) -> Unit) -> Unit {\n  NSApp::on_policy_raw(self, @Objc2Runtime.block_i64(fn(objc2_b0) { handler((@Objc2Runtime.enum_from_i64(objc2_b0) : NSAppPolicy)) }).unwrap())",
    ),
    content="true",
  )
  // Native `UInt64` lane (`block_u64`).
  inspect(
    out.mbt.contains(
      "@Objc2Runtime.block_u64(fn(objc2_b0) { handler(@Objc2Runtime.Bitflags::from_bits(objc2_b0.reinterpret_as_int64())) })",
    ),
    content="true",
  )
  // `Int64` lane of a mixed builder.
  inspect(
    out.mbt.contains(
      "handler : (NSCountStyle, Object?) -> Unit) -> Unit {\n  NSApp::on_style_raw(self, @Objc2Runtime.block_i64_id(fn(objc2_b0, objc2_b1) { handler((@Objc2Runtime.enum_from_i64(objc2_b0) : NSCountStyle), objc2_b1) })",
    ),
    content="true",
  )
  inspect(out.mbt.contains("handler : (DemoEdge) -> Unit"), content="true")
}

///|
test "in/out pointers to an enum or option set are typed Refs" {
  let out = te_out()
  inspect(
    out.mbt.contains(
      "pub fn NSApp::read_policy(self : NSApp, policy : Ref[NSAppPolicy]) -> Unit {\n  let objc2_policy_raw = Ref(@Objc2Runtime.enum_to_i64(policy.val))\n  let objc2_policy_buf = @Objc2Runtime.ref_i64_buf(objc2_policy_raw)\n  defer { policy.val = (@Objc2Runtime.enum_from_i64(objc2_policy_raw.val) : NSAppPolicy) }\n  defer @Objc2Runtime.ref_i64_back(objc2_policy_buf, objc2_policy_raw)\n",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "mask : Ref[@Objc2Runtime.Bitflags[DemoMask]]) -> Unit {\n  let objc2_mask_raw = Ref((mask.val.bits()).reinterpret_as_uint64())",
    ),
    content="true",
  )
  // Nullable C-function pointer: `Ref[T]?`.
  inspect(
    out.mbt.contains(
      "pub fn demo_edge_read(edge : Ref[DemoEdge]?) -> Unit {\n  let objc2_edge_raw = edge.map(fn(r) { Ref((@Objc2Runtime.enum_to_i64(r.val)).to_int()) })\n  let objc2_edge_buf = @Objc2Runtime.ref_opt_i32_buf(objc2_edge_raw)\n",
    ),
    content="true",
  )
}
