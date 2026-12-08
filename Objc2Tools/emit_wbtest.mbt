///|
const TINY_NATIVE_STUB : String =
  #|options(
  #|  "native-stub": [ "tiny.generated.c" ],
  #|)
  #|

///|
fn tiny_golden_c() -> String {
  read_utf8_file("Objc2Tools/testdata/tiny.generated.c").unwrap()
}

///|
fn tiny_golden_mbt() -> String {
  read_utf8_file("Objc2Tools/testdata/tiny.generated.mbt").unwrap()
}

///|
test "Tiny.h emit matches C/.mbt/native-stub goldens" {
  let ir = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  let out = ir.emit("tiny.generated.c").unwrap()
  assert_true(out.c == tiny_golden_c())
  assert_true(out.mbt == tiny_golden_mbt())
  inspect(out.native_stub, content=TINY_NATIVE_STUB)
}

///|
test "Tiny.h in-memory IR emit matches golden C" {
  let ir = parse_header("Tiny.h", TINY_H).unwrap()
  let out = emit(ir, "tiny.generated.c").unwrap()
  assert_true(out.c == tiny_golden_c())
  assert_true(out.mbt == tiny_golden_mbt())
}

///|
test "Tiny new uses A2 New family; foo uses shared trampolines" {
  let ir = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  let out = ir.emit("tiny.generated.c").unwrap()
  inspect(out.c.contains("objc2_Tiny_new"), content="false")
  inspect(out.c.contains("objc2_Tiny_foo"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("@Objc2Runtime.New"), content="true")
  inspect(out.mbt.contains("msg_send_i32"), content="true")
  inspect(out.mbt.contains("msg_send_id("), content="true")
  inspect(out.mbt.contains("fn Tiny::foo"), content="true")
  inspect(out.mbt.contains("fn Tiny::new"), content="true")
}

///|
test "ARC family from selector" {
  inspect(family_c_macro(retain_family("new")), content="OBJC2_FAMILY_NEW")
  inspect(family_c_macro(retain_family("alloc")), content="OBJC2_FAMILY_ALLOC")
  inspect(family_c_macro(retain_family("init")), content="OBJC2_FAMILY_INIT")
  inspect(family_c_macro(retain_family("copy")), content="OBJC2_FAMILY_COPY")
  inspect(
    family_c_macro(retain_family("mutableCopy")),
    content="OBJC2_FAMILY_MUTABLE_COPY",
  )
  inspect(family_c_macro(retain_family("foo")), content="OBJC2_FAMILY_OTHER")
  inspect(
    family_c_macro(retain_family("newObject")),
    content="OBJC2_FAMILY_NEW",
  )
  inspect(
    family_c_macro(retain_family("copying")),
    content="OBJC2_FAMILY_OTHER",
  )
  inspect(
    family_c_macro(retain_family("initWithString:")),
    content="OBJC2_FAMILY_INIT",
  )
}

///|
test "emit void 0-arg keeps a space after void" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "V",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "noop",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_V_noop"), content="false")
  inspect(out.mbt.contains("msg_send_void"), content="true")
  inspect(out.mbt.contains("fn V::noop"), content="true")
}

///|
test "camel_to_snake for CF symbols" {
  inspect(camel_to_snake("CFRetain"), content="cf_retain")
  inspect(
    camel_to_snake("openURLsWithApplicationAtURL"),
    content="open_urls_with_application_at_url",
  )
  inspect(camel_to_snake("sourceTrackIDs"), content="source_track_ids")
  inspect(camel_to_snake("CPUsage"), content="cp_usage")
  inspect(camel_to_snake("URLIsPlayingVideo"), content="url_is_playing_video")
  inspect(
    camel_to_snake("kCFURLIsDirectoryKey"),
    content="k_cfurl_is_directory_key",
  )
  inspect(camel_to_snake("CFRelease"), content="cf_release")
  inspect(camel_to_snake("CFStringGetLength"), content="cf_string_get_length")
  inspect(
    camel_to_snake("CFStringCreateWithCString"),
    content="cf_string_create_with_c_string",
  )
  inspect(
    camel_to_snake("MTLCreateSystemDefaultDevice"),
    content="mtl_create_system_default_device",
  )
}

///|
test "NSObject class-method cluster uses shared trampolines" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Host",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: true,
            selector: "ready",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [],
          },
          {
            class_method: true,
            selector: "code",
            return_ty: {
              spelling: "NSInteger",
              encode: "q",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: true,
            selector: "meta",
            return_ty: { spelling: "Class", encode: "#", nullability: None, },
            args: [],
          },
          {
            class_method: true,
            selector: "accepts:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "sel",
                ty: { spelling: "SEL", encode: ":", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "likes:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "obj",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "kindOf:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "cls",
                ty: { spelling: "Class", encode: "#", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "take:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "obj",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "setCode:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "n",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "pose:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "cls",
                ty: { spelling: "Class", encode: "#", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "pair:with:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "a",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "b",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "cancel:selector:object:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "target",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "sel",
                ty: { spelling: "SEL", encode: ":", nullability: None, },
              },
              {
                name: "obj",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "sig:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "sel",
                ty: { spelling: "SEL", encode: ":", nullability: None, },
              },
            ],
          },
          {
            class_method: true,
            selector: "bind:to:with:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "a",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "b",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "c",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "setAmount:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "value",
                ty: { spelling: "double", encode: "d", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_Host_"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("msg_send_bool_class"), content="true")
  inspect(out.mbt.contains("msg_send_i64_class"), content="true")
  inspect(out.mbt.contains("msg_send_cls_class"), content="true")
  inspect(out.mbt.contains("msg_send_bool_sel_class"), content="true")
  inspect(out.mbt.contains("msg_send_bool_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_bool_cls_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_i64_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_cls_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_id_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_id_sel_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_id_id_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_id_sel_class"), content="true")
  inspect(out.mbt.contains("msg_send_void_f64"), content="true")
}

///|
test "emit int arguments use shared trampolines" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasArg",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "bar:",
            return_ty: { spelling: "int", encode: "i", nullability: None, },
            args: [
              {
                name: "x",
                ty: { spelling: "int", encode: "i", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_HasArg_bar_"), content="false")
  inspect(out.mbt.contains("msg_send_i32_i32"), content="true")
  inspect(out.mbt.contains("sel_register(b\"bar:\")"), content="true")
}

///|
test "emit skips bitfield structs instead of failing" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasBits",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "decimal",
            return_ty: {
              spelling: "NSDecimal",
              encode: "{?=b8b4b1b1b18[8S]}",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: false,
            selector: "tag",
            return_ty: { spelling: "int", encode: "i", nullability: None, },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip HasBits decimal:"), content="true")
  inspect(out.c.contains("objc2_HasBits_tag"), content="false")
  inspect(out.mbt.contains("fn HasBits::tag"), content="true")
  inspect(out.mbt.contains("msg_send_i32"), content="true")
}

///|
test "NSRange getter splits to location and length Int64" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasRange",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "rangeValue",
            return_ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip HasRange rangeValue:"), content="false")
  inspect(out.c.contains("objc2_HasRange_rangeValue_location"), content="false")
  inspect(out.mbt.contains("msg_send_q2_tuple"), content="true")
  inspect(
    out.mbt.contains(
      "fn HasRange::range_value(self : HasRange) -> @Foundation.NSRange",
    ),
    content="true",
  )
}

///|
test "CFRange arg flattens to location and length on C functions" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFArrayGetCountOfValue",
        framework: "CoreFoundation",
        return_ty: { spelling: "CFIndex", encode: "q", nullability: None, },
        args: [
          {
            name: "theArray",
            ty: {
              spelling: "CFArrayRef",
              encode: "^{__CFArray=}",
              nullability: None,
            },
          },
          {
            name: "range",
            ty: { spelling: "CFRange", encode: "{?=qq}", nullability: None, },
          },
          {
            name: "value",
            ty: { spelling: "const void *", encode: "^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip CFArrayGetCountOfValue:"), content="false")
  inspect(out.c.contains("range_location"), content="true")
  inspect(out.c.contains("range_length"), content="true")
  inspect(out.mbt.contains("range : @CoreFoundation.CFRange"), content="true")
  inspect(out.mbt.contains("range.location, range.length"), content="true")
}

///|
test "CFRange return splits to location and length on C functions" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFStringFind",
        framework: "CoreFoundation",
        return_ty: { spelling: "CFRange", encode: "{?=qq}", nullability: None, },
        args: [
          {
            name: "theString",
            ty: {
              spelling: "CFStringRef",
              encode: "^{__CFString=}",
              nullability: None,
            },
          },
          {
            name: "stringToFind",
            ty: {
              spelling: "CFStringRef",
              encode: "^{__CFString=}",
              nullability: None,
            },
          },
          {
            name: "compareOptions",
            ty: {
              spelling: "CFStringCompareFlags",
              encode: "Q",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip CFStringFind:"), content="false")
  inspect(out.c.contains("objc2_struct_CFRange"), content="true")
  inspect(out.c.contains("objc2_CFStringFind_location"), content="true")
  inspect(out.c.contains("objc2_CFStringFind_length"), content="true")
  inspect(out.mbt.contains("-> @CoreFoundation.CFRange"), content="true")
  inspect(out.mbt.contains("fn cf_string_find_location"), content="false")
}

///|
test "last-arg NSError ** emits Result and stashes the slot" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasError",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "saveToURL:error:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "url",
                ty: { spelling: "NSURL *", encode: "@", nullability: None, },
              },
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "archiveWithDescriptor:error:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "descriptor",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip HasError saveToURL:error:"), content="false")
  inspect(
    out.c.contains("/* skip HasError archiveWithDescriptor:error:"),
    content="false",
  )
  inspect(out.c.contains("HasError_saveToURL"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(
    out.mbt.contains("Unit raise @Objc2Runtime.CocoaError"),
    content="true",
  )
  inspect(
    out.mbt.contains("Object? raise @Objc2Runtime.CocoaError"),
    content="true",
  )
  inspect(out.mbt.contains("msg_send_bool_id_error"), content="true")
  inspect(out.mbt.contains("msg_send_id_id_error"), content="true")
  inspect(out.mbt.contains("check_nserror"), content="true")
  inspect(out.mbt.contains("fn HasError::save_to_url_error"), content="true")
}

///|
test "Block args share the id trampoline and leftover NSError keys emit Result" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasBlock",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "completionHandler",
            return_ty: {
              spelling: "void (^)(void)",
              encode: "@?",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: false,
            selector: "performBlock:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "block",
                ty: {
                  spelling: "void (^)(void)",
                  encode: "@?",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: true,
            selector: "blockOperationWithBlock:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "block",
                ty: {
                  spelling: "void (^)(void)",
                  encode: "@?",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: true,
            selector: "archivedDataWithRootObject:requiringSecureCoding:error:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "object",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "requiresSecureCoding",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip HasBlock performBlock:"), content="false")
  inspect(
    out.c.contains("/* skip HasBlock blockOperationWithBlock:"),
    content="false",
  )
  inspect(
    out.c.contains(
      "/* skip HasBlock archivedDataWithRootObject:requiringSecureCoding:error:",
    ),
    content="false",
  )
  inspect(out.c.contains("HasBlock_performBlock"), content="false")
  inspect(out.c.contains("HasBlock_completionHandler"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("msg_send_void_id"), content="true")
  inspect(out.mbt.contains("msg_send_block"), content="true")
  inspect(out.mbt.contains("msg_send_id_id_class"), content="true")
  inspect(out.mbt.contains("msg_send_id_id_bool_error_class"), content="true")
  inspect(out.mbt.contains("@Objc2Runtime.Block"), content="true")
  inspect(out.mbt.contains("@Objc2Runtime.Block?"), content="true")
  inspect(out.mbt.contains("block_as_object"), content="true")
  inspect(out.mbt.contains("fn HasBlock::perform_block"), content="true")
  inspect(out.mbt.contains("fn HasBlock::completion_handler"), content="true")
}

///|
test "Block return with extra args is long-tail C via wrap_block_returned" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasBlockRet",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "handlerForKey:",
            return_ty: {
              spelling: "void (^)(void)",
              encode: "@?",
              nullability: None,
            },
            args: [
              {
                name: "key",
                ty: { spelling: "id", encode: "@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip HasBlockRet handlerForKey:"), content="false")
  inspect(out.c.contains("objc2_wrap_block_returned"), content="true")
  inspect(out.mbt.contains("adopt_block"), content="true")
  inspect(out.mbt.contains("@Objc2Runtime.Block?"), content="true")
}

///|
test "struct-return method with id arg borrows the FFI param" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasRangeArg",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "rangeOfString:",
            return_ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
            args: [
              {
                name: "searchString",
                ty: { spelling: "NSString *", encode: "@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("#borrow(obj, search_string)"), content="true")
}

///|
test "struct typedef is unique when methods and C functions share NSRange" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasRange",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "rangeValue",
            return_ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [
      {
        name: "NSUnionRange",
        framework: "Foundation",
        return_ty: {
          spelling: "NSRange",
          encode: "{_NSRange=QQ}",
          nullability: None,
        },
        args: [
          {
            name: "range1",
            ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
          },
          {
            name: "range2",
            ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("objc2_struct__NSRange"), content="true")
  inspect(out.c.contains("objc2_NSUnionRange_location"), content="true")
  inspect(out.c.contains("objc2_HasRange_rangeValue_location"), content="false")
  inspect(out.mbt.contains("msg_send_q2_tuple"), content="true")
  inspect(out.c.split("} objc2_struct__NSRange;").count(), content="2")
}

///|
test "CF Boolean encode C emits Bool" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFEqual",
        framework: "CoreFoundation",
        return_ty: { spelling: "Boolean", encode: "C", nullability: None, },
        args: [
          {
            name: "cf1",
            ty: { spelling: "CFTypeRef", encode: "^v", nullability: None, },
          },
          {
            name: "cf2",
            ty: { spelling: "CFTypeRef", encode: "^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip CFEqual:"), content="false")
  inspect(out.mbt.contains("-> Bool"), content="true")
  inspect(out.mbt.contains("cf_equal"), content="true")
}

///|
test "C function id / dispatch_queue_t args unwrap, do not bind Apple symbols" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFReadStreamSetDispatchQueue",
        framework: "CoreFoundation",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "stream",
            ty: {
              spelling: "CFReadStreamRef",
              encode: "^{__CFReadStream=}",
              nullability: None,
            },
          },
          {
            name: "q",
            ty: {
              spelling: "dispatch_queue_t",
              encode: "@",
              nullability: Some("nullable"),
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "nw_connection_create",
        framework: "Network",
        return_ty: {
          spelling: "nw_connection_t",
          encode: "@",
          nullability: Some("nonnull"),
        },
        args: [
          {
            name: "endpoint",
            ty: {
              spelling: "nw_endpoint_t",
              encode: "@",
              nullability: Some("nonnull"),
            },
          },
          {
            name: "parameters",
            ty: {
              spelling: "nw_parameters_t",
              encode: "@",
              nullability: Some("nullable"),
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "nw_connection_set_queue",
        framework: "Network",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "connection",
            ty: {
              spelling: "nw_connection_t",
              encode: "@",
              nullability: Some("nonnull"),
            },
          },
          {
            name: "queue",
            ty: {
              spelling: "dispatch_queue_t",
              encode: "@",
              nullability: Some("nullable"),
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "TakeBlock",
        framework: "Test",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "handler",
            ty: {
              spelling: "dispatch_block_t",
              encode: "@?",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("= \"CFReadStreamSetDispatchQueue\""), content="false")
  inspect(out.c.contains("= \"nw_connection_create\""), content="false")
  inspect(out.c.contains("objc2_unwrap(q)"), content="true")
  inspect(out.c.contains("objc2_unwrap(stream)"), content="false")
  inspect(out.c.contains("objc2_unwrap(endpoint)"), content="true")
  inspect(out.c.contains("objc2_unwrap(parameters)"), content="true")
  inspect(out.c.contains("objc2_unwrap(handler)"), content="true")
  inspect(
    out.c.contains("objc2_wrap_returned(nw_connection_create"),
    content="true",
  )
  inspect(
    out.mbt.contains("= \"objc2_CFReadStreamSetDispatchQueue\""),
    content="true",
  )
  inspect(
    out.mbt.contains("= \"CFReadStreamSetDispatchQueue\""),
    content="false",
  )
  inspect(out.mbt.contains("q : Object"), content="true")
  // nullable `dispatch_queue_t`: `Object?` publicly, NULL for None
  inspect(out.mbt.contains("q : Object?"), content="true")
  inspect(out.mbt.contains("parameters : Object"), content="true")
  inspect(out.mbt.contains("handler : @Objc2Runtime.Block"), content="true")
  inspect(out.mbt.contains("#borrow(stream, q)"), content="true")
}

///|
test "emit Class and Sel without unwrap" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "HasClass",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "isKindOfClass:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "aClass",
                ty: { spelling: "Class", encode: "#", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "respondsToSelector:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "aSelector",
                ty: { spelling: "SEL", encode: ":", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "class",
            return_ty: { spelling: "Class", encode: "#", nullability: None, },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_unwrap(a_class)"), content="false")
  inspect(out.c.contains("objc2_unwrap(aSelector)"), content="false")
  inspect(out.mbt.contains("a_class : Class"), content="true")
  inspect(out.mbt.contains("a_selector : Sel"), content="true")
  inspect(out.mbt.contains("msg_send_bool_cls"), content="true")
  inspect(out.mbt.contains("msg_send_bool_sel"), content="true")
  inspect(out.mbt.contains("msg_send_class"), content="true")
  inspect(
    out.mbt.contains("fn HasClass::class(self : HasClass) -> Class"),
    content="true",
  )
}

///|
test "double structs split from @encode, not CGSize by name" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Layer",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "position",
            return_ty: {
              spelling: "CGPoint",
              encode: "{CGPoint=dd}",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_send_struct_CGPoint"), content="false")
  inspect(out.c.contains("objc2_Layer_position_f0"), content="false")
  inspect(out.mbt.contains("msg_send_d2_tuple"), content="true")
  inspect(
    out.mbt.contains(
      "fn Layer::position(self : Layer) -> @CoreFoundation.CGPoint",
    ),
    content="true",
  )
  inspect(out.c.contains("objc2_CGSize"), content="false")
}

///|
test "mixed struct args pack into send_of trampolines" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Host",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "imageWithSize:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "size",
                ty: {
                  spelling: "CGSize",
                  encode: "{CGSize=dd}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: false,
            selector: "substringWithRange:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "range",
                ty: {
                  spelling: "NSRange",
                  encode: "{_NSRange=QQ}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: false,
            selector: "setLanguage:range:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "language",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "range",
                ty: {
                  spelling: "NSRange",
                  encode: "{_NSRange=QQ}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: false,
            selector: "initWithFrame:configuration:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "frame",
                ty: {
                  spelling: "CGRect",
                  encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                  nullability: None,
                },
              },
              {
                name: "configuration",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
          {
            class_method: false,
            selector: "containsPoint:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "point",
                ty: {
                  spelling: "CGPoint",
                  encode: "{CGPoint=dd}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: true,
            selector: "fillRect:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "rect",
                ty: {
                  spelling: "CGRect",
                  encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: true,
            selector: "vectorWithCGRect:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "r",
                ty: {
                  spelling: "CGRect",
                  encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                  nullability: None,
                },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_Host_"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("msg_send_id_d2"), content="true")
  inspect(out.mbt.contains("msg_send_id_q2"), content="true")
  inspect(out.mbt.contains("msg_send_void_id_q2"), content="true")
  inspect(out.mbt.contains("msg_send_id_d4_id"), content="true")
  inspect(out.mbt.contains("msg_send_id_d4_class"), content="true")
  inspect(out.mbt.contains("msg_send_bool_d2"), content="true")
  inspect(out.mbt.contains("msg_send_void_d4_class"), content="true")
  inspect(out.mbt.contains("size : @CoreFoundation.CGSize"), content="true")
  inspect(out.mbt.contains("range : @Foundation.NSRange"), content="true")
  inspect(out.mbt.contains("frame : @CoreFoundation.CGRect"), content="true")
}

///|
test "anonymous double structs get a C-safe type name" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Layer",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "viewport",
            return_ty: {
              spelling: "MTLViewport",
              encode: "{?=dddddd}",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_struct_?"), content="false")
  inspect(out.c.contains("objc2_struct_anon6d"), content="false")
  // ≤16-field structs publish only the tuple form.
  inspect(out.mbt.contains("msg_send_d6_field"), content="false")
}

///|
test "super chain walks past classes with no methods" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSObject",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "hash",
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
        name: "NSValue",
        super_name: Some("NSObject"),
        framework: "",
        methods: [],
      },
      {
        name: "NSNumber",
        super_name: Some("NSValue"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "integerValue",
            return_ty: {
              spelling: "NSInteger",
              encode: "q",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.mbt.contains("pub struct NSNumber(Object)"), content="true")
}

///|
test "translate_units lists fixtures then SDK packages" {
  let units = translate_units()
  inspect(units.length() > 2, content="true")
  inspect(units[0].sdk, content="false")
  inspect(units[0].header.contains("Tiny.h"), content="true")
  inspect(units[0].c_out.contains("Objc2Tools/testdata/"), content="true")
  let mut nsdk = 0
  let mut found_foundation = false
  for u in units {
    if u.sdk {
      nsdk = nsdk + 1
      inspect(u.c_out.contains("generated/"), content="true")
      inspect(u.mbt_out.contains("generated/"), content="true")
      inspect(u.config.has_suffix("/translation-config.toml"), content="true")
      if u.c_out.contains("generated/Foundation/") {
        found_foundation = true
        inspect(u.config, content="Foundation/translation-config.toml")
      }
    }
  }
  inspect(
    nsdk,
    content=(
      #|198
    ),
  )
  inspect(found_foundation, content="true")
}

///|
test "reserved MoonBit words as args get a trailing underscore" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSValue",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "initWithBytes:objCType:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "value",
                ty: {
                  spelling: "const void *",
                  encode: "r^v",
                  nullability: None,
                },
              },
              {
                name: "type",
                ty: {
                  spelling: "const char *",
                  encode: "r*",
                  nullability: None,
                },
              },
              {
                name: "final",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "extend",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "alias",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "declare",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "defer",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
              },
              {
                name: "use",
                ty: { spelling: "BOOL", encode: "B", nullability: None, },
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
  let mbt = emit(ir, "x.c").unwrap().mbt
  inspect(mbt.contains("type : Bytes"), content="false")
  inspect(mbt.contains("type_ : Bytes"), content="true")
  inspect(mbt.contains("final : Bool"), content="false")
  inspect(mbt.contains("final_ : Bool"), content="true")
  inspect(mbt.contains("extend : Bool"), content="false")
  inspect(mbt.contains("extend_ : Bool"), content="true")
  inspect(mbt.contains("alias : Bool"), content="false")
  inspect(mbt.contains("alias_ : Bool"), content="true")
  inspect(mbt.contains("declare : Bool"), content="false")
  inspect(mbt.contains("declare_ : Bool"), content="true")
  inspect(mbt.contains("defer : Bool"), content="false")
  inspect(mbt.contains("defer_ : Bool"), content="true")
  inspect(mbt.contains("use : Bool"), content="false")
  inspect(mbt.contains("use_ : Bool"), content="true")
}

///|
test "uppercase header arg names become snake_case MoonBit idents" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSURL",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: true,
            selector: "URLWithString:",
            return_ty: {
              spelling: "instancetype",
              encode: "@",
              nullability: Some("nullable"),
            },
            args: [
              {
                name: "URLString",
                ty: { spelling: "NSString *", encode: "@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.mbt.contains("url_string :"), content="true")
  inspect(out.mbt.contains("URLString"), content="false")
}

///|
test "emitted super chain exposes as_ casts to each ancestor" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSObject",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "hash",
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
        name: "NSValue",
        super_name: Some("NSObject"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "pointerValue",
            return_ty: { spelling: "void *", encode: "^v", nullability: None, },
            args: [],
          },
        ],
      },
      {
        name: "NSNumber",
        super_name: Some("NSValue"),
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "integerValue",
            return_ty: {
              spelling: "NSInteger",
              encode: "q",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.mbt.contains("pub struct NSNumber(Object)"), content="true")
  inspect(out.mbt.contains("fn NSNumber::as_nsvalue"), content="true")
  inspect(out.mbt.contains("fn NSNumber::as_nsobject"), content="true")
  inspect(out.mbt.contains("NSObject::from_object(self.0)"), content="true")
}

///|
test "nullable id arguments use shared trampolines" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Host",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "setObject:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "obj",
                ty: {
                  spelling: "id",
                  encode: "@",
                  nullability: Some("nullable"),
                },
              },
            ],
          },
          {
            class_method: false,
            selector: "isEqual:",
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "object",
                ty: { spelling: "id", encode: "@", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("objc2_Host_"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("msg_send_void_id"), content="true")
  inspect(out.mbt.contains("obj : Object?"), content="true")
  inspect(out.mbt.contains("object_or_none(obj)"), content="true")
  inspect(out.mbt.contains("msg_send_bool_id"), content="true")
}

///|
test "out-param C wrapper does not shadow a status argument" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "FSGetAsyncMountStatus",
        framework: "CoreServices",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "volumeOp",
            ty: { spelling: "void *", encode: "^v", nullability: None, },
          },
          {
            name: "status",
            ty: { spelling: "void *", encode: "^v", nullability: None, },
          },
          {
            name: "clientData",
            ty: { spelling: "void **", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("int32_t os_status"), content="true")
  inspect(out.c.contains("if (os_status != 0)"), content="true")
}

///|
test "colliding camelCase C names get uniquified MoonBit idents" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "SecIdentityCreate",
        framework: "Security",
        return_ty: {
          spelling: "SecIdentityRef",
          encode: "^{__SecIdentity=}",
          nullability: None,
        },
        args: [
          {
            name: "allocator",
            ty: {
              spelling: "CFAllocatorRef",
              encode: "^{__CFAllocator=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "sec_identity_create",
        framework: "Security",
        return_ty: { spelling: "id", encode: "@", nullability: None, },
        args: [
          {
            name: "identity",
            ty: {
              spelling: "SecIdentityRef",
              encode: "^{__SecIdentity=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.mbt.contains("fn sec_identity_create("), content="true")
  inspect(out.mbt.contains("fn sec_identity_create_2("), content="true")
  inspect(
    out.mbt.contains("pub extern \"C\" fn sec_identity_create_2"),
    content="false",
  )
  inspect(
    out.mbt.contains(
      "@Objc2Runtime.adopt_object(objc2_ffi_sec_identity_create_2",
    ),
    content="true",
  )
}

///|
test "NSZone* *_with_zone methods are skipped" {
  let zone_ty : TypeIr = {
    spelling: "NSZone *",
    encode: "^{_NSZone=}",
    nullability: None,
  }
  let id_ty : TypeIr = {
    spelling: "instancetype",
    encode: "@",
    nullability: None,
  }
  let ir : HeaderIr = {
    classes: [
      {
        name: "DummyZoneHost",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: true,
            selector: "allocWithZone:",
            return_ty: id_ty,
            args: [{ name: "zone", ty: zone_ty, }],
          },
          {
            class_method: false,
            selector: "copyWithZone:",
            return_ty: {
              spelling: "id",
              encode: "@",
              nullability: Some("nullable"),
            },
            args: [{ name: "zone", ty: zone_ty, }],
          },
          { class_method: true, selector: "new", return_ty: id_ty, args: [], },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "z.c").unwrap()
  inspect(out.mbt.contains("with_zone"), content="false")
  inspect(out.mbt.contains("DummyZoneHost::new"), content="true")
}

///|
test "float encode uses f32 trampolines, Double FFI" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSNumber",
        super_name: None,
        framework: "X",
        methods: [
          {
            class_method: false,
            selector: "floatValue",
            return_ty: { spelling: "float", encode: "f", nullability: None, },
            args: [],
          },
          {
            class_method: true,
            selector: "numberWithFloat:",
            return_ty: { spelling: "id", encode: "@", nullability: None, },
            args: [
              {
                name: "value",
                ty: { spelling: "float", encode: "f", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("objc_msgSend"), content="false")
  inspect(out.mbt.contains("msg_send_f32"), content="true")
  inspect(out.mbt.contains("msg_send_id_f32_class"), content="true")
  inspect(out.mbt.contains("-> Double"), content="true")
  inspect(out.mbt.contains("value : Double"), content="true")
}

///|
test "CGRect return with extra args splits fields" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSWindow",
        super_name: None,
        framework: "X",
        methods: [
          {
            class_method: false,
            selector: "frameRectForContentRect:styleMask:",
            return_ty: {
              spelling: "CGRect",
              encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
              nullability: None,
            },
            args: [
              {
                name: "content",
                ty: {
                  spelling: "CGRect",
                  encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
                  nullability: None,
                },
              },
              {
                name: "styleMask",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(
    out.mbt.contains(
      "frame_rect_for_content_rect_style_mask(self : NSWindow, content : @CoreFoundation.CGRect, style_mask : UInt64) -> @CoreFoundation.CGRect",
    ),
    content="true",
  )
  inspect(out.mbt.contains("style_mask : Int64"), content="true")
}

///|
test "CMTime mixed int struct splits fields and packs args" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CMTimeMake",
        framework: "CoreMedia",
        return_ty: {
          spelling: "CMTime",
          encode: "{?=qiIq}",
          nullability: None,
        },
        args: [
          {
            name: "value",
            ty: { spelling: "int64_t", encode: "q", nullability: None, },
          },
          {
            name: "timescale",
            ty: { spelling: "int32_t", encode: "i", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CMTimeGetSeconds",
        framework: "CoreMedia",
        return_ty: { spelling: "Float64", encode: "d", nullability: None, },
        args: [
          {
            name: "time",
            ty: { spelling: "CMTime", encode: "{?=qiIq}", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("objc2_struct_CMTime"), content="true")
  inspect(out.c.contains("int64_t value"), content="true")
  inspect(out.c.contains("int32_t timescale"), content="true")
  inspect(out.c.contains("uint32_t flags"), content="true")
  inspect(out.c.contains("objc2_CMTimeMake_value"), content="true")
  inspect(out.c.contains("time.value = time_value"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn cm_time_make(value : Int64, timescale : Int32) -> @CoreMedia.CMTime",
    ),
    content="true",
  )
  inspect(out.mbt.contains("cm_time_make_timescale"), content="false")
  inspect(out.mbt.contains("time_value : Int64"), content="true")
  inspect(out.mbt.contains("time_timescale : Int32"), content="true")
  inspect(out.mbt.contains("time_flags : Int32"), content="true")
}

///|
test "homogeneous int32 struct packs instead of flattening args" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "TakeII",
        framework: "X",
        return_ty: { spelling: "int", encode: "i", nullability: None, },
        args: [
          {
            name: "pair",
            ty: { spelling: "Pair", encode: "{?=ii}", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("objc2_struct_anon_ii"), content="true")
  inspect(out.c.contains("pair.f0 = pair_f0"), content="true")
  inspect(out.mbt.contains("pair_f0 : Int32"), content="true")
}

///|
test "opaque CGColor pointer is named type not Ptr" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "CALayer",
        super_name: None,
        framework: "X",
        methods: [
          {
            class_method: false,
            selector: "backgroundColor",
            return_ty: {
              spelling: "CGColorRef",
              encode: "^{CGColor=}",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: false,
            selector: "setBackgroundColor:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "color",
                ty: {
                  spelling: "CGColorRef",
                  encode: "^{CGColor=}",
                  nullability: None,
                },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "CGColorCreateGenericRGB",
        framework: "CoreGraphics",
        return_ty: {
          spelling: "CGColorRef",
          encode: "^{CGColor=}",
          nullability: None,
        },
        args: [
          {
            name: "red",
            ty: { spelling: "CGFloat", encode: "d", nullability: None, },
          },
          {
            name: "green",
            ty: { spelling: "CGFloat", encode: "d", nullability: None, },
          },
          {
            name: "blue",
            ty: { spelling: "CGFloat", encode: "d", nullability: None, },
          },
          {
            name: "alpha",
            ty: { spelling: "CGFloat", encode: "d", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("@Objc2Runtime.Ptr"), content="false")
  inspect(out.mbt.contains("@Objc2Runtime.CGColor"), content="true")
  inspect(out.mbt.contains("= \"CGColorCreateGenericRGB\""), content="true")
  inspect(out.mbt.contains("color : @Objc2Runtime.CGColor"), content="true")
}

///|
test "CMSampleBuffer names from opaque struct spelling" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CMSampleBufferCreateReady",
        framework: "CoreMedia",
        return_ty: {
          spelling: "struct opaqueCMSampleBuffer *",
          encode: "^{opaqueCMSampleBuffer=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("-> @Objc2Runtime.CMSampleBuffer"), content="true")
}

///|
test "CMSampleBufferRef names from spelling when encode is CFType" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "VNImageRequestHandler",
        super_name: None,
        framework: "Vision",
        methods: [
          {
            class_method: false,
            selector: "initWithCMSampleBuffer:options:",
            return_ty: {
              spelling: "id",
              encode: "@",
              nullability: Some("nullable"),
            },
            args: [
              {
                name: "sampleBuffer",
                ty: {
                  spelling: "CMSampleBufferRef",
                  encode: "^{opaqueCMSampleBuffer=}",
                  nullability: None,
                },
              },
              {
                name: "options",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "CMSampleBufferCreateReady",
        framework: "CoreMedia",
        return_ty: {
          spelling: "CMSampleBufferRef",
          encode: "^{__CFType=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("@Objc2Runtime.CMSampleBuffer"), content="true")
  inspect(out.mbt.contains("sampleBuffer : @Objc2Runtime.Ptr"), content="false")
}

///|
test "out-param Create returns named opaque not CFType" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CMSampleBufferCreateReady",
        framework: "CoreMedia",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "allocator",
            ty: {
              spelling: "CFAllocatorRef",
              encode: "^{__CFAllocator=}",
              nullability: None,
            },
          },
          {
            name: "sampleBufferOut",
            ty: {
              spelling: "CMSampleBufferRef *",
              encode: "^^{opaqueCMSampleBuffer=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "SecIdentityCreateWithCertificate",
        framework: "Security",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "certificateRef",
            ty: {
              spelling: "SecCertificateRef",
              encode: "^{__CFType=}",
              nullability: None,
            },
          },
          {
            name: "identityRef",
            ty: {
              spelling: "SecIdentityRef *",
              encode: "^^{__CFType=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(
    out.c.contains("CMSampleBufferCreateReady(allocator, &sample_buffer_out)"),
    content="true",
  )
  inspect(out.mbt.contains("-> @Objc2Runtime.CMSampleBuffer"), content="true")
  inspect(out.mbt.contains("sample_buffer_out"), content="false")
  inspect(out.mbt.contains("-> @Objc2Runtime.SecIdentity"), content="true")
}

///|
test "opaque pointers are named, CFString included" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Host",
        super_name: None,
        framework: "X",
        methods: [
          {
            class_method: false,
            selector: "context",
            return_ty: {
              spelling: "CGContextRef",
              encode: "^{CGContext=}",
              nullability: None,
            },
            args: [],
          },
          {
            class_method: false,
            selector: "setPixelBuffer:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "buffer",
                ty: {
                  spelling: "CVPixelBufferRef",
                  encode: "^{__CVBuffer=}",
                  nullability: None,
                },
              },
            ],
          },
          {
            class_method: false,
            selector: "setRectPtr:",
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "r",
                ty: {
                  spelling: "CGRect *",
                  encode: "^{CGRect=dddd}",
                  nullability: None,
                },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "CFStringCreateCopy",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "CFStringRef",
          encode: "^{__CFString=}",
          nullability: None,
        },
        args: [
          {
            name: "str",
            ty: {
              spelling: "CFStringRef",
              encode: "^{__CFString=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGFontCreateWithDataProvider",
        framework: "CoreGraphics",
        return_ty: {
          spelling: "CGFontRef",
          encode: "^{CGFont=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "FSMakeFSRef",
        framework: "CoreServices",
        return_ty: {
          spelling: "FSRef *",
          encode: "^{FSRef=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CVPixelBufferCreate",
        framework: "CoreVideo",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "pixelBufferOut",
            ty: {
              spelling: "CVPixelBufferRef *",
              encode: "^^v",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("@Objc2Runtime.CGContext"), content="true")
  inspect(
    out.mbt.contains("buffer : @Objc2Runtime.CVPixelBuffer"),
    content="true",
  )
  inspect(out.mbt.contains("@Objc2Runtime.CVBuffer"), content="false")
  inspect(out.mbt.contains("-> @Objc2Runtime.CGFont"), content="true")
  inspect(out.mbt.contains("cv_pixel_buffer_create"), content="true")
  inspect(out.mbt.contains("-> @Objc2Runtime.CVPixelBuffer"), content="true")
  let annotated : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CVPixelBufferCreate2",
        framework: "CoreVideo",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "pixelBufferOut",
            ty: {
              spelling: "CV_RETURNS_RETAINED_PARAMETER CVPixelBufferRef CV_NULLABLE * CV_NONNULL",
              encode: "^^v",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out2 = emit(annotated, "x.c").unwrap()
  inspect(out2.mbt.contains("-> @Objc2Runtime.CVPixelBuffer"), content="true")
  // CoreFoundation's own types are named opaques too.
  inspect(out.mbt.contains("str : @Objc2Runtime.CFString"), content="true")
  // `CGRect *r` is a struct out-param: no parameter, fields come back.
  inspect(
    out.mbt.contains(
      "Host::set_rect_ptr(self : Host) -> @CoreFoundation.CGRect",
    ),
    content="true",
  )
  // `CGRect` is a value struct, never an opaque handle.
  inspect(out.mbt.contains("CGRect::from_cftype"), content="false")
  let names : Map[String, Bool] = Map([])
  note_named_opaques(ir, names)
  let catalog = emit_opaques_mbt(names)
  inspect(catalog.contains("pub type CGContext"), content="true")
  inspect(catalog.contains("null_cgcontext()"), content="true")
  inspect(catalog.contains("pub type CVPixelBuffer"), content="true")
  inspect(catalog.contains("pub type CGFont"), content="true")
  inspect(catalog.contains("pub type CGColor"), content="false")
  inspect(catalog.contains("pub type CFString"), content="true")
  inspect(catalog.contains("pub type CGRect"), content="false")
  inspect(catalog.contains("pub type FS"), content="false")
}

///|
test "Simd.h clang spelling dump" {
  let ir = parse_header_file("Objc2Tools/testdata/Simd.h").unwrap()
  let host = ir.class("Host").unwrap()
  inspect(host.methods[0].return_ty.spelling, content="simd_float3")
  inspect(host.methods[0].return_ty.encode, content="")
  inspect(host.methods[2].return_ty.spelling, content="simd_float4x4")
  inspect(host.methods[4].return_ty.spelling, content="simd_quatf")
}

///|
test "homogeneous float struct packs with Double FFI convert" {
  let ir = parse_header_file("Objc2Tools/testdata/FloatStruct.h").unwrap()
  inspect(ir.functions[0].return_ty.encode, content="{CAFrameRateRange=fff}")
  inspect(ir.functions[1].args[0].ty.encode, content="{CAFrameRateRange=fff}")
  let host = ir.class("Host").unwrap()
  inspect(host.methods[0].return_ty.encode, content="{CAFrameRateRange=fff}")
  inspect(host.methods[2].return_ty.encode, content="{GCPoint2=ff}")
  let out = ir.emit("x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("objc2_struct_CAFrameRateRange"), content="true")
  inspect(out.c.contains("float minimum"), content="true")
  inspect(out.c.contains("float maximum"), content="true")
  inspect(out.c.contains("float preferred"), content="true")
  inspect(out.c.contains("msg_send_d3"), content="false")
  inspect(out.c.contains("(float)"), content="true")
  inspect(out.c.contains("(double)"), content="true")
  inspect(out.c.contains("objc2_CAFrameRateRangeMake_minimum"), content="true")
  inspect(
    out.c.contains("range.minimum = (float)range_minimum"),
    content="true",
  )
  inspect(out.c.contains("objc2_send_struct_CAFrameRateRange"), content="true")
  inspect(out.c.contains("objc2_struct_GCPoint2"), content="true")
  inspect(out.c.contains("float x"), content="true")
  // ≤16-field structs publish only the tuple form.
  inspect(out.mbt.contains("ca_frame_rate_range_make_minimum"), content="false")
  inspect(
    out.mbt.contains("ca_frame_rate_range_is_equal_to_range"),
    content="true",
  )
  inspect(
    out.mbt.contains("preferred_frame_rate_range_minimum"),
    content="false",
  )
  inspect(out.mbt.contains("minimum : Double"), content="true")
  inspect(out.mbt.contains("msg_send_d3"), content="false")
  inspect(out.mbt.contains("point_x"), content="false")
}

///|
test "simd_half packed_float and MTLPackedFloat3 flatten" {
  let ir = parse_header_file("Objc2Tools/testdata/Simd.h").unwrap()
  let host = ir.class("Host").unwrap()
  inspect(host.methods[9].return_ty.spelling, content="simd_half3")
  inspect(host.methods[11].return_ty.spelling, content="packed_float2")
  inspect(host.methods[13].return_ty.spelling, content="MTLPackedFloat3")
  let out = ir.emit("x.c").unwrap()
  inspect(out.c.contains("/* skip Host"), content="false")
  inspect(out.c.contains("simd_half3"), content="true")
  inspect(out.c.contains("(_Float16)"), content="true")
  inspect(out.c.contains("simd_packed_float2"), content="true")
  inspect(out.c.contains("objc2_struct_MTLPackedFloat3"), content="true")
  inspect(out.c.contains("float x"), content="true")
  // ≤16-field structs publish only the tuple form.
  inspect(out.mbt.contains("half_position_x"), content="false")
  inspect(out.mbt.contains("packed_xy_x"), content="false")
  inspect(out.mbt.contains("packed3_x"), content="false")
  inspect(out.mbt.contains("x : Double"), content="true")
}

///|
test "SIMD float3 getter/setter pack with simd.h" {
  let ir = parse_header_file("Objc2Tools/testdata/Simd.h").unwrap()
  let out = ir.emit("x.c").unwrap()
  inspect(out.c.contains("/* skip Host"), content="false")
  inspect(out.c.contains("#include <simd/simd.h>"), content="true")
  inspect(out.c.contains("simd_float3"), content="true")
  inspect(out.c.contains("simd_float4x4"), content="true")
  inspect(out.c.contains("simd_quatf"), content="true")
  inspect(out.c.contains("(float)"), content="true")
  inspect(out.c.contains("(double)"), content="true")
  inspect(out.c.contains("columns[0].x"), content="true")
  inspect(out.c.contains("vector.x"), content="true")
  // ≤16-field structs publish only the tuple form.
  inspect(out.mbt.contains("simd_position_x"), content="false")
  inspect(out.mbt.contains("set_simd_position"), content="true")
  inspect(out.mbt.contains("x : Double"), content="true")
  inspect(out.mbt.contains("simd_transform_c0x"), content="false")
  inspect(out.mbt.contains("simd_orientation_w"), content="false")
  inspect(
    out.mbt.contains(
      "simd_orientation(self : Host) -> (Double, Double, Double, Double)",
    ),
    content="true",
  )
  inspect(out.mbt.contains("convert_to_node_x"), content="false")
  inspect(out.mbt.contains("convert_to_node("), content="true")
  inspect(out.mbt.contains("node : Object"), content="true")
  inspect(out.mbt.contains("#borrow(obj, node)"), content="true")
}

///|
test "const void ** is an input array, not an out-param" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFArrayCreate",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "CFArrayRef",
          encode: "^{__CFArray=}",
          nullability: None,
        },
        args: [
          {
            name: "allocator",
            ty: {
              spelling: "CFAllocatorRef",
              encode: "^{__CFAllocator=}",
              nullability: None,
            },
          },
          {
            name: "values",
            ty: {
              spelling: "const void **",
              encode: "r^^v",
              nullability: None,
            },
          },
          {
            name: "numValues",
            ty: { spelling: "CFIndex", encode: "q", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("= \"CFArrayCreate\""), content="true")
  inspect(out.mbt.contains("values : @Objc2Runtime.Ptr"), content="true")
}

///|
test "CFErrorRef * is stripped; Create still returns" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFURLCreateBookmarkData",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "CFDataRef",
          encode: "^{__CFData=}",
          nullability: None,
        },
        args: [
          {
            name: "allocator",
            ty: {
              spelling: "CFAllocatorRef",
              encode: "^{__CFAllocator=}",
              nullability: None,
            },
          },
          {
            name: "error",
            ty: {
              spelling: "CFErrorRef *",
              encode: "^^{__CFError=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  // The CFErrorRef lands in a TLS slot and is raised as CocoaError.
  inspect(
    out.c.contains(
      "CFURLCreateBookmarkData(allocator, (void **)objc2_cferror_slot())",
    ),
    content="true",
  )
  inspect(out.mbt.contains("error :"), content="false")
  inspect(out.mbt.contains("raise @Objc2Runtime.CocoaError"), content="true")
  inspect(out.mbt.contains("cfurl_create_bookmark_data"), content="true")
}

///|
test "void and BOOL plus data out-param return the slot" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "FillThing",
        framework: "X",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "out",
            ty: { spelling: "CFTypeRef *", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CopyThing",
        framework: "X",
        return_ty: { spelling: "Boolean", encode: "C", nullability: None, },
        args: [
          {
            name: "src",
            ty: { spelling: "CFTypeRef", encode: "^v", nullability: None, },
          },
          {
            name: "out",
            ty: { spelling: "CFTypeRef *", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "MakeThingMid",
        framework: "X",
        return_ty: { spelling: "OSStatus", encode: "i", nullability: None, },
        args: [
          {
            name: "out",
            ty: { spelling: "CFTypeRef *", encode: "^^v", nullability: None, },
          },
          {
            name: "x",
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
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("void *out = 0;"), content="true")
  inspect(out.c.contains("FillThing(&out);"), content="true")
  inspect(out.c.contains("if (!CopyThing(src, &out))"), content="true")
  inspect(
    out.c.contains("int32_t os_status = MakeThingMid(&out, x);"),
    content="true",
  )
  inspect(out.mbt.contains("-> CFType"), content="true")
}

///|
test "multiple data out-params return a tuple" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "TwoOuts",
        framework: "X",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "a",
            ty: { spelling: "CFTypeRef *", encode: "^^v", nullability: None, },
          },
          {
            name: "b",
            ty: { spelling: "CFTypeRef *", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip TwoOuts"), content="false")
  inspect(out.c.contains("void *a = 0;"), content="true")
  inspect(
    out.c.contains("objc2_set_lane_i64(1, (int64_t)(intptr_t)b);"),
    content="true",
  )
  inspect(out.c.contains("return a;"), content="true")
  inspect(out.mbt.contains("-> (CFType, CFType)"), content="true")
  inspect(out.mbt.contains("= \"objc2_lane_ptr\""), content="true")
}

///|
test "enum constants emit Int64 consts" {
  let ir : HeaderIr = {
    classes: [],
    functions: [],
    constants: [
      {
        name: "kCFCompareLessThan",
        value: -1L,
        framework: "",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
      {
        name: "NSWindowStyleMaskTitled",
        value: 1L,
        framework: "",
        encode: "Q",
        group: "NSWindowStyleMask",
        options: true,
        text: "",
      },
      {
        name: "NSEnumerationConcurrent",
        value: 1L,
        framework: "",
        encode: "Q",
        group: "NSEnumerationOptions",
        options: true,
        text: "",
      },
      {
        name: "NSDataWritingAtomic",
        value: 1L,
        framework: "",
        encode: "Q",
        group: "NSDataWritingOptions",
        options: true,
        text: "",
      },
    ],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(
    out.mbt.contains("pub let kCFCompareLessThan : Int64 = -1L"),
    content="true",
  )
  inspect(out.mbt.contains("pub enum NSWindowStyleMask {}"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn NSWindowStyleMask::titled() -> @Objc2Runtime.Bitflags[NSWindowStyleMask] {\n  @Objc2Runtime.Bitflags::new(1L)\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSEnumerationOptions::concurrent() -> @Objc2Runtime.Bitflags[NSEnumerationOptions] {\n  @Objc2Runtime.Bitflags::new(1L)\n}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSDataWritingOptions::atomic_() -> @Objc2Runtime.Bitflags[NSDataWritingOptions] {\n  @Objc2Runtime.Bitflags::new(1L)\n}",
    ),
    content="true",
  )
}

///|
test "JSValueRef *exception is stripped like CFErrorRef *" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "JSEvaluateScript",
        framework: "JavaScriptCore",
        return_ty: {
          spelling: "JSValueRef",
          encode: "^{OpaqueJSValue=}",
          nullability: None,
        },
        args: [
          {
            name: "ctx",
            ty: {
              spelling: "JSContextRef",
              encode: "^{OpaqueJSContext=}",
              nullability: None,
            },
          },
          {
            name: "script",
            ty: {
              spelling: "JSStringRef",
              encode: "^{OpaqueJSString=}",
              nullability: None,
            },
          },
          {
            name: "exception",
            ty: {
              spelling: "JSValueRef *",
              encode: "^^{OpaqueJSValue=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("JSEvaluateScript(ctx, script, 0)"), content="true")
  inspect(out.mbt.contains("exception"), content="false")
  inspect(out.mbt.contains("js_evaluate_script"), content="true")
}

///|
test "OSErr plus data out-param returns the slot" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "FSNewAlias",
        framework: "CoreServices",
        return_ty: { spelling: "OSErr", encode: "s", nullability: None, },
        args: [
          {
            name: "alias",
            ty: { spelling: "AliasHandle *", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.c.contains("FSNewAlias"), content="true")
  inspect(out.c.contains("os_status"), content="true")
  inspect(out.c.contains("&alias"), content="true")
  inspect(out.mbt.contains("-> @Objc2Runtime.Ptr"), content="true")
}

///|
test "optional T** with pointer return is passed NULL" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CTFontCopyLocalizedName",
        framework: "CoreText",
        return_ty: {
          spelling: "CFStringRef",
          encode: "^{__CFString=}",
          nullability: None,
        },
        args: [
          {
            name: "font",
            ty: {
              spelling: "CTFontRef",
              encode: "^{__CTFont=}",
              nullability: None,
            },
          },
          {
            name: "nameKey",
            ty: {
              spelling: "CFStringRef",
              encode: "^{__CFString=}",
              nullability: None,
            },
          },
          {
            name: "actualLanguage",
            ty: {
              spelling: "CFStringRef *",
              encode: "^^{__CFString=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(
    out.c.contains("CTFontCopyLocalizedName(font, name_key, 0)"),
    content="true",
  )
  inspect(out.mbt.contains("actualLanguage"), content="false")
  inspect(
    out.mbt.contains("-> @Objc2Runtime.CFRetained[@Objc2Runtime.CFString]?"),
    content="true",
  )
}

///|
test "AliasHandle is not an out-param" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "GetAliasSize",
        framework: "CoreServices",
        return_ty: { spelling: "Size", encode: "l", nullability: None, },
        args: [
          {
            name: "alias",
            ty: { spelling: "AliasHandle", encode: "^^v", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(out.mbt.contains("get_alias_size"), content="true")
  inspect(out.mbt.contains("alias_ : CFType"), content="true")
  inspect(out.mbt.contains("-> Int64"), content="true")
}

///|
test "CFIndex plus data out-param returns the slot without 0-success" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFFTPCreateParsedResourceListing",
        framework: "CFNetwork",
        return_ty: { spelling: "CFIndex", encode: "q", nullability: None, },
        args: [
          {
            name: "alloc",
            ty: {
              spelling: "CFAllocatorRef",
              encode: "^{__CFAllocator=}",
              nullability: None,
            },
          },
          {
            name: "parsed",
            ty: {
              spelling: "CFDictionaryRef *",
              encode: "^^{__CFDictionary=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CFURLEnumeratorGetNextURL",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "CFURLEnumeratorResult",
          encode: "q",
          nullability: None,
        },
        args: [
          {
            name: "enumerator",
            ty: {
              spelling: "CFURLEnumeratorRef",
              encode: "^{__CFURLEnumerator=}",
              nullability: None,
            },
          },
          {
            name: "url",
            ty: {
              spelling: "CFURLRef *",
              encode: "^^{__CFURL=}",
              nullability: None,
            },
          },
          {
            name: "error",
            ty: {
              spelling: "CFErrorRef *",
              encode: "^^{__CFError=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(
    out.c.contains("(void)CFFTPCreateParsedResourceListing"),
    content="true",
  )
  inspect(out.c.contains("os_status"), content="false")
  inspect(out.c.contains("&parsed"), content="true")
  inspect(out.c.contains("&url"), content="true")
  inspect(
    out.c.contains("&url, (void **)objc2_cferror_slot())"),
    content="true",
  )
  inspect(out.mbt.contains("error :"), content="false")
  inspect(
    out.mbt.contains("cfftp_create_parsed_resource_listing"),
    content="true",
  )
  inspect(out.mbt.contains("cfurl_enumerator_get_next_url"), content="true")
}

///|
test "optional description T** keeps the integer return" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CFNetDiagnosticCopyNetworkStatusPassively",
        framework: "CFNetwork",
        return_ty: {
          spelling: "CFNetDiagnosticStatus",
          encode: "q",
          nullability: None,
        },
        args: [
          {
            name: "details",
            ty: {
              spelling: "CFNetDiagnosticRef",
              encode: "^{__CFNetDiagnostic=}",
              nullability: None,
            },
          },
          {
            name: "description",
            ty: {
              spelling: "CFStringRef *",
              encode: "^^{__CFString=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("/* skip"), content="false")
  inspect(
    out.c.contains("CFNetDiagnosticCopyNetworkStatusPassively(details, 0)"),
    content="true",
  )
  inspect(out.mbt.contains("description"), content="false")
  inspect(out.mbt.contains("-> Int64"), content="true")
}

///|
test "typed scalar pointers map to Ptr returns and Bytes args" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "BufHost",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            selector: "floatData",
            class_method: false,
            return_ty: {
              spelling: "const float *",
              encode: "r^f",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "getCharacters:range:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "buffer",
                ty: { spelling: "unichar *", encode: "^S", nullability: None, },
              },
              {
                name: "range",
                ty: {
                  spelling: "NSRange",
                  encode: "{_NSRange=QQ}",
                  nullability: None,
                },
              },
            ],
          },
          {
            selector: "methodForSelector:",
            class_method: false,
            return_ty: { spelling: "IMP", encode: "^?", nullability: None, },
            args: [
              {
                name: "sel",
                ty: { spelling: "SEL", encode: ":", nullability: None, },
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
  let out = emit(ir, "x.c").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn BufHost::float_data(self : BufHost) -> @Objc2Runtime.Ptr",
    ),
    content="true",
  )
  inspect(out.mbt.contains("@Objc2Runtime.msg_send_ptr"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn BufHost::get_characters_range(self : BufHost, buffer : Bytes, range : @Foundation.NSRange) -> Unit",
    ),
    content="true",
  )
  // `IMP` returns are raw pointers too (`emit_raw_ptr.mbt`).
  inspect(out.c.contains("/* skip BufHost methodForSelector:"), content="false")
  inspect(
    out.mbt.contains(
      "pub fn BufHost::method_for_selector(self : BufHost, sel : Sel) -> @Objc2Runtime.Ptr",
    ),
    content="true",
  )
}

///|
test "short, bool, and mixed double+int structs pack in C" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "CaptionHost",
        super_name: Some("NSObject"),
        framework: "AVFoundation",
        methods: [
          {
            selector: "flagPair",
            class_method: false,
            return_ty: {
              spelling: "FlagPair",
              encode: "{?=QB}",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "setPoint:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "pt",
                ty: {
                  spelling: "Point",
                  encode: "{Point=ss}",
                  nullability: None,
                },
              },
            ],
          },
          {
            selector: "captionSize",
            class_method: false,
            return_ty: {
              spelling: "AVCaptionSize",
              encode: "{AVCaptionSize={AVCaptionDimension=dq}{AVCaptionDimension=dq}}",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "badNested",
            class_method: false,
            return_ty: {
              spelling: "BadNested",
              encode: "{?={?=iB}{?=BB}}",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(out.c.contains("uint64_t f0;\n  _Bool f1;"), content="true")
  inspect(out.c.contains("int16_t f0;\n  int16_t f1;"), content="true")
  inspect(
    out.c.contains("double f0;\n  int64_t f1;\n  double f2;\n  int64_t f3;"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn CaptionHost::flag_pair_f1(self : CaptionHost) -> Bool",
    ),
    content="false",
  )
  inspect(
    out.mbt.contains(
      "pub fn CaptionHost::set_point(self : CaptionHost, pt : (Int32, Int32)) -> Unit",
    ),
    content="true",
  )
  inspect(out.c.contains("/* skip CaptionHost badNested:"), content="true")
}

///|
test "GLKVector4 union spelling flattens as 4-float struct" {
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
            return_ty: {
              spelling: "GLKVector4",
              encode: "(_GLKVector4={?=ffff}{?=ffff}{?=ffff}[4f])",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "setPosition:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "position",
                ty: {
                  spelling: "GLKVector4",
                  encode: "(_GLKVector4={?=ffff}{?=ffff}{?=ffff}[4f])",
                  nullability: None,
                },
              },
            ],
          },
          {
            selector: "setPoints:count:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "points",
                ty: {
                  spelling: "const simd_float2 * _Nonnull",
                  encode: "r^",
                  nullability: None,
                },
              },
              {
                name: "count",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "GLKQuaternionRotateVector3Array",
        framework: "GLKit",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "vectors",
            ty: {
              spelling: "GLKVector3 []",
              encode: "^(_GLKVector3={?=fff}{?=fff}{?=fff}[3f])",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(
    out.c.contains("/* skip GLKEffectPropertyLight position"),
    content="false",
  )
  inspect(
    out.c.contains("/* skip GLKEffectPropertyLight setPosition:"),
    content="false",
  )
  inspect(
    out.c.contains("/* skip GLKEffectPropertyLight setPoints:count:"),
    content="false",
  )
  inspect(
    out.mbt.contains(
      "pub fn GLKEffectPropertyLight::set_points_count(self : GLKEffectPropertyLight, points : Bytes, count : UInt64) -> Unit",
    ),
    content="true",
  )
  inspect(out.mbt.contains("vectors_x"), content="false")
  inspect(
    out.mbt.contains(
      "glk_quaternion_rotate_vector3_array(vectors : @Objc2Runtime.Ptr)",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "typedef struct {\n  float x;\n  float y;\n  float z;\n  float w;\n} objc2_struct_GLKVector4;",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn GLKEffectPropertyLight::set_position(self : GLKEffectPropertyLight, position : (Double, Double, Double, Double)) -> Unit",
    ),
    content="true",
  )
}

///|
test "long-tail C stubs wrap objc_msgSend in OBJC2_TRY and single-call struct tuple returns" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Box",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "many:b:c:d:e:f:g:",
            class_method: false,
            return_ty: {
              spelling: "NSInteger",
              encode: "q",
              nullability: None,
            },
            args: [
              {
                name: "a",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "b",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "c",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "d",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "e",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "f",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
              {
                name: "g",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
            ],
          },
          {
            selector: "frame",
            class_method: false,
            return_ty: {
              spelling: "CGRect",
              encode: "{CGRect={CGPoint=dd}{CGSize=dd}}",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "spanOf:",
            class_method: false,
            return_ty: {
              spelling: "NSRange",
              encode: "{_NSRange=QQ}",
              nullability: None,
            },
            args: [
              {
                name: "other",
                ty: { spelling: "Box *", encode: "@", nullability: None, },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "CMTimeMake",
        framework: "CoreMedia",
        return_ty: {
          spelling: "CMTime",
          encode: "{?=qiIq}",
          nullability: None,
        },
        args: [
          {
            name: "value",
            ty: { spelling: "int64_t", encode: "q", nullability: None, },
          },
          {
            name: "timescale",
            ty: { spelling: "int32_t", encode: "i", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "box.generated.m").unwrap()
  inspect(out.c.contains("= objc2_gil_release(); @try {"), content="true")
  inspect(out.c.contains("OBJC2_END_CATCH_RET(0)"), content="true")
  inspect(
    out.mbt.contains("pub fn Box::frame(self : Box) -> @CoreFoundation.CGRect"),
    content="true",
  )
  inspect(out.mbt.contains("msg_send_d4_tuple"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn Box::span_of(self : Box, other : Box) -> @Foundation.NSRange",
    ),
    content="true",
  )
  inspect(out.c.contains("objc2_Box_spanOf__pack"), content="true")
  inspect(out.c.contains("OBJC2_END_CATCH_ZERO("), content="true")
  inspect(
    out.mbt.contains(
      "pub fn cm_time_make(value : Int64, timescale : Int32) -> @CoreMedia.CMTime",
    ),
    content="true",
  )
  // Named value structs have no per-field accessors.
  inspect(
    out.mbt.contains("pub extern \"C\" fn cm_time_make_value("),
    content="false",
  )
}

///|
test "ObjCObject Eq Hash Show avoid collision with ObjC output and hash selectors" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "StreamNode",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "output",
            class_method: false,
            return_ty: {
              spelling: "NSInteger",
              encode: "q",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "hash",
            class_method: false,
            return_ty: {
              spelling: "NSUInteger",
              encode: "Q",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "stream.generated.m").unwrap()
  inspect(
    out.mbt.contains("pub impl @Objc2Runtime.ObjCObject for StreamNode"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub extend StreamNode with @Objc2Runtime.ObjCObject::{tap}",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("pub impl Show for StreamNode with output"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub extend StreamNode with Show::{output, to_string}"),
    content="false",
  )
  inspect(
    out.mbt.contains("pub extend StreamNode with Show::{to_string}"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub extend StreamNode with Hash::{hash_combine}"),
    content="true",
  )
}

///|
test "mid-arg NSError ** and single-slot ^@ Out[T] emit idiomatic signatures" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "FSItem",
        super_name: None,
        framework: "",
        methods: [
          {
            selector: "getResourceValue:forKey:error:",
            class_method: false,
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "value",
                ty: {
                  spelling: "FSItem * _Nullable * _Nonnull",
                  encode: "^@",
                  nullability: None,
                },
              },
              {
                name: "key",
                ty: { spelling: "FSItem *", encode: "@", nullability: None, },
              },
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
              },
            ],
          },
          {
            selector: "runWithError:flags:",
            class_method: false,
            return_ty: { spelling: "BOOL", encode: "B", nullability: None, },
            args: [
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
              },
              {
                name: "flags",
                ty: { spelling: "NSInteger", encode: "q", nullability: None, },
              },
            ],
          },
          {
            selector: "getObjects:count:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "objects",
                ty: {
                  spelling: "id _Nonnull [_Nullable]",
                  encode: "^@",
                  nullability: None,
                },
              },
              {
                name: "count",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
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
  let out = emit(ir, "fs.generated.m").unwrap()
  inspect(
    out.mbt.contains(
      "pub fn FSItem::get_resource_value_for_key_error(self : FSItem, value : @Objc2Runtime.Out[FSItem], key : FSItem) -> Unit raise @Objc2Runtime.CocoaError",
    ),
    content="true",
  )
  inspect(out.c.contains("objc2_stash_out_id(0, out_slot_0)"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn FSItem::run_with_error_flags(self : FSItem, flags : Int64) -> Unit raise @Objc2Runtime.CocoaError",
    ),
    content="true",
  )
  inspect(out.c.contains("/* skip FSItem getObjects:count:"), content="true")
}

///|
test "GetTypeID marks genuine CF opaques IsCFType and Mutable upcasts while leaving C handles plain" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "CTFontGetTypeID",
        framework: "CoreText",
        return_ty: { spelling: "CFTypeID", encode: "Q", nullability: None, },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CTFontGetSize",
        framework: "CoreText",
        return_ty: { spelling: "CGFloat", encode: "d", nullability: None, },
        args: [
          {
            name: "font",
            ty: {
              spelling: "CTFontRef",
              encode: "^{__CTFont=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGPathCreateMutable",
        framework: "CoreGraphics",
        return_ty: {
          spelling: "CGMutablePathRef",
          encode: "^{CGPath=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGPathGetTypeID",
        framework: "CoreGraphics",
        return_ty: { spelling: "CFTypeID", encode: "Q", nullability: None, },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGPathIsEmpty",
        framework: "CoreGraphics",
        return_ty: { spelling: "bool", encode: "B", nullability: None, },
        args: [
          {
            name: "path",
            ty: {
              spelling: "CGPathRef",
              encode: "^{CGPath=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "GetIconRef",
        framework: "CoreServices",
        return_ty: {
          spelling: "IconRef",
          encode: "^{OpaqueIconRef=}",
          nullability: None,
        },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "PhantomThingGetTypeID",
        framework: "CoreServices",
        return_ty: { spelling: "CFTypeID", encode: "Q", nullability: None, },
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let names : Map[String, Bool] = Map([])
  note_named_opaques(ir, names)
  let catalog = emit_opaques_mbt(names)
  inspect(catalog.contains("pub impl IsCFType for CTFont"), content="true")
  inspect(catalog.contains("adopt_ctfont_retained"), content="true")
  inspect(
    catalog.contains("pub impl IsCFType for CGMutablePath"),
    content="true",
  )
  inspect(
    catalog.contains(
      "pub fn CGMutablePath::as_cgpath(self : CGMutablePath) -> CGPath",
    ),
    content="true",
  )
  inspect(catalog.contains("pub type Icon"), content="true")
  inspect(catalog.contains("pub impl IsCFType for Icon"), content="false")
  inspect(catalog.contains("PhantomThing"), content="false")
  // Checked downcasts: own type ID, or the immutable base's for Mutable.
  inspect(
    catalog.contains(
      "pub fn CTFont::try_from_cftype(cf : CFType) -> CTFont? {\n  if cf_is_type(cf, b\"CTFontGetTypeID\")",
    ),
    content="true",
  )
  inspect(
    catalog.contains("cf_is_type(cf, b\"CGPathGetTypeID\")"),
    content="true",
  )
  inspect(catalog.contains("Icon::try_from_cftype"), content="false")
}

///|
test "parse_header extracts exported @ d and CF extern constants via @sym:" {
  let hdr =
    #|@interface KStr
    #|- (int)len;
    #|@end
    #|typedef KStr *KResourceKey;
    #|typedef const struct __CFString *CFStringRef;
    #|typedef const struct __CTFont *CTFontRef;
    #|extern const KResourceKey KURLNameKey;
    #|extern const CFStringRef kCFDemoKey;
    #|extern const CTFontRef kCTDemoFont;
    #|extern const double KDefaultWeight;
    #|
  let ir = parse_header("Sym.h", hdr).unwrap()
  let out = emit(ir, "sym.generated.m").unwrap()
  inspect(out.mbt.contains("pub fn kurl_name_key() -> KStr?"), content="true")
  inspect(
    out.mbt.contains("pub fn k_cf_demo_key() -> @Objc2Runtime.CFString?"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn k_ct_demo_font() -> @Objc2Runtime.CTFont?"),
    content="true",
  )
  inspect(
    out.mbt.contains("pub fn k_default_weight() -> Double"),
    content="true",
  )
}

///|
test "ObjC methods returning CF opaques and raw pointers with NSError ** emit Result" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "ImageGen",
        super_name: None,
        framework: "AVFoundation",
        methods: [
          {
            selector: "copyCGImageAtTime:actualTime:error:",
            class_method: false,
            return_ty: {
              spelling: "CGImageRef _Nullable",
              encode: "^{CGImage=}",
              nullability: Some("nullable"),
            },
            args: [
              {
                name: "requestedTime",
                ty: {
                  spelling: "CMTime",
                  encode: "{?=qiIq}",
                  nullability: None,
                },
              },
              {
                name: "actualTime",
                ty: {
                  spelling: "CMTime * _Nullable",
                  encode: "^{?=qiIq}",
                  nullability: Some("nullable"),
                },
              },
              {
                name: "outError",
                ty: {
                  spelling: "NSError * _Nullable * _Nullable",
                  encode: "^@",
                  nullability: Some("nullable"),
                },
              },
            ],
          },
          {
            selector: "createSampleBufferForRequest:error:",
            class_method: false,
            return_ty: {
              spelling: "CMSampleBufferRef _Nullable",
              encode: "^{opaqueCMSampleBuffer=}",
              nullability: Some("nullable"),
            },
            args: [
              {
                name: "request",
                ty: { spelling: "id", encode: "@", nullability: None, },
              },
              {
                name: "outError",
                ty: {
                  spelling: "NSError * _Nullable * _Nullable",
                  encode: "^@",
                  nullability: Some("nullable"),
                },
              },
            ],
          },
          {
            selector: "rawBufferWithLength:error:",
            class_method: false,
            return_ty: {
              spelling: "void * _Nullable",
              encode: "^v",
              nullability: Some("nullable"),
            },
            args: [
              {
                name: "length",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
              },
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
              },
            ],
          },
          {
            selector: "badImpWithError:",
            class_method: false,
            return_ty: { spelling: "IMP", encode: "^?", nullability: None, },
            args: [
              {
                name: "error",
                ty: { spelling: "NSError **", encode: "^@", nullability: None, },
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
  let out = emit(ir, "image_gen.generated.m").unwrap()
  inspect(
    out.c.contains("/* skip ImageGen copyCGImageAtTime:actualTime:error:"),
    content="false",
  )
  inspect(
    out.c.contains("/* skip ImageGen createSampleBufferForRequest:error:"),
    content="false",
  )
  inspect(
    out.c.contains("/* skip ImageGen rawBufferWithLength:error:"),
    content="false",
  )
  inspect(out.c.contains("/* skip ImageGen badImpWithError:"), content="false")
  inspect(
    out.c.contains(
      "objc2_stash_nserror_failed(r == 0 ? slot : 0, r == 0 ? 1 : 0);",
    ),
    content="true",
  )
  inspect(out.c.contains("OBJC2_END_CATCH_ERR_RET(0)"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn ImageGen::copy_cg_image_at_time_actual_time_error(self : ImageGen, requested_time : @CoreMedia.CMTime) -> (@Objc2Runtime.CGImage, @CoreMedia.CMTime) raise @Objc2Runtime.CocoaError",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn ImageGen::create_sample_buffer_for_request_error(self : ImageGen, request : Object) -> @Objc2Runtime.CMSampleBuffer raise @Objc2Runtime.CocoaError",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn ImageGen::raw_buffer_with_length_error(self : ImageGen, length : UInt64) -> @Objc2Runtime.Ptr raise @Objc2Runtime.CocoaError",
    ),
    content="true",
  )
}

///|
test "empty-encode SIMD vectors (MDLVoxelIndex, vector_uchar16, simd_long2) and non-square matrices emit" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "VoxelGrid",
        super_name: None,
        framework: "ModelIO",
        methods: [
          {
            selector: "setVoxelAtIndex:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "index",
                ty: {
                  spelling: "MDLVoxelIndex",
                  encode: "",
                  nullability: None,
                },
              },
            ],
          },
          {
            selector: "indexOfSpatialLocation:",
            class_method: false,
            return_ty: {
              spelling: "MDLVoxelIndex",
              encode: "",
              nullability: None,
            },
            args: [
              {
                name: "location",
                ty: {
                  spelling: "vector_float3",
                  encode: "",
                  nullability: None,
                },
              },
            ],
          },
          {
            selector: "dimensionOrder",
            class_method: false,
            return_ty: {
              spelling: "vector_uchar16",
              encode: "",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "extrinsicMatrix",
            class_method: false,
            return_ty: {
              spelling: "matrix_float4x3",
              encode: "{?=[4]}",
              nullability: None,
            },
            args: [],
          },
          {
            selector: "setSpan:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "span",
                ty: { spelling: "simd_long2", encode: "", nullability: None, },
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
  let out = emit(ir, "voxel.generated.m").unwrap()
  inspect(out.skips.length(), content="0")
  inspect(out.c.contains("#include <simd/simd.h>"), content="true")
  inspect(out.c.contains("simd_int4"), content="true")
  inspect(out.c.contains("simd_uchar16"), content="true")
  inspect(out.c.contains("simd_float4x3"), content="true")
  inspect(out.c.contains("s.sf"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn VoxelGrid::set_voxel_at_index(self : VoxelGrid, index : (Int32, Int32, Int32, Int32)) -> Unit",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn VoxelGrid::index_of_spatial_location(self : VoxelGrid, location : (Double, Double, Double)) -> (Int32, Int32, Int32, Int32)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn VoxelGrid::dimension_order_sf(self : VoxelGrid) -> Int32",
    ),
    content="false",
  )
  inspect(
    out.mbt.contains(
      "pub fn VoxelGrid::set_span(self : VoxelGrid, span : (Int64, Int64)) -> Unit",
    ),
    content="true",
  )
}

///|
test "d6 and q3 struct arguments pack into C structs (>4 double HFA, >16B int)" {
  let hdr =
    #|typedef struct CGAffineTransform {
    #|  double a, b, c, d, tx, ty;
    #|} CGAffineTransform;
    #|typedef struct MTLSize {
    #|  unsigned long width, height, depth;
    #|} MTLSize;
    #|_Bool CGAffineTransformIsIdentity(CGAffineTransform t);
    #|int CheckVolume(MTLSize sz);
    #|
  let ir = parse_header("Pack.h", hdr).unwrap()
  let out = emit(ir, "pack.generated.m").unwrap()
  inspect(
    out.c.contains(
      "int32_t CGAffineTransformIsIdentity(objc2_struct_CGAffineTransform t);",
    ),
    content="true",
  )
  inspect(
    out.c.contains("return CGAffineTransformIsIdentity(t);"),
    content="true",
  )
  inspect(
    out.c.contains("int32_t CheckVolume(objc2_struct_MTLSize sz);"),
    content="true",
  )
  inspect(out.c.contains("return CheckVolume(sz);"), content="true")
}

///|
test "snake_case OS_OBJECT retain family and C-string vs raw UInt8* free-fn returns" {
  let ir : HeaderIr = {
    classes: [],
    functions: [
      {
        name: "nw_endpoint_create_host",
        framework: "Network",
        return_ty: {
          spelling: "nw_endpoint_t",
          encode: "@",
          nullability: Some("nullable"),
        },
        args: [
          {
            name: "hostname",
            ty: { spelling: "const char *", encode: "r*", nullability: None, },
          },
          {
            name: "port",
            ty: { spelling: "const char *", encode: "r*", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "nw_endpoint_get_hostname",
        framework: "Network",
        return_ty: {
          spelling: "const char *",
          encode: "r*",
          nullability: Some("nullable"),
        },
        args: [
          {
            name: "endpoint",
            ty: { spelling: "nw_endpoint_t", encode: "@", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "nw_endpoint_copy_port_string",
        framework: "Network",
        return_ty: {
          spelling: "char *",
          encode: "*",
          nullability: Some("nullable"),
        },
        args: [
          {
            name: "endpoint",
            ty: { spelling: "nw_endpoint_t", encode: "@", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "SCErrorString",
        framework: "SystemConfiguration",
        return_ty: {
          spelling: "const char *",
          encode: "r*",
          nullability: None,
        },
        args: [
          {
            name: "status",
            ty: { spelling: "int", encode: "i", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CFDataGetBytePtr",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "const UInt8 *",
          encode: "r*",
          nullability: None,
        },
        args: [
          {
            name: "theData",
            ty: {
              spelling: "CFDataRef",
              encode: "^{__CFData=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "nw.generated.m").unwrap()
  inspect(out.skips.length(), content="0")
  inspect(
    out.c.contains(
      "return objc2_wrap_returned(nw_endpoint_create_host(hostname, port), OBJC2_FAMILY_NEW);",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "return objc2_cstr_to_bytes((const char *)nw_endpoint_get_hostname(objc2_unwrap(endpoint)));",
    ),
    content="true",
  )
  inspect(
    out.c.contains("void *objc2_cstr_to_bytes_free(char *utf8);"),
    content="true",
  )
  inspect(
    out.c.contains(
      "return objc2_cstr_to_bytes_free((char *)nw_endpoint_copy_port_string(objc2_unwrap(endpoint)));",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "return objc2_cstr_to_bytes((const char *)SCErrorString(status));",
    ),
    content="true",
  )
  // C-string results are `String`.
  inspect(
    out.mbt.contains("pub fn sc_error_string(status : Int32) -> String {"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "@Objc2Runtime.utf8_to_string(objc2_ffi_sc_error_string(status))",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub extern \"C\" fn cf_data_get_byte_ptr(the_data : @Objc2Runtime.CFData) -> @Objc2Runtime.Ptr = \"CFDataGetBytePtr\"",
    ),
    content="true",
  )
}

///|
test "MainThreadOnly trait impl and new_on_main / alloc_on_main emitted for main-thread classes" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSResponder",
        super_name: Some("NSObject"),
        framework: "AppKit",
        methods: [
          {
            class_method: true,
            selector: "new",
            return_ty: {
              spelling: "instancetype",
              encode: "@",
              nullability: None,
            },
            args: [],
          },
        ],
      },
      {
        name: "NSCustomControl",
        super_name: Some("NSResponder"),
        framework: "AppKit",
        methods: [
          {
            class_method: true,
            selector: "new",
            return_ty: {
              spelling: "instancetype",
              encode: "@",
              nullability: None,
            },
            args: [],
          },
        ],
      },
      {
        name: "PlainWorker",
        super_name: Some("NSObject"),
        framework: "AppKit",
        methods: [
          {
            class_method: true,
            selector: "new",
            return_ty: {
              spelling: "instancetype",
              encode: "@",
              nullability: None,
            },
            args: [],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "x.c").unwrap()
  inspect(
    out.mbt.contains(
      "pub impl @Objc2Runtime.MainThreadOnly for NSResponder with mtm(_self)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSResponder::new_on_main(mtm : @Objc2Runtime.MainThreadMarker) -> NSResponder",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub impl @Objc2Runtime.MainThreadOnly for NSCustomControl with mtm(_self)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn NSCustomControl::alloc_on_main(mtm : @Objc2Runtime.MainThreadMarker) -> NSCustomControl",
    ),
    content="true",
  )
  inspect(out.mbt.contains("MainThreadOnly for PlainWorker"), content="false")
}

///|
test "options case names drop the words shared with the group" {
  inspect(
    options_case_rest("NSWindowStyleMaskTitled", "NSWindowStyleMask"),
    content="Titled",
  )
  inspect(
    options_case_rest("kIOSurfaceLockReadOnly", "IOSurfaceLockOptions"),
    content="ReadOnly",
  )
  inspect(
    options_case_rest(
      "PHASESpatialPipelineFlagEarlyReflections", "PHASESpatialPipelineFlags",
    ),
    content="EarlyReflections",
  )
  inspect(
    options_case_rest(
      "CKQuerySubscriptionOptionsFiresOnce", "CKQuerySubscriptionOptions",
    ),
    content="FiresOnce",
  )
  inspect(
    options_case_rest("NSDataWritingAtomic", "NSDataWritingOptions"),
    content="Atomic",
  )
  inspect(
    options_case_rest(
      "CBCharacteristicPropertyRead", "CBCharacteristicProperties",
    ),
    content="Read",
  )
  inspect(
    camel_words("kIOSurfaceLock2D").join(" "),
    content="k IO Surface Lock2D",
  )
}

///|
test "value structs are named by their SDK owner and local inside it" {
  inspect(value_struct_owners("CGRect").join(" "), content="CoreFoundation")
  inspect(
    value_struct_owners("NSDirectionalEdgeInsets").join(" "),
    content="UIKit AppKit",
  )
  let text = "fn f(r : @CoreFoundation.CGRect, i : @UIKit.NSDirectionalEdgeInsets, n : @Foundation.NSRange) -> Unit"
  inspect(
    localize_pkg_refs("AppKit", text),
    content="fn f(r : @CoreFoundation.CGRect, i : NSDirectionalEdgeInsets, n : @Foundation.NSRange) -> Unit",
  )
  inspect(
    localize_pkg_refs("Foundation", text),
    content="fn f(r : @CoreFoundation.CGRect, i : @UIKit.NSDirectionalEdgeInsets, n : NSRange) -> Unit",
  )
  inspect(
    localize_pkg_refs("Metal", "@MetalKit.MTKView @Metal.MTLSize"),
    content="@MetalKit.MTKView MTLSize",
  )
}

///|
test "dispatch_queue_t / dispatch_data_t are the Dispatch handles when nameable" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "Worker",
        super_name: None,
        framework: "",
        methods: [
          {
            class_method: false,
            selector: "underlyingQueue",
            return_ty: {
              spelling: "NSObject<OS_dispatch_queue> *",
              encode: "@",
              nullability: Some("nullable"),
            },
            args: [],
          },
        ],
      },
    ],
    functions: [
      {
        name: "conn_set_queue",
        framework: "Test",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "queue",
            ty: {
              spelling: "dispatch_queue_t _Nonnull",
              encode: "@",
              nullability: Some("nonnull"),
            },
          },
          {
            name: "content",
            ty: {
              spelling: "dispatch_data_t",
              encode: "@",
              nullability: Some("nullable"),
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  add_dispatch_externals(cfg, "Test")
  let out = emit_with_config(ir, "x.c", cfg).unwrap()
  inspect(out.mbt.contains("queue : @Dispatch.DispatchQueue,"), content="true")
  inspect(out.mbt.contains("content : @Dispatch.DispatchData?"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn Worker::underlying_queue(self : Worker) -> @Dispatch.DispatchQueue? {",
    ),
    content="true",
  )
  // Dispatch itself (and the runtime below it) cannot import Dispatch.
  let own = TranslationConfig::empty()
  add_dispatch_externals(own, "Dispatch")
  inspect(own.is_external("DispatchQueue"), content="false")
}

///|
test "A1 tighter is_cf_ref_type: non-opaque structs, ^^, ^*, ^[, void * getters become Ptr; CF refs & containers keep CFType" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSObject",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            selector: "addObserver:forKeyPath:options:context:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "observer",
                ty: {
                  spelling: "NSObject *",
                  encode: "@",
                  nullability: Some("nonnull"),
                },
              },
              {
                name: "keyPath",
                ty: {
                  spelling: "NSString *",
                  encode: "@",
                  nullability: Some("nonnull"),
                },
              },
              {
                name: "options",
                ty: { spelling: "NSUInteger", encode: "Q", nullability: None, },
              },
              {
                name: "context",
                ty: {
                  spelling: "void * _Nullable",
                  encode: "^v",
                  nullability: Some("nullable"),
                },
              },
            ],
          },
          {
            selector: "observeValueForKeyPath:ofObject:change:context:",
            class_method: false,
            return_ty: { spelling: "void", encode: "v", nullability: None, },
            args: [
              {
                name: "keyPath",
                ty: {
                  spelling: "NSString * _Nullable",
                  encode: "@",
                  nullability: Some("nullable"),
                },
              },
              {
                name: "object",
                ty: {
                  spelling: "id _Nullable",
                  encode: "@",
                  nullability: Some("nullable"),
                },
              },
              {
                name: "change",
                ty: {
                  spelling: "NSDictionary * _Nullable",
                  encode: "@",
                  nullability: Some("nullable"),
                },
              },
              {
                name: "context",
                ty: {
                  spelling: "void * _Nullable",
                  encode: "^v",
                  nullability: Some("nullable"),
                },
              },
            ],
          },
        ],
      },
    ],
    functions: [
      {
        name: "UIApplicationMain",
        framework: "UIKit",
        return_ty: { spelling: "int", encode: "i", nullability: None, },
        args: [
          {
            name: "argc",
            ty: { spelling: "int", encode: "i", nullability: None, },
          },
          {
            name: "argv",
            ty: {
              spelling: "char * _Nullable * _Nonnull",
              encode: "^*",
              nullability: Some("nonnull"),
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGBitmapContextGetData",
        framework: "CoreGraphics",
        return_ty: {
          spelling: "void * _Nullable",
          encode: "^v",
          nullability: Some("nullable"),
        },
        args: [
          {
            name: "ctx",
            ty: {
              spelling: "CGContextRef",
              encode: "^{CGContext=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CGColorGetComponents",
        framework: "CoreGraphics",
        return_ty: {
          spelling: "const double * _Nullable",
          encode: "r^d",
          nullability: Some("nullable"),
        },
        args: [
          {
            name: "color",
            ty: {
              spelling: "CGColorRef",
              encode: "^{CGColor=}",
              nullability: None,
            },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CTParagraphStyleCreate",
        framework: "CoreText",
        return_ty: {
          spelling: "CTParagraphStyleRef",
          encode: "^{__CTParagraphStyle=}",
          nullability: None,
        },
        args: [
          {
            name: "settings",
            ty: {
              spelling: "const CTParagraphStyleSetting *",
              encode: "r^{CTParagraphStyleSetting=IQ^v}",
              nullability: None,
            },
          },
          {
            name: "settingCount",
            ty: { spelling: "CFIndex", encode: "q", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "MatrixUpload",
        framework: "Test",
        return_ty: { spelling: "void", encode: "v", nullability: None, },
        args: [
          {
            name: "arr",
            ty: { spelling: "int (*)[4]", encode: "^[4i]", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "CFArrayGetValueAtIndex",
        framework: "CoreFoundation",
        return_ty: {
          spelling: "const void *",
          encode: "r^v",
          nullability: None,
        },
        args: [
          {
            name: "theArray",
            ty: {
              spelling: "CFArrayRef",
              encode: "^{__CFArray=}",
              nullability: None,
            },
          },
          {
            name: "idx",
            ty: { spelling: "CFIndex", encode: "q", nullability: None, },
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
  let out = emit(ir, "a1.generated.m").unwrap()
  let ui_line = out.mbt
    .split("\n")
    .find_first(fn(l) { l.contains("ui_application_main(") })
    .unwrap()
    .to_owned()
  inspect(
    ui_line,
    content="pub extern \"C\" fn ui_application_main(argc : Int32, argv : @Objc2Runtime.Ptr) -> Int32 = \"objc2_UIApplicationMain\"",
  )
  inspect(
    out.mbt.contains(
      "cg_bitmap_context_get_data(ctx : @Objc2Runtime.CGContext) -> @Objc2Runtime.Ptr",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "cg_color_get_components(color : @Objc2Runtime.CGColor) -> @Objc2Runtime.Ptr",
    ),
    content="true",
  )
  inspect(out.mbt.contains("settings : @Objc2Runtime.Ptr"), content="true")
  inspect(out.mbt.contains("arr : @Objc2Runtime.Ptr"), content="true")
  inspect(
    out.mbt.contains(
      "cf_array_get_value_at_index(the_array : @Objc2Runtime.CFArray, idx : Int64) -> CFType",
    ),
    content="true",
  )
  let add_line = out.mbt
    .split("\n")
    .find_first(fn(l) { l.contains("pub fn NSObject::add_observer") })
    .unwrap()
    .to_owned()
  inspect(add_line.contains("context : @Objc2Runtime.Ptr"), content="true")
  let obs_line = out.mbt
    .split("\n")
    .find_first(fn(l) {
      l.contains("pub fn NSObject::observe_value_for_key_path")
    })
    .unwrap()
    .to_owned()
  inspect(obs_line.contains("context : @Objc2Runtime.Ptr"), content="true")
  inspect(out.mbt.contains("[S : @Objc2Runtime.IsCFType]"), content="false")
}

///|
test "ABI/perf codegen: STRET, no FPRET, OBJC2_CLAIM_ARV, OBJC2_SEL, objc2_BOOL" {
  let hdr =
    #|typedef struct MyRect { double x; double y; double w; double h; } MyRect;
    #|@interface AbiBench
    #|- (MyRect)rectForKey:(id)k flag:(_Bool)f;
    #|- (double)doubleForKey:(id)k flag:(_Bool)f extra:(double)e;
    #|- (id)otherForKey:(id)k flag:(_Bool)f extra:(double)e;
    #|- (id)copyForKey:(id)k flag:(_Bool)f extra:(double)e;
    #|@end
  let ir = parse_header("AbiBench.h", hdr).unwrap()
  let out = ir.emit("abi_bench.generated.m").unwrap()
  // P0-1: >16B struct returns go through OBJC2_SEND_STRUCT (x86_64 stret + nil zero)
  inspect(
    out.c.contains("OBJC2_SEND_STRUCT(objc2_struct_MyRect, Send,"),
    content="true",
  )
  // P0-6: ARM64 OBJC2_SEND_STRUCT also nil-checks & zeroes sret buffer.
  inspect(
    out.c.contains(
      "#else\n#define OBJC2_SEND_STRUCT(RetTy, SendFnTy, recv, ...) ({ void *_objc2_r_ = (void *)(recv); RetTy _objc2_out_; if (!_objc2_r_) { __builtin_memset(&_objc2_out_, 0, sizeof(_objc2_out_)); } else { _objc2_out_ = ((SendFnTy)objc_msgSend)(_objc2_r_, __VA_ARGS__); } _objc2_out_; })\n#endif",
    ),
    content="true",
  )
  // P0-2: OBJC2_MSGSEND_FPRET is completely removed
  inspect(out.c.contains("OBJC2_MSGSEND_FPRET"), content="false")
  inspect(out.c.contains("objc_msgSend_fpret"), content="false")
  // P0-3: objc2_BOOL follows __OBJC_BOOL_IS_BOOL
  inspect(out.c.contains("#if defined(__OBJC_BOOL_IS_BOOL)"), content="true")
  // P1-1: Other family claims autoreleased return via OBJC2_CLAIM_ARV + objc2_wrap_claimed,
  // while Copy family (+1) keeps objc2_wrap_returned(..., OBJC2_FAMILY_COPY).
  inspect(out.c.contains("objc2_wrap_claimed(OBJC2_CLAIM_ARV("), content="true")
  inspect(out.c.contains("OBJC2_FAMILY_COPY"), content="true")
  // P1-3: Valid selectors emit OBJC2_SEL (@selector in __OBJC__)
  inspect(
    out.c.contains("OBJC2_SEL(\"rectForKey:flag:\", rectForKey:flag:)"),
    content="true",
  )
}

///|
test "render_target_moon_pkg preserves multi-line native-stub lists" {
  let existing =
    #|// IOSurface.
    #|
    #|supported_targets = "native"
    #|
    #|options(
    #|  "native-stub": [
    #|    "iosurface.generated.m",
    #|    "iosurface_keys.c",
    #|    "iosurface_pixels.c",
    #|  ],
    #|)
  let rendered = render_target_moon_pkg(
    "IOSurface",
    existing,
    "iosurface.generated.m",
    ["Objc2Runtime"],
  )
  inspect(
    rendered.contains(
      "\"native-stub\": [ \"iosurface.generated.m\", \"iosurface_keys.c\", \"iosurface_pixels.c\" ],",
    ),
    content="true",
  )
}
