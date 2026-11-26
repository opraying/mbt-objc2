///|
/// Type precision in emitted signatures (`testdata/Types.h`; no SDK).
fn ty_ir() -> HeaderIr {
  parse_header_file("Objc2Tools/testdata/Types.h").unwrap()
}

///|
fn ty_out() -> Emitted {
  emit(ty_ir(), "ty.generated.m").unwrap()
}

///|
test "IR: unavailable methods are ! markers, object typedefs spell their class" {
  let ir = ty_ir()
  let thing = ir.class("Thing").unwrap()
  let sels = thing.methods.map(fn(m) { m.selector })
  assert_true(sels.contains("!init"))
  assert_true(sels.contains("!new"))
  let init = thing.methods.filter(fn(m) { m.selector == "initWithDevice:type:" })[0]
  inspect(init.args[0].ty.spelling, content="id<MTLDevice>")
  inspect(init.args[1].ty.spelling, content="NSString *")
}

///|
test "integer Ref handles are Int32; XRef * outs are typed results" {
  let out = ty_out()
  assert_true(
    out.mbt.contains(
      "pub fn midi_client_dispose_status(client : UInt) -> Int32 {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn midi_client_create_status(name : @Objc2Runtime.CFString) -> (Int32, UInt) {",
    ),
  )
  // Leading status of a scalar-out tuple: raise, return the rest.
  assert_true(
    out.mbt.contains(
      "pub fn midi_client_create(name : @Objc2Runtime.CFString) -> UInt raise @Objc2Runtime.StatusError {",
    ),
  )
  assert_true(out.c.contains("objc2_struct_scalar_u32 out_client;"))
}

///|
test "plain C struct-pointer typedefs are named opaques" {
  let out = ty_out()
  assert_true(out.mbt.contains("(ctx : @Objc2Runtime.CGLContextObj) -> Int32"))
  assert_true(out.mbt.contains("() -> @Objc2Runtime.CGLContextObj ="))
  // A `T _Nullable *` out of a named opaque returns that opaque.
  assert_true(
    out.mbt.contains(
      "cgl_create_contextish(flags : Int32) -> @Objc2Runtime.CGLContextObj",
    ),
  )
  assert_true(out.mbt.contains("(drawable : @Objc2Runtime.CpDrawable) -> Unit"))
  let names : Map[String, Bool] = Map([])
  note_named_opaques(ty_ir(), names)
  assert_true(names.contains("CGLContextObj"))
  assert_true(names.contains("CpDrawable"))
  // No `GetTypeID`: not a CF type.
  assert_true(names.get("CGLContextObj") == Some(false))
}

///|
test "void * buffers are Bytes; raw void * is Ptr; void *…Out in Copy is CF" {
  let out = ty_out()
  assert_true(
    out.mbt.contains(
      "set_event_parameter(in_event : @Objc2Runtime.Ptr, in_size : Int32, in_data_ptr : Bytes) -> Int32",
    ),
  )
  assert_true(
    out.mbt.contains(
      "vt_session_copy_property(session : CFType, key : @Objc2Runtime.CFString) -> CFType",
    ),
  )
  // CF collection values keep CFType.
  assert_true(
    out.mbt.contains("cf_array_append_value(array : CFType, value : CFType)"),
  )
}

///|
test "trailing bool * is a typed out (C function and method)" {
  let out = ty_out()
  assert_true(
    out.mbt.contains(
      "pub fn glk_matrix_invertish(m : Double) -> (Double, Bool) {",
    ),
  )
  // Struct return: the `bool *` stays a caller buffer (no struct + out compose).
  assert_true(out.mbt.contains("is_invertible : Bytes"))
  assert_false(out.c.contains("skip TyMat2Invert"))
  assert_true(out.mbt.contains("ty_mat2_invert"))
  assert_true(
    out.c.contains("objc2_set_lane_i64(0, (is_invertible.value) ? 1 : 0);"),
  )
  assert_true(
    out.mbt.contains(
      "pub fn Thing::get_secure_boot_enabled_error(self : Thing) -> Bool raise @Objc2Runtime.CocoaError {",
    ),
  )
}

///|
test "C functions returning objects / Class are typed" {
  let out = ty_out()
  assert_true(
    out.mbt.contains("pub fn ns_string_from_thing(x : Int32) -> NSString? {"),
  )
  assert_true(
    out.mbt.contains("NSString::adopt(objc2_ffi_ns_string_from_thing(x))"),
  )
  assert_true(
    out.mbt.contains("fn ns_class_from_string(name : NSString) -> Class"),
  )
}

///|
test "id<P>, object typedefs, init-family id, CF refs in methods" {
  let out = ty_out()
  assert_true(
    out.mbt.contains(
      "pub fn Thing::init_with_device_type(self : Thing, device : MTLDevice, type_ : NSString) -> Thing {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn Thing::color_matrix(self : Thing) -> @Objc2Runtime.CFString {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn Thing::thing_with_uuid(uuid : @Objc2Runtime.CFUUID) -> Thing? {",
    ),
  )
}

///|
test "NS_UNAVAILABLE init/new (incl. instance -new) are dropped, not re-inherited" {
  let out = ty_out()
  assert_false(out.mbt.contains("pub fn Thing::init("))
  assert_false(out.mbt.contains("pub fn Thing::new("))
  assert_false(out.mbt.contains("pub fn Odd::new("))
  assert_true(out.mbt.contains("pub fn Odd::poke("))
  // Classes without the marker still inherit +new.
  assert_true(out.mbt.contains("pub fn NSString::new() -> NSString {"))
}

///|
fn ty_cls(name : String, sup : String?, methods : Array[MethodIr]) -> ClassIr {
  { name, super_name: sup, framework: "", methods, }
}

///|
fn ty_void(sel : String) -> MethodIr {
  {
    class_method: false,
    selector: sel,
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [],
  }
}

///|
test "upcasts follow supers through other packages and the other platform's super" {
  let ir : HeaderIr = {
    classes: [
      ty_cls("NSObject", None, [ty_void("hash")]),
      ty_cls("NSUnit", Some("NSObject"), [ty_void("symbol")]),
      ty_cls("NSDimension", Some("NSUnit"), [ty_void("converter")]),
      ty_cls("NSControl", Some("NSObject"), [ty_void("cell")]),
      ty_cls("UIControl", Some("NSObject"), [ty_void("state")]),
      ty_cls("MXUnitSignalBars", Some("NSDimension"), [ty_void("bars")]),
      ty_cls("BCChatButton", Some("NSControl"), [
        ty_void("style"),
        ty_void("!super:UIControl"),
      ]),
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  for c in ["NSObject", "NSUnit", "NSDimension", "NSControl", "UIControl"] {
    cfg.add_external(
      c,
      if c == "UIControl" {
        "UIKit"
      } else if c == "NSControl" {
        "AppKit"
      } else {
        "Foundation"
      },
    )
  }
  let out = emit_with_config(ir, "x.m", cfg).unwrap()
  assert_true(
    out.mbt.contains(
      "pub fn MXUnitSignalBars::as_nsdimension(self : MXUnitSignalBars) -> @Foundation.NSDimension {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn MXUnitSignalBars::as_nsunit(self : MXUnitSignalBars) -> @Foundation.NSUnit {\n  @Foundation.NSUnit::from_object(self.0)",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn MXUnitSignalBars::as_nsobject(self : MXUnitSignalBars) -> @Foundation.NSObject {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn BCChatButton::as_nscontrol(self : BCChatButton) -> @AppKit.NSControl {",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub fn BCChatButton::as_uicontrol(self : BCChatButton) -> @UIKit.UIControl {\n  @UIKit.UIControl::from_object(self.as_object())",
    ),
  )
  assert_false(out.mbt.contains("BCChatButton::super"))
}

///|
test "Cargo.toml dependencies extend the dependency closure" {
  let cfg = TranslationConfig::empty()
  cfg.note_cargo_toml(
    "[package]\nname = \"objc2-sound-analysis\"\n\n[dependencies]\nobjc2 = { workspace = true }\nobjc2-avf-audio = { workspace = true, optional = true, features = [\n    \"AVAudioFormat\",\n] }\nobjc2-foundation = { workspace = true }\n\n[target.'cfg(target_os = \"macos\")'.dependencies]\nobjc2-app-kit = { workspace = true, optional = true }\n\n[dev-dependencies]\nobjc2-metal = { workspace = true }\n\n[features]\nobjc2-core-ml = [\"dep:objc2-core-ml\"]\n",
  )
  inspect(
    cfg.cargo_crates.join(","),
    content="objc2-avf-audio,objc2-foundation,objc2-app-kit",
  )
  let pkgs = cfg.dep_packages()
  assert_true(pkgs.contains("AVFAudio"))
  let all : Map[String, TranslationConfig] = Map([])
  all.set("SoundAnalysis", cfg)
  let av = TranslationConfig::empty()
  av.note_cargo_toml(
    "[dependencies]\nobjc2-core-audio-types = { workspace = true }\n",
  )
  all.set("AVFAudio", av)
  let closure = dep_closure("SoundAnalysis", all)
  assert_true(closure.contains("AVFAudio"))
  assert_true(closure.contains("CoreAudioTypes"))
  assert_false(closure.contains("SoundAnalysis"))
  // Foundation is implicit for packages outside its own closure.
  let att = TranslationConfig::empty()
  att.required_crates.push("objc2")
  all.set("AppTrackingTransparency", att)
  let fnd = TranslationConfig::empty()
  fnd.note_cargo_toml(
    "[dependencies]\nobjc2-core-foundation = { workspace = true }\n",
  )
  all.set("Foundation", fnd)
  all.set("CoreFoundation", TranslationConfig::empty())
  assert_true(
    dep_closure("AppTrackingTransparency", all).contains("Foundation"),
  )
  assert_true(
    dep_closure("AppTrackingTransparency", all).contains("CoreFoundation"),
  )
  assert_false(implicit_foundation("CoreFoundation", all))
  assert_false(dep_closure("CoreFoundation", all).contains("Foundation"))
}

///|
test "a class whose every method is skipped still emits its type" {
  let bad : MethodIr = {
    class_method: false,
    selector: "countWithObjects:",
    return_ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
    args: [
      {
        name: "u",
        ty: { spelling: "union U", encode: "(?=iq)", nullability: None, },
      },
    ],
  }
  let ir : HeaderIr = {
    classes: [
      ty_cls("NSObject", None, [ty_void("hash")]),
      ty_cls("Enumerish", Some("NSObject"), [bad]),
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit_with_config(ir, "x.m", TranslationConfig::empty()).unwrap()
  // `known` (own_emitted_classes) lists it, so other packages may name it.
  assert_false(out.mbt.contains("Enumerish::count_with_objects"))
  assert_true(out.mbt.contains("pub struct Enumerish"))
}

///|
test "a class owned by two packages resolves to the one in the closure" {
  let known : Map[String, String] = Map([])
  known_add(known, "NSLayoutConstraint", "UIKit")
  known_add(known, "NSLayoutConstraint", "AppKit")
  known_add(known, "NSLayoutConstraint", "UIKit")
  known_add(known, "NSView", "AppKit")
  assert_eq(known.get("NSLayoutConstraint"), Some("UIKit"))
  assert_eq(known.get("NSLayoutConstraint\tAppKit"), Some("AppKit"))
  assert_eq(known_base("NSLayoutConstraint\tAppKit"), "NSLayoutConstraint")
  let appkit : Map[String, Bool] = Map([])
  appkit.set("AppKit", true)
  let o = known_owners_for(known, appkit, fn(_) { false })
  assert_eq(o.get("NSLayoutConstraint"), Some("AppKit"))
  assert_eq(o.get("NSView"), Some("AppKit"))
  // Neither owner reachable: dropped. Both reachable: the primary wins.
  assert_true(known_owners_for(known, Map([]), fn(_) { false }).is_empty())
  let both : Map[String, Bool] = Map([])
  both.set("AppKit", true)
  both.set("UIKit", true)
  assert_eq(
    known_owners_for(known, both, fn(_) { false }).get("NSLayoutConstraint"),
    Some("UIKit"),
  )
}

///|
test "Is<Class> hierarchy traits are object-safe, cross-package qualified, and collision-safe" {
  let ir : HeaderIr = {
    classes: [
      ty_cls("NSObject", None, [ty_void("hash")]),
      ty_cls("NSUnit", Some("NSObject"), [ty_void("symbol")]),
      ty_cls("NSDimension", Some("NSUnit"), [ty_void("converter")]),
      ty_cls("UIControl", Some("NSObject"), [ty_void("state")]),
      ty_cls("MXUnitSignalBars", Some("NSDimension"), [ty_void("bars")]),
      ty_cls("LocalChild", Some("MXUnitSignalBars"), [ty_void("asLocalchild")]),
      ty_cls("IsColliding", None, [ty_void("ping")]),
      ty_cls("Colliding", Some("NSObject"), [ty_void("pong")]),
      ty_cls("BCChatButton", Some("NSDimension"), [
        ty_void("style"),
        ty_void("!super:UIControl"),
      ]),
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  for c in ["NSObject", "NSUnit", "NSDimension", "UIControl"] {
    cfg.add_external(c, if c == "UIControl" { "UIKit" } else { "Foundation" })
  }
  let out = emit_with_config(ir, "x.m", cfg).unwrap()
  // Object-safe trait: no `: @Objc2Runtime.ObjCObject` supertrait, only `as_<cls>(Self) -> <Cls>`.
  assert_true(
    out.mbt.contains(
      "pub(open) trait IsMXUnitSignalBars {\n  as_mxunitsignalbars(Self) -> MXUnitSignalBars\n}",
    ),
  )
  assert_false(
    out.mbt.contains("trait IsMXUnitSignalBars: @Objc2Runtime.ObjCObject"),
  )
  assert_true(
    out.mbt.contains(
      "pub impl IsMXUnitSignalBars for MXUnitSignalBars with as_mxunitsignalbars(self) {\n  self\n}",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub extend MXUnitSignalBars with IsMXUnitSignalBars::{as_mxunitsignalbars}",
    ),
  )
  // Cross-package ancestor impls use @Pkg.Is<Anc>
  assert_true(
    out.mbt.contains(
      "pub impl @Foundation.IsNSDimension for MXUnitSignalBars with as_nsdimension(self) {\n  self.as_nsdimension()\n}",
    ),
  )
  assert_true(
    out.mbt.contains(
      "pub impl @Foundation.IsNSObject for MXUnitSignalBars with as_nsobject(self) {\n  self.as_nsobject()\n}",
    ),
  )
  // Local ancestor impl uses unqualified Is<Anc>
  assert_true(
    out.mbt.contains(
      "pub impl IsMXUnitSignalBars for LocalChild with as_mxunitsignalbars(self) {\n  self.as_mxunitsignalbars()\n}",
    ),
  )
  // Method collision on `as_localchild` keeps impl, skips `pub extend`
  assert_true(
    out.mbt.contains(
      "pub impl IsLocalChild for LocalChild with as_localchild(self) {\n  self\n}",
    ),
  )
  assert_false(
    out.mbt.contains("pub extend LocalChild with IsLocalChild::{as_localchild}"),
  )
  // Name collision on `IsColliding` skips `pub(open) trait IsColliding`
  assert_false(out.mbt.contains("pub(open) trait IsColliding"))
  assert_true(
    out.mbt.contains(
      "pub impl @Foundation.IsNSObject for Colliding with as_nsobject(self) {\n  self.as_nsobject()\n}",
    ),
  )
  // `!super:UIControl` extra upcast is NOT a true superclass so no IsUIControl impl
  assert_false(out.mbt.contains("pub impl @UIKit.IsUIControl for BCChatButton"))
}
