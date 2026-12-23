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
        // Real IR spelling (verbatim C name); emission screams it
        // (Python `const_screaming` parity, pinned below).
        name: "NSUTF8StringEncoding",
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
  inspect(out.blood.contains("fn utf8_string("), content="true")
  inspect(out.blood.contains("@objc(\"characterAtIndex:\")"), content="true")
  inspect(
    out.blood.contains("fn length(obj: objc.Id<objc.NsString>) -> u64;"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn character_at_index(obj: objc.Id<objc.NsString>, index: u64) -> u16;",
    ),
    content="true",
  )
  // UTF8String return override -> CStr (phase-1 spec.json behaviour).
  inspect(
    out.blood.contains(
      "fn utf8_string(obj: objc.Id<objc.NsString>) -> std.ffi.CStr;",
    ),
    content="true",
  )
  // float encode -> f32 by design §4.2 (phase-1 copied MoonBit Double -> f64;
  // documented delta, pinned here so the choice is explicit).
  inspect(
    out.blood.contains("fn float_value(obj: objc.Id<objc.NsString>) -> f32;"),
    content="true",
  )
}

///|
test "blood NSString slice: ARC families Id vs Retained" {
  let out = blood_fixture_out()
  inspect(
    out.blood.contains(
      "fn init_with_string(obj: objc.Id<objc.NsString>, aString: objc.Id<objc.NsString>) -> objc.Retained<objc.NsString>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn string_with_string(cls: objc.ObjcClass, string: objc.Id<objc.NsString>) -> objc.Id<objc.NsString>;",
    ),
    content="true",
  )
  // copy family is +1 (design §4.4 fix vs phase-1 fall-through to Id).
  inspect(
    out.blood.contains(
      "fn copy(obj: objc.Id<objc.NsString>) -> objc.Retained<objc.NsString>;",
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
      "fn range_of_string(obj: objc.Id<objc.NsString>, searchString: objc.Id<objc.NsString>) -> NsRange;",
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
    out.blood.contains("encoding: NsStringEncoding, lossy: bool"),
    content="true",
  )
  inspect(
    out.blood.contains("-> Option<objc.Id<objc.NsData>>;"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub const NS_UTF8_STRING_ENCODING: NsStringEncoding = NsStringEncoding { raw: 4u64 }",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("pub const NS_MAX_VALUE: i64 = -1i64"),
    content="true",
  )
  inspect(out.blood.contains("pub struct NsDictionary {}"), content="true")
  inspect(
    out.blood.contains(
      "fn property_list_from_strings_file_format(obj: objc.Id<objc.NsString>) -> Option<objc.Id<NsDictionary>>;",
    ),
    content="true",
  )
  // Inherited NSObject ops re-emitted on NSString (design §4.9).
  inspect(out.blood.contains("fn description("), content="true")
  inspect(out.blood.contains("fn description("), content="true")
  inspect(out.blood.contains("fn hash("), content="true")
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
  inspect(out.blood.contains("pub extern service BlockMkSys {"), content="true")
  inspect(out.blood.contains("@objc_block(\"repeatable\")"), content="true")
  // Maker ops spell `make_` (round12 R6; `@objc_block` lowering keys
  // on the result type, not the op name — no C symbol embeds it).
  // blood16: Python `maker_name` slug parity — the fixture sig
  // `fn(objc.Id<objc.NsString>, mut bool) -> ()` slugs to
  // `make_id_nsstring_mutbool_ret_`.
  inspect(
    out.blood.contains("fn make_id_nsstring_mutbool_ret_"),
    content="true",
  )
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
        "raise: trampoline needs NsStringSys/NsErrorSys in same package",
      ) {
      found_raise = true
    }
  }
  inspect(found_raise, content="true")
  inspect(out.blood.contains("fails"), content="false")
  inspect(
    out.coverage.contains(
      "raise: trampoline needs NsStringSys/NsErrorSys in same package",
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
  // Fitted display names read the config rename (blood17 stage 1:
  // `public_method_name`), the same source the MoonBit emitter uses.
  cfg.method_renamed.set("NSString\tcharacterAtIndex:", "char_at")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  inspect(out.blood.contains("fn length("), content="false")
  inspect(out.blood.contains("@objc(\"length\")"), content="false")
  // Renamed op name, verbatim selector.
  inspect(out.blood.contains("fn char_at("), content="true")
  inspect(out.blood.contains("@objc(\"characterAtIndex:\")"), content="true")
}

///|
test "blood schemas: BLOOD_SCHEMA independent of EMIT_SCHEMA" {
  inspect(BLOOD_SCHEMA != EMIT_SCHEMA, content="true")
  // blood17: round16 fitted-name display parity (MoonBit fitted
  // names Python reads; C symbols frozen on legacy bases).
  // blood16: round15 maker slug parity (Python `maker_name`
  // pipeline) — display names only, no C symbol embeds a maker.
  // blood15: round14 keyword escaping (r#self etc. at every op-name
  // site) + missing bridges (file-manager/glyph pack, NSArray
  // count) + mechanical naming-tail flips — C symbols frozen.
  // blood14: round13 emit-form alignment to Python post-rename
  // output (bridge `<Marker>SysBridge` first; suffixes/RaiseErrorSlot/
  // AnyObj stems/acronym tokens per-item commits follow) — C symbols
  // frozen, buckets unchanged.
  // blood13: round12 Phase-B renames (R4 acronym-titled markers
  // first; R1/R3/R5/R6/R7/R8/R2 per-class commits follow) — C
  // symbols frozen, buckets unchanged.
  // blood12: style-only Blood-native layout (header/namespace;
  // section lines; @derive before @repr) — no renames/buckets.
  // blood11: marker casing + wrapper-const naming Python parity
  // (blood10: out-only Option<Id>-first pack bridges, blood9:
  // cross-package raise trampolines, blood8: ConstsSys extern-var
  // getters, blood7: bridge.m count bridges, blood6: inherited
  // materialized raises, blood5: multi-Id raises, blood4: FnIr
  // CFnsSys ops + ^? -> Ptr<u8>, blood3: pack bridges, blood2 raise
  // trampolines, blood1 scaffold).
  inspect(BLOOD_SCHEMA, content="blood17")
  inspect(
    blood_stamp_path("Foundation"),
    content="_cache/emit-stamps/Foundation.blood-stamp",
  )
  inspect(IR_CACHE_SCHEMA, content="hir34")
}

///|
test "blood maker slug: Python maker_name pipeline parity (blood16)" {
  // Expected values computed by gen_blood_objc.py `maker_name` on
  // the same sig strings (round15-emittail inventory: the pipeline
  // reconstructs every Python BlockMkSys name from its sig).
  inspect(
    blood_maker_name("fn(u64, mut bool) -> ()"),
    content="make_u64_mutbool_ret_",
  )
  inspect(blood_maker_name("fn() -> ()"), content="make__ret_")
  inspect(
    blood_maker_name("fn(Option<objc.Id<NsArray>>) -> bool"),
    content="make_opt_id_NsArray_ret_bool",
  )
  inspect(
    blood_maker_name(
      "fn(objc.Id<objc.AnyObj>, objc.Id<objc.NsString>) -> objc.Id<NsError>",
    ),
    content="make_id_anyobj_id_nsstring_ret_id_NsError",
  )
  inspect(
    blood_maker_name("fn(std.ffi.Ptr<u8>, NsRange) -> u64"),
    content="make_ptr_u8_NsRange_ret_u64",
  )
}

///|
test "blood marker casing: acronym title-casing (round12 R4)" {
  // Foundation NSURL* family: acronym tokens title-case (styleaudit
  // D4; reverses the blood11 verbatim-rest parity).
  inspect(blood_marker_name("NSURLRequest"), content="NsUrlRequest")
  inspect(
    blood_marker_name("NSURLSessionConfiguration"),
    content="NsUrlSessionConfiguration",
  )
  inspect(blood_marker_name("NSURLConnection"), content="NsUrlConnection")
  inspect(blood_marker_name("NSURLComponents"), content="NsUrlComponents")
  inspect(
    blood_marker_name("NSCachedURLResponse"),
    content="NsCachedUrlResponse",
  )
  inspect(blood_marker_name("NSHTTPURLResponse"), content="NsHttpUrlResponse")
  inspect(blood_marker_name("NSHTTPCookie"), content="NsHttpCookie")
  inspect(blood_marker_name("NSXMLParser"), content="NsXmlParser")
  inspect(blood_marker_name("NSXMLDocument"), content="NsXmlDocument")
  inspect(blood_marker_name("NSXMLDTDNode"), content="NsXmlDtdNode")
  inspect(blood_marker_name("NSOpenGLView"), content="NsOpenGlView")
  inspect(blood_marker_name("NSCIImageRep"), content="NsCiImageRep")
  inspect(blood_marker_name("NSSimpleCString"), content="NsSimpleCStr")
  inspect(blood_marker_name("NSURL"), content="NsUrl")
  // The three Python CLASS_MARKER exceptions normalise (unchanged).
  inspect(
    blood_marker_name("NSJSONSerialization"),
    content="NsJsonSerialization",
  )
  inspect(blood_marker_name("NSUUID"), content="NsUuid")
  inspect(
    blood_marker_name("NSISO8601DateFormatter"),
    content="NsIso8601DateFormatter",
  )
  // Ordinary NS names pass through apart from Ns; non-NS leading
  // acronyms title-case as one word (Python derive_marker parity).
  inspect(blood_marker_name("NSLinguisticTagger"), content="NsLinguisticTagger")
  inspect(blood_marker_name("NSRange"), content="NsRange")
  inspect(blood_marker_name("CALayer"), content="CaLayer")
  inspect(blood_marker_name("CIImage"), content="CiImage")
  inspect(blood_marker_name("UTType"), content="UtType")
  inspect(blood_marker_name("CAOpenGLLayer"), content="CaOpenGlLayer")
  inspect(blood_marker_name("WidgetDelegate"), content="WidgetDelegate")
  inspect(blood_marker_name("NSStringEncoding"), content="NsStringEncoding")
}

///|
test "blood round12 names: service names + R2 op prefix strip" {
  inspect(blood_service_name("NSString"), content="NsStringSys")
  inspect(blood_service_name("NSURLSession"), content="NsUrlSessionSys")
  inspect(blood_service_name("NSError"), content="NsErrorSys")
  inspect(blood_bridge_service_name("NSString"), content="NsStringSysBridge")
  inspect(
    blood_strip_op_prefix("NSString", "nsstring_string_with_utf8_string"),
    content="string_with_utf8_string",
  )
  inspect(blood_strip_op_prefix("NSStream", "nsstream_get"), content="get")
  inspect(
    blood_strip_op_prefix("NSString", "unrelated_op"),
    content="unrelated_op",
  )
}

///|
test "blood round13 names: AnyObj-mapped service stems class-derived (item 4)" {
  // Classes whose marker is the shared objc.AnyObj stem from the
  // CLASS name (Python svc_stem parity), never `AnyObjSys` — the
  // shared stem would collide across all of them. Emit already had
  // this form (blood_marker_name over the class name); pinned here.
  inspect(blood_service_name("NSObject"), content="NsObjectSys")
  inspect(blood_service_name("Object"), content="ObjectSys")
  inspect(blood_service_name("AnyObject"), content="AnyObjectSys")
  inspect(blood_service_name("NSCoding"), content="NsCodingSys")
  inspect(blood_service_name("NSSecureCoding"), content="NsSecureCodingSys")
  inspect(
    blood_service_name("NSItemProviderReading"),
    content="NsItemProviderReadingSys",
  )
  inspect(
    blood_service_name("NSItemProviderWriting"),
    content="NsItemProviderWritingSys",
  )
  inspect(
    blood_service_name("NSPasteboardReading"),
    content="NsPasteboardReadingSys",
  )
  inspect(
    blood_service_name("NSPasteboardWriting"),
    content="NsPasteboardWritingSys",
  )
  inspect(blood_service_name("NSObject") == "AnyObjSys", content="false")
  inspect(blood_bridge_service_name("NSObject"), content="NsObjectSysBridge")
  inspect(blood_bridge_service_name("NSCoding"), content="NsCodingSysBridge")
}

///|
test "blood round13 names: subsequent-token acronyms MTL/UI/CG (item 5)" {
  // Python _ACRONYM_TABLE parity: MTL/UI/CG title-case at EVERY
  // token position, not only via the first-token all-caps fallback.
  // The AppKit marker/service pair below was the one live marker
  // divergence in the baseline inventories.
  inspect(
    blood_marker_name("NSAccessibilityContainsTransientUI"),
    content="NsAccessibilityContainsTransientUi",
  )
  inspect(
    blood_service_name("NSAccessibilityContainsTransientUI"),
    content="NsAccessibilityContainsTransientUiSys",
  )
  inspect(blood_marker_name("NSViewCGContext"), content="NsViewCgContext")
  inspect(blood_marker_name("NSFooMTLTexture"), content="NsFooMtlTexture")
  // First-token forms unchanged (table now covers what the
  // all-caps fallback used to).
  inspect(blood_marker_name("CGPoint"), content="CgPoint")
  inspect(blood_marker_name("MTLTexture"), content="MtlTexture")
  inspect(blood_marker_name("UIView"), content="UiView")
  inspect(blood_marker_name("UICollectionView"), content="UiCollectionView")
  // Order guards: CString whole-token before CG, UUID before UI/ID.
  inspect(blood_marker_name("NSSimpleCString"), content="NsSimpleCStr")
  inspect(blood_marker_name("NSUUID"), content="NsUuid")
}

///|
test "blood keyword escapes: r# op names at emission sites (round14 S1)" {
  // Python register_op parity: exact bare keyword op names escape
  // with the raw-identifier prefix; suffixed forms pass through.
  inspect(blood_escape_keyword("self"), content="r#self")
  inspect(blood_escape_keyword("class"), content="r#class")
  inspect(blood_escape_keyword("test"), content="r#test")
  inspect(blood_escape_keyword("type"), content="r#type")
  inspect(blood_escape_keyword("region"), content="r#region")
  inspect(blood_escape_keyword("length"), content="length")
  inspect(blood_escape_keyword("self_plain"), content="self_plain")
  inspect(blood_escape_keyword("class_bridge"), content="class_bridge")
  inspect(blood_escape_keyword("nsobject_self"), content="nsobject_self")
  // Fixture: NSObject self/class/test/type selectors strip to bare
  // keyword ops and must emit escaped declarations (bare `fn
  // self(` is a Blood parse refusal that loads-refuses the file).
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSObject",
        super_name: None,
        framework: "Foundation",
        methods: [
          { class_method: false, selector: "self", return_ty: bns(), args: [], },
          {
            class_method: false,
            selector: "class",
            return_ty: bns(),
            args: [],
          },
          { class_method: false, selector: "test", return_ty: bns(), args: [], },
          { class_method: false, selector: "type", return_ty: bns(), args: [], },
          {
            class_method: false,
            selector: "length",
            return_ty: bns(),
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
  let opts = BloodOptions::new("foundation", "Foundation")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  inspect(out.blood.contains("fn r#self("), content="true")
  inspect(out.blood.contains("fn r#class("), content="true")
  // blood17 fitted parity: MoonBit `mbt_safe_ident` spells the
  // MoonBit-reserved `test`/`type` stems `test_`/`type_` (Python
  // production carries the same trailing underscore, no r# escape).
  inspect(out.blood.contains("fn test_("), content="true")
  inspect(out.blood.contains("fn type_("), content="true")
  inspect(out.blood.contains("fn length("), content="true")
  inspect(out.blood.contains("fn self("), content="false")
  inspect(out.blood.contains("fn class("), content="false")
  inspect(out.blood.contains("fn r#test("), content="false")
  inspect(out.blood.contains("fn r#type("), content="false")
  // Selectors stay verbatim under the escapes.
  inspect(out.blood.contains("@objc(\"self\")"), content="true")
  inspect(out.blood.contains("@objc(\"test\")"), content="true")
}

///|
test "blood fitted names: _cls twin, mbt_safe stem (round16 slice 1)" {
  // Python/MoonBit parity (blood17 stage 1): a class method whose
  // selector also exists as an instance method keeps `_cls`; the
  // MoonBit-reserved stem `member` spells `member_`.
  let ir : HeaderIr = {
    classes: [
      {
        name: "W",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "addObject:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "obj", ty: bt("NSString *", "@", Some("nonnull")), }],
          },
          {
            class_method: true,
            selector: "addObject:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "obj", ty: bt("NSString *", "@", Some("nonnull")), }],
          },
          {
            class_method: false,
            selector: "member:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "obj", ty: bt("NSString *", "@", Some("nonnull")), }],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  let opts = BloodOptions::new("foundation", "Foundation")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  inspect(out.blood.contains("fn add_object("), content="true")
  inspect(out.blood.contains("fn add_object_cls("), content="true")
  inspect(out.blood.contains("fn member_("), content="true")
  inspect(out.blood.contains("@objc(\"member:\")"), content="true")
}

///|
test "blood fitted names: _and_return_error drop, _error kept (round16)" {
  // Stage 2 (`rewrite_error_methods` parity): a raising
  // `…AndReturnError:` method drops the stem suffix; when the stem
  // is already another method's name the `_error` suffix stays
  // (the `arrayWithContentsOfURL:error:` shape). C symbols stay on
  // the legacy selector bases either way.
  let err_ty = bt("NSError **", "^@", None)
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
            return_ty: bt("NSUInteger", "Q", None),
            args: [],
          },
        ],
      },
      {
        name: "NSError",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "domain",
            return_ty: bns(),
            args: [],
          },
        ],
      },
      {
        name: "W",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "preflightAndReturnError:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "error", ty: err_ty, }],
          },
          {
            class_method: true,
            selector: "arrayWithContentsOfURL:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "url", ty: bt("NSString *", "@", Some("nonnull")), }],
          },
          {
            class_method: true,
            selector: "arrayWithContentsOfURL:error:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "url", ty: bt("NSString *", "@", Some("nonnull")), },
              { name: "error", ty: err_ty, },
            ],
          },
          {
            class_method: false,
            selector: "copyItemAtPath:toPath:error:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "src", ty: bt("NSString *", "@", Some("nonnull")), },
              { name: "dst", ty: bt("NSString *", "@", Some("nonnull")), },
              { name: "error", ty: err_ty, },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  let opts = BloodOptions::new("foundation", "Foundation")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  // `_and_return_error` stem drop (display only).
  inspect(out.blood.contains("fn preflight_plain("), content="true")
  inspect(
    out.blood.contains("preflight_and_return_error_plain("),
    content="false",
  )
  // Legacy symbol basis unchanged (single-piece selector kept whole).
  inspect(
    out.blood.contains("blood_foundation_w_preflight_and_return_error"),
    content="true",
  )
  // Stem taken by the non-error sibling: `_error` stays.
  inspect(
    out.blood.contains("fn array_with_contents_of_url_error_plain("),
    content="true",
  )
  inspect(
    out.blood.contains("fn array_with_contents_of_url_plain("),
    content="false",
  )
  inspect(
    out.blood.contains("blood_foundation_w_array_with_contents_of_url"),
    content="true",
  )
  // Multi-Id raise: stage-3 labelled shortening drops the middle
  // `toPath` label from the display (`copy_item_at_path_plain`, the
  // Python production spelling); the symbol stays on the legacy base.
  inspect(out.blood.contains("fn copy_item_at_path_plain("), content="true")
  inspect(
    out.blood.contains("copy_item_at_path_to_path_plain("),
    content="false",
  )
  inspect(
    out.blood.contains("blood_foundation_w_copy_item_at_path_to_path"),
    content="true",
  )
  inspect(
    out.blood.contains("@objc(\"copyItemAtPath:toPath:error:\")"),
    content="true",
  )
}

///|
test "blood fitted names: labelled owner, retry, taken (round16 slice 2)" {
  // Stage 3 (`add_labelled_forms` parity): the extending overload
  // wins the one-piece base, tied groups retry wider (keeping their
  // long names), and a hand-written name blocks the base outright.
  let s = bt("NSString *", "@", Some("nonnull"))
  let s_opt = bt("NSString *", "@", Some("nullable"))
  let ir : HeaderIr = {
    classes: [
      {
        name: "W",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "openDoc:name:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "p1", ty: s, }, { name: "p2", ty: s, }],
          },
          {
            class_method: false,
            selector: "openDoc:name:mode:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "p1", ty: s, },
              { name: "p2", ty: s, },
              { name: "p3", ty: s_opt, },
            ],
          },
          {
            class_method: false,
            selector: "fooBar:baz:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "p1", ty: s, }, { name: "p2", ty: s, }],
          },
          {
            class_method: false,
            selector: "fooBar:qux:",
            return_ty: bt("BOOL", "B", None),
            args: [{ name: "p1", ty: s, }, { name: "p2", ty: s, }],
          },
        ],
      },
      {
        name: "V",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "watchThing:forKey:options:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "p1", ty: s, },
              { name: "p2", ty: s, },
              { name: "p3", ty: bt("NSUInteger", "Q", None), },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  cfg.handwritten_methods.set("V\twatch_thing", true)
  let opts = BloodOptions::new("foundation", "Foundation")
  let out = ir.emit_blood_with_config("x.m", cfg, opts).unwrap()
  // Extending overload wins the base; the shorter sibling keeps its
  // long name.
  inspect(out.blood.contains("fn open_doc("), content="true")
  inspect(out.blood.contains("fn open_doc_name("), content="true")
  inspect(out.blood.contains("fn open_doc_name_mode("), content="false")
  // Tied one-label groups: no winner at k=1, names stay long.
  inspect(out.blood.contains("fn foo_bar("), content="false")
  inspect(out.blood.contains("fn foo_bar_baz("), content="true")
  inspect(out.blood.contains("fn foo_bar_qux("), content="true")
  // Hand-written `watch_thing` blocks the k=1 base; the k=2 retry
  // still wins its wider base.
  inspect(out.blood.contains("fn watch_thing_for_key("), content="true")
  inspect(
    out.blood.contains("fn watch_thing_for_key_options("),
    content="false",
  )
  inspect(out.blood.contains("fn watch_thing("), content="false")
  inspect(
    out.blood.contains("@objc(\"watchThing:forKey:options:\")"),
    content="true",
  )
}

///|
test "blood fitted names: extending overload wins base (round16 slice 2)" {
  let ir = blood_fnptr_fixture_ir()
  let cfg = TranslationConfig::empty()
  let state = blood_state_new()
  let names = class_names_with_methods(ir.classes)
  blood_fitted_ops_into(state, ir, cfg, names)
  inspect(
    state.fitted_ops
    .get(
      blood_fitted_key("NSArray", false, "sortedArrayUsingFunction:context:"),
    )
    .unwrap_or(""),
    content="sorted_array_using_function_context",
  )
  inspect(
    state.fitted_ops
    .get(
      blood_fitted_key(
        "NSArray", false, "sortedArrayUsingFunction:context:hint:",
      ),
    )
    .unwrap_or(""),
    content="sorted_array_using_function",
  )
}

///|
test "blood fitted names: by-value struct args keep labelled plan (round16 slice 3)" {
  let pt = bt("NSPoint", "{_NSPoint=dd}", None)
  let ir : HeaderIr = {
    classes: [
      {
        name: "W",
        super_name: None,
        framework: "AppKit",
        methods: [
          {
            class_method: false,
            selector: "continueTracking:at:inView:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "lastPoint", ty: pt, },
              { name: "at", ty: pt, },
              { name: "inView", ty: bt("NSView *", "@", Some("nonnull")), },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let cfg = TranslationConfig::empty()
  let state = blood_state_new()
  let names = class_names_with_methods(ir.classes)
  blood_fitted_ops_into(state, ir, cfg, names)
  inspect(
    state.fitted_ops
    .get(blood_fitted_key("W", false, "continueTracking:at:inView:"))
    .unwrap_or(""),
    content="continue_tracking",
  )
}

///|
test "blood fitted names: completion suffix drop on @? blocks (round16 slice 3)" {
  let ir : HeaderIr = {
    classes: [
      {
        name: "W",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "beginAccessingResourcesWithCompletionHandler:",
            return_ty: bt("void", "v", None),
            args: [
              {
                name: "handler",
                ty: bt("void (^)(NSError *)", "@?\tv\t@", Some("nonnull")),
              },
            ],
          },
          {
            class_method: false,
            selector: "setCompletionBlock:",
            return_ty: bt("void", "v", None),
            args: [
              {
                name: "block",
                ty: bt("void (^)(void)", "@?\tv", Some("nullable")),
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
  let cfg = TranslationConfig::empty()
  let state = blood_state_new()
  let names = class_names_with_methods(ir.classes)
  blood_fitted_ops_into(state, ir, cfg, names)
  inspect(
    state.fitted_ops
    .get(
      blood_fitted_key(
        "W", false, "beginAccessingResourcesWithCompletionHandler:",
      ),
    )
    .unwrap_or(""),
    content="begin_accessing_resources",
  )
  inspect(
    state.fitted_ops
    .get(blood_fitted_key("W", false, "setCompletionBlock:"))
    .unwrap_or(""),
    content="set",
  )
}

///|
test "blood const screaming: word splits incl. NS prefix (round12 R5)" {
  inspect(
    blood_const_screaming("NSUTF8StringEncoding"),
    content="NS_UTF8_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSASCIIStringEncoding"),
    content="NS_ASCII_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSNEXTSTEPStringEncoding"),
    content="NS_NEXTSTEP_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSISOLatin1StringEncoding"),
    content="NS_ISO_LATIN1_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSISO2022JPStringEncoding"),
    content="NS_ISO2022_JP_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSUTF16BigEndianStringEncoding"),
    content="NS_UTF16_BIG_ENDIAN_STRING_ENCODING",
  )
  inspect(
    blood_const_screaming("NSUTF32LittleEndianStringEncoding"),
    content="NS_UTF32_LITTLE_ENDIAN_STRING_ENCODING",
  )
  // Plain (non-wrapper) const shapes: NS splits as its own word,
  // non-NS names simply scream; snake input stays snake.
  inspect(
    blood_const_screaming("NSOrderedAscending"),
    content="NS_ORDERED_ASCENDING",
  )
  inspect(
    blood_const_screaming("CGBlendModeNormal"),
    content="CG_BLEND_MODE_NORMAL",
  )
  inspect(blood_const_screaming("someConst"), content="SOME_CONST")
  // Already-screamed input re-splits the merged NS token.
  inspect(
    blood_const_screaming("NSUTF8_STRING_ENCODING"),
    content="NS_UTF8_STRING_ENCODING",
  )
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
          {
            // Instance non-init raise: never materialized onto
            // subclasses by `config.apply` (walk-only candidate).
            class_method: false,
            selector: "validateValue:forKey:error:",
            return_ty: bt("BOOL", "B", None),
            args: [
              { name: "value", ty: bns(), },
              { name: "key", ty: bns(), },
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
  // Plain op in NsStringSys: trailing mut RaiseErrorSlot, Option<Id> return.
  inspect(
    out.blood.contains(
      "fn string_with_contents_of_file_plain(cls: objc.ObjcClass, path: objc.Id<objc.NsString>, enc: NsStringEncoding, mut error_slot: RaiseErrorSlot) -> Option<objc.Id<objc.NsString>>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "@objc(\"stringWithContentsOfFile:encoding:error:\")\n    fn string_with_contents_of_file_plain(",
    ),
    content="true",
  )
  // Callback accessor + shared support types, deduped in one package.
  inspect(
    out.blood.contains(
      "@c_symbol(\"blood_foundation_nsstring_string_with_contents_of_file_encoding\")\n    fn string_with_contents_of_file_callback() -> std.ffi.CFn<fn(Option<std.ffi.Ptr<u8>>) -> ()>;",
    ),
    content="true",
  )
  inspect(out.blood.contains("pub struct RaiseErrorSlot {"), content="true")
  inspect(
    out.blood.contains("pub extern service RaiseHeapSys {"),
    content="true",
  )
  inspect(
    out.blood.contains("pub extern service RaiseMemSys {"),
    content="true",
  )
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
      "let result = NsStringSys.string_with_contents_of_file_plain(cls, path, enc, mut err_slot)",
    ),
    content="true",
  )
  // Wrapper: no receiver, fails Exception, NSError translated.
  inspect(
    out.blood.contains(
      "pub fn nsstring_string_with_contents_of_file_encoding(path: objc.Id<objc.NsString>, enc: NsStringEncoding) -> objc.Id<objc.NsString> needs { NsStringSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, NsErrorSys, std.Unsafe } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "objc.try_c_fn(NsStringSys.string_with_contents_of_file_callback(), at.raw())?",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("let dom = NsErrorSys.domain(err_id)"),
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
/// Cross-package raise fixture (AppKit-like): `NSWorkspace` only — no
/// `NSString`/`NSError` classes in this package, so the guarded
/// trampoline's error home is the `foundation` dependency (Python
/// round-4 parity: `foundation.NsStringSys`/`foundation.NsErrorSys`/
/// `foundation.NsError`; `Raise*` support stays package-local).
fn blood_cross_raise_fixture_ir() -> HeaderIr {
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
        name: "NSWorkspace",
        super_name: Some("NSObject"),
        framework: "AppKit",
        methods: [
          {
            class_method: false,
            selector: "typeOfFile:error:",
            return_ty: bns(),
            args: [
              { name: "absoluteFilePath", ty: bns(), },
              { name: "error", ty: err_ty, },
            ],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
}

///|
test "blood raise cross-package: foundation-qualified refs, local Raise support" {
  let opts = {
    ..BloodOptions::new("appkit", "AppKit"),
    deps: ["bloodobjc", "foundation"],
  }
  let out = blood_cross_raise_fixture_ir()
    .emit_blood_with_config(
      "app-kit.generated.m",
      TranslationConfig::empty(),
      opts,
    )
    .unwrap()
  // Wrapper needs + error translation qualify cross-package.
  inspect(
    out.blood.contains(
      "needs { NsWorkspaceSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, foundation.NsStringSys, foundation.NsErrorSys, std.Unsafe }",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let err_id = objc.Id.from_raw_unchecked<foundation.NsError>(c.error_raw)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("let dom = foundation.NsErrorSys.domain(err_id)"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let ename = foundation.NsStringSys.utf8_string(dom).to_str() ?? \"\"",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let desc = foundation.NsErrorSys.localized_description(err_id)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let reason = foundation.NsStringSys.utf8_string(desc).to_str() ?? \"\"",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("objc.end_autoreleased<foundation.NsError>(move err_id)"),
    content="true",
  )
  // No unqualified error-service leak; no local NsError marker from
  // the raise path (other ops may still register one — none here).
  inspect(out.blood.contains("let dom = NsErrorSys."), content="false")
  inspect(out.blood.contains("let ename = NsStringSys."), content="false")
  inspect(out.blood.contains("pub struct NsError {}"), content="false")
  // Raise support stays package-local (Python parity): emitted once
  // in this package, never referenced cross-package.
  inspect(out.blood.contains("pub struct RaiseErrorSlot {"), content="true")
  inspect(
    out.blood.contains("pub extern service RaiseHeapSys {"),
    content="true",
  )
  inspect(
    out.blood.contains("pub extern service RaiseMemSys {"),
    content="true",
  )
  inspect(out.blood.contains("foundation.RaiseHeapSys"), content="false")
  inspect(out.blood.contains("foundation.RaiseMemSys"), content="false")
  inspect(out.blood.contains("foundation.RaiseErrorSlot"), content="false")
  inspect(out.blood.contains("mut error_slot: RaiseErrorSlot"), content="true")
  inspect(
    out.blood.contains("let _ = RaiseMemSys.copy_in(buf, p"),
    content="true",
  )
  inspect(out.blood.contains("if RaiseHeapSys.alloc(mut out,"), content="true")
  // Guarded coverage; the same-package skip is gone for this selector.
  inspect(out.coverage.contains("emitted-guarded"), content="true")
  inspect(
    out.coverage.contains(
      "raise: trampoline needs NsStringSys/NsErrorSys in same package",
    ),
    content="false",
  )
  // Manifest carries both deps + the trampoline body symbol.
  inspect(
    out.manifest.contains("Dep { name: \"bloodobjc\", allow_ffi: true }"),
    content="true",
  )
  inspect(
    out.manifest.contains("Dep { name: \"foundation\", allow_ffi: true }"),
    content="true",
  )
  inspect(
    out.manifest.contains("\"blood_appkit_nsworkspace_type_of_file\""),
    content="true",
  )
}

///|
test "blood raise cross-package gate: no foundation dep keeps the skip" {
  let out = blood_cross_raise_fixture_ir()
    .emit_blood_with_config(
      "app-kit.generated.m",
      TranslationConfig::empty(),
      BloodOptions::new("appkit", "AppKit"),
    )
    .unwrap()
  inspect(
    out.blood.contains("pub fn nsworkspace_type_of_file("),
    content="false",
  )
  inspect(
    out.blood.contains("pub extern service RaiseHeapSys {"),
    content="false",
  )
  inspect(
    out.coverage.contains(
      "raise: trampoline needs NsStringSys/NsErrorSys in same package",
    ),
    content="true",
  )
  inspect(
    out.manifest.contains("Dep { name: \"foundation\", allow_ffi: true }"),
    content="false",
  )
}

///|
test "blood deps: required-crates widen deps with foundation only" {
  let plain = blood_deps_for_config(TranslationConfig::empty())
  inspect(plain.length() == 1, content="true")
  inspect(plain[0], content="bloodobjc")
  let cfg = TranslationConfig::empty()
  cfg.required_crates.push("objc2")
  cfg.required_crates.push("objc2-foundation")
  let wide = blood_deps_for_config(cfg)
  inspect(wide.length() == 2, content="true")
  inspect(wide[0], content="bloodobjc")
  inspect(wide[1], content="foundation")
  // Same-package Foundation output keeps the single-dep manifest.
  let fout = blood_raise_fixture_out()
  inspect(
    fout.manifest.contains(
      "deps: [Dep { name: \"bloodobjc\", allow_ffi: true }]",
    ),
    content="true",
  )
  inspect(
    fout.manifest.contains("Dep { name: \"foundation\", allow_ffi: true }"),
    content="false",
  )
}

///|
test "blood raise init: alloc outside guard, placeholder forgotten on failure" {
  let out = blood_raise_fixture_out()
  inspect(
    out.blood.contains(
      "fn init_with_contents_of_file_plain(obj: objc.Id<objc.NsString>, path: objc.Id<objc.NsString>, mut usedEncoding: u64, mut error_slot: RaiseErrorSlot) -> Option<objc.Id<objc.NsString>>;",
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
      "pub fn nsstring_init_with_contents_of_file_used_encoding(path: objc.Id<objc.NsString>, mut usedEncoding: u64) -> objc.Retained<objc.NsString> needs { NsStringSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, NsErrorSys, std.Unsafe, objc.ObjcArc } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let alloc_handle = NsStringSys.alloc(NsStringSys.cls())",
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
      "@objc(\"recentlyAddedString:\")\n    fn recently_added_string(cls: objc.ObjcClass, path: objc.Id<objc.NsString>) -> objc.Id<objc.NsString>;",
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
  // Inherited plain ops still emit on subclasses.
  inspect(out.blood.contains("fn recently_added_string("), content="true")
}

///|
test "blood raise skips: unconfirmed selector, inherited walk-only" {
  let out = blood_raise_fixture_out()
  let mut found_unconfirmed = false
  let mut found_inherited = false
  for s in out.skips {
    if s.contains("mysteryThing:") &&
      s.contains("raise: selector unconfirmed (colon count != arg count)") {
      found_unconfirmed = true
    }
    if s.contains("NSMutableString validateValue:forKey:error:") &&
      s.contains("raise: inherited trampoline not duplicated per subclass") {
      found_inherited = true
    }
  }
  inspect(found_unconfirmed, content="true")
  inspect(found_inherited, content="true")
  // No plain op / wrapper is emitted for any of the skipped shapes.
  inspect(out.blood.contains("mystery_thing_plain"), content="false")
  // Walk-only inherited raise (instance, non-init): no subclass copy.
  inspect(
    out.blood.contains("nsmutablestring_validate_value_for_key_plain"),
    content="false",
  )
  inspect(
    out.blood.contains("pub fn nsmutablestring_validate_value_for_key("),
    content="false",
  )
  // Apply-materialized raises DO emit on the subclass (next test).
  inspect(
    out.blood.contains("string_with_contents_of_file_plain"),
    content="true",
  )
}

///|
test "blood raise inherited: materialized factory+init emit on subclass" {
  let out = blood_raise_fixture_out()
  // Factory (class method copied by config.apply): plain op lives in
  // the SUBCLASS service; return marker follows the IR spelling
  // (defining NSString), matching the own-class shape.
  inspect(
    out.blood.contains(
      "fn string_with_contents_of_file_plain(cls: objc.ObjcClass, path: objc.Id<objc.NsString>, enc: NsStringEncoding, mut error_slot: RaiseErrorSlot) -> Option<objc.Id<objc.NsString>>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "@c_symbol(\"blood_foundation_nsmutablestring_string_with_contents_of_file_encoding\")\n    fn string_with_contents_of_file_callback() -> std.ffi.CFn<fn(Option<std.ffi.Ptr<u8>>) -> ()>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nsmutablestring_string_with_contents_of_file_encoding_body(ctx: Option<std.ffi.Ptr<u8>>) needs { NsMutableStringSys, RaiseMemSys } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let result = NsMutableStringSys.string_with_contents_of_file_plain(cls, path, enc, mut err_slot)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nsmutablestring_string_with_contents_of_file_encoding(path: objc.Id<objc.NsString>, enc: NsStringEncoding) -> objc.Id<objc.NsString> needs { NsMutableStringSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, NsStringSys, NsErrorSys, std.Unsafe } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub struct NsmutablestringStringWithContentsOfFileEncodingCtx {",
    ),
    content="true",
  )
  // Init (instancetype instance copy): receiver/result marker is the
  // SUBCLASS marker; alloc resolves on the subclass service.
  inspect(
    out.blood.contains(
      "fn init_with_contents_of_file_plain(obj: objc.Id<NsMutableString>, path: objc.Id<objc.NsString>, mut usedEncoding: u64, mut error_slot: RaiseErrorSlot) -> Option<objc.Id<NsMutableString>>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let alloc_handle = NsMutableStringSys.alloc(NsMutableStringSys.cls())",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nsmutablestring_init_with_contents_of_file_used_encoding(path: objc.Id<objc.NsString>, mut usedEncoding: u64) -> objc.Retained<NsMutableString> needs { NsMutableStringSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, NsStringSys, NsErrorSys, std.Unsafe, objc.ObjcArc } fails { objc.Exception } {",
    ),
    content="true",
  )
  // Walk-only instance raise: own trampoline on NSString only.
  inspect(out.blood.contains("validate_value_plain"), content="true")
  // Multi-Id class-method copy materializes as well.
  inspect(out.blood.contains("combine_plain"), content="true")
  // Coverage: subclass factory recorded as guarded on the subclass.
  inspect(
    out.coverage.contains(
      "\"class\":\"NSMutableString\",\"method\":\"nsmutablestring_string_with_contents_of_file_encoding\"",
    ),
    content="true",
  )
}

///|
test "blood raise multi-Id: two Id params cross as ctx words" {
  let out = blood_raise_fixture_out()
  // Plain op: both Id params ride the send; trailing mut error slot.
  inspect(
    out.blood.contains(
      "fn combine_plain(cls: objc.ObjcClass, a: objc.Id<objc.NsString>, b: objc.Id<objc.NsString>, mut error_slot: RaiseErrorSlot) -> Option<objc.Id<objc.NsString>>;",
    ),
    content="true",
  )
  // Ctx struct: one u64 word per Id param + result/error words.
  inspect(
    out.blood.contains("pub struct NsstringCombineWithCtx {"),
    content="true",
  )
  inspect(
    out.blood.contains("@c_symbol(\"blood_foundation_nsstring_combine_with\")"),
    content="true",
  )
  // Body reconstructs BOTH Ids from ctx words and forgets each.
  inspect(
    out.blood.contains(
      "let a = objc.Id.from_raw_unchecked<objc.NsString>(buf[0])",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let b = objc.Id.from_raw_unchecked<objc.NsString>(buf[1])",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("objc.Id.forget<objc.NsString>(move a)"),
    content="true",
  )
  inspect(
    out.blood.contains("objc.Id.forget<objc.NsString>(move b)"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let result = NsStringSys.combine_plain(cls, a, b, mut err_slot)",
    ),
    content="true",
  )
  // Wrapper packs one raw_value word per Id param, guarded + fails.
  inspect(
    out.blood.contains(
      "pub fn nsstring_combine_with(a: objc.Id<objc.NsString>, b: objc.Id<objc.NsString>) -> objc.Id<objc.NsString> needs { NsStringSys, RaiseHeapSys, RaiseMemSys, objc.TryRuntime, objc.Runtime, objc.AutoreleasePool, NsErrorSys, std.Unsafe } fails { objc.Exception } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "w0: objc.Id.raw_value<objc.NsString>(a), w1: objc.Id.raw_value<objc.NsString>(b), result_raw: 0u64, error_raw: 0u64",
    ),
    content="true",
  )
  // The old blanket refusal is gone from skips for this selector
  // (the apply-materialized NSMutableString copy emits too — see the
  // inherited-raise test below).
  let mut found_refusal = false
  for s in out.skips {
    if s.contains("combine:with:error:") &&
      s.contains("multiple Id params - body lowering refused") {
      found_refusal = true
    }
  }
  inspect(found_refusal, content="false")
  inspect(out.coverage.contains("emitted-guarded"), content="true")
}

///|
/// Pack-bridge fixture: NSStringEncoding tuple (a), applyTransform
/// analog (b), out-only completePath analog (c), unplaceable-selector
/// skip + out-only `Option<Id>`-first natural tuple (d), rotation-
/// positive scan (e), protocol-receiver bridge (f), and the
/// bound-streams unit-primary shape (g). Shapes mirror parsed
/// Foundation IR.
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
        name: "NSInputStream",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "hasBytesAvailable",
            return_ty: bt("BOOL", "B", None),
            args: [],
          },
        ],
      },
      {
        name: "NSOutputStream",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "hasSpaceAvailable",
            return_ty: bt("BOOL", "B", None),
            args: [],
          },
        ],
      },
      {
        name: "NSStream",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: true,
            selector: "getBoundStreamsWithBufferSize:inputStream:outputStream:",
            return_ty: bt("void", "v", None),
            args: [
              { name: "bufferSize", ty: bt("NSUInteger", "Q", None), },
              { name: "inputStream", ty: bt("NSInputStream **", "^@", None), },
              { name: "outputStream", ty: bt("NSOutputStream **", "^@", None), },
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
      "pub fn nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion(data: objc.Id<objc.NsData>, move encodingOptions: Option<objc.Id<NsDictionary>>) -> (NsStringEncoding, Option<objc.Id<objc.NsString> >, bool) needs { NsStringSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let primary_raw = NsStringSysBridge.string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge(objc.Id.raw_value<objc.NsData>(data), match move encodingOptions { .Some(id) => { let r = objc.Id.raw_value<NsDictionary>(id); objc.Id.forget<NsDictionary>(move id); r }, .None => 0u64 }, mut out)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(NsStringEncoding.from_raw(primary_raw), if out.o0_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(out.o0_raw)) }, out.o1 != 0u64)",
    ),
    content="true",
  )
  // Extern op in the per-class bridge service; inherited wrapper on
  // NSMutableString points at the same defining-class C symbol.
  inspect(
    out.blood.contains(
      "fn string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge(data: u64, encodingOptions: u64, mut out: NsstringStringEncodingForDataEncodingOptionsConvertedStringUsedLossyConversionOut) -> u64 = \"blood_foundation_nsstring_string_encoding_for_data_encoding_options_converted_string_used_lossy_conversion_bridge\";",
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
    out.blood.contains("pub extern service NsMutableStringSysBridge {"),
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
      "pub fn nsmutablestring_apply_transform_reverse_range_updated_range(obj: objc.Id<NsMutableString>, transform: objc.Id<objc.NsString>, reverse: bool, move range: NsRange) -> (bool, NsRange) needs { NsMutableStringSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "NsMutableStringSysBridge.apply_transform_reverse_range_updated_range_bridge(objc.Id.raw_value<NsMutableString>(obj), objc.Id.raw_value<objc.NsString>(transform), if reverse { 1u64 } else { 0u64 }, range.location, range.length, mut out)",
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
      "pub fn nsstring_complete_path_into_string_case_sensitive_matches_into_array_filter_types(obj: objc.Id<objc.NsString>, caseSensitive: bool, filterTypes: objc.Id<NsArray>) -> (u64, Option<objc.Id<objc.NsString> >, Option<objc.Id<NsArray> >) needs { NsStringSysBridge } {",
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
test "blood bridge skips: unconfirmed selector; out-only Option<Id>-first natural" {
  let out = blood_bridge_fixture_out()
  let mut found_unconfirmed = false
  let mut found_parser = false
  for s in out.skips {
    if s.contains("NSString mysteryOut:") &&
      s.contains("bridge: selector unconfirmed (colon count != arg count)") {
      found_unconfirmed = true
    }
    if s.contains("tuple first element Option<Id<>>") {
      found_parser = true
    }
  }
  inspect(found_unconfirmed, content="true")
  inspect(found_parser, content="false")
  // Out-only Option<Id>-first shape (`fetchInto:`: object primary +
  // object out, no scalar/range lane) emits in natural order — the
  // linguisticTagsInRange:/bound-streams Python round-6 analog.
  inspect(
    out.blood.contains(
      "pub fn nsstring_fetch_into(obj: objc.Id<objc.NsString>) -> (Option<objc.Id<objc.NsString> >, Option<objc.Id<objc.NsString> >) needs { NsStringSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(if primary_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(primary_raw)) }, if out.o0_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<objc.NsString>(out.o0_raw)) })",
    ),
    content="true",
  )
  // No wrapper/op text for the skipped shape in gen.blood.
  inspect(out.blood.contains("mysteryOut"), content="false")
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
      "pub fn nsstring_scan_into_count_into(obj: objc.Id<objc.NsString>) -> (u64, Option<objc.Id<objc.NsString> >, Option<objc.Id<objc.NsString> >) needs { NsStringSysBridge } {",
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
      "pub fn widgetdelegate_widget_did_finish_into(obj: objc.Id<WidgetDelegate>) -> (bool, Option<objc.Id<WidgetDelegate> >) needs { WidgetDelegateSysBridge } {",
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

///|
test "blood bridge bound streams: unit-primary Option-first natural order" {
  let out = blood_bridge_fixture_out()
  // Unit primary + two object outs: natural (Option<Id<A>>, Option<Id<B>>)
  // order, no rotation partner and no parser-limitation skip.
  inspect(
    out.blood.contains(
      "pub fn nsstream_get_bound_streams_with_buffer_size_input_stream_output_stream(bufferSize: u64) -> (Option<objc.Id<NsInputStream> >, Option<objc.Id<NsOutputStream> >) needs { NsStreamSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "let _ = NsStreamSysBridge.get_bound_streams_with_buffer_size_bridge(bufferSize, mut out)",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "(if out.o0_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<NsInputStream>(out.o0_raw)) }, if out.o1_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<NsOutputStream>(out.o1_raw)) })",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "[NSStream getBoundStreamsWithBufferSize:a_bufferSize inputStream:&o0_local outputStream:&o1_local];",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains(
      "uint64_t blood_foundation_nsstream_get_bound_streams_with_buffer_size_input_stream_output_stream_bridge(uint64_t bufferSize, BloodNsstreamGetBoundStreamsWithBufferSizeInputStreamOutputStreamOut *out)",
    ),
    content="true",
  )
}

///|
/// Pointer+count fixture: `...WithObjects:count:` family shapes
/// mirror parsed Foundation IR (`const[]` input spellings, `cnt`
/// trailing arg, `instancetype` returns), plus a void count method,
/// a sibling-param count method, and an output-buffer
/// `getObjects:andKeys:count:` that must NOT become a count bridge.
fn blood_count_bridge_fixture_ir() -> HeaderIr {
  let const_arr = bt("ObjectType _Nonnull const[]", "^@", Some("nullable"))
  let const_keys = bt(
    "KeyType<NSCopying> _Nonnull const[]",
    "^@",
    Some("nullable"),
  )
  let out_buf = bt("ObjectType _Nonnull[]", "^@", Some("nullable"))
  let cnt_ty = bt("NSUInteger", "Q", None)
  let inst = bt("instancetype", "@", Some("nonnull"))
  let void_ty = bt("void", "v", None)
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
        name: "NSArray",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: true,
            selector: "arrayWithObjects:count:",
            return_ty: inst,
            args: [
              { name: "objects", ty: const_arr, },
              { name: "cnt", ty: cnt_ty, },
            ],
          },
          {
            class_method: false,
            selector: "initWithObjects:count:",
            return_ty: inst,
            args: [
              { name: "objects", ty: const_arr, },
              { name: "cnt", ty: cnt_ty, },
            ],
          },
          {
            class_method: false,
            selector: "addObjects:count:",
            return_ty: void_ty,
            args: [
              { name: "objects", ty: const_arr, },
              { name: "count", ty: cnt_ty, },
            ],
          },
          {
            class_method: false,
            selector: "replaceObjectsInRange:withObjects:count:",
            return_ty: void_ty,
            args: [
              { name: "range", ty: bns_range(), },
              { name: "objects", ty: const_arr, },
              { name: "count", ty: cnt_ty, },
            ],
          },
          {
            class_method: false,
            selector: "getObjects:andKeys:count:",
            return_ty: void_ty,
            args: [
              { name: "objects", ty: out_buf, },
              { name: "keys", ty: out_buf, },
              { name: "count", ty: cnt_ty, },
            ],
          },
        ],
      },
      {
        name: "NSDictionary",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: true,
            selector: "dictionaryWithObjects:forKeys:count:",
            return_ty: inst,
            args: [
              { name: "objects", ty: const_arr, },
              { name: "keys", ty: const_keys, },
              { name: "cnt", ty: cnt_ty, },
            ],
          },
        ],
      },
      {
        name: "NSMutableArray",
        super_name: Some("NSArray"),
        framework: "Foundation",
        methods: [],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
}

///|
fn blood_count_bridge_fixture_out() -> EmittedBlood {
  blood_count_bridge_fixture_ir()
  .emit_blood_with_config(
    "foundation.generated.m",
    TranslationConfig::empty(),
    BloodOptions::new("foundation", "Foundation"),
  )
  .unwrap()
}

///|
test "blood count bridge: factory/init/dict extern ops + bridge.m bodies" {
  let out = blood_count_bridge_fixture_out()
  // Blood ops live in the receiving class services (Python shape):
  // class factories take no cls param; init takes the receiver.
  inspect(
    out.blood.contains(
      "fn array_with_objects_count(@ptr objects: [u64], count: u64) -> objc.Id<NsArray> = \"blood_foundation_nsarray_array_with_objects_count\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn init_with_objects_count(obj: objc.Id<NsArray>, @ptr objects: [u64], count: u64) -> objc.Retained<NsArray> = \"blood_foundation_nsarray_init_with_objects_count\";",
    ),
    content="true",
  )
  // Synthetic alloc+init composite (round14 S2, Python new_* mode):
  // NSArray only, no receiver param, Retained return.
  inspect(
    out.blood.contains(
      "fn new_with_objects_count(@ptr objects: [u64], count: u64) -> objc.Retained<NsArray> = \"blood_foundation_nsarray_new_with_objects_count\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn dictionary_with_objects_for_keys_count(@ptr objects: [u64], @ptr keys: [u64], count: u64) -> objc.Id<NsDictionary> = \"blood_foundation_nsdictionary_dictionary_with_objects_for_keys_count\";",
    ),
    content="true",
  )
  // Inherited factory on the subclass: own extern op + C capture.
  inspect(
    out.blood.contains(
      "fn array_with_objects_count(@ptr objects: [u64], count: u64) -> objc.Id<NsMutableArray> = \"blood_foundation_nsmutablearray_array_with_objects_count\";",
    ),
    content="true",
  )
  // bridge.m C bodies: verbatim-selector forwards.
  inspect(
    out.bridge_m.contains(
      "void *blood_foundation_nsarray_array_with_objects_count(void **objects, int64_t count) {\n  return [objc_getClass(\"NSArray\") arrayWithObjects:objects count:(NSUInteger)count];\n}",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "void *blood_foundation_nsarray_init_with_objects_count(void *obj, void **objects, int64_t count) {\n  return [(id)obj initWithObjects:objects count:(NSUInteger)count];\n}",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "void *blood_foundation_nsarray_new_with_objects_count(void **objects, int64_t count) {\n  return [[objc_getClass(\"NSArray\") alloc] initWithObjects:objects count:(NSUInteger)count];\n}",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "void *blood_foundation_nsdictionary_dictionary_with_objects_for_keys_count(void **objects, void **keys, int64_t count) {\n  return [objc_getClass(\"NSDictionary\") dictionaryWithObjects:objects forKeys:keys count:(NSUInteger)count];\n}",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "return [objc_getClass(\"NSMutableArray\") arrayWithObjects:objects count:(NSUInteger)count];",
    ),
    content="true",
  )
  inspect(out.bridge_m.contains("#import <objc/runtime.h>"), content="true")
  // Manifest links bridge.m (no pack bridges in this fixture).
  inspect(out.manifest.contains("c_sources: [\"bridge.m\"]"), content="true")
  inspect(
    out.manifest.contains(
      "\"blood_foundation_nsarray_array_with_objects_count\"",
    ),
    content="true",
  )
  inspect(out.coverage.contains("emitted-bridge"), content="true")
}

///|
test "blood count bridge skips: void return, sibling param, output buffer" {
  let out = blood_count_bridge_fixture_out()
  let mut found_void = false
  let mut found_sibling = false
  let mut found_buffer = false
  for s in out.skips {
    if s.contains("NSArray addObjects:count:") &&
      s.contains("variadic bridge: non-Id return ()") {
      found_void = true
    }
    if s.contains("NSArray replaceObjectsInRange:withObjects:count:") &&
      s.contains("variadic bridge: sibling params unsupported (phase-2)") {
      found_sibling = true
    }
    if s.contains("NSArray getObjects:andKeys:count:") &&
      s.contains("out-param needs C bridge") {
      found_buffer = true
    }
  }
  inspect(found_void, content="true")
  inspect(found_sibling, content="true")
  // Output buffers keep the pre-existing generic bucket untouched.
  inspect(found_buffer, content="true")
  inspect(out.blood.contains("nsarray_add_objects_count"), content="false")
  inspect(
    out.blood.contains("nsarray_get_objects_and_keys_count"),
    content="false",
  )
}

///|
test "blood bool-out pack bridges: fileExists/glyph tuples (round14 S2)" {
  // Lone `BOOL *` out + word primary -> pack bridge tuple
  // (Python fitted `(Bool, Bool)` / `(CGGlyph, Bool)` parity);
  // a lone `NSUInteger *` out stays a plain mut-out op and a
  // record primary never enters the bridge lane.
  let bool_out = bt("BOOL *", "^B", None)
  let bool_ty = bt("BOOL", "B", None)
  let ir : HeaderIr = {
    classes: [
      {
        name: "NSObject",
        super_name: None,
        framework: "Foundation",
        methods: [],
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
        ],
      },
      {
        name: "NSFileManager",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "fileExistsAtPath:isDirectory:",
            return_ty: bool_ty,
            args: [
              { name: "path", ty: bns(), },
              { name: "isDirectory", ty: bool_out, },
            ],
          },
        ],
      },
      {
        name: "NSLayoutManager",
        super_name: Some("NSObject"),
        framework: "AppKit",
        methods: [
          {
            class_method: false,
            selector: "glyphAtIndex:isValidIndex:",
            return_ty: bt("CGGlyph", "I", None),
            args: [
              { name: "glyphIndex", ty: bt("NSUInteger", "Q", None), },
              { name: "isValidIndex", ty: bool_out, },
            ],
          },
        ],
      },
      {
        name: "NSWidget",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "totalCount:",
            return_ty: bool_ty,
            args: [{ name: "total", ty: bt("NSUInteger *", "^Q", None), }],
          },
          {
            class_method: false,
            selector: "rangeWithBoolOut:",
            return_ty: bns_range(),
            args: [{ name: "flag", ty: bool_out, }],
          },
        ],
      },
    ],
    functions: [],
    constants: [],
    docs: Map([]),
  }
  let out = ir
    .emit_blood_with_config(
      "x.generated.m",
      TranslationConfig::empty(),
      BloodOptions::new("foundation", "Foundation"),
    )
    .unwrap()
  // File-manager tuple bridge: service, extern op, wrapper, C body.
  inspect(
    out.blood.contains("pub extern service NsFileManagerSysBridge {"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn file_exists_at_path_is_directory_bridge(obj_raw: u64, path: u64, mut out: NsfilemanagerFileExistsAtPathIsDirectoryOut) -> u64 = \"blood_foundation_nsfilemanager_file_exists_at_path_is_directory_bridge\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nsfilemanager_file_exists_at_path_is_directory(obj: objc.Id<NsFileManager>, path: objc.Id<objc.NsString>) -> (bool, bool) needs { NsFileManagerSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.blood.contains("(primary_raw != 0u64, out.o0 != 0u64)"),
    content="true",
  )
  inspect(
    out.bridge_out.contains("fileExistsAtPath:a_path isDirectory:&o0_local"),
    content="true",
  )
  // Glyph tuple bridge: (u32, bool) primary-first tuple.
  inspect(
    out.blood.contains("pub extern service NsLayoutManagerSysBridge {"),
    content="true",
  )
  inspect(
    out.blood.contains(
      "pub fn nslayoutmanager_glyph_at_index_is_valid_index(obj: objc.Id<NsLayoutManager>, glyphIndex: u64) -> (u32, bool) needs { NsLayoutManagerSysBridge } {",
    ),
    content="true",
  )
  inspect(
    out.bridge_out.contains("glyphAtIndex:a_glyphIndex isValidIndex:&o0_local"),
    content="true",
  )
  // Controls stay plain: ^Q scalar out and record-primary ^B.
  inspect(
    out.blood.contains(
      "fn total_count(obj: objc.Id<NsWidget>, mut total: u64) -> bool;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn range_with_bool_out(obj: objc.Id<NsWidget>, mut flag: bool) -> NsRange;",
    ),
    content="true",
  )
  inspect(out.blood.contains("NsWidgetSysBridge"), content="false")
  inspect(out.coverage.contains("emitted-bridge"), content="true")
}

///|
/// FnIr + `^?` fixture (round7): shapes mirror the parsed Foundation
/// union IR — IMP returns (`methodForSelector:`), elaborated-prototype
/// comparator params (`sortedArrayUsingFunction:context:`), nullable
/// nested-prototype fn pointers (`NSPointerFunctions`), and real
/// `FnIr` rows (opaque-zone, const-decimal-pointer, callback-struct,
/// va_list, pseudo-fn prefixes).
fn blood_fnptr_fixture_ir() -> HeaderIr {
  let cmp_ty = bt(
    "NSInteger (*)(ObjectType _Nonnull, ObjectType _Nonnull, void * _Nullable)",
    "^?",
    Some("nonnull"),
  )
  let hash_ty = bt(
    "NSUInteger (*)(const void * _Nonnull, NSUInteger (* _Nullable)(const void * _Nonnull))",
    "^?",
    Some("nullable"),
  )
  let handler_ty = bt("NSUncaughtExceptionHandler *", "^?", Some("nullable"))
  {
    classes: [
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
        ],
      },
      {
        name: "NSObject",
        super_name: None,
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "methodForSelector:",
            return_ty: bt("IMP", "^?", None),
            args: [{ name: "aSelector", ty: bt("SEL", ":", None), }],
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
            selector: "sortedArrayUsingFunction:context:",
            return_ty: bt("NSArray *", "@", Some("nonnull")),
            args: [
              { name: "comparator", ty: cmp_ty, },
              { name: "context", ty: bt("void *", "^v", Some("nullable")), },
            ],
          },
          {
            class_method: false,
            selector: "sortedArrayUsingFunction:context:hint:",
            return_ty: bt("NSArray *", "@", Some("nonnull")),
            args: [
              { name: "comparator", ty: cmp_ty, },
              { name: "context", ty: bt("void *", "^v", Some("nullable")), },
              { name: "hint", ty: bt("NSData *", "@", Some("nullable")), },
            ],
          },
        ],
      },
      {
        name: "NSMutableArray",
        super_name: Some("NSArray"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "sortUsingFunction:context:",
            return_ty: bt("void", "v", None),
            args: [
              { name: "compare", ty: cmp_ty, },
              { name: "context", ty: bt("void *", "^v", Some("nullable")), },
            ],
          },
        ],
      },
      {
        name: "NSInvocation",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "invokeUsingIMP:",
            return_ty: bt("void", "v", None),
            args: [{ name: "imp", ty: bt("IMP", "^?", Some("nonnull")), }],
          },
        ],
      },
      {
        name: "NSPointerFunctions",
        super_name: Some("NSObject"),
        framework: "Foundation",
        methods: [
          {
            class_method: false,
            selector: "hashFunction",
            return_ty: hash_ty,
            args: [],
          },
          {
            class_method: false,
            selector: "setHashFunction:",
            return_ty: bt("void", "v", None),
            args: [{ name: "value", ty: hash_ty, }],
          },
        ],
      },
    ],
    functions: [
      {
        name: "NSStringFromSelector",
        framework: "Foundation",
        return_ty: bns(),
        args: [{ name: "aSelector", ty: bt("SEL", ":", None), }],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSUnionRange",
        framework: "Foundation",
        return_ty: bns_range(),
        args: [{ name: "a", ty: bns_range(), }, { name: "b", ty: bns_range(), }],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSGetUncaughtExceptionHandler",
        framework: "Foundation",
        return_ty: handler_ty,
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSSetUncaughtExceptionHandler",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [{ name: "", ty: handler_ty, }],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSZoneMalloc",
        framework: "Foundation",
        return_ty: bt("void *", "^v", Some("nonnull")),
        args: [
          { name: "zone", ty: bt("NSZone *", "^{_NSZone=}", Some("nonnull")), },
          { name: "size", ty: bt("NSUInteger", "Q", None), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSDecimalCompare",
        framework: "Foundation",
        return_ty: bt("NSComparisonResult", "q", None),
        args: [
          {
            name: "leftOperand",
            ty: bt(
              "const NSDecimal *",
              "r^{?=b8b4b1b1b18[8S]}",
              Some("nonnull"),
            ),
          },
          {
            name: "rightOperand",
            ty: bt(
              "const NSDecimal *",
              "r^{?=b8b4b1b1b18[8S]}",
              Some("nonnull"),
            ),
          },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSCreateHashTable",
        framework: "Foundation",
        return_ty: bt("NSHashTable *", "@", Some("nonnull")),
        args: [
          {
            name: "callBacks",
            ty: bt("NSHashTableCallBacks", "{?=^?^?^?^?^?}", None),
          },
          { name: "capacity", ty: bt("NSUInteger", "Q", None), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "VTCreateTable",
        framework: "Foundation",
        return_ty: bt("VTTable *", "@", Some("nonnull")),
        args: [
          {
            name: "valueCallBacks",
            ty: bt("VTValueCallBacks", "{?=^?^?^?}", None),
          },
          { name: "capacity", ty: bt("NSUInteger", "Q", None), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSLogv",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [
          { name: "format", ty: bns(), },
          { name: "args", ty: bt("va_list", "*", None), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSGetSizeAndAlignment",
        framework: "Foundation",
        return_ty: bt("const char *", "r*", Some("nonnull")),
        args: [
          { name: "typePtr", ty: bt("const char *", "r*", Some("nonnull")), },
          { name: "sizep", ty: bt("NSUInteger *", "^Q", Some("nullable")), },
          { name: "alignp", ty: bt("NSUInteger *", "^Q", Some("nullable")), },
        ],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NSFoo",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "NsFoo",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@sym:SomeNotification",
        framework: "Foundation",
        return_ty: bns(),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@sym:SomeVersionNumber",
        framework: "Foundation",
        return_ty: bt("double", "d", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        // Unaudited nullability: Option<Id<...>> getter form (live-probed).
        name: "@sym:SomeOptionalNotification",
        framework: "Foundation",
        return_ty: bt("NSString *", "@", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@sym:SomeRangeValue",
        framework: "Foundation",
        return_ty: bns_range(),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@conforms:NSString:NSCopying",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
      {
        name: "@opaque:MyThing",
        framework: "Foundation",
        return_ty: bt("void", "v", None),
        args: [],
        returns_retained: false,
        returns_not_retained: false,
      },
    ],
    constants: [],
    docs: Map([]),
  }
}

///|
fn blood_fnptr_fixture_out() -> EmittedBlood {
  blood_fnptr_fixture_ir()
  .emit_blood_with_config(
    "foundation.generated.m",
    TranslationConfig::empty(),
    BloodOptions::new("foundation", "Foundation"),
  )
  .unwrap()
}

///|
test "blood caret-question: IMP returns, comparator params, nullable fn pointers" {
  let out = blood_fnptr_fixture_out()
  // IMP return crosses as a raw Ptr<u8> word (MoonBit Ptr / phase-1
  // @Objc2Runtime.Ptr parity), own and inherited.
  inspect(
    out.blood.contains(
      "fn method_for_selector(obj: objc.Id<objc.AnyObj>, aSelector: objc.ObjcSel) -> std.ffi.Ptr<u8>;",
    ),
    content="true",
  )
  inspect(out.blood.contains("fn method_for_selector("), content="true")
  // Elaborated comparator prototype: raw word param; nullable void*
  // context stays Option<Ptr<u8>>.
  inspect(
    out.blood.contains(
      "fn sorted_array_using_function_context(obj: objc.Id<NsArray>, comparator: std.ffi.Ptr<u8>, context: Option<std.ffi.Ptr<u8>>) -> objc.Id<NsArray>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn sorted_array_using_function(obj: objc.Id<NsArray>, comparator: std.ffi.Ptr<u8>, context: Option<std.ffi.Ptr<u8>>, hint: Option<objc.Id<objc.NsData>>) -> objc.Id<NsArray>;",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn sort_using_function(obj: objc.Id<NsMutableArray>, compare: std.ffi.Ptr<u8>, context: Option<std.ffi.Ptr<u8>>);",
    ),
    content="true",
  )
  // Nullable nested-prototype fn pointer wraps Option on both sides.
  inspect(out.blood.contains("fn hash_function("), content="true")
  inspect(
    out.blood.contains(
      "fn set_hash_function(obj: objc.Id<NsPointerFunctions>, value: Option<std.ffi.Ptr<u8>>);",
    ),
    content="true",
  )
  inspect(out.blood.contains("-> Option<std.ffi.Ptr<u8>>;"), content="true")
  // IMP-typed param (nonnull) is a plain raw word.
  inspect(out.blood.contains("imp: std.ffi.Ptr<u8>"), content="true")
  // No ^? record skips any more in this fixture.
  let mut found_caret_skip = false
  for s in out.skips {
    if s.contains("unsupported encode ^?") {
      found_caret_skip = true
    }
  }
  inspect(found_caret_skip, content="false")
}

///|
test "blood FnIr: CFnsSys extern ops, slug dedup, struct-pointer words" {
  let out = blood_fnptr_fixture_out()
  inspect(out.blood.contains("pub extern service CFnsSys {"), content="true")
  inspect(
    out.blood.contains(
      "fn ns_string_from_selector(aSelector: objc.ObjcSel) -> objc.Id<objc.NsString> = \"NSStringFromSelector\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn ns_union_range(move a: NsRange, move b: NsRange) -> NsRange = \"NSUnionRange\";",
    ),
    content="true",
  )
  // ^? returns/params on C functions: nullable wraps Option.
  inspect(
    out.blood.contains(
      "fn ns_get_uncaught_exception_handler() -> Option<std.ffi.Ptr<u8>> = \"NSGetUncaughtExceptionHandler\";",
    ),
    content="true",
  )
  inspect(
    out.blood.contains(
      "fn ns_set_uncaught_exception_handler(arg0: Option<std.ffi.Ptr<u8>>) = \"NSSetUncaughtExceptionHandler\";",
    ),
    content="true",
  )
  // Opaque empty-body struct pointer (NSZone *) crosses as a raw word.
  inspect(
    out.blood.contains(
      "fn ns_zone_malloc(zone: std.ffi.Ptr<u8>, size: u64) -> std.ffi.Ptr<u8> = \"NSZoneMalloc\";",
    ),
    content="true",
  )
  // Const bitfield-struct pointer (NSDecimal *) crosses as a raw word.
  inspect(
    out.blood.contains(
      "fn ns_decimal_compare(leftOperand: std.ffi.Ptr<u8>, rightOperand: std.ffi.Ptr<u8>) -> i64 = \"NSDecimalCompare\";",
    ),
    content="true",
  )
  // By-value callback struct: ^? fields are raw Ptr<u8> words.
  inspect(out.blood.contains("pub struct VtValueCallBacks {"), content="true")
  inspect(
    out.blood.contains(
      "fn vt_create_table(move valueCallBacks: VtValueCallBacks, capacity: u64) -> objc.Id<objc.AnyObj> = \"VTCreateTable\";",
    ),
    content="true",
  )
  // char* return raw Ptr, CStr param, scalar outs as mut (plain-path
  // convention shared with methods).
  inspect(
    out.blood.contains(
      "fn ns_get_size_and_alignment(typePtr: std.ffi.CStr, mut sizep: u64, mut alignp: u64) -> std.ffi.Ptr<u8> = \"NSGetSizeAndAlignment\";",
    ),
    content="true",
  )
  // Slug dedup: NSFoo/NsFoo snake-collide; second op suffixes _2, IR
  // order preserved, C symbol untouched.
  inspect(out.blood.contains("fn ns_foo() = \"NSFoo\";"), content="true")
  inspect(out.blood.contains("fn ns_foo_2() = \"NsFoo\";"), content="true")
  // Manifest carries emitted C symbols + method selectors.
  for
    sym in [
      "NSUnionRange", "NSStringFromSelector", "methodForSelector:", "sortedArrayUsingFunction:context:",
    ] {
    inspect(out.manifest.contains("\"\{sym}\""), content="true")
  }
  inspect(out.coverage.contains("\"status\":\"emitted\""), content="true")
  inspect(out.coverage.contains("\"kind\":\"c-function\""), content="true")
}

///|
test "blood FnIr skips: va_list, too-wide callbacks, pseudo-fn prefixes" {
  let out = blood_fnptr_fixture_out()
  let mut found_va = false
  let mut found_wide = false
  let mut found_sym = false
  let mut found_struct_var = false
  let mut found_conforms = false
  let mut found_opaque = false
  for s in out.skips {
    if s.contains("@fn NSLogv:") &&
      s.contains("C function: va_list param unsupported") {
      found_va = true
    }
    if s.contains("@fn NSCreateHashTable:") &&
      s.contains("C function: struct too wide") {
      found_wide = true
    }
    if s.contains("@fn @sym:SomeNotification:") &&
      s.contains("pseudo-fn @sym: deferred (extern var)") {
      found_sym = true
    }
    if s.contains("@fn @sym:SomeRangeValue:") &&
      s.contains("extern var: unsupported type NsRange") {
      found_struct_var = true
    }
    if s.contains("@fn @conforms:NSString:NSCopying:") &&
      s.contains("pseudo-fn @conforms: deferred (conformance input)") {
      found_conforms = true
    }
    if s.contains("@fn @opaque:MyThing:") &&
      s.contains("pseudo-fn @opaque: deferred (opaque typedef input)") {
      found_opaque = true
    }
  }
  inspect(found_va, content="true")
  inspect(found_wide, content="true")
  // `@sym:` rows emit ConstsSys getters now (no blanket deferral);
  // the struct-typed var keeps a precise skip.
  inspect(found_sym, content="false")
  inspect(found_struct_var, content="true")
  inspect(found_conforms, content="true")
  inspect(found_opaque, content="true")
  // Skipped C names never reach the manifest; no deferred bucket text.
  inspect(out.manifest.contains("\"NSLogv\""), content="false")
  inspect(out.manifest.contains("@sym:"), content="false")
  inspect(out.coverage.contains("C function deferred to M2"), content="false")
}

///|
test "blood ConstsSys: extern var getter ops and bridge.m bodies" {
  let out = blood_fnptr_fixture_out()
  // Object-pointer var: Id-typed op over a void* C getter.
  inspect(
    out.blood.contains(
      "pub extern service ConstsSys {\n    fn some_notification() -> objc.Id<objc.NsString> = \"blood_foundation_sym_some_notification\";",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "void * blood_foundation_sym_some_notification(void) {\n  void **p = (void **)dlsym(RTLD_DEFAULT, \"SomeNotification\");\n  return p ? *p : (void *)0;\n}",
    ),
    content="true",
  )
  inspect(out.bridge_m.contains("#include <dlfcn.h>"), content="true")
  // Scalar var: encode-mapped C return type, value cast.
  inspect(
    out.blood.contains(
      "fn some_version_number() -> f64 = \"blood_foundation_sym_some_version_number\";",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains(
      "double blood_foundation_sym_some_version_number(void) {\n  double *p = (double *)dlsym(RTLD_DEFAULT, \"SomeVersionNumber\");\n  return p ? *p : (double)0;\n}",
    ),
    content="true",
  )
  // Unaudited-nullability var: Option<Id<...>> over the same getter.
  inspect(
    out.blood.contains(
      "fn some_optional_notification() -> Option<objc.Id<objc.NsString>> = \"blood_foundation_sym_some_optional_notification\";",
    ),
    content="true",
  )
  inspect(
    out.bridge_m.contains("dlsym(RTLD_DEFAULT, \"SomeOptionalNotification\")"),
    content="true",
  )
  // Manifest admits the getter symbols; coverage marks extern-var.
  inspect(
    out.manifest.contains("\"blood_foundation_sym_some_notification\""),
    content="true",
  )
  inspect(out.coverage.contains("\"kind\":\"extern-var\""), content="true")
  inspect(
    out.coverage.contains(
      "\"class\":\"@fn\",\"method\":\"some_notification\",\"selector\":\"@sym:SomeNotification\"",
    ),
    content="true",
  )
}
