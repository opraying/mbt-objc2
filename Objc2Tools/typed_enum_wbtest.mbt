///|
/// Plain C enums as newtypes and `NSOperatingSystemVersion` as a named
/// struct (`testdata/TypedEnum.h`; no SDK needed).
fn te_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/testdata/TypedEnum.h").unwrap()
}

///|
fn te_out() -> Emitted {
  emit(te_ir(), "te.generated.m").unwrap()
}

///|
test "enum groups: newtype over the constants' published type" {
  let out = te_out()
  inspect(
    out.mbt.contains(
      "#derive(Eq, Hash, Compare, Debug)\npub(all) struct NSAppPolicy(Int64)\n",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("pub extend NSAppPolicy with @debug.Debug::{to_repr}"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub(all) struct NSCountStyle(UInt64)\n"),
    content="true",
  )
  // Plain C `enum`: `unsigned int` underlying type.
  inspect(out.mbt.contains("pub(all) struct DemoEdge(UInt)\n"), content="true")
  inspect(
    out.mbt.contains(
      "pub impl @Objc2Runtime.CEnum for NSCountStyle with to_raw(self) {\n  self.0.reinterpret_as_int64()\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub impl @Objc2Runtime.CEnum for DemoEdge with from_raw(raw) {\n  DemoEdge(raw.to_int().reinterpret_as_uint())\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("pub extend NSAppPolicy with Show::{output, to_string}"),
    content="true",
  )
}

///|
test "enum constants: typed case methods, raw consts keep their names" {
  let out = te_out()
  inspect(
    out.mbt.contains(
      "pub fn NSAppPolicy::accessory() -> NSAppPolicy {\n  NSAppPolicy(NSAppPolicyAccessory)\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("pub const NSAppPolicyAccessory : Int64 = 1L"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn NSCountStyle::memory() -> NSCountStyle {"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub const NSCountStyleMemory : UInt64 = 2UL"),
    content="true",
  )
  // Options stay `Bitflags`, anonymous enums stay plain.
  inspect(
    out.mbt.contains("pub fn DemoMask::a() -> @Objc2Runtime.Bitflags[DemoMask]"),
    content="true",
  )
  inspect(out.mbt.contains("struct DemoMask"), content="false")
  inspect(
    out.mbt.contains("pub let kDemoAnonymous : UInt = 7U"),
    content="true",
  )
}

///|
test "enum arguments, returns and properties use the newtype" {
  let out = te_out()
  // Trampoline property getter / setter.
  inspect(
    out.mbt.contains(
      "pub fn NSApp::activation_policy(self : NSApp) -> NSAppPolicy {\n  (@Objc2Runtime.enum_from_i64(@Objc2Runtime.msg_send_i64(",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSApp::set_activation_policy(self : NSApp, value : NSAppPolicy) -> Unit {\n  @Objc2Runtime.msg_send_void_i64(self.as_object(), @Objc2Runtime.sel_register(b\"setActivationPolicy:\"), @Objc2Runtime.enum_to_i64(value))",
    ),
    content="true",
  )
  // An enum next to a count: the two cannot be swapped.
  inspect(
    out.mbt.contains(
      "pub fn NSApp::string_from_byte_count_count_style(self : NSApp, count : Int64, style : NSCountStyle) -> Object?",
    ),
    content="true",
  )
  // Long-tail stub, 32-bit enum.
  inspect(
    out.mbt.contains(
      "pub fn NSApp::divide_edge_amount(self : NSApp, edge : DemoEdge, amount : Double) -> Unit {\n  nsapp_divideEdge_amount_(self.as_object(), @Objc2Runtime.enum_to_i32(edge), amount)",
    ),
    content="true",
  )
  // C functions.
  inspect(
    out.mbt.contains(
      "pub fn ns_app_policy_for(style : NSCountStyle) -> NSAppPolicy {\n  (@Objc2Runtime.enum_from_i64(objc2_ffi_ns_app_policy_for(@Objc2Runtime.enum_to_i64(style))) : NSAppPolicy)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn demo_edge_flip(edge : DemoEdge) -> DemoEdge {\n  (@Objc2Runtime.enum_from_i32(objc2_ffi_demo_edge_flip(@Objc2Runtime.enum_to_i32(edge))) : DemoEdge)",
    ),
    content="true",
  )
}

///|
test "enum groups from another package resolve to the declaring package" {
  // The using package's header only references the group; the `known`
  // map (`generated_owned_classes` over the declaring package's output)
  // supplies its owner.
  let decl = te_out()
  inspect(
    generated_owned_classes(decl.mbt).contains("NSAppPolicy"),
    content="true",
  )
  inspect(
    generated_owned_classes(decl.mbt).contains("DemoEdge"),
    content="true",
  )
  let ir = te_ir()
  let user : HeaderIr = { ..ir, constants: [], }
  let cfg = TranslationConfig::empty()
  cfg.add_external("NSAppPolicy", "AppKit")
  cfg.add_external("DemoEdge", "CoreGraphics")
  let out = emit_with_config(user, "u.generated.m", cfg).unwrap()
  inspect(out.mbt.contains("struct NSAppPolicy"), content="false")
  inspect(
    out.mbt.contains(
      "pub fn NSApp::activation_policy(self : NSApp) -> @AppKit.NSAppPolicy {",
    ),
    content="true",
  )
  inspect(out.mbt.contains(") : @AppKit.NSAppPolicy)"), content="true")
  inspect(
    out.mbt.contains("edge : @CoreGraphics.DemoEdge, amount : Double"),
    content="true",
  )
  // Not resolvable: stays a plain integer.
  inspect(out.mbt.contains("style : UInt64"), content="true")
  // The serial path registers the same names.
  let owned = TranslationConfig::empty().own_emitted_classes(ir)
  inspect(
    owned.contains("NSCountStyle") && !owned.contains("DemoMask"),
    content="true",
  )
}

///|
test "NSOperatingSystemVersion is a named Foundation struct" {
  let out = te_out()
  inspect(
    out.mbt.contains(
      "({ major_version: objc2_v0, minor_version: objc2_v1, patch_version: objc2_v2 } : @Foundation.NSOperatingSystemVersion)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSApp::is_at_least(self : NSApp, version : @Foundation.NSOperatingSystemVersion) -> Bool {\n  nsapp_isAtLeast_(self.as_object(), version.major_version, version.minor_version, version.patch_version)",
    ),
    content="true",
  )
}

///|
test "enum newtypes pull in the debug import" {
  let existing = "import {\n  \"opraying/objc2/Objc2Runtime\",\n}\n"
  let out = render_target_moon_pkg(
    "X",
    existing,
    "x.generated.m",
    ["Objc2Runtime"],
    debug=true,
  )
  inspect(
    out.contains(
      "  \"opraying/objc2/Objc2Runtime\",\n  \"moonbitlang/core/debug\",\n}",
    ),
    content="true",
  )
  let again = render_target_moon_pkg(
    "X",
    out,
    "x.generated.m",
    ["Objc2Runtime"],
    debug=true,
  )
  inspect(again == out, content="true")
}
