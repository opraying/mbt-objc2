///|
const TINY_SKIP_FOO_TOML : String =
  #|# Tiny.h fixture. Same idea as objc2 translation-config.toml
  #|# (skip / rename / nullability). Everything is FFI — no Rust `unsafe`.
  #|class.Tiny.methods.foo.skipped = true
  #|

///|
test "Tiny.h + toml skip foo: golden has no foo" {
  let ir = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  let cfg = parse_config(TINY_SKIP_FOO_TOML).unwrap()
  let out = emit_with_config(ir, "tiny.generated.c", cfg).unwrap()
  inspect(out.c.contains("objc2_Tiny_foo"), content="false")
  inspect(out.mbt.contains("tiny_foo"), content="false")
  let golden_c = read_utf8_file("Objc2Tools/testdata/tiny.skip-foo.generated.c").unwrap()
  let golden_mbt = read_utf8_file(
    "Objc2Tools/testdata/tiny.skip-foo.generated.mbt",
  ).unwrap()
  assert_true(out.c == golden_c)
  assert_true(out.mbt == golden_mbt)
}

///|
test "multiline allowlist array" {
  let toml =
    #|allowlist = [
    #|  "Tiny.new",
    #|]
    #|
  let cfg = parse_config(toml).unwrap()
  inspect(cfg.should_emit("Tiny", "new"), content="true")
  inspect(cfg.should_emit("Tiny", "foo"), content="false")
}

///|
test "allowlist emits only listed Class.selector" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let cfg = parse_config("allowlist = [\"Tiny.new\"]\n").unwrap()
  let applied = cfg.apply(ir)
  let tiny = applied.class("Tiny").unwrap()
  inspect(tiny.methods.length(), content="1")
  inspect(tiny.methods[0].selector, content="new")
  let out = emit_with_config(ir, "tiny.generated.c", cfg).unwrap()
  inspect(out.c.contains("objc2_Tiny_foo"), content="false")
  inspect(out.c.contains("objc2_Tiny_new"), content="false")
  inspect(out.mbt.contains("fn Tiny::new"), content="true")
  inspect(out.mbt.contains("fn Tiny::foo"), content="false")
  inspect(out.mbt.contains("msg_send_id("), content="true")
}

///|
test "rename changes MoonBit name, not C symbol" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let cfg = parse_config("class.Tiny.methods.new.renamed = \"make\"\n").unwrap()
  let out = emit_with_config(ir, "tiny.generated.c", cfg).unwrap()
  inspect(out.mbt.contains("fn Tiny::make() -> Tiny {"), content="true")
  inspect(out.mbt.contains("msg_send_id("), content="true")
  inspect(out.c.contains("objc2_Tiny_new"), content="false")
  inspect(out.mbt.contains("fn Tiny::new()"), content="false")
}

///|
test "force return nullability nonnull emits Object" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let cfg = parse_config(
    "class.Tiny.methods.new.return.nullability = \"nonnull\"\n",
  ).unwrap()
  let applied = cfg.apply(ir)
  inspect(
    applied.class("Tiny").unwrap().methods[1].return_ty.nullability.unwrap(),
    content="nonnull",
  )
  let out = emit_with_config(ir, "tiny.generated.c", cfg).unwrap()
  inspect(out.mbt.contains("@Objc2Runtime.nonnull_result("), content="true")
  inspect(out.mbt.contains("fn Tiny::new() -> Tiny {"), content="true")
  inspect(out.mbt.contains("fn Tiny::new() -> Tiny?"), content="false")
}

///|
test "unsafe true still emits (objc2 unsafe is not a skip)" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let cfg = parse_config("class.Tiny.methods.foo.unsafe = true\n").unwrap()
  let out = emit_with_config(ir, "tiny.generated.c", cfg).unwrap()
  inspect(out.c.contains("objc2_Tiny_foo"), content="false")
  inspect(out.mbt.contains("fn Tiny::foo"), content="true")
  inspect(out.mbt.contains("fn Tiny::new"), content="true")
}

///|
test "protocol method skip uses the same key as class methods" {
  let cfg = parse_config("protocol.PDEPanel.methods.panelView.skipped = true\n").unwrap()
  inspect(cfg.should_emit("PDEPanel", "panelView"), content="false")
  inspect(cfg.should_emit("PDEPanel", "panelName"), content="true")
}

///|
test "quoted selector and argument nullability" {
  let toml =
    #|class.Tiny.methods."bar:".skipped = true
    #|class.Tiny.methods."bar:".arguments.0.nullability = "nullable"
    #|
  let cfg = parse_config(toml).unwrap()
  inspect(cfg.should_emit("Tiny", "bar:"), content="false")
  inspect(cfg.arg_nullability.get("Tiny\tbar:\t0").unwrap(), content="nullable")
}

///|
test "class skip drops the class" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let cfg = parse_config("class.Tiny.skipped = true\n").unwrap()
  let applied = cfg.apply(ir)
  let missing = match applied.class("Tiny") {
    None => true
    Some(_) => false
  }
  inspect(missing, content="true")
}

///|
test "root_class and struct field names parse" {
  let cfg = parse_config(
    "root_class = \"NSObject\"\nstruct.CGSize.fields = [\"width\", \"height\"]\n",
  ).unwrap()
  inspect(cfg.root_class_name().unwrap(), content="NSObject")
  inspect(cfg.struct_fields.get("CGSize").unwrap()[0], content="width")
  inspect(cfg.struct_fields.get("CGSize").unwrap()[1], content="height")
}

///|
test "framework unit metadata parse" {
  let cfg = parse_config(
    "framework = \"Foundation\"\nimport = \"<Foundation/Foundation.h>\"\nstub = \"foundation.generated\"\n",
  ).unwrap()
  inspect(cfg.unit.get("framework").unwrap(), content="Foundation")
  inspect(cfg.unit.get("import").unwrap(), content="<Foundation/Foundation.h>")
  inspect(cfg.unit.get("stub").unwrap(), content="foundation.generated")
}

///|
test "objc2 required-crates and crate map to our package dirs" {
  let cfg = parse_config(
    "crate = \"objc2-metal\"\nrequired-crates = [\"objc2\", \"objc2-foundation\"]\n",
  ).unwrap()
  inspect(cfg.unit.get("crate").unwrap(), content="objc2-metal")
  inspect(crate_package("objc2"), content="Objc2Runtime")
  inspect(crate_package("objc2-foundation"), content="Foundation")
  inspect(cfg.required_packages()[0], content="Objc2Runtime")
  inspect(cfg.required_packages()[1], content="Foundation")
}

///|
test "framework unit skips classes from another .framework" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSString",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "length",
            return_ty: {
              spelling: "NSUInteger",
              encode: "Q",
              nullability: None,
            },
            args: [],
          },
        ],
      },
      {
        name: "CALayer",
        super_name: None,
        framework: "QuartzCore",
        methods: [
          {
            class_method: true,
            selector: "new",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = parse_config("framework = \"Foundation\"\n").unwrap()
  let applied = cfg.apply(ir)
  inspect(applied.class("NSString").unwrap().name, content="NSString")
  inspect(applied.classes.length(), content="1")
}

///|
test "sdk-scoped unit drops libc functions with no .framework" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFRetain",
        framework: "CoreFoundation",
        return_ty: { spelling: "CFTypeRef", encode: "^v", nullability: None, },
        args: [
          {
            name: "cf",
            ty: { spelling: "CFTypeRef", encode: "^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "raise",
        framework: "",
        return_ty: { spelling: "int", encode: "i", nullability: None, },
        args: [
          {
            name: "sig",
            ty: { spelling: "int", encode: "i", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let cfg = parse_config("framework = \"CoreFoundation\"\n").unwrap()
  let applied = cfg.apply(ir)
  inspect(applied.function("CFRetain").unwrap().name, content="CFRetain")
  inspect(applied.functions.length(), content="1")
}

///|
test "copied objc2 foundation translation-config.toml parses" {
  let cfg = load_config_file("Foundation/translation-config.toml").unwrap()
  inspect(cfg.unit.get("framework").unwrap(), content="Foundation")
  inspect(cfg.unit.get("crate").unwrap(), content="objc2-foundation")
  inspect(cfg.required_packages()[0], content="Objc2Runtime")
}

///|
test "empty config emit matches B2 Tiny goldens" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let out = emit_with_config(ir, "tiny.generated.c", TranslationConfig::empty()).unwrap()
  let plain = emit(ir, "tiny.generated.c").unwrap()
  assert_true(out.c == plain.c)
  assert_true(out.mbt == plain.mbt)
}

///|
test "note_handwritten_mbt records generic and async methods" {
  let cfg = TranslationConfig::empty()
  cfg.note_handwritten_mbt(
    (
      #|pub fn[T : Show] NSArrayOf::iter(self : NSArrayOf[T]) -> Iter[T] {
      #|pub async fn NSURLSession::fetch(self : NSURLSession) -> Unit {
      #|pub fn NSString::of(s : String) -> NSString {
      #|fnord(x)
    ),
  )
  assert_true(cfg.handwritten_methods.contains("NSArrayOf\titer"))
  assert_true(cfg.handwritten_methods.contains("NSURLSession\tfetch"))
  assert_true(cfg.handwritten_methods.contains("NSString\tof"))
  assert_eq(cfg.handwritten_methods.length(), 3)
}

///|
test "O4: generated class emits T::cast" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let out = emit(ir, "tiny.generated.c").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn[S : @Objc2Runtime.ObjCObject] Tiny::cast(x : S) -> Tiny? {",
    ),
    content="true",
  )
}
