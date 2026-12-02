///|
/// Platform availability across union slices (weak C functions), N-slice
/// unions, and C-only (alt slice) emits.

///|
fn pty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None, }
}

///|
fn cfn(name : String, ret : TypeIr, args : Array[ArgIr]) -> FnIr {
  {
    name,
    framework: "",
    return_ty: ret,
    args,
    returns_retained: false,
    returns_not_retained: false,
  }
}

///|
test "partial_functions: absent from a parsed slice or an unparsed slice" {
  let both = cfn("Shared", pty("int32_t", "i"), [])
  let mac_only = cfn(
    "SCDynamicStoreCopyConsoleUser",
    pty("CFStringRef", "^{__CFString=}"),
    [],
  )
  let sym = cfn("@sym:kMacOnly", pty("CFStringRef", "^{__CFString=}"), [])
  let mac : HeaderIr = {
    classes: [],
    functions: [both, mac_only, sym],
    constants: [],
    docs: Map([]),
  }
  let ios : HeaderIr = {
    classes: [],
    functions: [both],
    constants: [],
    docs: Map([]),
  }
  let slices : Array[SliceIr] = [
    { target: MacOS, ir: mac, },
    { target: IOSSim, ir: ios, },
  ]
  let primary : Array[PlatformTarget] = [MacOS, IOSSim]
  inspect(
    joined(partial_functions(slices, primary)),
    content="SCDynamicStoreCopyConsoleUser",
  )
  // Absent from a secondary slice it did not parse on (Metal on watchOS):
  // not partial; the package is unsupported there.
  inspect(
    joined(partial_functions(slices, primary)),
    content="SCDynamicStoreCopyConsoleUser",
  )
  // Present on a secondary slice but missing from a parsed one: partial.
  let tv : HeaderIr = {
    classes: [],
    functions: [both, mac_only],
    constants: [],
    docs: Map([]),
  }
  inspect(
    joined(
      partial_functions(
        [{ target: MacOS, ir: mac, }, { target: TvOSSim, ir: tv, }],
        primary,
      ),
    ),
    content="Shared | SCDynamicStoreCopyConsoleUser",
  )
  // The unit did not parse on a primary slice (CarPlay has no macOS
  // framework): everything is partial.
  inspect(
    joined(partial_functions([{ target: IOSSim, ir: mac, }], primary)),
    content="Shared | SCDynamicStoreCopyConsoleUser",
  )
  // Single-slice debugging run: nothing is partial.
  inspect(
    partial_functions([{ target: MacOS, ir: mac, }], [MacOS]).length(),
    content="0",
  )
}

///|
test "weak C function: dlsym-resolved stub, never bound to the Apple symbol" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      cfn("Shared", pty("int32_t", "i"), [
        { name: "x", ty: pty("int32_t", "i"), },
      ]),
      cfn("PlatformOnly", pty("int32_t", "i"), [
        { name: "x", ty: pty("int32_t", "i"), },
      ]),
      cfn("PlatformVoid", pty("void", "v"), []),
      cfn("PlatformCF", pty("CFStringRef", "^{__CFString=}"), [
        { name: "s", ty: pty("CFStringRef", "^{__CFString=}"), },
      ]),
      cfn("NSStringFromPlatformThing", pty("NSString *", "@"), [
        { name: "v", ty: pty("NSInteger", "q"), },
      ]),
    ],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  cfg.weak_fns.set("PlatformOnly", true)
  cfg.weak_fns.set("PlatformVoid", true)
  cfg.weak_fns.set("PlatformCF", true)
  cfg.weak_fns.set("NSStringFromPlatformThing", true)
  let out = emit_with_config(ir, "x.generated.m", cfg).unwrap()
  // Available everywhere: still direct-bound, zero overhead.
  inspect(out.mbt.contains("= \"Shared\""), content="true")
  inspect(out.c.contains("Shared("), content="false")
  // Partial: MoonBit binds the stub; the stub calls through objc2_weak_symbol.
  inspect(out.mbt.contains("= \"PlatformOnly\""), content="false")
  inspect(out.mbt.contains("= \"objc2_PlatformOnly\""), content="true")
  inspect(out.mbt.contains("= \"objc2_PlatformVoid\""), content="true")
  inspect(out.mbt.contains("= \"objc2_PlatformCF\""), content="true")
  inspect(
    out.c.contains(
      "static int32_t objc2_na_PlatformOnly(int32_t x) { int32_t objc2_z; __builtin_memset(&objc2_z, 0, sizeof(objc2_z)); return objc2_z; }",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "#define PlatformOnly ((int32_t (*)(int32_t x))objc2_weak_symbol(&objc2_wk_PlatformOnly, \"PlatformOnly\", (void *)objc2_na_PlatformOnly))",
    ),
    content="true",
  )
  inspect(
    out.c.contains("static void objc2_na_PlatformVoid(void) {}"),
    content="true",
  )
  inspect(
    out.c.contains("static void *objc2_na_PlatformCF(void *s)"),
    content="true",
  )
  // No extern prototype for a weak function (it would be an undefined
  // symbol on the platform that lacks it).
  inspect(out.c.contains("int32_t PlatformOnly(int32_t x);"), content="false")
  inspect(
    out.c.contains(
      "void *objc2_weak_symbol(void **cache, const char *name, void *fallback);",
    ),
    content="true",
  )
  // id-returning wrappers keep their shape (wrap of NULL → None).
  inspect(
    out.c.contains("return objc2_wrap_returned(NSStringFromPlatformThing(v)"),
    content="true",
  )
}

///|
test "merge_union over 3+ slices keeps macOS-vs-rest float variants" {
  let v3d = pty("SCNVector3", "{SCNVector3=ddd}")
  let v3f = pty("SCNVector3", "{SCNVector3=fff}")
  let set_mac : MethodIr = {
    class_method: false,
    selector: "setPosition:",
    return_ty: pty("void", "v"),
    args: [{ name: "position", ty: v3d, }],
  }
  let set_ios : MethodIr = {
    ..set_mac,
    args: [{ name: "position", ty: v3f, }],
  }
  let tv_only : MethodIr = {
    class_method: false,
    selector: "focusThing",
    return_ty: pty("void", "v"),
    args: [],
  }
  let node = fn(ms : Array[MethodIr]) -> HeaderIr {
    {
      classes: [
        {
          name: "SCNNode",
          super_name: Some("NSObject"),
          framework: "SceneKit",
          methods: ms,
        },
      ],
      functions: [],
      constants: [],
      docs: Map([]),
    }
  }
  let un = merge_union(
    [
      { target: MacOS, ir: node([set_mac]), },
      { target: IOSSim, ir: node([set_ios]), },
      { target: TvOSSim, ir: node([set_ios, tv_only]), },
      { target: VisionOSSim, ir: node([set_ios]), },
    ],
    "SceneKit",
  )
  inspect(joined(un.long_tail), content="SCNNode.setPosition:")
  inspect(un.notes.length(), content="0")
  let sels = un.ir.classes[0].methods.map(fn(m) { m.selector })
  inspect(joined(sels), content="setPosition: | focusThing")
}

///|
test "C-only (alt slice) emit keeps long-tail struct stubs the trampolines do not cover" {
  let v4 = pty("GLKVector4", "(_GLKVector4={?=ffff}{?=ffff}{?=ffff}[4f])")
  let ir : HeaderIr = {
    classes: [
      {
        name: "GLKEffectPropertyLight",
        super_name: Some("NSObject"),
        framework: "GLKit",
        methods: [
          {
            selector: "position",
            class_method: false,
            return_ty: v4,
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  let full = emit_with_config(ir, "x.generated.m", cfg).unwrap()
  inspect(
    full.c.contains("objc2_GLKEffectPropertyLight_position_pack("),
    content="true",
  )
  cfg.emit_mbt = false
  let c_only = emit_with_config(ir, "x.generated.m", cfg).unwrap()
  inspect(
    c_only.c.contains("objc2_GLKEffectPropertyLight_position_pack("),
    content="true",
  )
  inspect(c_only.mbt, content="")
}

///|
test "plain-C prelude declares every runtime helper a stub uses" {
  // Two data outs on a void return: TLS lanes, no Objective-C.
  let rs = pty("CFReadStreamRef *", "^^{__CFReadStream=}")
  let ws = pty("CFWriteStreamRef *", "^^{__CFWriteStream=}")
  let ir : HeaderIr = {
    classes: [],
    functions: [
      cfn("CFStreamCreatePairWithSocketToCFHost", pty("void", "v"), [
        { name: "alloc", ty: pty("CFAllocatorRef", "^{__CFAllocator=}"), },
        { name: "readStream", ty: rs, },
        { name: "writeStream", ty: ws, },
      ]),
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "cf-network.generated.m").unwrap()
  inspect(out.c.contains("objc2_set_lane_i64("), content="true")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(
    out.c.contains("void objc2_set_lane_i64(int32_t idx, int64_t v);"),
    content="true",
  )
  // Declared before the first use.
  let decl = out.c
    .find("void objc2_set_lane_i64(int32_t idx, int64_t v);")
    .unwrap()
  let used = out.c.find("  objc2_set_lane_i64(").unwrap()
  inspect(decl < used, content="true")
}

///|
test "framework without umbrella: import every header minus skipped modules" {
  let cfg = parse_config(
    "framework = \"OpenGLES\"\nmodule.ES2.skipped = true\nmodule.gltypes.skipped = true\nmodule.kept.skipped = false\n",
  ).unwrap()
  let src = framework_headers_source(
    "OpenGLES",
    ["EAGL.h", "ES2/gl.h", "ES2/glext.h", "gltypes.h", "kept.h", "usb/USB.h"],
    cfg,
  )
  inspect(
    src,
    content=(
      #|#import <OpenGLES/EAGL.h>
      #|#import <OpenGLES/kept.h>
      #|#import <OpenGLES/usb/USB.h>
      #|
    ),
  )
  // A unit with a custom `import` keeps it.
  let u = sdk_unit(
    "IOKit", "IOKit.m", "<IOKit/IOKitLib.h>", "IOKit/translation-config.toml", "io-kit.generated",
    "",
  )
  inspect(
    unit_slice_source(u, cfg, "IOKit", "/nonexistent", false),
    content="#import <IOKit/IOKitLib.h>\n",
  )
  // Default umbrella import with no SDK headers found: unchanged.
  let d = sdk_unit(
    "IOKit", "IOKit.m", "<IOKit/IOKit.h>", "IOKit/translation-config.toml", "io-kit.generated",
    "",
  )
  inspect(
    unit_slice_source(d, cfg, "IOKit", "/nonexistent", false),
    content="#import <IOKit/IOKit.h>\n",
  )
}

///|
test "generate -j: a package's own classes in the known map stay local" {
  let known : Map[String, String] = Map([])
  known.set("NSObject", "Foundation")
  known.set("CALayer", "QuartzCore")
  known.set("NSManagedObjectModel", "CoreData")
  let wave : Map[String, Int32] = Map([])
  wave.set("Foundation", 0)
  wave.set("QuartzCore", 1)
  wave.set("AppKit", 2)
  wave.set("CoreData", 2)
  let earlier = fn(me : String) {
    let mine = wave.get(me).unwrap_or(0)
    fn(v : String) { wave.get(v).unwrap_or(99) < mine }
  }
  // QuartzCore: Foundation is in its closure; its own CALayer never is.
  let qc_closure : Map[String, Bool] = Map([])
  qc_closure.set("Foundation", true)
  let qc = known_owners_for(known, qc_closure, earlier("QuartzCore"))
  inspect(qc.get("NSObject") == Some("Foundation"), content="true")
  inspect(qc.get("CALayer") is None, content="true")
  // AppKit: CoreData is neither a dep nor an earlier wave, so it is not seen
  // (no AppKit -> CoreData import just because the old tree had CoreData).
  let app = known_owners_for(known, qc_closure, earlier("AppKit"))
  inspect(app.get("NSManagedObjectModel") is None, content="true")
  inspect(app.get("CALayer") == Some("QuartzCore"), content="true")
}

///|
test "union: struct pointers differing in float width are variants, not one word" {
  let pd : TypeIr = {
    spelling: "SCNVector3 *",
    encode: "^{SCNVector3=ddd}",
    nullability: None,
  }
  let pf : TypeIr = {
    spelling: "SCNVector3 *",
    encode: "^{SCNVector3=fff}",
    nullability: None,
  }
  inspect(widen_type(pd, Map([]), pf, Map([])) is None, content="true")
  let get_mac : MethodIr = {
    class_method: false,
    selector: "getBoundingSphereCenter:radius:",
    return_ty: pty("BOOL", "B"),
    args: [
      { name: "center", ty: pd, },
      { name: "radius", ty: pty("CGFloat *", "^d"), },
    ],
  }
  let get_ios : MethodIr = {
    ..get_mac,
    args: [
      { name: "center", ty: pf, },
      { name: "radius", ty: pty("CGFloat *", "^f"), },
    ],
  }
  let node = fn(m : MethodIr) -> HeaderIr {
    {
      classes: [
        {
          name: "SCNNode",
          super_name: Some("NSObject"),
          framework: "SceneKit",
          methods: [m],
        },
      ],
      functions: [],
      constants: [],
      docs: Map([]),
    }
  }
  let un = merge_union(
    [
      { target: MacOS, ir: node(get_mac), },
      { target: IOSSim, ir: node(get_ios), },
    ],
    "SceneKit",
  )
  inspect(
    joined(un.long_tail),
    content="SCNNode.getBoundingSphereCenter:radius:",
  )
}

///|
test "symbol constants: CamelCase keeps the snake name over a native snake symbol" {
  let ns = pty("NSString *", "@")
  let ir : HeaderIr = {
    classes: [],
    functions: [
      cfn("@sym:ar_error_domain", ns, []),
      cfn("@sym:ARErrorDomain", ns, []),
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn ar_error_domain() -> Object? {\n  @Objc2Runtime.symbol_id(b\"ARErrorDomain\")",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn ar_error_domain_2() -> Object? {\n  @Objc2Runtime.symbol_id(b\"ar_error_domain\")",
    ),
    content="true",
  )
}
