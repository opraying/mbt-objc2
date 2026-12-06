///|
fn joined(a : Array[String]) -> String {
  let b = StringBuilder()
  for i, s in a {
    if i > 0 {
      b.write_string(" | ")
    }
    b.write_string(s)
  }
  b.to_string()
}

///|
fn obj_ty(spelling : String) -> TypeIr {
  { spelling, encode: "@", nullability: None, }
}

///|
fn cls(
  name : String,
  sup : String?,
  fw : String,
  methods : Array[MethodIr],
) -> ClassIr {
  { name, super_name: sup, framework: fw, methods, }
}

///|
test "union: widen NSView / UIView to common ancestor" {
  let mac_supers : Map[String, String] = Map([])
  mac_supers.set("NSView", "NSResponder")
  mac_supers.set("NSResponder", "NSObject")
  let ios_supers : Map[String, String] = Map([])
  ios_supers.set("UIView", "UIResponder")
  ios_supers.set("UIResponder", "NSObject")
  inspect(
    common_ancestor("NSView", mac_supers, "UIView", ios_supers).unwrap_or("-"),
    content="NSObject",
  )
  let w = widen_type(
    { spelling: "NSView *", encode: "@", nullability: Some("nonnull"), },
    mac_supers,
    { spelling: "UIView *", encode: "@", nullability: Some("nullable"), },
    ios_supers,
  ).unwrap()
  inspect(w.spelling, content="NSObject *")
  inspect(w.nullability.unwrap_or("-"), content="nullable")
  // Different ABI: no widening.
  inspect(
    widen_type(
      obj_ty("id"),
      mac_supers,
      { spelling: "double", encode: "d", nullability: None, },
      ios_supers,
    )
    is None,
    content="true",
  )
  // Unrelated roots fall back to id.
  inspect(
    widen_type(obj_ty("Foo *"), Map([]), obj_ty("Bar *"), Map([])).unwrap().spelling,
    content="id",
  )
}

///|
test "union: merge_slices unions classes, methods, functions, constants" {
  let m_shared : MethodIr = {
    class_method: false,
    selector: "title",
    return_ty: obj_ty("NSString *"),
    args: [],
  }
  let m_view_mac : MethodIr = {
    class_method: false,
    selector: "view",
    return_ty: obj_ty("NSView *"),
    args: [],
  }
  let m_view_ios : MethodIr = {
    class_method: false,
    selector: "view",
    return_ty: obj_ty("UIView *"),
    args: [],
  }
  let m_bad_mac : MethodIr = {
    class_method: false,
    selector: "scale",
    return_ty: { spelling: "float", encode: "f", nullability: None, },
    args: [],
  }
  let m_bad_ios : MethodIr = {
    class_method: false,
    selector: "scale",
    return_ty: { spelling: "double", encode: "d", nullability: None, },
    args: [],
  }
  let m_ios_only : MethodIr = {
    class_method: true,
    selector: "touchOnly",
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [],
  }
  let mac : HeaderIr = {
    classes: [
      cls("NSObject", None, "Foundation", []),
      cls("NSResponder", Some("NSObject"), "AppKit", []),
      cls("NSView", Some("NSResponder"), "AppKit", []),
      cls("WKWebView", Some("NSView"), "WebKit", [
        m_shared, m_view_mac, m_bad_mac,
      ]),
      cls("WKMacOnly", Some("NSObject"), "WebKit", []),
    ],
    functions: [
      {
        name: "WKShared",
        framework: "WebKit",
        return_ty: obj_ty("NSView *"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [
      {
        name: "WKConstA",
        value: 1L,
        framework: "WebKit",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "WKConstB",
        value: 2L,
        framework: "WebKit",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
    ],
    docs: Map([]),
  }
  let ios : HeaderIr = {
    classes: [
      cls("NSObject", None, "Foundation", []),
      cls("UIResponder", Some("NSObject"), "UIKit", []),
      cls("UIView", Some("UIResponder"), "UIKit", []),
      cls("WKWebView", Some("UIView"), "WebKit", [
        m_view_ios, m_bad_ios, m_ios_only, m_shared,
      ]),
      cls("WKiOSOnly", Some("NSObject"), "WebKit", []),
    ],
    functions: [
      {
        name: "WKShared",
        framework: "WebKit",
        return_ty: obj_ty("UIView *"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "WKiOSFn",
        framework: "WebKit",
        return_ty: obj_ty("id"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [
      {
        name: "WKConstA",
        value: 1L,
        framework: "WebKit",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "WKConstB",
        value: 3L,
        framework: "WebKit",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "WKConstC",
        value: 4L,
        framework: "WebKit",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
    ],
    docs: Map([]),
  }
  let (ir, notes) = merge_slices(
    [{ target: MacOS, ir: mac, }, { target: IOSSim, ir: ios, }],
    "WebKit",
  )
  let names = ir.classes.map(fn(c) { c.name })
  inspect(
    joined(names),
    content="NSObject | NSResponder | NSView | WKWebView | WKMacOnly | UIResponder | UIView | WKiOSOnly",
  )
  let wk = ir.classes[3]
  inspect(wk.super_name.unwrap_or("-"), content="NSView")
  inspect(
    joined(wk.methods.map(fn(m) { "\{m.selector}:\{m.return_ty.spelling}" })),
    content="title:NSString * | view:NSObject * | touchOnly:void | !super:UIView:void",
  )
  inspect(
    joined(ir.functions.map(fn(f) { "\{f.name}:\{f.return_ty.spelling}" })),
    content="WKShared:NSObject * | WKiOSFn:id",
  )
  inspect(
    joined(ir.constants.map(fn(c) { "\{c.name}=\{c.value}" })),
    content="WKConstA=1 | WKConstC=4",
  )
  inspect(
    joined(notes),
    content="union macos+ios-sim: WKWebView superclass NSView / UIView, keeping NSView | union macos+ios-sim: drop WKWebView -scale (ret f vs d) | union macos+ios-sim: drop const WKConstB (2 vs 3)",
  )
}

///|
test "union: parse_cli_slices" {
  inspect(
    joined(parse_cli_slices(["Objc2Tools"]).unwrap().map(fn(t) { t.name() })),
    content=(
      #|macos | ios-sim | tvos-sim | visionos-sim | watchos-sim
    ),
  )
  inspect(
    joined(
      parse_cli_slices(["Objc2Tools", "--target", "ios-sim"])
      .unwrap()
      .map(fn(t) { t.name() }),
    ),
    content="ios-sim",
  )
  inspect(
    joined(
      parse_cli_slices(["Objc2Tools", "--slices=macos, maccatalyst,macos"])
      .unwrap()
      .map(fn(t) { t.name() }),
    ),
    content="macos | maccatalyst",
  )
  inspect(
    parse_cli_slices(["Objc2Tools", "--slices", "nope"]) is Err(_),
    content="true",
  )
}

///|
test "partial generate: --only / --with-deps / owned classes" {
  let (only, deps) = parse_cli_only([
    "Objc2Tools", "--only", "opraying/objc2/WebKit,AppKit", "-p", "UIKit", "--with-deps",
  ])
  inspect(joined(only), content="WebKit | AppKit | UIKit")
  inspect(deps, content="true")
  let (none, nodeps) = parse_cli_only(["Objc2Tools", "--target", "macos"])
  inspect(none.length(), content="0")
  inspect(nodeps, content="false")
  let cfgs : Map[String, TranslationConfig] = Map([])
  let a = TranslationConfig::empty()
  a.required_crates.push("objc2-b")
  cfgs.set("A", a)
  cfgs.set("B", TranslationConfig::empty())
  inspect(only_closure(["A"], false, cfgs).length(), content="1")
  let mbt =
    #|pub struct NSView {
    #|pub struct WKWebView(Object)
    #|pub fn x() -> Unit {}
  inspect(joined(generated_owned_classes(mbt)), content="NSView | WKWebView")
}

///|
test "needs_cftype_using finds bare CFType only" {
  let gen = "pub extern \"C\" fn f(x : CFType) -> Int32 = \"f\""
  inspect(needs_cftype_using("BrowserEngineCore", gen, ""), content="true")
  inspect(needs_cftype_using("CoreFoundation", gen, ""), content="false")
  inspect(
    needs_cftype_using(
      "GLKit", gen, "pub using @CoreFoundation { type CFType }",
    ),
    content="false",
  )
  inspect(
    needs_cftype_using(
      "X", "fn g() -> @Objc2Runtime.CFType? { None }\n// CFType comment", "",
    ),
    content="false",
  )
  inspect(
    needs_cftype_using("X", "fn h(a : CFTypeID) -> Unit {}", ""),
    content="false",
  )
}

///|
test "union: float-width variants keep one MoonBit signature and branch the C" {
  let v3d : TypeIr = {
    spelling: "SCNVector3",
    encode: "{SCNVector3=ddd}",
    nullability: None,
  }
  let v3f : TypeIr = {
    spelling: "SCNVector3",
    encode: "{SCNVector3=fff}",
    nullability: None,
  }
  let set_mac : MethodIr = {
    class_method: false,
    selector: "setPosition:",
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [{ name: "position", ty: v3d, }],
  }
  let set_ios : MethodIr = {
    ..set_mac,
    args: [{ name: "position", ty: v3f, }],
  }
  let mac : HeaderIr = {
    classes: [cls("SCNNode", Some("NSObject"), "SceneKit", [set_mac])],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let ios : HeaderIr = {
    classes: [cls("SCNNode", Some("NSObject"), "SceneKit", [set_ios])],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let un = merge_union(
    [{ target: MacOS, ir: mac, }, { target: IOSSim, ir: ios, }],
    "SceneKit",
  )
  inspect(joined(un.long_tail), content="SCNNode.setPosition:")
  inspect(un.notes.length(), content="0")
  let cfg = TranslationConfig::empty()
  cfg.add_external("NSObject", "Foundation")
  let (_, out, notes) = emit_union(un, "scene-kit.generated.m", cfg, MacOS).unwrap()
  inspect(
    joined(notes),
    content="union: 1 platform-variant method(s) (per-platform C stubs)",
  )
  inspect(out.c.contains("#if TARGET_OS_OSX"), content="true")
  inspect(out.mbt.contains("msg_send_void_d3"), content="false")
  inspect(out.mbt.contains("objc2_SCNNode_setPosition_"), content="true")
}

///|
test "union: Blocks passing a float-width struct by value are platform variants" {
  let blk = fn(f : String) -> TypeIr {
    {
      spelling: "SCNVector3 (^)(id, SCNVector3)",
      encode: "@?\t{SCNVector3=\{f}}\t@\tid\t{SCNVector3=\{f}}\tSCNVector3\tSCNVector3",
      nullability: None,
    }
  }
  let s : Map[String, String] = Map([])
  inspect(widen_type(blk("ddd"), s, blk("fff"), s) is None, content="true")
  let m_mac : MethodIr = {
    class_method: false,
    selector: "setVectorBlock:",
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [{ name: "block", ty: blk("ddd"), }],
  }
  let m_ios : MethodIr = {
    ..m_mac,
    args: [{ name: "block", ty: blk("fff"), }],
  }
  let hdr = fn(m : MethodIr) -> HeaderIr {
    {
      classes: [cls("SCNThing", Some("NSObject"), "SceneKit", [m])],
      functions: [],
      constants: [],
      docs: Map([]),
    }
  }
  let un = merge_union(
    [{ target: MacOS, ir: hdr(m_mac), }, { target: IOSSim, ir: hdr(m_ios), }],
    "SceneKit",
  )
  inspect(joined(un.long_tail), content="SCNThing.setVectorBlock:")
  let cfg = TranslationConfig::empty()
  cfg.add_external("NSObject", "Foundation")
  let (_, out, _) = emit_union(un, "scene-kit.generated.m", cfg, MacOS).unwrap()
  let parts = out.c.split("\n#else\n/* Generated").to_array()
  inspect(parts.length(), content="2")
  let mac_c = parts[0].to_owned()
  let ios_c = parts[1].to_owned()
  inspect(mac_c.contains("{SCNVector3=fff}"), content="false")
  inspect(ios_c.contains("{SCNVector3=ddd}"), content="false")
  inspect(ios_c.contains("{SCNVector3=fff}"), content="true")
}

///|
test "union: same-named pointers to differently tagged structs widen" {
  let a : TypeIr = {
    spelling: "AudioComponentInstance",
    encode: "^{ComponentInstanceRecord=[1q]}",
    nullability: None,
  }
  let b : TypeIr = {
    spelling: "AudioComponentInstance",
    encode: "^{OpaqueAudioComponentInstance=}",
    nullability: None,
  }
  inspect(
    widen_type(a, Map([]), b, Map([])).unwrap().encode,
    content="^{ComponentInstanceRecord=[1q]}",
  )
  let c : TypeIr = {
    spelling: "OtherRef",
    encode: "^{Other=}",
    nullability: None,
  }
  inspect(widen_type(a, Map([]), c, Map([])) is None, content="true")
}

///|
test "clang IR drops variadic ObjC methods" {
  let src =
    #|@interface Foo
    #|+ (id)listWithObjects:(id)first, ...;
    #|+ (id)listWithObjects:(const id *)objs count:(unsigned long)n;
    #|@end
  match parse_header("variadic.h", src) {
    Err(e) => inspect(e.length() > 0, content="true")
    Ok(ir) => {
      let sels = ir.classes[0].methods.map(fn(m) { m.selector })
      inspect(joined(sels), content="listWithObjects:count:")
    }
  }
}

///|
test "struct with fixed C array splits into lanes" {
  let cfg = TranslationConfig::empty()
  let q = struct_split("{?=[16q]}", cfg).unwrap()
  inspect(q.fields.length(), content="16")
  inspect(struct_needs_pack(q), content="true")
  let f = struct_split("{?=[10f]}", cfg).unwrap()
  inspect(f.fields.length(), content="10")
  let c = struct_split("{?=[3C]}", cfg).unwrap()
  inspect(c.fields.length(), content="3")
  inspect(field_member_c_ty(c.fields[0]), content="uint8_t")
  let m = struct_split("{MPSStateTextureInfo=QQQQQQQ[4Q]}", cfg).unwrap()
  inspect(m.fields.length(), content="11")
  inspect(struct_split("{?=[17q]}", cfg) is None, content="true")
}

///|
test "struct of SIMD fields: clang appends fields, emitter declares the record" {
  let src =
    #|typedef float simd_float3 __attribute__((ext_vector_type(3)));
    #|typedef struct { simd_float3 boxMin; simd_float3 boxMax; } Box;
    #|@interface Oct
    #|- (Box)box;
    #|- (void)setBox:(Box)b;
    #|@end
  match parse_header("rec.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let ty = ir.classes[0].methods[0].return_ty
      inspect(ty.encode.contains("\tsimd_float3|boxMin"), content="true")
      let sp = type_split(ty, TranslationConfig::empty()).unwrap()
      inspect(sp.fields.length(), content="6")
      inspect(sp.fields[3].name, content="boxMax_x")
      inspect(sp.fields[3].access, content="boxMax.x")
      inspect(split_pack_ty(sp), content="objc2_rec_Box")
      let out = emit(ir, "x.c").unwrap()
      inspect(
        out.c.contains(
          "typedef struct {\n  simd_float3 boxMin;\n  simd_float3 boxMax;\n} objc2_rec_Box;",
        ),
        content="true",
      )
      inspect(out.c.contains("/* skip"), content="false")
    }
  }
}

///|
test "record_split expands arrays of vectors" {
  let sp = record_split("{GKTriangle=}\tvector_float3[3]|points", "GKTriangle").unwrap()
  inspect(sp.fields.length(), content="9")
  inspect(sp.fields[4].access, content="points[1].y")
  inspect(sp.record_decl.contains("simd_float3 points[3];"), content="true")
}

///|
test "union widens Block object params, NSInteger/NSUInteger, scalar unions" {
  let s : Map[String, String] = Map([])
  let blk = fn(img : String) -> TypeIr {
    {
      spelling: "void (^)(\{img} *, NSError *)",
      encode: "@?\tv\t@\t\{img} *\t@\tNSError *",
      nullability: None,
    }
  }
  let w = widen_type(blk("NSImage"), s, blk("UIImage"), s).unwrap()
  inspect(w.encode, content="@?\tv\t@\tid\t@\tNSError *")
  let q : TypeIr = {
    spelling: "NSLineBreakMode",
    encode: "Q",
    nullability: None,
  }
  let sq : TypeIr = {
    spelling: "NSLineBreakMode",
    encode: "q",
    nullability: None,
  }
  inspect(widen_type(q, s, sq, s).unwrap().encode, content="Q")
  let ra : TypeIr = {
    spelling: "MTLResourceID",
    encode: "{MTLResourceID=Q}",
    nullability: None,
  }
  let rb : TypeIr = {
    spelling: "MTLResourceID",
    encode: "{MTLResourceID=(?=QQ)}",
    nullability: None,
  }
  inspect(widen_type(ra, s, rb, s).unwrap().encode, content="{MTLResourceID=Q}")
  inspect(widen_type(rb, s, ra, s).unwrap().encode, content="{MTLResourceID=Q}")
  let d : TypeIr = { spelling: "X", encode: "{X=(?=Qd)}", nullability: None, }
  inspect(widen_type(ra, s, d, s) is None, content="true")
}

///|
test "blocking C functions get a stub that releases the MoonBit lock" {
  inspect(fn_releases_gil("CFRunLoopRunInMode"), content="true")
  inspect(fn_releases_gil("UIApplicationMain"), content="true")
  inspect(fn_releases_gil("WKApplicationMain"), content="true")
  inspect(fn_releases_gil("VTCompressionSessionCompleteFrames"), content="true")
  inspect(fn_releases_gil("VTCompressionSessionInvalidate"), content="true")
  inspect(
    fn_releases_gil("VTDecompressionSessionWaitForAsynchronousFrames"),
    content="true",
  )
  inspect(fn_releases_gil("VTDecompressionSessionInvalidate"), content="true")
  inspect(fn_releases_gil("SecItemCopyMatching"), content="true")
  inspect(fn_releases_gil("AudioObjectGetPropertyData"), content="true")
  inspect(fn_releases_gil("FSEventStreamStart"), content="true")
  inspect(fn_releases_gil("IOConnectCallMethod"), content="true")
  inspect(fn_releases_gil("AXUIElementCopyAttributeValue"), content="true")
  inspect(fn_releases_gil("CGRectGetWidth"), content="false")
  let f : FnIr = {
    name: "CFRunLoopRun",
    framework: "",
    return_ty: { spelling: "void", encode: "v", nullability: None, },
    args: [],
    returns_retained: false,
    returns_not_retained: false,
  }
  inspect(fn_binds_directly(f, TranslationConfig::empty()), content="false")
  let c = emit_c_free_fn(f, TranslationConfig::empty()).unwrap()
  inspect(
    c.contains("= objc2_gil_release();\n  CFRunLoopRun();"),
    content="true",
  )
  let plain_c = with_runtime_decls(
    "#ifndef MOONBIT_FFI_EXPORT\n#define MOONBIT_FFI_EXPORT\n#endif\n" + c,
  )
  inspect(plain_c.contains("int32_t objc2_gil_release(void);"), content="true")
  inspect(
    plain_c.contains("void objc2_gil_restore_ptr(int32_t *token);"),
    content="true",
  )
}

///|
test "clang IR: strong properties are instance, class properties are class" {
  let src =
    #|@interface Anim
    #|@property(nullable, strong) id timingFunction;
    #|@property(class, readonly, strong) id defaultFunction;
    #|@end
  match parse_header("props.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let kinds = ir.classes[0].methods.map(fn(m) {
        (if m.class_method { "+" } else { "-" }) + m.selector
      })
      inspect(
        joined(kinds),
        content="-timingFunction | -setTimingFunction: | +defaultFunction",
      )
    }
  }
}

///|
test "char / uint8_t are integers, BOOL / Boolean stay Bool" {
  let src =
    #|typedef signed char BOOL;
    #|typedef unsigned char Boolean;
    #|typedef unsigned char UInt8;
    #|@interface Num
    #|+ (id)numberWithChar:(char)value;
    #|- (char)charValue;
    #|- (UInt8)byte;
    #|- (BOOL)flag;
    #|- (Boolean)cfFlag;
    #|@end
    #|UInt8 MIDIByte(UInt8 b, Boolean on);
  match parse_header("chars.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let ms = ir.classes[0].methods
      inspect(ms[0].args[0].ty.encode, content="s")
      inspect(ms[1].return_ty.encode, content="s")
      inspect(ms[2].return_ty.encode, content="s")
      inspect(ms[3].return_ty.encode, content="c")
      inspect(ms[4].return_ty.encode, content="C")
      let f = ir.functions[0]
      inspect(f.return_ty.encode, content="s")
      inspect(f.args[1].ty.encode, content="C")
      let out = ir.emit("chars.generated.m").unwrap()
      inspect(out.mbt.contains("value : Int"), content="true")
      inspect(out.mbt.contains("-> Int32"), content="true")
      inspect(out.mbt.contains("UInt16"), content="false")
    }
  }
}

///|
test "nullable ObjC arguments are optional; results stay optional" {
  let src =
    #|#pragma clang assume_nonnull begin
    #|@interface NSObject
    #|@end
    #|@interface NSDictionary : NSObject
    #|@end
    #|@interface Exc : NSObject
    #|+ (Exc *)excWithName:(NSDictionary *)name reason:(nullable NSDictionary *)reason;
    #|- (NSDictionary *)name;
    #|@end
    #|#pragma clang assume_nonnull end
  match parse_header("null.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let m = ir.class("Exc").unwrap().methods[0]
      assert_true(
        m.args.map(fn(a) { a.ty.nullability }) ==
        [Some("nonnull"), Some("nullable")],
      )
      assert_true(m.return_ty.nullability == Some("nonnull"))
      let out = ir.emit("null.generated.m").unwrap()
      inspect(
        out.mbt.contains(
          "exc_with_name_reason(name : Object, reason : Object?) -> Exc {",
        ),
        content="true",
      )
    }
  }
}

///|
test "array parameters decay to pointers" {
  let src =
    #|typedef unsigned char uuid_t[16];
    #|@interface U
    #|- (void)a:(const uuid_t _Nonnull)x;
    #|- (void)b:(uuid_t)y;
    #|@end
    #|void f(const uuid_t _Nonnull z);
  inspect(ir_json("n.h", src).contains("[16C]"), content="false")
  inspect(ir_json("n.h", src).contains("\"encode\":\"^C\""), content="true")
}

///|
test "macro-qualified property types keep their class spelling" {
  let src =
    #|#define TV_NO __attribute__((availability(tvos,unavailable)))
    #|@interface NSString
    #|@end
    #|@interface U
    #|@property (nullable, copy) NSString *title TV_NO;
    #|@end
  match parse_header("mq.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let m = ir.class("U").unwrap().methods[0]
      inspect(m.return_ty.spelling, content="NSString *")
      assert_true(m.return_ty.nullability == Some("nullable"))
    }
  }
}

///|
test "C scalar pointer args are Bytes (const + count: Array); bare void * is Ptr, CFTypeRef stays CFType" {
  let src =
    #|typedef unsigned int UInt32;
    #|typedef const void *CFTypeRef;
    #|int SurfSetPurgeable(void *surface, UInt32 state, UInt32 *oldState);
    #|void Fill(const float *values, long n, CFTypeRef obj);
  match parse_header("sp.h", src) {
    Err(e) => fail(e)
    Ok(ir) => {
      let out = ir.emit("sp.generated.m").unwrap()
      inspect(out.mbt.contains("old_state : Bytes"), content="true")
      inspect(out.mbt.contains("values : ArrayView[Double]"), content="true")
      inspect(out.mbt.contains("surface : @Objc2Runtime.Ptr"), content="true")
      inspect(out.mbt.contains("obj : CFType"), content="true")
      inspect(out.c.contains("objc2_bytes_or_null(old_state)"), content="true")
      inspect(out.mbt.contains("= \"objc2_SurfSetPurgeable\""), content="true")
    }
  }
}
