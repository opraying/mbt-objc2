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
  // Raise method: this fixture has no NSError class, so the guarded
  // trampoline SKIPs with the same-package reason (no op, no wrapper).
  inspect(
    out.blood.contains("nsstring_write_to_file_atomically_encoding_error"),
    content="false",
  )
  let mut found_raise = false
  for s in out.skips {
    if s.contains("writeToFile:atomically:encoding:error:") &&
      s.contains(
        "raise: trampoline needs GenNSString/GenNSError in same package",
      ) {
      found_raise = true
    }
  }
  inspect(found_raise, content="true")
  inspect(out.blood.contains("fails"), content="false")
  inspect(
    out.coverage.contains(
      "raise: trampoline needs GenNSString/GenNSError in same package",
    ),
    content="true",
  )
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
  // blood3: pack-bridge emission shape (blood2 raise trampolines,
  // blood1 M0 scaffold).
  inspect(BLOOD_SCHEMA, content="blood3")
  inspect(
    blood_stamp_path("Foundation"),
    content="_cache/emit-stamps/Foundation.blood-stamp",
  )
  inspect(IR_CACHE_SCHEMA, content="hir34")
}

///|
/// Raise-trampoline fixture: NSString + NSError in one package (the
/// same-package prerequisite), an `alloc` for guarded init, an
/// availability-only method (avail doc, no `NSError **`), an
/// unconfirmable selector, a multi-`Id` raise, and a subclass that
/// inherits the raises.
fn blood_raise_fixture_ir() -> HeaderIr {
  let err_ty = bt("NSError **", "^@", Some("nullable"))
  {
    classes: [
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
        ],
      },
      {
        name: "NSError",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "domain",
            return_ty: bns(),
            args: [],
          },
          {
            class_method: false,
            selector: "localizedDescription",
            return_ty: bns(),
            args: [],
          },
          {
            class_method: false,
            selector: "code",
            return_ty: bt("NSInteger", "q", None),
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
            class_method: true,
            selector: "alloc",
            return_ty: bt("instancetype", "@", Some("nonnull")),
            args: [],
          },
          {
            class_method: true,
            selector: "stringWithContentsOfFile:encoding:error:",
            return_ty: bns(),
            args: [
              { name: "path", ty: bns(), },
              { name: "enc", ty: bt("NSStringEncoding", "Q", None), },
              { name: "error", ty: err_ty, },
            ],
          },
          {
            class_method: false,
            selector: "initWithContentsOfFile:usedEncoding:error:",
            return_ty: bt("instancetype", "@", None),
            args: [
              { name: "path", ty: bns(), },
              {
                name: "usedEncoding",
                ty: bt("NSStringEncoding *", "^Q", None),
              },
              { name: "error", ty: err_ty, },
            ],
          },
          {
            class_method: true,
            selector: "recentlyAddedString:",
            return_ty: bns(),
            args: [{ name: "path", ty: bns(), }],
          },
          {
            class_method: true,
            selector: "mysteryThing:",
            return_ty: bns(),
            args: [{ name: "path", ty: bns(), }, { name: "error", ty: err_ty, }],
          },
          {
            class_method: true,
            selector: "combine:with:error:",
            return_ty: bns(),
            args: [
              { name: "a", ty: bns(), },
              { name: "b", ty: bns(), },
              { name: "error", ty: err_ty, },
            ],
          },
        ],
      },
      {
        name: "NSMutableString",
        super_name: Some("NSString"),
        framework: "Foundation",
        methods: [],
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
    ],
    docs: Map([
      ("avail:method:NSString +recentlyAddedString:", "macos=150000,0,0"),
    ]),
  }
}

///|
fn blood_raise_fixture_out() -> EmittedBlood {
  blood_raise_fixture_ir()
  .emit_blood_with_config(
    "foundation.generated.m",
    TranslationConfig::empty(),
    BloodOptions::new("foundation", "Foundation"),
  )
  .unwrap()
}

///|
test "blood raise factory: plain op, cb, ctx, guarded body and wrapper" {
  let out = blood_raise_fixture_out()
  // Plain op in GenNSString: trailing mut RaiseErrSlot, Option<Id> return.
  inspect(
    out.blood.contains(
      "fn nsstring_string_with_contents_of_file_encoding_plain(cls: objc.ObjcClass, path: objc.Id<objc.NsString>, enc: NSStringEncoding, mut error_slot: RaiseErrSlot) -> Option<objc.Id<objc.NsString>>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "@objc(\"stringWithContentsOfFile:encoding:error:\")\n    fn nsstring_string_with_contents_of_file_encoding_plain(",
    ),
    content="true",
  )
  // Callback accessor + shared support types, deduped in one package.
  inspect(
    out.blood.contains(
      "@c_symbol(\"blood_foundation_nsstring_string_with_contents_of_file_encoding\")\n    fn nsstring_string_with_contents_of_file_encoding_cb() -> std.ffi.CFn<fn(Option<std.ffi.Ptr<u8>>) -> ()>;",
    ),
    content="true",
  )
  inspect(out.blood.contains("pub struct RaiseErrSlot {"), content="true")
  inspect(out.blood.contains("pub extern service RaiseHeap {"), content="true")
  inspect(out.blood.contains("pub extern service RaiseMem {"), content="true")
  // Ctx struct + guarded @c_fn body.
  inspect(
    out.blood.contains(
      "pub struct NsstringStringWithContentsOfFileEncodingCtx {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "@c_fn(\"blood_foundation_nsstring_string_with_contents_of_file_encoding\")",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let result = GenNSString.nsstring_string_with_contents_of_file_encoding_plain(cls, path, enc, mut err_slot)",
    ),
    content="true",
  )
  // Wrapper: no receiver, fails Exception, NSError translated.
  inspect(
    out.blood.contains(
      "pub fn nsstring_string_with_contents_of_file_encoding(path: objc.Id<objc.NsString>, enc: NSStringEncoding) -> objc.Id<objc.NsString> needs { GenNSString, RaiseHeap, RaiseMem, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, GenNSError, std.Unsafe } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "objc.try_c_fn(GenNSString.nsstring_string_with_contents_of_file_encoding_cb(), at.raw())?",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("let dom = GenNSError.nserror_domain(err_id)"),
    content="true",
  )
  inspect(
    out.blood.contains("fail objc.Exception { name: ename, reason }"),
    content="true",
  )
  inspect(out.coverage.contains("emitted-guarded"), content="true")
  // Manifest: body symbol + C helpers + verbatim selector.
  for
    sym in [
      "blood_foundation_nsstring_string_with_contents_of_file_encoding", "posix_memalign",
      "free", "memcpy", "domain", "localizedDescription", "stringWithContentsOfFile:encoding:error:",
    ] {
    inspect(out.manifest.contains("\"\{sym}\""), content="true")
  }
}

///|
test "blood raise init: alloc outside guard, placeholder forgotten on failure" {
  let out = blood_raise_fixture_out()
  inspect(
    out.blood.contains(
      "fn nsstring_init_with_contents_of_file_used_encoding_plain(obj: objc.Id<objc.NsString>, path: objc.Id<objc.NsString>, mut usedEncoding: u64, mut error_slot: RaiseErrSlot) -> Option<objc.Id<objc.NsString>>;",
    ),
    content="true",
  )
  // Wrapper takes no receiver; alloc happens before the guarded call.
  inspect(
    out.blood.contains(
      "pub fn nsstring_init_with_contents_of_file_used_encoding(obj:",
    ),
    content="false",
  )
  inspect(
    out.blood.contains(
      "pub fn nsstring_init_with_contents_of_file_used_encoding(path: objc.Id<objc.NsString>, mut usedEncoding: u64) -> objc.Retained<objc.NsString> needs { GenNSString, RaiseHeap, RaiseMem, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, GenNSError, std.Unsafe, objc.ObjcArc } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let alloc_handle = GenNSString.nsstring_alloc(GenNSString.cls_nsstring())",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "w0: objc.Retained.raw_value<objc.NsString>(alloc_handle)",
    ),
    content="true",
  )
  // Thrown exception: placeholder released, never consumed as a result.
  inspect(
    out.blood.contains(
      "    if thrown is .Some(exc) {\n        objc.release<objc.NsString>(move alloc_handle)\n        fail exc\n    }",
    ),
    content="true",
  )
  // NSError failure: placeholder forgotten (not consumed), then fail.
  inspect(
    out.blood.contains(
      "    if c.error_raw != 0u64 {\n        objc.Retained.forget<objc.NsString>(move alloc_handle)\n        let err_id =",
    ),
    content="true",
  )
  // Body: receiver word guards reconstruction; usedEncoding ref-out
  // crosses in, is passed mut, and is written back to the ctx word.
  inspect(out.blood.contains("    if buf[0] != 0u64 {"), content="true")
  inspect(out.blood.contains("let usedEncoding: u64 = buf[2]"), content="true")
  inspect(out.blood.contains("buf[2] = usedEncoding"), content="true")
  inspect(out.blood.contains("usedEncoding = c.w2"), content="true")
  // Success: placeholder forgotten, result word returned as Retained.
  inspect(
    out.blood.contains(
      "    objc.Retained.forget<objc.NsString>(move alloc_handle)\n    objc.Retained.from_raw_unchecked<objc.NsString>(c.result_raw)",
    ),
    content="true",
  )
}

///|
test "blood raise os-only demotion: avail-only method emits as plain op" {
  let out = blood_raise_fixture_out()
  // No `NSError **` in IR => plain op, even though the avail doc marks
  // it newer than the floor (the MoonBit form would raise for OS only).
  inspect(
    out.blood.contains(
      "@objc(\"recentlyAddedString:\")\n    fn nsstring_recently_added_string(cls: objc.ObjcClass, path: objc.Id<objc.NsString>) -> objc.Id<objc.NsString>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("nsstring_recently_added_string_plain"),
    content="false",
  )
  inspect(
    out.blood.contains("pub fn nsstring_recently_added_string("),
    content="false",
  )
  // Inherited plain ops still emit on subclasses (only raises skip).
  inspect(
    out.blood.contains("fn nsmutablestring_recently_added_string("),
    content="true",
  )
}

///|
test "blood raise skips: unconfirmed selector, multi-Id, inherited" {
  let out = blood_raise_fixture_out()
  let mut found_unconfirmed = false
  let mut found_multi = false
  let mut found_inherited = false
  for s in out.skips {
    if s.contains("mysteryThing:") &&
      s.contains("raise: selector unconfirmed (colon count != arg count)") {
      found_unconfirmed = true
    }
    if s.contains("combine:with:error:") &&
      s.contains("raise: multiple Id params - body lowering refused (probed)") {
      found_multi = true
    }
    if s.contains("NSMutableString stringWithContentsOfFile:encoding:error:") &&
      s.contains("raise: inherited trampoline not duplicated per subclass") {
      found_inherited = true
    }
  }
  inspect(found_unconfirmed, content="true")
  inspect(found_multi, content="true")
  inspect(found_inherited, content="true")
  // No plain op / wrapper is emitted for any of the skipped shapes.
  inspect(out.blood.contains("mystery_thing_plain"), content="false")
  inspect(
    out.blood.contains("nsstring_combine_with_error_plain"),
    content="false",
  )
  inspect(
    out.blood.contains(
      "nsmutablestring_string_with_contents_of_file_encoding_plain",
    ),
    content="false",
  )
  inspect(
    out.blood.contains(
      "nsmutablestring_init_with_contents_of_file_used_encoding_plain",
    ),
    content="false",
  )
}

///|
/// Pack-bridge fixture: NSStringEncoding tuple (a), applyTransform
/// analog (b), out-only completePath analog (c), unplaceable selector +
/// all-`Option<Id>` tuple skips (d), rotation-positive scan (e), and a
/// protocol-receiver bridge (f). Shapes mirror parsed Foundation IR.
fn blood_bridge_fixture_ir() -> HeaderIr {
  {
    classes: [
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
        ],
      },
      {
        name: "NSData",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "length",
            return_ty: bt("NSUInteger", "Q", None),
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
        name: "NSArray",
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
        name: "NSString",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: true,
            selector: "stringEncodingForData:encodingOptions:convertedString:usedLossyConversion:",
            return_ty: bt("NSStringEncoding", "Q", None),
            args: [
              { name: "data", ty: bt("NSData *", "@", Some("nonnull")), },
              {
                name: "encodingOptions",
                ty: bt("NSDictionary *", "@", Some("nullable")),
              },
              { name: "convertedString", ty: bt("NSString **", "^@", None), },
              { name: "usedLossyConversion", ty: bt("BOOL *", "^B", None), },
            ],
          },
          {
            class_method: false,
            selector: "completePathIntoString:caseSensitive:matchesIntoArray:filterTypes:",
            return_ty: bt("NSUInteger", "Q", None),
            args: [
              { name: "into", ty: bt("NSString **", "^@", None), },
              { name: "caseSensitive", ty: bt("BOOL", "B", None), },
              { name: "matchesIntoArray", ty: bt("NSArray **", "^@", None), },
              { name: "filterTypes", ty: bt("NSArray *", "@", None), },
            ],
          },
          {
            class_method: false,
            selector: "mysteryOut:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "path", ty: bns(), },
              { name: "out", ty: bt("NSString **", "^@", None), },
            ],
          },
          {
            class_method: false,
            selector: "fetchInto:",
            return_ty: bt("NSString *", "@", Some("nullable")),
            args: [{ name: "into", ty: bt("NSString **", "^@", None), }],
          },
          {
            class_method: false,
            selector: "scanIntoCount:into:",
            return_ty: bt("NSString *", "@", Some("nullable")),
            args: [
              { name: "count", ty: bt("NSUInteger *", "^Q", None), },
              { name: "into", ty: bt("NSString **", "^@", None), },
            ],
          },
        ],
      },
      {
        name: "NSMutableString",
        super_name: Some("NSString"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "applyTransform:reverse:range:updatedRange:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "transform", ty: bt("NSString *", "@", Some("nonnull")), },
              { name: "reverse", ty: bt("BOOL", "B", None), },
              { name: "range", ty: bns_range(), },
              {
                name: "updatedRange",
                ty: bt("NSRange *", "^{_NSRange=QQ}", None),
              },
            ],
          },
        ],
      },
      {
        name: "NSIndexSet",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "count",
            return_ty: bt("NSUInteger", "Q", None),
            args: [],
          },
          {
            class_method: false,
            selector: "getIndexes:maxCount:inIndexRange:",
            return_ty: bt("NSUInteger", "Q", None),
            args: [
              { name: "indexes", ty: bt("unsigned int *", "^I", None), },
              { name: "bufferSize", ty: bt("NSUInteger", "Q", None), },
              {
                name: "inIndexRange",
                ty: bt("NSRange *", "^{_NSRange=QQ}", None),
              },
            ],
          },
        ],
      },
      {
        name: "WidgetDelegate",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "widgetDidFinishInto:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "into", ty: bt("id<WidgetDelegate> **", "^@", None), },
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
        name: "NSASCII_STRING_ENCODING",
        value: 1L,
        framework: "Foundation",
        encode: "Q",
        group: "NSStringEncoding",
        options: false,
        text: "",
      },
    ],
    docs: Map([]),
  }
}

///|
fn blood_bridge_fixture_out() -> EmittedBlood {
  blood_bridge_fixture_ir()
  .emit_blood_with_config(
    "foundation.generated.m",
    TranslationConfig::empty(),
    BloodOptions::new("foundation", "Foundation"),
  )
  .unwrap()
}

///|
test "blood bridge NSStringEncoding tuple: wrapper, extern, C send, manifest" {
  let out = blood_bridge_fixture_out()
  // Wrapper: primary wrapper lane first, object lane Option<Id>,
  // scalar bool lane last; Option<Id> param crosses with move+forget.
  inspect(
    out.blood.contains(
      "pub fn nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion(data: objc.Id<objc.NsData>, move encodingOptions: Option<objc.Id<NsDictionary>>) -> (NSStringEncoding, Option<objc.Id<objc.NsString> >, bool) needs { GenNSStringBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let primary_raw = GenNSStringBridge.nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge(objc.Id.raw_value<objc.NsData>(data), match move encodingOptions { .Some(id) => { let r = objc.Id.raw_value<NsDictionary>(id); objc.Id.forget<NsDictionary>(move id); r }, .None => 0u64 }, mut out)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(NSStringEncoding.from_raw(primary_raw), if out.o0_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(out.o0_raw)) }, out.o1 != 0u64)",
    ),
    content="true",
  )
  // Extern op in the per-class bridge service; inherited wrapper on
  // NSMutableString points at the same defining-class C symbol.
  inspect(
    out.blood.contains(
      "fn nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge(data: u64, encodingOptions: u64, mut out: NsstringStringEncodingForDataEncodingOptionsConvertedStringUsedLossyConversionOut) -> u64 = \"blood_foundation_nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nsmutablestring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion(",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("pub extern service GenNSMutableStringBridge {"),
    content="true",
  )
  // bridge_out.m: header, typedef, locals, verbatim-selector send in
  // IR arg order, lane assigns, primary word return.
  inspect(
    out.bridge_out.contains("#import <Foundation/Foundation.h>"),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "typedef struct {\n  void *o0_raw;\n  uint64_t o1;\n} BloodNsstringStringEncodingForDataEncodingOptionsConvertedStringUsedLossyConversionOut;",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "NSStringEncoding ret_primary = [NSString stringEncodingForData:a_data encodingOptions:a_encodingOptions convertedString:&o0_local usedLossyConversion:&o1_local];",
    ),
    content="true",
  )
  inspect(out.bridge_out.contains("NSString *o0_local = nil;"), content="true")
  inspect(out.bridge_out.contains("BOOL o1_local = NO;"), content="true")
  inspect(
    out.bridge_out.contains("out->o0_raw = (__bridge void *)o0_local;"),
    content="true",
  )
  inspect(
    out.bridge_out.contains("out->o1 = o1_local ? 1u : 0u;"),
    content="true",
  )
  inspect(
    out.bridge_out.contains("return (uint64_t)ret_primary;"),
    content="true",
  )
  // Defining-class dedupe: exactly one C fn for the symbol despite the
  // inherited NSMutableString wrapper.
  let parts = out.bridge_out.split(
    "blood_foundation_nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge",
  )
  inspect(parts.count(), content="2")
  // Manifest: C symbol + macos Link c_sources wiring.
  inspect(
    out.manifest.contains(
      "\"blood_foundation_nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge\"",
    ),
    content="true",
  )
  inspect(
    out.manifest.contains("c_sources: [\"bridge_out.m\"]"),
    content="true",
  )
  inspect(out.manifest.contains("frameworks: [\"Foundation\"]"), content="true")
  inspect(
    out.coverage.contains("\"status\":\"emitted-bridge\""),
    content="true",
  )
  inspect(
    out.coverage.contains("\"status\":\"emitted-bridge-inherited\""),
    content="true",
  )
}

///|
test "blood bridge applyTransform: NSRange param words and range lane" {
  let out = blood_bridge_fixture_out()
  inspect(
    out.blood.contains(
      "pub fn nsmutablestring_apply_transform_reverse_range_updated_range(obj: objc.Id<NsMutableString>, transform: objc.Id<objc.NsString>, reverse: bool, move range: NsRange) -> (bool, NsRange) needs { GenNSMutableStringBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "GenNSMutableStringBridge.nsmutablestring_apply_transform_reverse_range_updated_range_bridge(objc.Id.raw_value<NsMutableString>(obj), objc.Id.raw_value<objc.NsString>(transform), if reverse { 1u64 } else { 0u64 }, range.location, range.length, mut out)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(primary_raw != 0u64, NsRange { location: out.o0_location, length: out.o0_length })",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "uint64_t blood_foundation_nsmutablestring_apply_transform_reverse_range_updated_range_bridge(void *obj, void *transform, uint64_t reverse, uint64_t range_location, uint64_t range_length, BloodNsmutablestringApplyTransformReverseRangeUpdatedRangeOut *out) {",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "NSRange a_range = NSMakeRange((NSUInteger)range_location, (NSUInteger)range_length);",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "BOOL ret_primary = [(NSMutableString *)obj applyTransform:a_transform reverse:a_reverse range:a_range updatedRange:&o0_local];",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains("return ret_primary ? 1u : 0u;"),
    content="true",
  )
}

///|
test "blood bridge out-only completePath: primary stays first (no rotation)" {
  let out = blood_bridge_fixture_out()
  inspect(
    out.blood.contains(
      "pub fn nsstring_complete_path_into_string_case_sensitive_matches_into_array_filter_types(obj: objc.Id<objc.NsString>, caseSensitive: bool, filterTypes: objc.Id<NsArray>) -> (u64, Option<objc.Id<objc.NsString> >, Option<objc.Id<NsArray> >) needs { GenNSStringBridge } {",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "[(NSString *)obj completePathIntoString:&o0_local caseSensitive:a_caseSensitive matchesIntoArray:&o1_local filterTypes:a_filterTypes]",
    ),
    content="true",
  )
  inspect(out.bridge_out.contains("NSUInteger ret_primary ="), content="true")
}

///|
test "blood bridge skips: unconfirmed selector, all-Option<Id> tuple" {
  let out = blood_bridge_fixture_out()
  let mut found_unconfirmed = false
  let mut found_parser = false
  for s in out.skips {
    if s.contains("NSString mysteryOut:") &&
      s.contains("bridge: selector unconfirmed (colon count != arg count)") {
      found_unconfirmed = true
    }
    if s.contains("NSString fetchInto:") &&
      s.contains(
        "tuple first element Option<Id<>>: tuple-type parser limitation (probed)",
      ) {
      found_parser = true
    }
  }
  inspect(found_unconfirmed, content="true")
  inspect(found_parser, content="true")
  // No wrapper/op text for the skipped shapes in gen.blood.
  inspect(out.blood.contains("mysteryOut"), content="false")
  inspect(out.blood.contains("fetch_into"), content="false")
  // Buffer out with a count sibling is never a single-slot lane.
  let mut found_buffer = false
  for s in out.skips {
    if s.contains("getIndexes:maxCount:inIndexRange:") &&
      s.contains("(buffer; phase-2)") {
      found_buffer = true
    }
  }
  inspect(found_buffer, content="true")
  inspect(out.bridge_out.contains("get_indexes_max_count"), content="false")
}

///|
test "blood bridge rotation and protocol receiver cast" {
  let out = blood_bridge_fixture_out()
  // Option<Id> primary rotates last behind the scalar+object lanes.
  inspect(
    out.blood.contains(
      "pub fn nsstring_scan_into_count_into(obj: objc.Id<objc.NsString>) -> (u64, Option<objc.Id<objc.NsString> >, Option<objc.Id<objc.NsString> >) needs { GenNSStringBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(out.o0, if out.o1_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(out.o1_raw)) }, if primary_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(primary_raw)) })",
    ),
    content="true",
  )
  // Protocol receiver: id<P> cast + protocol out local (not a class type).
  inspect(
    out.blood.contains(
      "pub fn widgetdelegate_widget_did_finish_into(obj: objc.Id<WidgetDelegate>) -> (bool, Option<objc.Id<WidgetDelegate> >) needs { GenWidgetDelegateBridge } {",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "[(id<WidgetDelegate>)obj widgetDidFinishInto:&o0_local]",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains("id<WidgetDelegate> o0_local = nil;"),
    content="true",
  )
}
