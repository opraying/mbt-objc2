///|
/// Runtime / call-semantics emit: async exception path, NSError convention,
/// foreign categories, protocol class methods, C-string constants, folded
/// status returns.

///|
fn sem_ty(spelling : String, encode : String) -> TypeIr {
  { spelling, encode, nullability: None, }
}

///|
test "async companion raises when the completion send throws" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Loader",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "loadWithCompletionHandler:",
            class_method: false,
            return_ty: sem_ty("void", "v"),
            args: [
              {
                name: "completionHandler",
                ty: sem_ty("void (^)(NSError *)", "@?\tv\t@\tNSError *"),
              },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "loader.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "  Loader::load_with_completion_handler_raw(self, objc2_box.block_error())\n  objc2_box.raise_if_thrown()\n  objc2_box.wait_error()",
    ),
    content="true",
  )
  // Typed: cancellation is a scheduler signal, not an Error, so the
  // companion can name CocoaError and callers get domain / code / message.
  inspect(
    out.mbt.contains(
      "pub async fn Loader::load_async(self : Loader) -> Unit raise @Objc2Runtime.CocoaError {",
    ),
    content="true",
  )
}

///|
test "async companion: returned operation is resumed and cancelled with the wait" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Job",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "cancel",
            class_method: false,
            return_ty: sem_ty("void", "v"),
            args: [],
          },
        ],
      },
      {
        name: "Runner",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "startWithCompletionHandler:",
            class_method: false,
            return_ty: sem_ty("Job *", "@"),
            args: [
              {
                name: "completionHandler",
                ty: sem_ty("void (^)(NSError *)", "@?\tv\t@\tNSError *"),
              },
            ],
          },
          {
            // Returns a non-operation object: no companion.
            selector: "peekWithCompletionHandler:",
            class_method: false,
            return_ty: sem_ty("Runner *", "@"),
            args: [
              {
                name: "completionHandler",
                ty: sem_ty("void (^)(NSError *)", "@?\tv\t@\tNSError *"),
              },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "runner.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "  let objc2_op = Runner::start_with_completion_handler_raw(self, objc2_box.block_error())\n  objc2_box.raise_if_thrown()\n  match objc2_op {\n    Some(op) => {\n      objc2_box.cancel_with(op.as_object())\n    }\n    None => ()\n  }\n  objc2_box.wait_error()",
    ),
    content="true",
  )
  // Only session tasks start suspended.
  inspect(out.mbt.contains("sel_register(b\"resume\")"), content="false")
  inspect(out.mbt.contains("fn Runner::peek_async"), content="false")
}

///|
test "BOOL + NSError ** long-tail: return value decides, slot only on failure" {
  let err_ty = sem_ty("NSError **", "^@")
  let ir : HeaderIr = {
    classes: [
      {
        name: "Auth",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "obtain:error:flags:",
            class_method: false,
            return_ty: sem_ty("BOOL", "B"),
            args: [
              { name: "right", ty: sem_ty("id", "@"), },
              { name: "error", ty: err_ty, },
              { name: "flags", ty: sem_ty("int", "i"), },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "auth.generated.m").unwrap()
  inspect(
    out.c.contains("objc2_stash_nserror_failed(r ? 0 : slot, r ? 0 : 1);"),
    content="true",
  )
  inspect(out.c.contains("objc2_stash_nserror_failed(slot,"), content="false")
}

///|
test "foreign category emits free functions on the qualified owner" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSUserActivity(AppClip)",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "appClipActivationPayload",
            class_method: false,
            return_ty: sem_ty("APActivationPayload *", "@"),
            args: [],
          },
          {
            selector: "copyStateWithName:count:extra:pad:more:last:seven:",
            class_method: false,
            return_ty: sem_ty("NSUserActivity *", "@"),
            args: [
              { name: "a", ty: sem_ty("id", "@"), },
              { name: "b", ty: sem_ty("long", "q"), },
              { name: "c", ty: sem_ty("id", "@"), },
              { name: "d", ty: sem_ty("id", "@"), },
              { name: "e", ty: sem_ty("id", "@"), },
              { name: "f", ty: sem_ty("id", "@"), },
              { name: "g", ty: sem_ty("id", "@"), },
            ],
          },
        ],
      },
      {
        name: "APActivationPayload",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "URL",
            class_method: false,
            return_ty: sem_ty("id", "@"),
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
  cfg.add_external("NSUserActivity", "Foundation")
  cfg.add_external("NSObject", "Foundation")
  let out = emit_with_config(ir, "app_clip.generated.m", cfg).unwrap()
  inspect(
    out.mbt.contains(
      "pub fn ns_user_activity_app_clip_activation_payload(objc2_self : @Foundation.NSUserActivity) -> APActivationPayload? {",
    ),
    content="true",
  )
  // No method on the foreign type, no type redefinition.
  inspect(out.mbt.contains("pub fn NSUserActivity::"), content="false")
  inspect(out.mbt.contains("type NSUserActivity"), content="false")
  // Long-tail stub symbol carries the declaring framework.
  inspect(
    out.c.contains(
      "objc2_NSUserActivity_AppClip_copyStateWithName_count_extra_pad_more_last_seven_(",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "= \"objc2_NSUserActivity_AppClip_copyStateWithName_count_extra_pad_more_last_seven_\"",
    ),
    content="true",
  )
  inspect(out.mbt.contains("-> @Foundation.NSUserActivity? {"), content="true")
}

///|
test "foreign category on an unnamed class is a skip, not a type" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSWidget(Kit)",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "kitThing",
            class_method: false,
            return_ty: sem_ty("id", "@"),
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "kit.generated.m").unwrap()
  inspect(out.c.contains("/* skip NSWidget(Kit) *"), content="true")
  inspect(out.mbt.contains("NSWidget"), content="false")
}

///|
test "protocol class methods merge into conforming classes" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSSecureCoding",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "supportsSecureCoding",
            class_method: true,
            return_ty: sem_ty("BOOL", "B"),
            args: [],
          },
        ],
      },
      {
        name: "Doc",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "title",
            class_method: false,
            return_ty: sem_ty("id", "@"),
            args: [],
          },
        ],
      },
      {
        name: "SubDoc",
        super_name: Some("Doc"),
        framework: "",
        methods: [
          {
            selector: "page",
            class_method: false,
            return_ty: sem_ty("long", "q"),
            args: [],
          },
        ],
      },
    ],
    functions: [
      {
        name: "@conforms:Doc:NSSecureCoding",
        framework: "",
        return_ty: sem_ty("NSSecureCoding", "@"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "doc.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn Doc::supports_secure_coding() -> Bool {\n  @Objc2Runtime.msg_send_bool_class(@Objc2Runtime.class_get(b\"Doc\")",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn SubDoc::supports_secure_coding() -> Bool {"),
    content="true",
  )
}

///|
test "protocol class methods: unavailable markers are never inherited" {
  // UIPopoverBackgroundView: `+arrowBase` comes from a protocol, and an IR
  // `!` marker (unavailable) must not become a method named `!arrow_base`.
  let ir : HeaderIr = {
    classes: [
      {
        name: "Methods",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "arrowBase",
            class_method: true,
            return_ty: sem_ty("CGFloat", "d"),
            args: [],
          },
          {
            selector: "!arrowHeight",
            class_method: true,
            return_ty: sem_ty("CGFloat", "d"),
            args: [],
          },
        ],
      },
      {
        name: "Pop",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            selector: "!arrowBase",
            class_method: true,
            return_ty: sem_ty("CGFloat", "d"),
            args: [],
          },
          {
            selector: "tag",
            class_method: false,
            return_ty: sem_ty("long", "q"),
            args: [],
          },
        ],
      },
    ],
    functions: [
      {
        name: "@conforms:Pop:Methods",
        framework: "",
        return_ty: sem_ty("Methods", "@"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "pop.generated.m").unwrap()
  inspect(out.mbt.contains("::!"), content="false")
  inspect(out.mbt.contains("pub fn Pop::arrow_base("), content="false")
  inspect(out.mbt.contains("pub fn Pop::arrow_height("), content="false")
}

///|
test "C-string constants: char arrays and const char * symbols" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "@sym:FSKitVersionString",
        framework: "",
        return_ty: sem_ty("const char []", "[C]"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@sym:kFooName",
        framework: "",
        return_ty: sem_ty("const char *const", "r*"),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "fs.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn fs_kit_version_string() -> Bytes {\n  @Objc2Runtime.symbol_cstr(b\"FSKitVersionString\")\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("@Objc2Runtime.symbol_cstr_ptr(b\"kFooName\")"),
    content="true",
  )
}

///|
test "status return folded into an out slot is kept in last_status" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CGLChoosePixelFormat",
        framework: "",
        return_ty: sem_ty("CGLError", "i"),
        args: [
          {
            name: "attribs",
            ty: sem_ty("const CGLPixelFormatAttribute *", "r^i"),
          },
          {
            name: "pix",
            ty: sem_ty("CGLPixelFormatObj *", "^^{_CGLPixelFormatObject}"),
          },
          { name: "npix", ty: sem_ty("GLint *", "^i"), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "cgl.generated.c").unwrap()
  inspect(
    out.c.contains("  int32_t os_status = CGLChoosePixelFormat(") &&
    out.c.contains(
      "  objc2_set_last_status(os_status);\n  if (os_status != 0) {",
    ),
    content="true",
  )
  inspect(
    out.c.contains("void objc2_set_last_status(int32_t status);"),
    content="true",
  )
}

///|
test "clang: char-array constants and protocol class properties" {
  let h =
    #|@interface NSObject
    #|@end
    #|@protocol Coding
    #|@property (class, readonly) BOOL supportsSecureCoding;
    #|@end
    #|@interface Doc : NSObject <Coding>
    #|- (id)title;
    #|@end
    #|extern const unsigned char DocKitVersionString[];
    #|extern const char *const DocKitName;
  let ir = parse_header("Doc.h", h).unwrap()
  let sym = ir.function("@sym:DocKitVersionString").unwrap()
  inspect(sym.return_ty.encode, content="[C]")
  inspect(
    ir.function("@sym:DocKitName").unwrap().return_ty.encode,
    content="r*",
  )
  let out = emit(ir, "doc.generated.m").unwrap()
  inspect(
    out.mbt.contains("pub fn Doc::supports_secure_coding() -> "),
    content="true",
  )
  inspect(
    out.mbt.contains("@Objc2Runtime.symbol_cstr(b\"DocKitVersionString\")"),
    content="true",
  )
}

///|
test "class whose methods all skip still emits its type" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSFastEnumeration",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "badImp",
            class_method: false,
            return_ty: sem_ty("IMP", "^?"),
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "fe.generated.m").unwrap()
  inspect(
    out.mbt.contains("pub struct NSFastEnumeration(Object)"),
    content="true",
  )
}
