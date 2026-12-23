///|
/// M0 wbtests for `emit_blood` (design §5.1): hand-built HeaderIr fixtures
/// shaped like NSString methods. No Blood toolchain involved — these pin
/// the emitter's text contract (selector verbatim, family ownership,
/// nullability placement, block/struct decode, manifest invariant).

///|
fn bt(spelling : String, encode : String, nullability : String?) -> TypeIr {
  { spelling, encode, nullability, }
}

///|
fn bns() -> TypeIr {
  bt("NSString *", "@", Some("nonnull"))
}

///|
fn bns_range() -> TypeIr {
  bt("NSRange", "{_NSRange=QQ}", None)
}

///|
fn blood_fixture_ir() -> HeaderIr {
  {
    classes: [
      {
        name: "NSData",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "bytes",
            return_ty: bt("const void *", "^v", None),
            args: [],
          },
        ],
      },
      {
        name: "NSDictionary",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "count",
            return_ty: bt("NSUInteger", "Q", None),
            args: [],
          },
        ],
      },
      {
        name: "NSObject",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "description",
            return_ty: bns(),
            args: [],
          },
          {
            class_method: false,
            selector: "hash",
            return_ty: bt("NSUInteger", "Q", None),
            args: [],
          },
        ],
      },
      {
        name: "NSString",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "length",
            return_ty: bt("NSUInteger", "Q", None),
            args: [],
          },
          {
            class_method: false,
            selector: "characterAtIndex:",
            return_ty: bt("unichar", "S", None),
            args: [{ name: "index", ty: bt("NSUInteger", "Q", None), }],
          },
          {
            class_method: false,
            selector: "UTF8String",
            return_ty: bt("const char *", "*", Some("nonnull")),
            args: [],
          },
          {
            class_method: false,
            selector: "floatValue",
            return_ty: bt("float", "f", None),
            args: [],
          },
          {
            class_method: false,
            selector: "initWithString:",
            return_ty: bt("instancetype", "@", None),
            args: [{ name: "aString", ty: bns(), }],
          },
          {
            class_method: true,
            selector: "stringWithString:",
            return_ty: bns(),
            args: [{ name: "string", ty: bns(), }],
          },
          {
            class_method: false,
            selector: "copy",
            return_ty: bt("instancetype", "@", Some("nonnull")),
            args: [],
          },
          {
            class_method: false,
            selector: "rangeOfString:",
            return_ty: bns_range(),
            args: [{ name: "searchString", ty: bns(), }],
          },
          {
            class_method: false,
            selector: "substringWithRange:",
            return_ty: bns(),
            args: [{ name: "range", ty: bns_range(), }],
          },
          {
            class_method: false,
            selector: "getCharacters:range:",
            return_ty: bt("void", "v", None),
            args: [
              { name: "buffer", ty: bt("unichar *", "^S", None), },
              { name: "range", ty: bns_range(), },
            ],
          },
          {
            class_method: false,
            selector: "getLineStart:end:contentsEnd:forRange:",
            return_ty: bt("void", "v", None),
            args: [
              { name: "startPtr", ty: bt("NSUInteger *", "^Q", None), },
              { name: "end", ty: bt("NSUInteger *", "^Q", None), },
              { name: "contentsEnd", ty: bt("NSUInteger *", "^Q", None), },
              { name: "forRange", ty: bns_range(), },
            ],
          },
          {
            class_method: false,
            selector: "dataUsingEncoding:allowLossyConversion:",
            return_ty: bt("NSData *", "@", Some("nullable")),
            args: [
              { name: "encoding", ty: bt("NSStringEncoding", "Q", None), },
              { name: "lossy", ty: bt("BOOL", "B", None), },
            ],
          },
          {
            class_method: false,
            selector: "propertyListFromStringsFileFormat",
            return_ty: bt("NSDictionary *", "@", None),
            args: [],
          },
          {
            class_method: false,
            selector: "enumerateLinesUsingBlock:",
            return_ty: bt("void", "v", None),
            args: [
              {
                name: "block",
                ty: bt(
                  "void (^)(NSString *, BOOL *)",
                  "@?\tv\t@\tNSString *\t^B\tBOOL *",
                  None,
                ),
              },
            ],
          },
          {
            class_method: false,
            selector: "writeToFile:atomically:encoding:error:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "path", ty: bns(), },
              { name: "useAuxiliaryFile", ty: bt("BOOL", "B", None), },
              { name: "enc", ty: bt("NSStringEncoding", "Q", None), },
              { name: "error", ty: bt("NSError **", "^@", Some("nullable")), },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [
      {
        name: "NSUTF8_STRING_ENCODING",
        value: 4L,
        framework: "Foundation",
        encode: "Q",
        group: "NSStringEncoding",
        options: false,
        text: "",
      },
      {
        name: "NSMaxValue",
        value: -1L,
        framework: "Foundation",
        encode: "",
        group: "",
        options: false,
        text: "",
      },
    ],
    docs: Map([]),
  }
}

///|
fn blood_fixture_out() -> EmittedBlood {
  let ir = blood_fixture_ir()
  ir
  .emit_blood_with_config(
    "foundation.generated.m",
    TranslationConfig::empty(),
    BloodOptions::new("foundation", "Foundation"),
  )
  .unwrap()
}

///|
test "blood NSString slice: selectors verbatim, ops mirrored" {
  let out = blood_fixture_out()
  // Acronym selector round-trips exactly (no snake reconstruction).
  inspect(out.blood.contains("@objc(\"UTF8String\")"), content="true")
  inspect(out.blood.contains("fn nsstring_utf8_string("), content="true")
  inspect(out.blood.contains("@objc(\"characterAtIndex:\")"), content="true")
  inspect(
    out.blood.contains(
      "fn nsstring_length(obj: objc.Id<objc.NsString>) -> u64;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn nsstring_character_at_index(obj: objc.Id<objc.NsString>, index: u64) -> u16;",
    ),
    content="true",
  )
  // UTF8String return override -> CStr (phase-1 spec.json behaviour).
  inspect(
    out.blood.contains(
      "fn nsstring_utf8_string(obj: objc.Id<objc.NsString>) -> std.ffi.CStr;",
    ),
    content="true",
  )
  // float encode -> f32 by design §4.2 (phase-1 copied MoonBit Double -> f64;
  // documented delta, pinned here so the choice is explicit).
  inspect(
    out.blood.contains(
      "fn nsstring_float_value(obj: objc.Id<objc.NsString>) -> f32;",
    ),
    content="true",
  )
}

///|
test "blood NSString slice: ARC families Id vs Retained" {
  let out = blood_fixture_out()
  inspect(
    out.blood.contains(
      "fn nsstring_init_with_string(obj: objc.Id<objc.NsString>, aString: objc.Id<objc.NsString>) -> objc.Retained<objc.NsString>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn nsstring_string_with_string(cls: objc.ObjcClass, string: objc.Id<objc.NsString>) -> objc.Id<objc.NsString>;",
    ),
    content="true",
  )
  // copy family is +1 (design §4.4 fix vs phase-1 fall-through to Id).
  inspect(
    out.blood.contains(
      "fn nsstring_copy(obj: objc.Id<objc.NsString>) -> objc.Retained<objc.NsString>;",
    ),
    content="true",
  )
}

///|
test "blood NSString slice: structs by value, ptr buffers, mut outs" {
  let out = blood_fixture_out()
  inspect(out.blood.contains("pub struct NsRange {"), content="true")
  inspect(out.blood.contains("pub location: u64"), content="true")
  inspect(out.blood.contains("pub length: u64"), content="true")
  inspect(
    out.blood.contains(
      "fn nsstring_range_of_string(obj: objc.Id<objc.NsString>, searchString: objc.Id<objc.NsString>) -> NsRange;",
    ),
    content="true",
  )
  inspect(out.blood.contains("move range: NsRange"), content="true")
  inspect(out.blood.contains("@ptr buffer: [u8]"), content="true")
  inspect(out.blood.contains("mut startPtr: u64"), content="true")
  inspect(out.blood.contains("mut contentsEnd: u64"), content="true")
}

///|
test "blood NSString slice: nullability, enum wrapper, markers, inheritance" {
  let out = blood_fixture_out()
  inspect(
    out.blood.contains("encoding: NSStringEncoding, lossy: bool"),
    content="true",
  )
  inspect(
    out.blood.contains("-> Option<objc.Id<objc.NsData>>;"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub const NSUTF8_STRING_ENCODING: NSStringEncoding = NSStringEncoding { raw: 4u64 }",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("pub const NSMaxValue: i64 = -1i64"),
    content="true",
  )
  inspect(out.blood.contains("pub struct NsDictionary {}"), content="true")
  inspect(
    out.blood.contains(
      "fn nsstring_property_list_from_strings_file_format(obj: objc.Id<objc.NsString>) -> Option<objc.Id<NsDictionary>>;",
    ),
    content="true",
  )
  // Inherited NSObject ops re-emitted on NSString (design §4.9).
  inspect(out.blood.contains("fn nsstring_description("), content="true")
  inspect(out.blood.contains("fn nsobject_description("), content="true")
  inspect(out.blood.contains("fn nsstring_hash("), content="true")
}

///|
test "blood NSString slice: block decode + maker, raise skip" {
  let out = blood_fixture_out()
  inspect(
    out.blood.contains(
      "objc.ObjcBlock<fn(objc.Id<objc.NsString>, mut bool) -> ()>",
    ),
    content="true",
  )
  inspect(out.blood.contains("pub extern service BlockMkGen {"), content="true")
  inspect(out.blood.contains("@objc_block(\"repeatable\")"), content="true")
  // Raise method skipped whole (v1, design §4.7-A): no op, skip recorded.
  inspect(
    out.blood.contains("nsstring_write_to_file_atomically_encoding_error"),
    content="false",
  )
  let mut found_raise = false
  for s in out.skips {
    if s.contains("writeToFile:atomically:encoding:error:") &&
      s.contains("raise CocoaError: guarded trampoline phase-2") {
      found_raise = true
    }
  }
  inspect(found_raise, content="true")
  inspect(out.blood.contains("fails"), content="false")
  inspect(out.coverage.contains("raise CocoaError"), content="true")
}

///|
test "blood manifest invariant + sorted symbols" {
  let out = blood_fixture_out()
  let sels = [
    "NSString", "NSObject", "length", "UTF8String", "characterAtIndex:", "initWithString:",
    "copy", "rangeOfString:", "enumerateLinesUsingBlock:", "_Block_copy",
  ]
  for sel in sels {
    inspect(out.manifest.contains("\"\{sel}\""), content="true")
  }
  // Skipped raise selector must NOT be in the manifest.
  inspect(
    out.manifest.contains("writeToFile:atomically:encoding:error:"),
    content="false",
  )
  // Sorted: "UTF8String" (U=0x55) sorts before "length" (l=0x6c).
  match (out.manifest.find("\"UTF8String\""), out.manifest.find("\"length\"")) {
    (Some(a), Some(b)) => inspect(a < b, content="true")
    _ => inspect(false, content="true")
  }
}

///|
test "blood config: skip drops op, rename changes op name only" {
  let ir = blood_fixture_ir()
  let cfg = TranslationConfig::empty()
  cfg.method_skipped.set("NSString\tlength", true)
  let opts = BloodOptions::new("foundation", "Foundation")
  opts.renamed_ops.set("NSString\tcharacterAtIndex:", "charAt")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  inspect(out.blood.contains("fn nsstring_length("), content="false")
  inspect(out.blood.contains("@objc(\"length\")"), content="false")
  // Renamed op name, verbatim selector.
  inspect(out.blood.contains("fn nsstring_char_at("), content="true")
  inspect(out.blood.contains("@objc(\"characterAtIndex:\")"), content="true")
}

///|
test "blood schemas: BLOOD_SCHEMA independent of EMIT_SCHEMA" {
  inspect(BLOOD_SCHEMA != EMIT_SCHEMA, content="true")
  inspect(
    blood_stamp_path("Foundation"),
    content="_cache/emit-stamps/Foundation.blood-stamp",
  )
  inspect(IR_CACHE_SCHEMA, content="hir34")
}
