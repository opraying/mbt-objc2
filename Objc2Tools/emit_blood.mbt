///|
/// Phase-2 M0 prototype: `HeaderIr` -> Blood `@objc` bindings.
///
/// Design: blood-objc/docs/PHASE2_DESIGN.md §4 (M0 slice, §6 step 1).
/// Input is the same post-`config.apply` IR the MoonBit emitter consumes;
/// selectors are copied verbatim from `MethodIr.selector` (no snake-case
/// reconstruction — that phase-1 loss does not exist here).
///
/// M0 scope (honest boundaries, see FINDINGS.md in the prototype tree):
/// - Types: scalars, `Id`/`Retained` objects, `Option` nullability,
///   `CStr`/`Ptr<u8>` pointers, `@ptr` buffers, `mut` scalar outs,
///   by-value `@repr(C)` structs (<=4 scalar leaves), tab-extension
///   Blocks (`objc.ObjcBlock<fn(...)>`) + deduplicated makers.
/// - `NSError **` methods emit the guarded raise trampoline (design
///   §4.7 option B, mirroring the phase-1 Python `emit_raise`): a plain
///   `@objc` op carrying a trailing `mut error_slot: RaiseErrorSlot`, an
///   `@c_symbol` `_callback` accessor, a word-packed ctx struct, an `@c_fn`
///   body calling the plain op under `RaiseMemSys`, and a `fails
///   { objc.Exception }` wrapper (alloc outside the guard for `init`
///   families; failed init forgets the alloc placeholder, success
///   returns the `Retained` result word). Eligibility mirrors Python
///   where IR carries the fact: the `NSError **` is the true error
///   marker (`error_out_index`); availability-only raises have no such
///   arg in IR and demote to plain ops. Raises with >= 2 `Id` params
///   cross every `Id` as one `u64` ctx word (Python round-6 parity,
///   live-proven on `copyItemAtPath:toPath:error:`). Inherited raises
///   emit per subclass exactly where `config.apply` materialized the
///   copy onto that subclass (Python/MoonBit parity — see
///   `blood_emit_raise_method`); superclass-walk-only candidates,
///   non-trailing error slots,
///   uncrossable ctx params/returns, and a missing
///   `NsStringSys`/`NsErrorSys` home (same package, or a declared
///   `foundation` dep — cross-package qualified refs, Python
///   round-4 parity) SKIP with precise reasons (never guess
///   a selector). Non-raise out shapes (`id *`, struct-by-value outs,
///   double outs) emit a C pack bridge into `bridge_out.m` (Python
///   `emit_pack_bridge` parity, §4.6): primary return is the C return
///   word, out lanes ride one `@repr(C)` out struct crossed by `mut`,
///   and the Blood wrapper folds lanes into a tuple (`Option<Id<T>>`
///   for object lanes; emitted in natural order, rotated last only
///   when an `Option<Id>` primary exists alongside outs whose first
///   lane is non-object — Python round-6 tupleopt parity, probed on
///   Blood 0.0.19). IR arg order IS selector order (colon-count
///   checked), so placement is certain; unsupported lane/param shapes
///   SKIP precisely. Raise+`id *` combos stay skiplisted (Python
///   parity); raise+scalar-ref crosses via the trampoline ctx above.
/// - Pointer+count selectors (`...WithObjects:count:` family) emit a
///   plain-extern C count bridge into `bridge.m` (Python
///   `emit_variadic_bridge` parity): the Blood op in `<Marker>Sys` takes
///   `@ptr <arr>: [u64]` raw element words + trailing `count: u64`;
///   the C function forwards to the verbatim selector (class captured
///   via `objc_getClass`; factory +0 / init +1 ownership mirrors the
///   plain path). Input arrays are IR `const[]` `^@` spellings;
///   output buffers (`getObjects:...`), sibling params, and
///   non-`Id` returns SKIP precisely.
/// - `FnIr` C functions emit plain extern ops in `CFnsSys` (§4.10):
///   type mapping reuses `blood_type` under the `FnParam`/`FnReturn`
///   positions; ineligible shapes SKIP with precise `C function: ...`
///   reasons and pseudo-fns (`@conforms:`/`@opaque:`/`@typedef:`)
///   SKIP with `pseudo-fn ...` reasons (never guessed). `@sym:` extern
///   variables have no Blood extern-var form (probed refusals in
///   FINDINGS): eligible rows emit `ConstsSys` ops backed by generated
///   C getters in `bridge.m` returning the variable's value (the
///   proven `void *` -> `Id` ABI of the count bridges); ineligible
///   rows SKIP with precise `extern var: ...` reasons.
/// - `^?` C-function-pointer/IMP types (encode `^?`, no enriched
///   signature in IR) cross as raw `std.ffi.Ptr<u8>` words (`Option<`
///   when nullable), mirroring MoonBit's `Ptr` and phase-1's
///   `@Objc2Runtime.Ptr` -> `Ptr<u8>` mapping: callers pass `NULL` or a
///   `@c_fn` thunk's address (`CFn.raw()` under `std.Unsafe`). Opaque /
///   const struct pointers on C functions likewise cross as `Ptr<u8>`
///   (FnIr positions only; method out-struct pointers still skip).
/// - Enums/bitflags collapse to scalars (§4.5), except groups named in
///   `BloodOptions.enum_wrappers` (seeded: `NSStringEncoding`, mirroring
///   phase-1's transparent wrapper + const table).
/// - Inherited methods are re-emitted per subclass (§4.9 default),
///   selector+kind deduped.
///
/// Output shape mirrors phase-1 `gen.blood` (`pub extern service <Marker>Sys`
/// with `cls` + bare `<snake>` ops, round12 R2) so diffs stay
/// meaningful; free-fn wrappers keep `<class>_<snake>` names.
/// Op-name derivation: C symbols stay on the legacy selector-derived
/// bases; service-op DISPLAY names follow the MoonBit fitted names
/// (`blood_fitted_ops`, blood17) so paired phases agree.

///|
/// Bump when Blood emitter output shape changes. Independent of
/// `EMIT_SCHEMA` (emit_stamp.mbt) so Blood tweaks never bust MoonBit
/// stamps, and vice versa. Folded into `<Pkg>.blood-stamp` files only.
/// blood3: pack-bridge (`bridge_out.m`) emission for out-param shapes.
/// blood4: `FnIr` C-function ops (`GenCFns`) + `^?` C-function-pointer /
/// IMP types crossing as `std.ffi.Ptr<u8>` words.
/// blood5: multi-`Id` raise trampolines (every `Id` param crosses as
/// one `u64` ctx word; Python round-6 parity).
/// blood6: inherited raise trampolines for `config.apply`-materialized
/// subclass copies (superclass-walk candidates still skip).
/// blood7: `bridge.m` count bridges for pointer+count selectors
/// (`...WithObjects:count:` family, `@ptr [u64]` + `count: u64`).
/// blood8: `GenConsts` extern-var getters for `@sym:` rows (C getter
/// bodies in `bridge.m`).
/// blood9: cross-package raise trampolines — when this package does
/// not carry `NSString`/`NSError` but declares a `foundation` dep,
/// error-translation refs qualify as `foundation.GenNSString` /
/// `foundation.GenNSError` / `foundation.NsError` (Python round-4
/// parity); `RaiseHeapSys`/`RaiseMemSys`/`RaiseErrorSlot` stay package-local.
/// blood10: out-only `Option<Id>`-first pack bridges emit in natural
/// order (Python round-6 tupleopt parity; Blood 0.0.19 probes show no
/// tuple-parser generic drop) instead of skipping as a parser
/// limitation. Rotation is retained when an `Option<Id>` primary lane
/// exists alongside outs whose first lane is non-object.
/// blood11: marker casing + wrapper-const naming Python parity —
/// `NS`->`Ns` with verbatim rest (URL/XML/HTTP preserved; only
/// ISO8601/UUID/JSON normalise) and wrapper-group consts screamed
/// (`NSUTF8StringEncoding` -> `NSUTF8_STRING_ENCODING`).
/// blood12: style-only Blood-native layout (round11 emitstyle) —
/// three-line `/// GENERATED` header + coverage line, `namespace
/// <pkg>;` terminator, `///` section lines for the consts/services/
/// bridge/raise-support runs, `@derive` before `@repr` on
/// transparent wrappers. No name, bucket, or symbol changes.
/// blood13: round12 Phase-B renames (r11 audits) — Blood-side names
/// only; emitted C symbols (`@c_symbol`/`@c_fn` strings, `=
/// "<symbol>"` externs, C bridge fn names, manifest `ffi.symbols`)
/// are byte-identical (derived from the legacy op names). Classes
/// land in per-class commits under this one schema bump: R4 marker
/// acronym title-casing (this commit), then R1 services, R3 `cls`,
/// R5 consts, R6 makers, R7 raise services, R8 suffixes, R2 op
/// prefix strip (see round12-emitrenames FINDINGS).
/// blood14: round13 emit-form alignment to the Python generator's
/// post-rename production output (canonical) — Blood-side names
/// only, C symbols frozen as above. Items land in per-item commits
/// under this one schema bump: (1) bridge services
/// `<Marker>BridgeSys` -> `<Marker>SysBridge` (this commit),
/// (2) raise suffixes `_raw` -> `_plain` / `_impl` -> `_body`,
/// (3) `RaiseErrSlot` -> `RaiseErrorSlot`,
/// (4) AnyObj-mapped service stems pinned class-derived
/// (already the emit form; wbtest pins added),
/// (5) subsequent-token acronyms MTL/UI/CG in the marker table.
/// blood15: round14 switch-rehearsal fixes (round13-switch4
/// FINDINGS blockers) — Blood-side names only, C symbols frozen.
/// (1) keyword escaping: bare service ops that spell Blood
/// keywords (`self`/`class`/`test`/`type`/... after the R2 prefix
/// strip) emit raw-identifier escapes (`r#self` etc., Python
/// `register_op` parity) at every op-name emission site — bare
/// `fn self(` failed Blood parse and refused the whole package.
/// (2) missing bridges: `NsFileManagerSysBridge` tuple-out pack
/// bridge, NSLayoutManager glyph pack bridges, NSArray
/// `new_with_objects_count` count bridge.
/// (3) mechanical naming-tail flips vs Python (wrapper/bridge
/// naming construction sites).
/// blood16: round15 emit-tail flips — Blood-side names only, C
/// symbols frozen (maker ops embed no C symbol). Maker slug parity:
/// `blood_maker_name` now applies Python `maker_name`'s exact
/// replacement pipeline (`objc.Id<objc.AnyObj>` -> `id_anyobj`,
/// `Option<` -> `opt_`, `fn(` dropped, ` -> ` -> `_ret_`, ...).
/// Wrapper/bridge/plain op bases stay selector-derived: Python
/// bases are MoonBit fitted names, unavailable in HeaderIr (see
/// round15-emittail FINDINGS for the itemized STOP evidence).
/// blood17: round16 fitted-name display parity — service-op display
/// bases now follow the MoonBit fitted names Python reads (stage-1
/// `public_method_name` incl. config `method_renamed` + `_cls` +
/// uniquify, the `_error`/`_and_return_error` stem drop, completion
/// suffix drop, and labelled short forms; see `blood_fitted_ops`).
/// Blood display names only: C symbols (`@c_symbol`/`@c_fn` strings,
/// `= "<symbol>"` externs, bridge/count fn names, manifest
/// `ffi.symbols`, ctx/struct type names) stay on the legacy
/// selector-derived op bases, byte-identical to blood16.
pub const BLOOD_SCHEMA : String = "blood17"

///|
#derive(Eq)
pub struct EmittedBlood {
  blood : String
  manifest : String
  coverage : String
  skips : Array[String]
  /// `bridge_out.m` C pack bridges (empty when no bridge emitted);
  /// written beside `gen.blood` by the `--blood-out` sibling pass and
  /// linked via the manifest `macos: Link` `c_sources`.
  bridge_out : String
  /// `bridge.m` C count bridges (empty when none emitted); same
  /// sibling-pass writing / manifest linking as `bridge_out`.
  bridge_m : String
}

///|
pub extend EmittedBlood with Eq::{equal, not_equal}

///|
/// Blood-side emit options (design §4.1). `return_overrides` is keyed
/// `Class.selector` (verbatim selector) — the phase-1 `spec.json`
/// equivalent. `only_classes` empty means every class.
#derive(Eq)
pub struct BloodOptions {
  package_name : String
  framework : String
  /// Blood package dependencies (`package.blood` `deps:`, Python
  /// `spec.package.deps` parity). Seeded `["bloodobjc"]` by
  /// `BloodOptions::new`; the `--blood-out` sibling pass widens it
  /// from the unit's `required-crates` (see
  /// `blood_deps_for_config`). A `foundation` dep both legalizes
  /// cross-package raise refs and is emitted in the manifest.
  deps : Array[String]
  emit_inherited : Bool
  only_classes : Array[String]
  return_overrides : Map[String, String]
  enum_wrappers : Map[String, Bool]
  /// `Class\tselector` -> replacement method name (config
  /// `method_renamed`, applied to the Blood op name only — the
  /// `@objc("...")` selector stays verbatim, design §3.2).
  renamed_ops : Map[String, String]
}

///|
pub extend BloodOptions with Eq::{equal, not_equal}

///|
/// Defaults seeded from phase-1 `gen/spec.json` (return overrides) and
/// the phase-1 `NSStringEncoding` wrapper decision.
pub fn BloodOptions::new(
  package_name : String,
  framework : String,
) -> BloodOptions {
  let ro : Map[String, String] = Map([])
  ro.set("NSString.UTF8String", "std.ffi.CStr")
  ro.set("NSString.stringWithUTF8String:", "objc.Id<objc.NsString>")
  ro.set("NSValue.objCType", "std.ffi.CStr")
  let ew : Map[String, Bool] = Map([])
  ew.set("NSStringEncoding", true)
  {
    package_name,
    framework,
    deps: ["bloodobjc"],
    emit_inherited: true,
    only_classes: [],
    return_overrides: ro,
    enum_wrappers: ew,
    renamed_ops: Map([]),
  }
}

///|
/// Blood `deps:` for one SDK unit (Python `spec.package.deps`
/// parity): `bloodobjc` always, plus `foundation` when the unit's
/// `required-crates` (plus its `Cargo.toml` crates) name the
/// Foundation package — e.g. AppKit/UIKit dep `objc2-foundation`,
/// Foundation itself does not. Only Blood packages emit_blood can
/// produce are listed; other framework crates have no Blood package
/// yet and never appear (mirroring phase-1, whose specs dep only
/// `bloodobjc` + `foundation`).
fn blood_deps_for_config(cfg : TranslationConfig) -> Array[String] {
  let deps : Array[String] = ["bloodobjc"]
  for p in cfg.dep_packages() {
    match p {
      "Foundation" =>
        if !deps.contains("foundation") {
          deps.push("foundation")
        }
      _ => ()
    }
  }
  deps
}

///|
#derive(Eq)
enum BloodPos {
  Param
  Return
  BlockArg
  BlockRet
  /// `FnIr` C-function parameter: like `Param`, plus opaque/const
  /// struct pointers cross as raw `Ptr<u8>` words (see `blood_ptr_type`).
  FnParam
  /// `FnIr` C-function return: like `Return`, same pointer exemption.
  FnReturn
}

///|
pub extend BloodPos with Eq::{equal, not_equal}

///|
struct BloodState {
  markers : Map[String, Bool]
  structs : Map[String, String]
  wrappers_used : Map[String, Bool]
  block_sigs : Array[String]
  symbols : Map[String, Bool]
  skips : Array[String]
  coverage : Array[String]
  const_lines : Array[String]
  const_names : Map[String, Bool]
  raise_wrappers : Array[String]
  mut raise_needed : Bool
  /// `NsStringSys` + `NsErrorSys` will both be emitted in this package
  /// (same-package trampoline home, Python parity). When false but
  /// `opts.deps` declares `foundation`, trampolines qualify the
  /// error services cross-package instead (Python round-4 parity).
  mut has_string_error : Bool
  /// Classes whose superclass chain (in this IR) carries an `alloc`
  /// class method — required for guarded `init` trampolines.
  alloc_classes : Map[String, Bool]
  /// Protocol class names in this IR (`is_protocol_ir`): bridge C code
  /// casts receivers/out locals to `id<P>` for these (not class types).
  protocols : Map[String, Bool]
  /// Pack-bridge outputs (Python `emit_pack_bridge` parity): Blood out
  /// structs + C typedefs/fns deduped by defining-class symbol, extern
  /// ops per receiving class, and top-level wrapper functions.
  bridge_structs_blood : Array[String]
  bridge_c_structs : Array[String]
  bridge_c_fns : Array[String]
  bridge_wrappers : Array[String]
  bridge_svc_order : Array[String]
  bridge_svc_ops : Map[String, Array[String]]
  /// C symbols already emitted (defining-class dedupe) and their shape
  /// signatures (inherited re-emissions must match the defining shape).
  bridge_seen : Map[String, Bool]
  bridge_shapes : Map[String, String]
  mut bridge_needed : Bool
  /// `bridge.m` pointer+count bridges (Python `emit_variadic_bridge`
  /// parity): C bodies deduped by symbol (per receiving class).
  count_bridge_c_fns : Array[String]
  count_bridge_seen : Map[String, Bool]
  mut count_bridge_needed : Bool
  /// `ConstsSys` extern-var ops + their C getter bodies in `bridge.m`
  /// (`@sym:` rows; getter emission also sets `count_bridge_needed`).
  const_ops : Array[String]
  const_c_fns : Array[String]
  /// `CFnsSys` extern C-function ops (one line per emitted `FnIr`).
  fn_ops : Array[String]
  mut need_bits_f64 : Bool
  mut need_f64_bits : Bool
  mut need_bits_f32 : Bool
  mut need_f32_bits : Bool
  /// MoonBit fitted public names by defining method (`blood_fitted_ops`):
  /// `DefCls\tclass|instance\tselector` -> snake name. Service-op
  /// DISPLAY bases only; symbols keep the legacy selector bases.
  fitted_ops : Map[String, String]
  /// Service display names already emitted (`Svc\tdisplay`), for the
  /// Python `register_op` collision suffix on fitted displays.
  fitted_svc_used : Map[String, Bool]
}

///|
fn blood_state_new() -> BloodState {
  {
    markers: Map([]),
    structs: Map([]),
    wrappers_used: Map([]),
    block_sigs: [],
    symbols: Map([]),
    skips: [],
    coverage: [],
    const_lines: [],
    const_names: Map([]),
    raise_wrappers: [],
    raise_needed: false,
    has_string_error: false,
    alloc_classes: Map([]),
    protocols: Map([]),
    bridge_structs_blood: [],
    bridge_c_structs: [],
    bridge_c_fns: [],
    bridge_wrappers: [],
    bridge_svc_order: [],
    bridge_svc_ops: Map([]),
    bridge_seen: Map([]),
    bridge_shapes: Map([]),
    bridge_needed: false,
    count_bridge_c_fns: [],
    count_bridge_seen: Map([]),
    count_bridge_needed: false,
    const_ops: [],
    const_c_fns: [],
    fn_ops: [],
    need_bits_f64: false,
    need_f64_bits: false,
    need_bits_f32: false,
    need_f32_bits: false,
    fitted_ops: Map([]),
    fitted_svc_used: Map([]),
  }
}

///|
/// `<Pkg>.blood-stamp` beside the MoonBit stamps (design §4.8). M0 only
/// stores; the try-skip fast path is M1 wiring (documented in FINDINGS).
pub fn blood_stamp_path(pkg : String) -> String {
  "_cache/emit-stamps/\{pkg}.blood-stamp"
}

///|
pub fn blood_stamp_store(pkg : String, material : String) -> Unit {
  if pkg.is_empty() {
    return
  }
  let body = "blood=\{BLOOD_SCHEMA}\nir=\{IR_CACHE_SCHEMA}\n\{material}\n"
  ignore(write_utf8_file(blood_stamp_path(pkg), body))
}

// ---------------------------------------------------------------------------
// Small string helpers (house style: StringBuilder + char loops).
// ---------------------------------------------------------------------------

///|
fn blood_escape(s : String) -> String {
  let buf = StringBuilder()
  for c in s.to_array() {
    if c == '\\' || c == '"' {
      buf.write_char('\\')
    }
    buf.write_char(c)
  }
  buf.to_string()
}

///|
fn blood_json_str(s : String) -> String {
  "\"\{blood_escape(s)}\""
}

///|
fn blood_is_ident(s : String) -> Bool {
  if s.is_empty() {
    return false
  }
  let chars = s.to_array()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    let ok_first = ('A' <= c && c <= 'Z') || ('a' <= c && c <= 'z') || c == '_'
    let ok_rest = ok_first || ('0' <= c && c <= '9')
    if (i == 0 && !ok_first) || (i > 0 && !ok_rest) {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn blood_replace_all(s : String, from : String, to : String) -> String {
  if from.is_empty() || !s.contains(from) {
    return s
  }
  let buf = StringBuilder()
  let mut rest = s
  while rest.contains(from) {
    match rest.split_once(from) {
      Some((a, b)) => {
        buf.write_string(a.to_owned())
        buf.write_string(to)
        rest = b.to_owned()
      }
      None => break
    }
  }
  buf.write_string(rest)
  buf.to_string()
}

///|
/// Acronym table for marker title-casing (round11 styleaudit D4 /
/// Phase-B step 4): longest table key that prefixes `s`, as
/// `(key, replacement)`. Order is longest-first so merged acronym
/// runs split greedily (`HTTPURL` -> `Http` + `Url`, `XMLDTD` ->
/// `Xml` + `Dtd`, `CString` whole-token before `CI`/`CG`).
/// Round13 item 5 adds `MTL`/`UI`/`CG` (Python `_ACRONYM_TABLE`
/// parity): previously emit covered those only via the first-token
/// all-caps fallback, so subsequent tokens stayed verbatim
/// (`...TransientUI`); the table now applies at every token
/// position. `CString` stays ahead of `CG` and `UUID` ahead of
/// `ID`/`UI` in the list.
fn blood_acronym_prefix(s : String) -> (String, String)? {
  for
    (key, rep) in [
      ("ISO8601", "Iso8601"),
      ("CString", "CStr"),
      ("HTTP", "Http"),
      ("UUID", "Uuid"),
      ("JSON", "Json"),
      ("PICT", "Pict"),
      ("URL", "Url"),
      ("XML", "Xml"),
      ("XPC", "Xpc"),
      ("DTD", "Dtd"),
      ("ATS", "Ats"),
      ("EPS", "Eps"),
      ("PDF", "Pdf"),
      ("MTL", "Mtl"),
      ("NS", "Ns"),
      ("ID", "Id"),
      ("GL", "Gl"),
      ("CI", "Ci"),
      ("UI", "Ui"),
      ("CG", "Cg"),
    ] {
    if s.has_prefix(key) {
      return Some((key, rep))
    }
  }
  None
}

///|
/// Title-case one camel token of a class name: greedily rewrite
/// leading acronym-table spans; a first token that is an all-caps
/// run of length >= 2 with no table match title-cases as one word
/// (Python `derive_marker` parity: `CALayer` -> `Ca...`,
/// `UTType` -> `Ut...`, `CGPoint` -> `Cg...`).
fn blood_title_token(token : String, is_first : Bool) -> String {
  let buf = StringBuilder()
  let mut rest = token
  let mut matched = false
  while !rest.is_empty() {
    match blood_acronym_prefix(rest) {
      Some((key, rep)) => {
        buf.write_string(rep)
        rest = rest[key.length():].to_owned()
        matched = true
      }
      None => {
        buf.write_string(rest)
        rest = ""
      }
    }
  }
  if matched {
    return buf.to_string()
  }
  if is_first && token.length() >= 2 {
    let chars = token.to_array()
    let mut all_upper = true
    for c in chars {
      if !('A' <= c && c <= 'Z') {
        all_upper = false
      }
    }
    if all_upper {
      let titled = StringBuilder()
      titled.write_char(chars[0].to_ascii_uppercase())
      let mut i = 1
      while i < chars.length() {
        titled.write_char(chars[i].to_ascii_lowercase())
        i = i + 1
      }
      return titled.to_string()
    }
  }
  token
}

///|
/// Marker naming: camel tokens with acronym-table title-casing
/// (round11 styleaudit D4 — reverses the blood11 "verbatim rest"
/// parity: `NSURLRequest` -> `NsUrlRequest`, `NSXMLParser` ->
/// `NsXmlParser`, `NSHTTPURLResponse` -> `NsHttpUrlResponse`,
/// `NSOpenGLView` -> `NsOpenGlView`, `NSCIImageRep` -> `NsCiImageRep`,
/// `NSSimpleCString` -> `NsSimpleCStr`; the blood11 exceptions stay
/// `ISO8601` -> `Iso8601`, `UUID` -> `Uuid`, `JSON` -> `Json`).
/// Subsequent-token MTL/UI/CG title-case too (round13 item 5):
/// `NSAccessibilityContainsTransientUI` ->
/// `NsAccessibilityContainsTransientUi`.
/// `NSURL`/`NSString`/`NSData` themselves stay upstream `objc.*`
/// handles via `blood_marker` (Python `CLASS_MARKER` parity).
fn blood_marker_name(class_name : String) -> String {
  let toks = blood_split_camel(class_name)
  if toks.is_empty() {
    return class_name
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < toks.length() {
    let tok = toks[i]
    // `split_camel` breaks `CString` into `C` + `String`; the
    // acronym table entry applies to the merged token.
    if tok == "C" && i + 1 < toks.length() && toks[i + 1] == "String" {
      buf.write_string("CStr")
      i = i + 2
    } else {
      buf.write_string(blood_title_token(tok, i == 0))
      i = i + 1
    }
  }
  buf.to_string()
}

///|
/// Per-class service name (round12 R1): `<Marker>Sys` over the
/// acronym-titled marker stem (`NSString` -> `NsStringSys`,
/// `NSURLSession` -> `NsUrlSessionSys`). The `Sys` suffix keeps the
/// service distinct from the marker struct in the same namespace.
/// The stem is always derived from the CLASS name via
/// `blood_marker_name`, never from the registered marker: classes
/// whose marker is the shared `objc.AnyObj` (`NSObject`, `Object`,
/// `NSCoding`, `NSSecureCoding`, `NSItemProviderReading/Writing`,
/// `NSPasteboardReading/Writing`) would otherwise all collide as
/// `AnyObjSys`. Python `svc_stem` parity (round13 item 4 — emit
/// already had the class-derived form; wbtest pins it).
fn blood_service_name(class_name : String) -> String {
  "\{blood_marker_name(class_name)}Sys"
}

///|
/// Pack-bridge companion service name (round13 item 1; round12 R1
/// companion): `<Marker>SysBridge` — Python `bridge_svc_name` parity
/// (the `Sys` stem stays attached to the marker, `Bridge` terminal;
/// round12 emit chose `<Marker>BridgeSys`, python lane chose this form
/// and python is canonical).
fn blood_bridge_service_name(class_name : String) -> String {
  "\{blood_marker_name(class_name)}SysBridge"
}

///|
/// Service-op spelling of a legacy receiver-prefixed op name
/// (round12 R2): strip the single `<emit_cls_lower>_` prefix built
/// at the two op-construction sites (plain path + raise-op base).
/// The legacy prefixed name remains the source for coverage keys
/// on wrapper lanes, wrapper/`_body`/ctx names, and every C symbol
/// (`blood_<pkg>_<opname>...`); only the in-service op name and
/// `Svc.op(...)` call sites use the bare form — the service carries
/// the receiver (round11 styleaudit section 1.2). Baseline census
/// (Foundation + AppKit `--blood-out`): 0 within-service collisions
/// after stripping, bridge services included.
fn blood_strip_op_prefix(emit_cls : String, op : String) -> String {
  let prefix = "\{emit_cls.to_lower()}_"
  if op.has_prefix(prefix) {
    op[prefix.length():].to_owned()
  } else {
    op
  }
}

///|
/// Raw-identifier escape for a bare service-op name that spells a
/// Blood keyword (round14 S1; Python `register_op` parity —
/// Python `KEYWORDS` set plus `test`, a hard Blood keyword whose
/// Python legacy fitted name already carried a trailing `test_`).
/// Applied to the FINAL emitted op name at every emission site
/// (plain ops after the R2 strip — inherited plain ops ride the
/// same site — raise `_plain`/`_callback` spellings, bridge
/// `_bridge` ops, the count-bridge op, `CFnsSys`/`ConstsSys`
/// ops, and the prefixed raise/bridge wrapper `pub fn` names);
/// suffixed forms (`self_plain`, `class_bridge`, `nsobject_self`)
/// never match and pass through unchanged. Escaped and bare
/// spellings are one name in Blood, so declaration and call sites
/// written through the same helper stay consistent; coverage
/// keys keep the bare spelling.
fn blood_escape_keyword(name : String) -> String {
  let keywords : Array[String] = [
    "class", "type", "self", "in", "is", "mut", "move", "where", "fn", "let", "match",
    "loop", "region", "test",
  ]
  if keywords.contains(name) {
    "r#\{name}"
  } else {
    name
  }
}

///|
/// Emitted name for an enum-wrapper group (round12 R4): the group
/// is an ObjC type name (`NSStringEncoding`); its Blood struct and
/// every type reference use the acronym-titled marker form
/// (`NsStringEncoding`).
fn blood_wrapper_name(group : String) -> String {
  blood_marker_name(group)
}

///|
/// True when a Blood type string is the emitted (titled) name of
/// any enum-wrapper group (`blood_type` returns titled names, so
/// ctx-kind classification must recognize them).
fn blood_is_wrapper_bt(opts : BloodOptions, bt : String) -> Bool {
  for group, _ in opts.enum_wrappers {
    if blood_wrapper_name(group) == bt {
      return true
    }
  }
  false
}

///|
/// Python `split_camel` parity: split before an uppercase that follows
/// a lowercase/digit, or before the last uppercase of an acronym run
/// that precedes a lowercase (`UTF16BigEndian` -> `[UTF16, Big, Endian]` forms).
fn blood_split_camel(s : String) -> Array[String] {
  let chars = s.to_array()
  let toks : Array[String] = []
  let mut start = 0
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    let is_upper = 'A' <= c && c <= 'Z'
    let prev_lower_or_digit = i > start &&
      (
        ('a' <= chars[i - 1] && chars[i - 1] <= 'z') ||
        ('0' <= chars[i - 1] && chars[i - 1] <= '9')
      )
    let prev_upper = i > start && 'A' <= chars[i - 1] && chars[i - 1] <= 'Z'
    let next_lower = i + 1 < chars.length() &&
      'a' <= chars[i + 1] &&
      chars[i + 1] <= 'z'
    if is_upper &&
      i > start &&
      (prev_lower_or_digit || (prev_upper && next_lower)) {
      toks.push(s[start:i].to_owned())
      start = i
    }
    i = i + 1
  }
  if start < chars.length() {
    toks.push(s[start:].to_owned())
  }
  toks
}

///|
fn blood_ascii_upper(s : String) -> String {
  let buf = StringBuilder()
  for c in s.to_array() {
    buf.write_char(c.to_ascii_uppercase())
  }
  buf.to_string()
}

///|
/// SCREAMING_SNAKE const naming with word splits (round12 R5,
/// round11 styleaudit D6): split on `_`, `split_camel` each piece,
/// uppercase tokens, rejoin with `_`. A leading merged `NS` token
/// splits as its own word (`NSOrderedAscending` ->
/// `NS_ORDERED_ASCENDING`, `NSUTF8StringEncoding` ->
/// `NS_UTF8_STRING_ENCODING`, `NSASCIIStringEncoding` ->
/// `NS_ASCII_STRING_ENCODING`). Applies to wrapper-group consts
/// and plain consts alike (plain consts stayed verbatim ObjC
/// PascalCase through blood12).
fn blood_const_screaming(objc_name : String) -> String {
  let toks : Array[String] = []
  for piece in objc_name.split("_") {
    for tok in blood_split_camel(piece.to_owned()) {
      if toks.is_empty() &&
        tok.has_prefix("NS") &&
        tok != "NS" &&
        tok.length() > 2 {
        toks.push("NS")
        toks.push(tok[2:].to_owned())
      } else {
        toks.push(tok)
      }
    }
  }
  let upper : Array[String] = []
  for t in toks {
    if !t.is_empty() {
      upper.push(blood_ascii_upper(t))
    }
  }
  upper.join("_")
}

///|
/// Qualified Blood marker for an ObjC class name; registers a local
/// marker when the type is not an upstream `objc.*` handle.
fn blood_marker(state : BloodState, class_name : String) -> String {
  match class_name {
    "NSString" => "objc.NsString"
    "NSData" => "objc.NsData"
    "NSURL" => "objc.NsUrl"
    "NSObject" | "Object" | "AnyObj" => "objc.AnyObj"
    _ => {
      let name = blood_marker_name(class_name)
      state.markers.set(name, true)
      name
    }
  }
}

///|
/// Op-name snake from the verbatim selector: split on `:`, snake each
/// piece with the house `camel_to_snake`, join with `_`.
fn blood_op_snake(selector : String) -> String {
  let buf = StringBuilder()
  let mut first = true
  for piece in selector.split(":") {
    if piece.is_empty() {
      continue
    }
    if !first {
      buf.write_char('_')
    }
    first = false
    buf.write_string(camel_to_snake(piece.to_owned()))
  }
  let mut s = buf.to_string()
  if s.is_empty() {
    s = camel_to_snake(selector)
  }
  s
}

///|
/// Fitted-name table key for one defining method.
fn blood_fitted_key(
  def_cls : String,
  class_method : Bool,
  selector : String,
) -> String {
  let kind = match class_method {
    true => "class"
    false => "instance"
  }
  "\{def_cls}\t\{kind}\t\{selector}"
}

///|
/// Stem of a raising `…_error` / `…_and_return_error` name, mirroring
/// `error_method_stem` (idiom_error.mbt) minus the `Type::` split.
fn blood_error_stem(name : String) -> String? {
  let stem = if name.has_suffix("_and_return_error") {
    name[:name.length() - 17].to_owned()
  } else if name.has_suffix("_error") {
    name[:name.length() - 6].to_owned()
  } else {
    return None
  }
  if !is_plain_ident(stem) ||
    is_mbt_reserved(stem) ||
    is_opaque_builtin_method(stem) ||
    stem.has_suffix("_") {
    None
  } else {
    Some(stem)
  }
}

///|
/// One labelled-form candidate (stage 3 plan, `LabelPlan` parity).
struct BloodLabelPlan {
  key : String
  short : String
  labels : Array[String]
  /// Index in `names` of the first labelled parameter.
  first : Int32
  /// Bare parameter names, `self` placeholder first for instance methods.
  names : Array[String]
  /// Trailing-optional flags aligned with `names`.
  optionals : Array[Bool]
}

///|
/// The class's options-enum groups (`Bitflags[…]` parameter types).
fn blood_bitflags_groups(applied : HeaderIr) -> Map[String, Bool] {
  let groups : Map[String, Bool] = Map([])
  for c in applied.constants {
    if c.options && !c.group.is_empty() {
      groups.set(c.group, true)
    }
  }
  groups
}

///|
fn blood_arg_is_bitflags(ty : TypeIr, groups : Map[String, Bool]) -> Bool {
  groups.contains(clean_objc_spelling(ty.spelling).trim().to_owned())
}

///|
/// Whether a nullable IR type publishes as a MoonBit `T?` parameter
/// (the only shape `rewrite_trailing_optionals` makes optional).
/// SEL (`:`), scalar refs (`^Q`, `^v`, … publish `mut`/`Ptr`) stay
/// positional in MoonBit despite a `nullable` annotation — the
/// round16 inventory showed both directions of this error.
fn blood_ty_nullable_optional(ty : TypeIr) -> Bool {
  let k = encode_key(ty.encode)
  ty.nullability == Some("nullable") && k != ":" && !is_scalar_ptr_encode(k)
}

///|
/// Trailing-optional flags over the public parameters, mirroring
/// `rewrite_trailing_optionals` (idiom_optional.mbt): the trailing run
/// of nullable / option-set parameters becomes optional, with the
/// single-argument exceptions (lone option set; `set_*` / self-named /
/// name-suffixed lone nullable).
fn blood_pub_optionals(
  pub_args : Array[ArgIr],
  bare_names : Array[String],
  current_name : String,
  groups : Map[String, Bool],
) -> Array[Bool] {
  let n = pub_args.length()
  let flags : Array[Bool] = []
  for _ in 0..<n {
    flags.push(false)
  }
  let mut run = 0
  while run < n {
    let a = pub_args[n - 1 - run]
    // Out/array parameters publish non-Option types (`Out[T]`,
    // ArrayView, inout) and never become trailing optionals.
    let out_shape = is_out_param(a.ty) ||
      is_id_out_arg(a) ||
      is_id_array_in(a.ty)
    if !out_shape &&
      (blood_ty_nullable_optional(a.ty) || blood_arg_is_bitflags(a.ty, groups)) {
      run = run + 1
    } else {
      break
    }
  }
  if n == 1 && run == 1 {
    let a = pub_args[0]
    let nullable = blood_ty_nullable_optional(a.ty)
    if !nullable {
      return flags
    }
    let pname = bare_names[0]
    if current_name.has_prefix("set_") ||
      current_name == pname ||
      current_name.has_suffix("_\{pname}") {
      return flags
    }
  }
  let mut t = 0
  while t < run {
    flags[n - 1 - t] = true
    t = t + 1
  }
  flags
}

///|
/// Stage-3 plan for one method at base width `k` (`label_plan` parity,
/// mains only: no `_raw`/`_async`/`new_with_` companions). Public
/// parameters mirror the MoonBit emitter's (stripped outs and folded
/// array counts drop; data outs stay as `Out[T]` params); trampoline,
/// struct ptr/array, and SIMD shapes disqualify (their MoonBit headers
/// take flattened params, so the piece count cannot match there).
fn blood_label_plan(
  meth : MethodIr,
  current_name : String,
  k : Int32,
  config : TranslationConfig,
  groups : Map[String, Bool],
) -> BloodLabelPlan? {
  if current_name.has_suffix("_cls") {
    return None
  }
  if meth_split_struct(meth, config) is Some(_) {
    return None
  }
  let pub_args : Array[ArgIr] = []
  let bare_names : Array[String] = []
  for i, a in meth.args {
    // MoonBit public params drop only stripped outs; data outs stay
    // as `Out[T]` / inout params, and a `count:` right after an id
    // array folds into the array length (emit.mbt param loop).
    if is_stripped_out(a) || is_count_after_array(meth.args, i) {
      continue
    }
    // By-value named structs publish as one parameter; only SIMD
    // spellings (and the struct ptr/array lanes) flatten in MoonBit.
    if struct_array_arg(meth.args, i, config) is Some(_) ||
      struct_ptr_arg(meth.args, i, config) is Some(_) ||
      simd_split(a.ty.spelling) is Some(_) {
      return None
    }
    pub_args.push(a)
    bare_names.push(arg_ident(a, i))
  }
  let pieces = selector_pieces(meth.selector)
  if pieces.iter().any(fn(p) { p.contains("_") }) {
    return None
  }
  let n = pub_args.length()
  let pieces2 : Array[String] = pieces.copy()
  if pieces2.length() == n + 1 && pieces2[pieces2.length() - 1] == "error" {
    ignore(pieces2.pop())
  }
  if pieces2.length() != n || n <= k {
    return None
  }
  let base0 = pieces2[:k].map(piece_ident).join("_")
  if base0 == current_name || !is_plain_ident(base0) {
    return None
  }
  let labels = pieces2[k:].map(piece_ident)
  let self_off = if meth.class_method { 0 } else { 1 }
  let names : Array[String] = []
  if self_off == 1 {
    names.push("self")
  }
  for nm in bare_names {
    names.push(nm)
  }
  for li, label in labels {
    if !is_plain_ident(label) || label == "self" {
      return None
    }
    for lj, other in labels {
      if lj != li && other == label {
        return None
      }
    }
    for j, nm in names {
      if nm == label && j != self_off + k + li {
        return None
      }
    }
  }
  let pub_opts = blood_pub_optionals(pub_args, bare_names, current_name, groups)
  let optionals : Array[Bool] = []
  if self_off == 1 {
    optionals.push(false)
  }
  for o in pub_opts {
    optionals.push(o)
  }
  Some({ key: "", short: base0, labels, first: self_off + k, names, optionals, })
}

///|
/// `blood_label_plan` with the fitted-table key stamped by the caller
/// (the plan itself is class-agnostic).
fn blood_label_plan_for(
  cls_name : String,
  meth : MethodIr,
  current_name : String,
  k : Int32,
  config : TranslationConfig,
  groups : Map[String, Bool],
) -> BloodLabelPlan? {
  match blood_label_plan(meth, current_name, k, config, groups) {
    Some(p) =>
      Some({
        key: blood_fitted_key(cls_name, meth.class_method, meth.selector),
        short: p.short,
        labels: p.labels,
        first: p.first,
        names: p.names,
        optionals: p.optionals,
      })
    None => None
  }
}

///|
/// Group owner exactly as `group_owner` (idiom_labels.mbt): the member
/// extending every other with optional-only extra labels, else the
/// unique fewest-labels member; `None` on a tie. Returns the member
/// index and whether the win extends (siblings stay unrelabelled).
fn blood_label_group_owner(members : Array[BloodLabelPlan]) -> (Int32, Bool)? {
  for idx, cand in members {
    let mut ok = true
    for o in members {
      if o.labels.length() > cand.labels.length() {
        ok = false
        break
      }
      for t, l in o.labels {
        if cand.labels[t] != l {
          ok = false
          break
        }
      }
      if !ok {
        break
      }
      for t in o.labels.length()..<cand.labels.length() {
        if !cand.optionals[cand.first + t] {
          ok = false
          break
        }
      }
      if !ok {
        break
      }
    }
    if ok {
      return Some((idx, true))
    }
  }
  let mut best : Int32 = -1
  let mut tie = false
  for idx, m in members {
    if best < 0 {
      best = idx
    } else if m.labels.length() < members[best].labels.length() {
      best = idx
      tie = false
    } else if m.labels.length() == members[best].labels.length() {
      tie = true
    }
  }
  if tie || best < 0 {
    None
  } else {
    Some((best, false))
  }
}

///|
/// Stage 3 — labelled short forms (`add_labelled_forms` parity):
/// rounds widen the base from one to three selector pieces; per round,
/// same-base groups elect an owner (taken names block the base for
/// that round). Only the elected owner is renamed; an extending win
/// finishes the whole group, others retry wider.
fn blood_labelled_forms(
  applied : HeaderIr,
  config : TranslationConfig,
  ordered : Array[ClassIr],
  current : Map[String, String],
  taken : Map[String, Bool],
) -> Unit {
  let groups = blood_bitflags_groups(applied)
  let done : Map[String, Bool] = Map([])
  for k in 1..<4 {
    let by_short : Map[String, Array[BloodLabelPlan]] = Map([])
    for cls in ordered {
      for meth in cls.methods {
        let key = blood_fitted_key(cls.name, meth.class_method, meth.selector)
        if done.contains(key) {
          continue
        }
        let name = current.get(key).unwrap_or("")
        match blood_label_plan_for(cls.name, meth, name, k, config, groups) {
          Some(p) => {
            let gkey = "\{cls.name}::\{p.short}"
            match by_short.get(gkey) {
              Some(arr) => arr.push(p)
              None => by_short.set(gkey, [p])
            }
          }
          None => ()
        }
      }
    }
    for gkey, members in by_short {
      if taken.contains(gkey) {
        continue
      }
      match blood_label_group_owner(members) {
        Some((idx, extends)) => {
          taken.set(gkey, true)
          let owner = members[idx]
          current.set(owner.key, owner.short)
          done.set(owner.key, true)
          if extends {
            for m in members {
              done.set(m.key, true)
            }
          }
        }
        None => ()
      }
    }
  }
}

///|
/// MoonBit fitted public names for every method of `applied`, computed
/// the way the MoonBit pipeline derives them (round16 port):
///
/// - Stage 1 (`emit.mbt`/`emit_class.mbt`): `public_method_name` —
///   config `method_renamed` verbatim (plus `_cls`), else
///   `method_ident` (whole-selector snake, `mbt_safe_ident`, `_cls`
///   for class methods with an instance twin) — then `uniquify_ident`
///   per defining class over the boilerplate seeds the emitter uses.
/// - Stage 2 (`rewrite_error_methods`, idiom_error.mbt): raising
///   methods (`error_out_index` — the IR form of the `NSError **`
///   CocoaError marker) drop a trailing `_and_return_error`/`_error`
///   when the stem is still free package-wide.
/// - Stage 2b (`rewrite_completion_names`): names ending in a
///   completion/reply suffix drop it when the last public parameter
///   is a Block and stem (and its `_raw` form) are free.
///
/// Taken sets seed from stage-1 names plus `config.handwritten_methods`
/// (the config scan of the package's hand-written `.mbt`). MoonBit-only
/// companions (`_raw`/`_async`/struct trampolines) and hand-written
/// bodies the config scan misses are NOT modelled; the paired
/// inventory (round16 FINDINGS) carries the residuals. Stage 3
/// (`add_labelled_forms`) runs over the stage-2 names in
/// `blood_labelled_forms`.
fn blood_fitted_ops_into(
  state : BloodState,
  applied : HeaderIr,
  config : TranslationConfig,
  names : Map[String, Bool],
) -> Unit {
  let ordered = class_emit_order(
    applied.classes,
    class_names_with_methods(applied.classes),
    applied,
  )
  let current : Map[String, String] = Map([])
  let taken : Map[String, Bool] = Map([])
  for k, _ in config.handwritten_methods {
    match k.split_once("\t") {
      Some((cls_name, meth_name)) =>
        taken.set("\{cls_name}::\{meth_name}", true)
      None => ()
    }
  }
  // Stage 1: per-class public names in emission order.
  for cls in ordered {
    let used : Map[String, Bool] = Map([])
    used.set("from_object", true)
    used.set("as_object", true)
    used.set("adopt", true)
    used.set("static_class", true)
    for a in emitted_ancestor_names(cls, names, applied) {
      used.set("as_\{a.to_lower()}", true)
    }
    for meth in cls.methods {
      let cls_suffix = meth.class_method &&
        has_instance_selector(cls.methods, meth.selector)
      let base = match
        config.method_renamed.get(item_key(cls.name, meth.selector)) {
        Some(r) => if cls_suffix { "\{r}_cls" } else { r }
        None => method_ident(meth.selector, cls_suffix)
      }
      let name = uniquify_ident(base, used)
      current.set(
        blood_fitted_key(cls.name, meth.class_method, meth.selector),
        name,
      )
      taken.set("\{cls.name}::\{name}", true)
    }
  }
  // Stage 2: `_error` stem drops for raising methods (text order).
  for cls in ordered {
    for meth in cls.methods {
      match error_out_index(meth) {
        Some(_) => ()
        None => continue
      }
      let key = blood_fitted_key(cls.name, meth.class_method, meth.selector)
      let name = current.get(key).unwrap_or("")
      match blood_error_stem(name) {
        Some(stem) =>
          if !taken.contains("\{cls.name}::\{stem}") {
            taken.set("\{cls.name}::\{stem}", true)
            current.set(key, stem)
          }
        None => ()
      }
    }
  }
  // Stage 2b: completion/reply suffix drops (last param is a Block).
  for cls in ordered {
    for meth in cls.methods {
      let key = blood_fitted_key(cls.name, meth.class_method, meth.selector)
      let name = current.get(key).unwrap_or("")
      let stem = strip_completion_suffix(name)
      if stem == name ||
        !is_plain_ident(stem) ||
        is_mbt_reserved(stem) ||
        is_opaque_builtin_method(stem) ||
        stem.has_suffix("_") ||
        stem == "init" ||
        stem == "new" {
        continue
      }
      if taken.contains("\{cls.name}::\{stem}") ||
        taken.contains("\{cls.name}::\{stem}_raw") {
        continue
      }
      let mut last_block = false
      for a in meth.args {
        if !is_stripped_out(a) {
          // ObjC Block args carry enriched `@?` encodes (clang_ir.c
          // `enrich_block_encode`); `^?` is the C fn-pointer lane.
          let k = encode_key(a.ty.encode)
          last_block = k.has_prefix("@?") || k.has_prefix("^?")
        }
      }
      if last_block {
        taken.set("\{cls.name}::\{stem}", true)
        current.set(key, stem)
      }
    }
  }
  // Stage 3: labelled short forms over the stage-2 names.
  blood_labelled_forms(applied, config, ordered, current, taken)
  for k, v in current {
    state.fitted_ops.set(k, v)
  }
}

///|
/// Service-op DISPLAY base for one method: the MoonBit fitted snake
/// (prefix-fitted and stripped exactly like the legacy op, so the
/// 120-byte budget matches Python `fit_ident`'s input), falling back
/// to the stripped legacy op when no fitted entry exists (synthetic
/// ops, FnIr lanes). Symbols never derive from this.
fn blood_fitted_display(
  state : BloodState,
  emit_cls : String,
  def_cls : String,
  class_method : Bool,
  selector : String,
  legacy_op : String,
) -> String {
  match
    state.fitted_ops.get(blood_fitted_key(def_cls, class_method, selector)) {
    Some(snake) => {
      let mut cand = "\{emit_cls.to_lower()}_\{snake}"
      if cand.length() > 120 {
        cand = "\{cand[:110]}_\{cand.length()}"
      }
      blood_strip_op_prefix(emit_cls, cand)
    }
    None => blood_strip_op_prefix(emit_cls, legacy_op)
  }
}

///|
/// Python collision parity for fitted displays within one service:
/// the generator suffixes an inherited collision with the defining
/// class (`_<def.lower()>`, its `opname_override` rule) and any
/// residual collision with `_2`, `_3`, … (`register_op`).
fn blood_unique_svc_op(
  state : BloodState,
  svc : String,
  display : String,
  def_cls : String,
) -> String {
  let key = "\{svc}\t\{display}"
  if !state.fitted_svc_used.contains(key) {
    state.fitted_svc_used.set(key, true)
    return display
  }
  let cand = "\{display}_\{def_cls.to_lower()}"
  if !state.fitted_svc_used.contains("\{svc}\t\{cand}") {
    state.fitted_svc_used.set("\{svc}\t\{cand}", true)
    return cand
  }
  let mut n = 2
  let mut cand2 = "\{cand}_2"
  while state.fitted_svc_used.contains("\{svc}\t\{cand2}") {
    n = n + 1
    cand2 = "\{cand}_\{n}"
  }
  state.fitted_svc_used.set("\{svc}\t\{cand2}", true)
  cand2
}

///|
let blood_keywords : Array[String] = [
  "class", "type", "self", "in", "is", "mut", "move", "where", "fn", "let", "match",
  "loop", "test", "provide", "needs", "fails", "extern", "service", "namespace",
  "pub", "priv", "return", "defer", "try", "catch", "throw", "async", "await", "while",
  "break", "continue", "if", "else", "struct", "enum", "const", "impl",
]

///|
fn blood_param_name(
  raw : String,
  index : Int32,
  used : Map[String, Bool],
) -> String {
  let mut name = raw.trim().to_owned()
  while name.has_suffix("~") || name.has_suffix("?") {
    name = name[:name.length() - 1].to_owned()
  }
  if !blood_is_ident(name) {
    name = "arg\{index}"
  }
  if blood_keywords.contains(name) || name == "obj" || name == "cls" {
    name = "\{name}_"
  }
  let base = name
  let mut n = 2
  while used.contains(name) {
    name = "\{base}_\{n}"
    n = n + 1
  }
  used.set(name, true)
  name
}

// ---------------------------------------------------------------------------
// Structs (§4.5): `{Name=...}` -> `@repr(C)` Blood struct, by value.
// ---------------------------------------------------------------------------

///|
fn blood_struct_field_names(
  struct_name : String,
  count : Int32,
) -> Array[String] {
  let known : Array[String] = match struct_name {
    "NSRange" | "_NSRange" => ["location", "length"]
    "NSEdgeInsets" | "_NSEdgeInsets" | "UIEdgeInsets" | "_UIEdgeInsets" =>
      ["top", "left", "bottom", "right"]
    "NSOperatingSystemVersion" | "_NSOperatingSystemVersion" =>
      ["major_version", "minor_version", "patch_version"]
    _ => []
  }
  let out : Array[String] = []
  let mut i = 0
  while i < count {
    if i < known.length() {
      out.push(known[i])
    } else {
      out.push("f\{i}")
    }
    i = i + 1
  }
  out
}

///|
fn blood_encoding_scalar(enc : @Objc2Encode.Encoding) -> Result[String, String] {
  match enc {
    @Objc2Encode.Encoding::Char => Ok("i8")
    @Objc2Encode.Encoding::Short => Ok("i16")
    @Objc2Encode.Encoding::Int => Ok("i32")
    @Objc2Encode.Encoding::Long => Ok("i64")
    @Objc2Encode.Encoding::LongLong => Ok("i64")
    @Objc2Encode.Encoding::UChar => Ok("u8")
    @Objc2Encode.Encoding::UShort => Ok("u16")
    @Objc2Encode.Encoding::UInt => Ok("u32")
    @Objc2Encode.Encoding::ULong => Ok("u64")
    @Objc2Encode.Encoding::ULongLong => Ok("u64")
    @Objc2Encode.Encoding::Float => Ok("f32")
    @Objc2Encode.Encoding::Double => Ok("f64")
    @Objc2Encode.Encoding::Bool => Ok("bool")
    @Objc2Encode.Encoding::Void => Err("void struct field")
    @Objc2Encode.Encoding::CString => Ok("std.ffi.Ptr<u8>")
    @Objc2Encode.Encoding::Object => Ok("objc.Id<objc.AnyObj>")
    @Objc2Encode.Encoding::Class => Ok("objc.ObjcClass")
    @Objc2Encode.Encoding::Sel => Ok("objc.ObjcSel")
    @Objc2Encode.Encoding::Pointer(_) => Ok("std.ffi.Ptr<u8>")
    @Objc2Encode.Encoding::Array(_, _) => Err("array field in struct")
    @Objc2Encode.Encoding::Union(_, _) => Err("union")
    @Objc2Encode.Encoding::Struct(_, _) => Err("nested struct field")
  }
}

///|
/// Blood type name for a by-value struct encode (`{Name=...}`, tab
/// extensions already split by the caller). Registers the `@repr(C)`
/// definition on first use. CG geometry reuses upstream `objc.Cg*`.
/// `fn_pos` (C-function param/return only): `^?` fn-pointer fields are
/// reduced to `^v` before parsing (the MoonBit `struct_layout_encode`
/// reduction) so callback-table structs parse with raw-word fields;
/// method struct decoding is unchanged.
fn blood_struct_type(
  state : BloodState,
  spelling : String,
  base_encode : String,
  fn_pos : Bool,
) -> Result[String, String] {
  let enc = if fn_pos {
    blood_replace_all(base_encode, "^?", "^v")
  } else {
    base_encode
  }
  match @Objc2Encode.Encoding::parse(enc) {
    Err(_) => Err("struct encode unparsed: \{enc}")
    Ok(@Objc2Encode.Encoding::Struct(raw_name, fields)) => {
      let mut name = raw_name
      if name.has_prefix("_") {
        name = name[1:].to_owned()
      }
      if !blood_is_ident(name) {
        // Anonymous encode (`{?=qqq}`): fall back to the spelling's type
        // name (`NSOperatingSystemVersion`); still not an ident -> skip.
        let mut cand = clean_objc_spelling(spelling)
        while cand.has_suffix("*") {
          cand = cand[:cand.length() - 1].trim().to_owned()
        }
        if cand.has_prefix("_") {
          cand = cand[1:].to_owned()
        }
        if blood_is_ident(cand) {
          name = cand
        } else {
          return Err("anonymous struct")
        }
      }
      match name {
        "CGPoint" => return Ok("objc.CgPoint")
        "CGSize" => return Ok("objc.CgSize")
        "CGRect" => return Ok("objc.CgRect")
        _ => ()
      }
      if fields.is_empty() {
        return Err("simd struct")
      }
      if fields.length() > 4 {
        return Err("struct too wide")
      }
      let blood_name = blood_marker_name(name)
      if state.structs.contains(blood_name) {
        return Ok(blood_name)
      }
      let field_names = blood_struct_field_names(name, fields.length())
      let buf = StringBuilder()
      buf.write_string("/// `")
      buf.write_string(if spelling.is_empty() { name } else { spelling })
      buf.write_string(
        "` by value (generated).\n@derive(Copy)\n@repr(C)\npub struct ",
      )
      buf.write_string(blood_name)
      buf.write_string(" {\n")
      let mut i = 0
      while i < fields.length() {
        match blood_encoding_scalar(fields[i]) {
          Err(e) => return Err(e)
          Ok(fty) => {
            buf.write_string("    pub ")
            buf.write_string(field_names[i])
            buf.write_string(": ")
            buf.write_string(fty)
            buf.write_string("\n")
          }
        }
        i = i + 1
      }
      buf.write_string("}\n")
      state.structs.set(blood_name, buf.to_string())
      Ok(blood_name)
    }
    Ok(_) => Err("unsupported encode \{base_encode}")
  }
}

// ---------------------------------------------------------------------------
// Core type mapping (§4.2/§4.3). Returns (binder prefix, Blood type).
// Binder prefixes: "" | "move " | "@ptr " | "mut " (rendered before the
// param name by the caller).
// ---------------------------------------------------------------------------

///|
fn blood_scalar_by_encode(
  k : String,
  spelling : String,
) -> Result[String, String] {
  match k {
    "v" => Ok("()")
    "B" => Ok("bool")
    "c" => if is_bool_spelling(spelling) { Ok("bool") } else { Ok("i8") }
    "C" => if is_bool_spelling(spelling) { Ok("bool") } else { Ok("u8") }
    "s" => Ok("i16")
    "S" => Ok("u16")
    "i" => Ok("i32")
    "I" => Ok("u32")
    "q" | "l" => Ok("i64")
    "Q" | "L" => Ok("u64")
    "f" => Ok("f32")
    "d" => Ok("f64")
    _ => Err("unsupported encode \{k}")
  }
}

///|
fn blood_is_retained_family(family : RetainFamily) -> Bool {
  match family {
    Alloc | New | Copy | MutableCopy | Init => true
    Other => false
  }
}

///|
fn blood_wrap_option(
  ty : String,
  nullability : String?,
  pos : BloodPos,
) -> String {
  match nullability {
    Some("nullable") => "Option<\{ty}>"
    Some(_) => ty
    None =>
      match pos {
        Return | FnReturn => "Option<\{ty}>"
        Param | BlockArg | BlockRet | FnParam => ty
      }
  }
}

///|
fn blood_type(
  state : BloodState,
  ty : TypeIr,
  pos : BloodPos,
  receiver : String,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  cls_name : String,
  selector : String,
  family : RetainFamily,
) -> Result[(String, String), String] {
  // Return overrides (verbatim Class.selector key) win over everything.
  if pos == Return {
    match opts.return_overrides.get("\{cls_name}.\{selector}") {
      Some(o) => return Ok(("", o))
      None => ()
    }
  }
  let parts : Array[String] = []
  for seg in ty.encode.split("\t") {
    parts.push(seg.to_owned())
  }
  let base = if parts.length() == 0 { ty.encode } else { parts[0] }
  let k = encode_key(base)
  let clean = clean_objc_spelling(ty.spelling)

  // Enum-wrapper groups (seeded: NSStringEncoding) cross as the wrapper.
  if opts.enum_wrappers.contains(clean) {
    let emitted = blood_wrapper_name(clean)
    state.wrappers_used.set(emitted, true)
    return Ok(("", emitted))
  }

  if k == "@" {
    let named = named_objc_class(
      { spelling: ty.spelling, encode: "@", nullability: ty.nullability, },
      receiver,
      names,
      root,
    )
    let marker = match named {
      Some(n) => blood_marker(state, n)
      None => "objc.AnyObj"
    }
    let inner = if pos == Return && blood_is_retained_family(family) {
      "objc.Retained<\{marker}>"
    } else {
      "objc.Id<\{marker}>"
    }
    return Ok(("", blood_wrap_option(inner, ty.nullability, pos)))
  }
  if k.has_prefix("@?") {
    return blood_block_type(
      state, ty, parts, receiver, names, root, opts, cls_name, selector,
    )
  }
  if k == "#" {
    // Class/SEL handles: only explicit `nullable` wraps (unaudited None
    // stays plain — phase-1 proved the plain form lowers).
    let wrapped = match ty.nullability {
      Some("nullable") => "Option<objc.ObjcClass>"
      _ => "objc.ObjcClass"
    }
    return Ok(("", wrapped))
  }
  if k == ":" {
    let wrapped = match ty.nullability {
      Some("nullable") => "Option<objc.ObjcSel>"
      _ => "objc.ObjcSel"
    }
    return Ok(("", wrapped))
  }
  if k == "*" {
    match pos {
      // Raw `char *` returns cross as `Ptr<u8>` (phase-1 majority form;
      // an Id<NsString> bridge would need a conversion the compiler does
      // not synthesize). Return overrides (UTF8String etc.) still win.
      // C-function returns take the same raw form (§4.10).
      Return | FnReturn =>
        Ok(("", blood_wrap_option("std.ffi.Ptr<u8>", ty.nullability, BlockRet)))
      Param | BlockArg | FnParam =>
        Ok(("", blood_wrap_option("std.ffi.CStr", ty.nullability, pos)))
      BlockRet => Ok(("", "std.ffi.CStr"))
    }
  } else if k.has_prefix("{") {
    match
      blood_struct_type(
        state,
        ty.spelling,
        k,
        pos == FnParam || pos == FnReturn,
      ) {
      Err(e) => Err(e)
      Ok(name) =>
        match pos {
          Param | BlockArg | FnParam => Ok(("move ", name))
          Return | BlockRet | FnReturn => Ok(("", name))
        }
    }
  } else if k.has_prefix("(") {
    Err("union")
  } else if k.has_prefix("^") {
    blood_ptr_type(
      state, ty, k, pos, receiver, names, root, opts, cls_name, selector, family,
    )
  } else if k.has_prefix("[") {
    Err("unsupported encode \{k}")
  } else {
    match blood_scalar_by_encode(k, ty.spelling) {
      Err(e) => Err(e)
      Ok(s) => Ok(("", s))
    }
  }
}

///|
fn blood_ptr_type(
  _state : BloodState,
  ty : TypeIr,
  k : String,
  pos : BloodPos,
  _receiver : String,
  _names : Map[String, Bool],
  _root : String?,
  _opts : BloodOptions,
  _cls_name : String,
  _selector : String,
  _family : RetainFamily,
) -> Result[(String, String), String] {
  let pointee = k[1:].to_owned()
  let pk = encode_key(pointee)
  if pk == "v" {
    // `void *`: plain raw pointer (buffers and context slots alike — IR
    // cannot tell them apart; phase-1 `@ptr [u8]` needed MoonBit Bytes).
    let wrapped = match ty.nullability {
      Some("nullable") => "Option<std.ffi.Ptr<u8>>"
      _ => "std.ffi.Ptr<u8>"
    }
    return Ok(("", wrapped))
  }
  if pk == "?" {
    // `^?` C function pointer / IMP: IR carries no enriched signature
    // (clang_ir.c enriches only `@?` blocks), so — like MoonBit's raw
    // `Ptr` (emit_raw_ptr.mbt) and phase-1's `@Objc2Runtime.Ptr` ->
    // `Ptr<u8>` — it crosses as one raw word. Callers pass `NULL` or a
    // `@c_fn` thunk address (`CFn.raw()` under `std.Unsafe`); an `IMP`
    // returned here (`methodForSelector:`) can be passed back into an
    // IMP-typed param or wrapped with `CFn.from_raw` by the caller.
    let wrapped = match ty.nullability {
      Some("nullable") => "Option<std.ffi.Ptr<u8>>"
      _ => "std.ffi.Ptr<u8>"
    }
    return Ok(("", wrapped))
  }
  if pk == "@" {
    // `id *` out slots (error slots are handled at method level).
    return Err("out-param needs C bridge")
  }
  if pk.has_prefix("@?") {
    return Err("unsupported encode \{k}")
  }
  if pk.has_prefix("{") {
    // Struct pointers: method params are out slots (bridge territory,
    // unchanged). On C functions (`FnParam`/`FnReturn`) an opaque
    // empty-body struct (`^{_NSZone=}` handles) or a `const` struct
    // pointer (input buffers like `NSDecimal *`) crosses as one raw
    // word — the design §4.2 CF/opaque degradation, FnIr-scoped so
    // method buckets are untouched. A non-const, non-opaque struct
    // pointer is an out slot and stays precisely skipped.
    let fn_pos = pos == FnParam || pos == FnReturn
    let is_opaque_handle = match @Objc2Encode.Encoding::parse(pointee) {
      Ok(@Objc2Encode.Encoding::Struct(_, fields)) => fields.is_empty()
      _ => false
    }
    let const_spelling = ty.spelling.trim().has_prefix("const ")
    if fn_pos && (is_opaque_handle || const_spelling) {
      let wrapped = match ty.nullability {
        Some("nullable") => "Option<std.ffi.Ptr<u8>>"
        _ => "std.ffi.Ptr<u8>"
      }
      return Ok(("", wrapped))
    }
    return Err("out-param needs C bridge")
  }
  if pk.has_prefix("^") {
    return Err("out-param needs C bridge")
  }
  // Byte buffers (`unichar *`, `unsigned char *`, `uint8_t *`): phase-1
  // `@ptr` slice form. Buffer-ness is spelling-driven (IR has no Bytes).
  let clean = clean_objc_spelling(ty.spelling)
  let is_buffer = clean.contains("unichar") ||
    clean.contains("unsigned char") ||
    clean.contains("uint8_t") ||
    clean.contains("UInt8") ||
    clean == "char *" ||
    clean == "const char *"
  match pos {
    Return | BlockRet | FnReturn => Ok(("", "std.ffi.Ptr<u8>"))
    Param | BlockArg | FnParam =>
      if is_buffer {
        Ok(("@ptr ", "[u8]"))
      } else {
        match blood_scalar_by_encode(pk, ty.spelling) {
          Err(e) => Err(e)
          Ok(s) => Ok(("mut ", s))
        }
      }
  }
}

///|
/// Decode a tab-extended block encode (`@?\t<ret>(<argEnc><argSpell>)*[<retSpell>]`,
/// clang_ir.c enrichment) into `objc.ObjcBlock<fn(...) -> ...>` and record
/// the signature for maker emission. Bare `@?` skips (cannot type it).
fn blood_block_type(
  state : BloodState,
  _ty : TypeIr,
  parts : Array[String],
  receiver : String,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  cls_name : String,
  selector : String,
) -> Result[(String, String), String] {
  if parts.length() < 2 {
    return Err("block sig unparsed")
  }
  let ret_enc = parts[1]
  // Odd segment count (>2): trailing return spelling (typedef'd blocks).
  let mut ret_spelling = ""
  let mut arg_end = parts.length()
  if parts.length() % 2 == 1 && parts.length() > 2 {
    ret_spelling = parts[parts.length() - 1].trim().to_owned()
    arg_end = parts.length() - 1
  }
  let mut i = 2
  if (arg_end - i) % 2 != 0 {
    return Err("block sig unparsed")
  }
  let arg_types : Array[String] = []
  while i < arg_end {
    let aenc = parts[i]
    let aspell = parts[i + 1]
    let aty : TypeIr = { spelling: aspell, encode: aenc, nullability: None, }
    let ak = encode_key(aenc)
    // `^B`/`^c` stop-flag outs cross as `mut bool` (phase-1 probe rule;
    // IR carries no arg name here, so pointer-to-BOOL is the signal).
    if (ak == "^B" || ak == "^c" || ak == "^C") && aspell.contains("BOOL") {
      arg_types.push("mut bool")
    } else {
      match
        blood_type(
          state,
          aty,
          BlockArg,
          receiver,
          names,
          root,
          opts,
          cls_name,
          selector,
          Other,
        ) {
        Err(e) => return Err(e)
        Ok((binder, bt)) =>
          if binder.is_empty() || binder == "move " {
            // `move` is an @objc-op binder; inside a closure signature the
            // struct type stands alone (phase-1 form).
            arg_types.push(bt)
          } else if binder == "@ptr " {
            arg_types.push("std.ffi.Ptr<u8>")
          } else {
            arg_types.push("\{binder}\{bt}")
          }
      }
    }
    i = i + 2
  }
  let ret_ty : TypeIr = {
    spelling: ret_spelling,
    encode: ret_enc,
    nullability: None,
  }
  let ret_rendered = match
    blood_type(
      state,
      ret_ty,
      BlockRet,
      receiver,
      names,
      root,
      opts,
      cls_name,
      selector,
      Other,
    ) {
    Err(e) => return Err(e)
    Ok((_, bt)) => bt
  }
  let sig = "fn(\{arg_types.join(", ")}) -> \{ret_rendered}"
  if !state.block_sigs.contains(sig) {
    state.block_sigs.push(sig)
  }
  Ok(("", "objc.ObjcBlock<\{sig}>"))
}

///|
/// Maker name for a block signature string: Python `maker_name`
/// slug parity (blood16) — the exact token-replacement pipeline of
/// gen_blood_objc.py, in order: the two special Id forms first,
/// then generic `objc.Id<` / `Option<` / Ptr forms, `mut bool`,
/// `fn(` dropped, ` -> ` -> `_ret_`, punctuation folds (`,`/`<`/`.`
/// -> `_`, spaces/`>`/parens dropped). Maker ops embed no C symbol
/// (`@objc_block` lowering keys on the result type), so this flip
/// is display-name only. sig spelling is this emitter's own
/// `fn(types) -> ret` block-sig rendering.
fn blood_maker_name(sig : String) -> String {
  let mut s = blood_replace_all(sig, "objc.Id<objc.AnyObj>", "id_anyobj")
  s = blood_replace_all(s, "objc.Id<objc.NsString>", "id_nsstring")
  s = blood_replace_all(s, "objc.Id<", "id_")
  s = blood_replace_all(s, "Option<", "opt_")
  s = blood_replace_all(s, "std.ffi.Ptr<u8>", "ptr_u8")
  s = blood_replace_all(s, "mut bool", "mutbool")
  s = blood_replace_all(s, "fn(", "")
  s = blood_replace_all(s, " -> ", "_ret_")
  s = blood_replace_all(s, ",", "_")
  s = blood_replace_all(s, " ", "")
  s = blood_replace_all(s, "<", "_")
  s = blood_replace_all(s, ">", "")
  s = blood_replace_all(s, "(", "")
  s = blood_replace_all(s, ")", "")
  s = blood_replace_all(s, ".", "_")
  let mut name = "make_\{s}"
  // Python `fit_ident` caps at 120 with an md5 suffix; no current
  // package maker reaches the cap (longest flipped forms are far
  // shorter), so a deterministic length suffix keeps the bound.
  if name.length() > 120 {
    name = "\{name[:111]}_\{name.length()}"
  }
  name
}

// ---------------------------------------------------------------------------
// Method / class emission.
// ---------------------------------------------------------------------------

///|
fn blood_coverage_emit(
  state : BloodState,
  cls_name : String,
  op : String,
  selector : String,
  kind : String,
  defined_in : String,
) -> Unit {
  blood_coverage_emit_status(
    state, cls_name, op, selector, kind, defined_in, "emitted",
  )
}

///|
fn blood_coverage_emit_status(
  state : BloodState,
  cls_name : String,
  op : String,
  selector : String,
  kind : String,
  defined_in : String,
  status : String,
) -> Unit {
  state.coverage.push(
    "{\"class\":" +
    blood_json_str(cls_name) +
    ",\"method\":" +
    blood_json_str(op) +
    ",\"selector\":" +
    blood_json_str(selector) +
    ",\"status\":" +
    blood_json_str(status) +
    ",\"kind\":" +
    blood_json_str(kind) +
    ",\"defined_in\":" +
    blood_json_str(defined_in) +
    "}",
  )
}

///|
fn blood_skip(
  state : BloodState,
  cls_name : String,
  selector : String,
  reason : String,
) -> Unit {
  state.skips.push("\{cls_name} \{selector}: \{reason}")
  state.coverage.push(
    "{\"class\":" +
    blood_json_str(cls_name) +
    ",\"method\":" +
    blood_json_str(selector) +
    ",\"selector\":" +
    blood_json_str(selector) +
    ",\"status\":\"skipped\",\"reason\":" +
    blood_json_str(reason) +
    "}",
  )
}

///|
/// One ctx-crossing param/receiver of a raise trampoline: a single `u64`
/// word in the packed ctx struct, reconstructed in the `@c_fn` body.
/// `kind` is `id:<marker>` / `optid:<marker>` / `wrapper:<bt>` / `cls` /
/// `sel` / the scalar Blood type itself (Python `ctx_words_for` parity,
/// restricted to the single-word kinds `emit_blood` can prove).
struct BloodCtxDesc {
  pname : String
  bt : String
  kind : String
  binder : String
}

///|
fn blood_is_scalar_bt(bt : String) -> Bool {
  match bt {
    "u64"
    | "i64"
    | "u32"
    | "i32"
    | "u16"
    | "i16"
    | "u8"
    | "i8"
    | "bool"
    | "f64"
    | "f32" => true
    _ => false
  }
}

///|
fn blood_ctx_kind(opts : BloodOptions, bt : String) -> String? {
  if bt.has_prefix("Option<objc.Id<") && bt.has_suffix(">>") {
    let inner = bt["Option<objc.Id<".length():bt.length() - 2].to_owned()
    if inner.is_empty() {
      return None
    }
    return Some("optid:\{inner}")
  }
  if bt.has_prefix("objc.Id<") && bt.has_suffix(">") {
    let inner = bt["objc.Id<".length():bt.length() - 1].to_owned()
    if inner.is_empty() {
      return None
    }
    return Some("id:\{inner}")
  }
  if opts.enum_wrappers.contains(bt) || blood_is_wrapper_bt(opts, bt) {
    return Some("wrapper:\{bt}")
  }
  if bt == "objc.ObjcClass" {
    return Some("cls")
  }
  if bt == "objc.ObjcSel" {
    return Some("sel")
  }
  if blood_is_scalar_bt(bt) {
    return Some(bt)
  }
  None
}

///|
fn blood_kind_inner(kind : String) -> String {
  match kind.split_once(":") {
    Some((_, rest)) => rest.to_owned()
    None => ""
  }
}

///|
/// Blood expression packing `var` (of Blood type `bt`, ctx `kind`) into
/// one `u64` word (Python `wrapper_word_exprs`).
fn blood_ctx_word_expr(vname : String, bt : String, kind : String) -> String {
  if kind.has_prefix("id:") {
    return "objc.Id.raw_value<\{blood_kind_inner(kind)}>(\{vname})"
  }
  if kind.has_prefix("optid:") {
    return "match \{vname} { .Some(id) => objc.Id.raw_value<\{blood_kind_inner(kind)}>(id), .None => 0u64 }"
  }
  if kind.has_prefix("wrapper:") {
    return "\{bt}.raw(\{vname})"
  }
  if kind == "cls" {
    return "objc.ObjcClass.raw_value(\{vname})"
  }
  if kind == "sel" {
    return "objc.ObjcSel.raw_value(\{vname})"
  }
  match kind {
    "u64" => vname
    "i64" => "\{vname}.to_u64()"
    "u32" | "u16" | "u8" => "\{vname}.to_u64()"
    "i32" | "i16" | "i8" => "\{vname}.to_i64().to_u64()"
    "bool" => "if \{vname} { 1u64 } else { 0u64 }"
    "f64" => "\{vname}.to_bits()"
    "f32" => "\{vname}.to_bits().to_u64()"
    _ => vname
  }
}

///|
/// Blood expression packing a scalar/plain-op result into its word
/// (Python `scalar_to_word_expr`; differs from the ctx form only for
/// `u64`, matching the probed Python text).
fn blood_scalar_to_word(vname : String, bt : String, kind : String) -> String {
  if kind.has_prefix("wrapper:") {
    return "\{bt}.raw(\{vname})"
  }
  if kind == "cls" {
    return "objc.ObjcClass.raw_value(\{vname})"
  }
  if kind == "sel" {
    return "objc.ObjcSel.raw_value(\{vname})"
  }
  match kind {
    "bool" => "if \{vname} { 1u64 } else { 0u64 }"
    "f64" => "\{vname}.to_bits()"
    "f32" => "\{vname}.to_bits().to_u64()"
    "i64" => "\{vname}.to_u64()"
    "i32" | "i16" | "i8" => "\{vname}.to_i64().to_u64()"
    _ => "\{vname}.to_u64()"
  }
}

///|
/// Inverse of the word packing, for wrapper result / ref-out writeback
/// (Python `word_to_scalar_expr`).
fn blood_word_to_scalar(word : String, bt : String, kind : String) -> String {
  if kind.has_prefix("wrapper:") {
    return "\{bt}.from_raw(\{word})"
  }
  if kind == "cls" {
    return "objc.ObjcClass.from_raw_unchecked(\{word})"
  }
  if kind == "sel" {
    return "objc.ObjcSel.from_raw_unchecked(\{word})"
  }
  match kind {
    "u64" => word
    "i64" => "\{word}.to_i64()"
    "u32" => "\{word}.to_u32()"
    "i32" => "\{word}.to_i32()"
    "u16" => "\{word}.to_u16()"
    "i16" => "\{word}.to_i16()"
    "u8" => "\{word}.to_u8()"
    "i8" => "\{word}.to_i8()"
    "bool" => "\{word} != 0u64"
    "f64" => "std.f64.from_bits(\{word})"
    "f32" => "std.f32.from_bits(\{word}.to_u32())"
    _ => word
  }
}

///|
/// Reconstruct one ctx param in the `@c_fn` body from `buf[idx]`.
/// Returns (let line, forget line or "") (Python `body_reconstruct`).
fn blood_ctx_reconstruct(
  pname : String,
  bt : String,
  kind : String,
  idx : Int32,
) -> (String, String) {
  let w = "buf[\{idx}]"
  if kind.has_prefix("id:") {
    let inner = blood_kind_inner(kind)
    return (
      "        let \{pname} = objc.Id.from_raw_unchecked<\{inner}>(\{w})",
      "        objc.Id.forget<\{inner}>(move \{pname})",
    )
  }
  if kind.has_prefix("optid:") {
    let inner = blood_kind_inner(kind)
    return (
      "        let \{pname}: Option<objc.Id<\{inner}>> = if \{w} == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<\{inner}>(\{w})) }",
      "        match move \{pname} { .Some(id) => objc.Id.forget<\{inner}>(move id), .None => () }",
    )
  }
  if kind.has_prefix("wrapper:") {
    return ("        let \{pname}: \{bt} = \{bt}.from_raw(\{w})", "")
  }
  if kind == "cls" {
    return (
      "        let \{pname} = objc.ObjcClass.from_raw_unchecked(\{w})",
      "",
    )
  }
  if kind == "sel" {
    return ("        let \{pname} = objc.ObjcSel.from_raw_unchecked(\{w})", "")
  }
  let conv = blood_word_to_scalar(w, bt, kind)
  ("        let \{pname}: \{bt} = \{conv}", "")
}

///|
fn blood_colon_count(s : String) -> Int32 {
  let mut n = 0
  for c in s.to_array() {
    if c == ':' {
      n = n + 1
    }
  }
  n
}

///|
/// Base op name for a raise trampoline op (and, with selector `alloc`,
/// the alloc op an `init` wrapper calls). Mirrors the plain-path naming
/// (rename maps, `<cls_lower>_<snake>`) with a tighter 100-char cap so
/// the `_plain`/`_callback`/`_body` suffixes (round13 item 2: python
/// production keeps `_plain`/`_body`, reversing round12 R8's
/// `_raw`/`_impl`; `_callback` already aligned) and the ctx type stay inside
/// Blood's 128-byte identifier limit.
fn blood_selector_without_last_piece(selector : String) -> String {
  let pieces : Array[String] = []
  for p in selector.split(":") {
    pieces.push(p.to_owned())
  }
  let mut end = pieces.length()
  if end > 0 && pieces[end - 1].is_empty() {
    end = end - 1
  }
  if end < 2 {
    return selector
  }
  let kept : Array[String] = []
  let mut i = 0
  while i < end - 1 {
    kept.push(pieces[i])
    i = i + 1
  }
  kept.join(":")
}

///|
fn blood_raise_op_base(
  emit_cls : String,
  def_cls : String,
  selector : String,
  opts : BloodOptions,
  drop_last : Bool,
) -> String {
  let mut op_snake = ""
  let mut renamed = false
  match opts.renamed_ops.get("\{emit_cls}\t\{selector}") {
    Some(r) => {
      op_snake = camel_to_snake(r)
      renamed = true
    }
    None =>
      match opts.renamed_ops.get("\{def_cls}\t\{selector}") {
        Some(r) => {
          op_snake = camel_to_snake(r)
          renamed = true
        }
        None => ()
      }
  }
  if !renamed {
    // Raise ops drop the trailing `error` selector piece, matching the
    // MoonBit/Python public names (the error arg is stripped there).
    let sel_for_snake = if drop_last {
      blood_selector_without_last_piece(selector)
    } else {
      selector
    }
    op_snake = blood_op_snake(sel_for_snake)
  }
  let mut op = "\{emit_cls.to_lower()}_\{op_snake}"
  if op.length() > 100 {
    op = "\{op[:90]}_\{op.length()}"
  }
  op
}

///|
fn blood_ctx_type_name(opname : String) -> String {
  let buf = StringBuilder()
  for piece in opname.split("_") {
    if piece.is_empty() {
      continue
    }
    let chars = piece.to_array()
    buf.write_char(chars[0].to_ascii_uppercase())
    if chars.length() > 1 {
      buf.write_string(piece[1:].to_owned())
    }
  }
  buf.write_string("Ctx")
  let mut s = buf.to_string()
  if s.length() > 120 {
    s = "\{s[:110]}_\{s.length()}"
  }
  s
}

///|
/// Guarded raise trampoline for one method (Python `emit_raise` port).
/// Called only when `error_out_index(meth)` is `Some` — the IR form of
/// the MoonBit `raise CocoaError` whose body carries a true `NSError **`
/// error marker. Every unsupported shape SKIPs with a precise reason;
/// no selector or position is ever guessed.
fn blood_emit_raise_method(
  state : BloodState,
  emit_cls : String,
  def_cls : String,
  meth : MethodIr,
  err_idx : Int32,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
  out : Array[String],
) -> Unit {
  let selector = meth.selector
  // Inherited raises: superclass-walk candidates (`def_cls != emit_cls`,
  // the `emit_inherited` loop in `blood_emit_class`) skip — Python
  // parity: its inherited loop never emits raises, and its surface
  // duplicates a trampoline per subclass ONLY where MoonBit's own
  // emitter materialized the method onto that subclass. In IR terms
  // that materialized set is exactly the applied-IR class method list
  // (`config.apply` copies: class methods + `instancetype` inits from
  // superclasses via `inherit_root_class_methods`, adopted-protocol
  // class methods via `inherit_protocol_class_methods`, allowlisted
  // inherits) — candidates arriving with `def_cls == emit_cls` from
  // that list, own or materialized, emit here; walk-only candidates
  // (every other inherited raise, e.g. `validateValue:forKey:error:`
  // on ~270 classes) keep the inherited skip.
  if def_cls != emit_cls {
    blood_skip(
      state, emit_cls, selector, "raise: inherited trampoline not duplicated per subclass",
    )
    return ()
  }
  // Python round-4 gate (`emit()` in gen_blood_objc.py): without a
  // same-package NSString+NSError home, trampolines may still emit
  // when this package deps `foundation` — `blood_emit_raise_method`
  // then qualifies the error-translation refs cross-package.
  if !state.has_string_error && !opts.deps.contains("foundation") {
    blood_skip(
      state, emit_cls, selector, "raise: trampoline needs NsStringSys/NsErrorSys in same package",
    )
    return ()
  }
  // Selector confirmation: IR selectors are verbatim, so a colon-count
  // mismatch means this row cannot be confirmed — never guess.
  if blood_colon_count(selector) != meth.args.length() ||
    selector.contains("::") {
    blood_skip(
      state, emit_cls, selector, "raise: selector unconfirmed (colon count != arg count)",
    )
    return ()
  }
  let mut err_count = 0
  for a in meth.args {
    if is_error_arg(a) {
      err_count = err_count + 1
    }
  }
  if err_count > 1 {
    blood_skip(
      state, emit_cls, selector, "raise: multiple NSError** error args unconfirmed",
    )
    return ()
  }
  // The probed plain-op shape carries the error slot trailing; a
  // non-last `NSError **` cannot be placed honestly.
  if err_idx != meth.args.length() - 1 {
    blood_skip(
      state, emit_cls, selector, "raise: NSError** not in last position (trailing RaiseErrorSlot only)",
    )
    return ()
  }
  let mut ai0 = 0
  for a in meth.args {
    if ai0 != err_idx && is_id_out_arg(a) {
      blood_skip(state, emit_cls, selector, "raise with ref/out param: phase-2")
      return ()
    }
    ai0 = ai0 + 1
  }
  let is_class = meth.class_method
  let family = retain_family(selector)
  let is_init = !is_class &&
    (match family {
      Init => true
      _ => false
    })
  // Plan ctx-crossable params (error arg excluded).
  let descs : Array[BloodCtxDesc] = []
  let used_params : Map[String, Bool] = Map([])
  let mut ai = 0
  for a in meth.args {
    if ai != err_idx {
      let pname = blood_param_name(a.name, ai, used_params)
      match
        blood_type(
          state,
          a.ty,
          Param,
          emit_cls,
          names,
          root,
          opts,
          emit_cls,
          selector,
          Other,
        ) {
        Err(e) => {
          blood_skip(state, emit_cls, selector, e)
          return ()
        }
        Ok((binder, bt)) => {
          if binder == "@ptr " {
            blood_skip(
              state, emit_cls, selector, "raise with Bytes param: ctx slice crossing unsupported",
            )
            return ()
          }
          if bt.has_prefix("objc.ObjcBlock<") {
            blood_skip(
              state, emit_cls, selector, "raise with block param: ctx block crossing unsupported",
            )
            return ()
          }
          if bt == "std.ffi.CStr" || bt == "Option<std.ffi.CStr>" {
            blood_skip(
              state, emit_cls, selector, "raise with CStr param: no CStr-from-raw constructor",
            )
            return ()
          }
          if binder == "move " {
            blood_skip(
              state, emit_cls, selector, "raise with mut/move param: ctx crossing unsupported",
            )
            return ()
          }
          match blood_ctx_kind(opts, bt) {
            None => {
              blood_skip(
                state,
                emit_cls,
                selector,
                "raise ctx uncrossable param type \{bt}",
              )
              return ()
            }
            Some(kind) => {
              if binder == "mut " &&
                !blood_is_scalar_bt(kind) &&
                !kind.has_prefix("wrapper:") &&
                kind != "cls" &&
                kind != "sel" {
                blood_skip(
                  state, emit_cls, selector, "raise with ref/out param: phase-2",
                )
                return ()
              }
              descs.push({ pname, bt, kind, binder, })
            }
          }
        }
      }
    }
    ai = ai + 1
  }
  let marker = blood_marker(state, emit_cls)
  let mut plain_ret = ""
  let mut wrapper_ret = ""
  let mut result_kind = "unit"
  let mut result_inner = ""
  let mut result_bt = ""
  let mut result_kind_str = ""
  match
    blood_type(
      state,
      meth.return_ty,
      Return,
      emit_cls,
      names,
      root,
      opts,
      emit_cls,
      selector,
      family,
    ) {
    Err(e) => {
      blood_skip(state, emit_cls, selector, e)
      return ()
    }
    Ok((_, bt)) =>
      if is_init {
        // IR adaptation of Python's optional-init shape: family `Init`
        // carries the failable-init fact directly, so the plain op is
        // `Option<Id>` and the wrapper returns `Retained`.
        if !state.alloc_classes.contains(emit_cls) {
          blood_skip(
            state, emit_cls, selector, "raise init: no alloc op for receiver class",
          )
          return ()
        }
        plain_ret = "Option<objc.Id<\{marker}>>"
        wrapper_ret = "objc.Retained<\{marker}>"
        result_kind = "id"
        result_inner = marker
      } else if bt == "()" {
        plain_ret = ""
        wrapper_ret = "()"
        result_kind = "unit"
      } else if bt.has_prefix("objc.Retained<") ||
        bt.has_prefix("Option<objc.Retained<") {
        blood_skip(
          state, emit_cls, selector, "raise returning Retained: trampoline shape not yet runtime-proven",
        )
        return ()
      } else if bt.has_prefix("Option<objc.Id<") && bt.has_suffix(">>") {
        result_inner = bt["Option<objc.Id<".length():bt.length() - 2].to_owned()
        plain_ret = bt
        wrapper_ret = bt
        result_kind = "optid"
      } else if bt.has_prefix("objc.Id<") && bt.has_suffix(">") {
        result_inner = bt["objc.Id<".length():bt.length() - 1].to_owned()
        plain_ret = "Option<\{bt}>"
        wrapper_ret = bt
        result_kind = "id"
      } else if bt == "std.ffi.CStr" ||
        bt == "std.ffi.Ptr<u8>" ||
        bt.has_prefix("Option<std.ffi.") {
        blood_skip(
          state,
          emit_cls,
          selector,
          "raise returning Ptr/CStr over ctx unsupported: \{bt}",
        )
        return ()
      } else if bt.has_prefix("objc.ObjcBlock<") {
        blood_skip(
          state, emit_cls, selector, "raise returning block over ctx unsupported",
        )
        return ()
      } else if bt.has_prefix("Option<") {
        blood_skip(
          state,
          emit_cls,
          selector,
          "raise returning Option over ctx unsupported: \{bt}",
        )
        return ()
      } else {
        match blood_ctx_kind(opts, bt) {
          None => {
            blood_skip(
              state,
              emit_cls,
              selector,
              "raise returning uncrossable type over ctx: \{bt}",
            )
            return ()
          }
          Some(k) => {
            plain_ret = bt
            wrapper_ret = bt
            result_kind = "scalar"
            result_bt = bt
            result_kind_str = k
          }
        }
      }
  }
  // >= 2 non-receiver `Id` params are allowed (Python round-6 parity):
  // every `Id` crosses as one `u64` ctx word — the wrapper packs
  // `Id.raw_value`, the `@c_fn` body reconstructs via
  // `Id.from_raw_unchecked` + `Id.forget` (live-proven shape; the
  // earlier "(probed)" blanket refusal does not reproduce on it).
  let mut opname = blood_raise_op_base(emit_cls, def_cls, selector, opts, true)
  while used_ops.contains(opname) || used_ops.contains("\{opname}_plain") {
    opname = "\{opname}_2"
  }
  let plain_name = "\{opname}_plain"
  // Service-op spellings strip the receiver prefix (round12 R2);
  // `plain_name` (legacy) stays the dedupe key.
  // Display bases are the MoonBit fitted names (blood17); `opname`
  // (legacy) below stays the symbol/ctx/wrapper basis.
  let fit_display = blood_fitted_display(
    state,
    emit_cls,
    def_cls,
    meth.class_method,
    selector,
    opname,
  )
  let svc_plain = blood_escape_keyword(
    blood_unique_svc_op(
      state,
      blood_service_name(emit_cls),
      "\{fit_display}_plain",
      def_cls,
    ),
  )
  let svc_callback = blood_escape_keyword(
    blood_unique_svc_op(
      state,
      blood_service_name(emit_cls),
      "\{fit_display}_callback",
      def_cls,
    ),
  )
  used_ops.set(opname, true)
  used_ops.set(plain_name, true)
  let ctx_type = blood_ctx_type_name(opname)
  let body_symbol = "blood_\{opts.package_name}_\{opname}"
  let svc = blood_service_name(emit_cls)
  // Cross-package error home (Python `emit_raise` round-4 parity):
  // when NSString/NSError are not emitted in this package, qualify
  // the error-translation services and the NsError marker as
  // `foundation.*`; `RaiseHeapSys`/`RaiseMemSys`/`RaiseErrorSlot` stay
  // package-local (Python emits them once per package that has any
  // trampoline, foundation included). Same-package output is
  // unchanged byte-for-byte.
  let cross_err = !state.has_string_error
  let str_home = blood_service_name("NSString")
  let err_home = blood_service_name("NSError")
  let str_svc = if cross_err { "foundation.\{str_home}" } else { str_home }
  let err_svc = if cross_err { "foundation.\{err_home}" } else { err_home }
  // Error-translation ops are bare service ops (round12 R2 strip
  // of the legacy prefixed spellings).
  let err_domain_op = blood_escape_keyword(
    blood_strip_op_prefix("NSError", "nserror_domain"),
  )
  let err_desc_op = blood_escape_keyword(
    blood_strip_op_prefix("NSError", "nserror_localized_description"),
  )
  let str_utf8_op = blood_escape_keyword(
    blood_strip_op_prefix("NSString", "nsstring_utf8_string"),
  )
  let err_marker = if cross_err {
    "foundation.NsError"
  } else {
    blood_marker(state, "NSError")
  }
  // --- plain op + callback accessor (in the class service) ---
  let plain_params : Array[String] = []
  if is_class {
    plain_params.push("cls: objc.ObjcClass")
  } else {
    plain_params.push("obj: objc.Id<\{marker}>")
  }
  for d in descs {
    plain_params.push("\{d.binder}\{d.pname}: \{d.bt}")
  }
  plain_params.push("mut error_slot: RaiseErrorSlot")
  let plain_ret_text = if plain_ret.is_empty() {
    ""
  } else {
    " -> \{plain_ret}"
  }
  out.push(
    "    @objc(\"\{blood_escape(selector)}\")\n    fn \{svc_plain}(\{plain_params.join(", ")})\{plain_ret_text};\n    @c_symbol(\"\{blood_escape(body_symbol)}\")\n    fn \{svc_callback}() -> std.ffi.CFn<fn(Option<std.ffi.Ptr<u8>>) -> ()>;\n",
  )
  state.symbols.set(selector, true)
  state.symbols.set(body_symbol, true)
  for
    sym in [
      "posix_memalign", "free", "memcpy", "domain", "localizedDescription",
    ] {
    state.symbols.set(sym, true)
  }
  state.raise_needed = true
  let kind_s = if is_class { "class" } else { "instance" }
  blood_coverage_emit_status(
    state, emit_cls, opname, selector, kind_s, def_cls, "emitted-guarded",
  )
  // --- ctx word plan ---
  let all_descs : Array[BloodCtxDesc] = []
  if !is_class {
    all_descs.push({
      pname: "obj",
      bt: "objc.Id<\{marker}>",
      kind: "id:\{marker}",
      binder: "",
    })
  }
  for d in descs {
    all_descs.push(d)
  }
  let word_total = all_descs.length() + 2
  let result_idx = word_total - 2
  let error_idx = word_total - 1
  let nbytes = word_total * 8
  let zeros : Array[String] = []
  let mut zi = 0
  while zi < word_total {
    zeros.push("0u64")
    zi = zi + 1
  }
  // --- ctx struct + @c_fn body + wrapper ---
  let bb = StringBuilder()
  bb.write_string("@derive(Copy)\n@repr(C)\npub struct \{ctx_type} {\n")
  let mut wi = 0
  while wi < word_total - 2 {
    bb.write_string("    pub w\{wi}: u64\n")
    wi = wi + 1
  }
  bb.write_string("    pub result_raw: u64\n    pub error_raw: u64\n}\n\n")
  bb.write_string("@c_fn(\"\{blood_escape(body_symbol)}\")\n")
  bb.write_string(
    "pub fn \{blood_escape_keyword("\{opname}_body")}(ctx: Option<std.ffi.Ptr<u8>>) needs { \{svc}, RaiseMemSys } {\n",
  )
  bb.write_string("    let .Some(p) = ctx else { return }\n")
  bb.write_string("    if p.raw() == 0u64 { return }\n")
  bb.write_string("    let buf: [u64; \{word_total}] = [\{zeros.join(", ")}]\n")
  bb.write_string(
    "    let _ = RaiseMemSys.copy_in(buf, p, std.ffi.CSize.from_u64(\{nbytes}u64))\n",
  )
  if is_class {
    bb.write_string("    if true {\n")
  } else {
    bb.write_string("    if buf[0] != 0u64 {\n")
  }
  let reconstruct : Array[String] = []
  let forgets : Array[String] = []
  let mut idx = if is_class { 0 } else { 1 }
  if !is_class {
    let (let_line, forget_line) = blood_ctx_reconstruct(
      "obj",
      "objc.Id<\{marker}>",
      "id:\{marker}",
      0,
    )
    reconstruct.push(let_line)
    forgets.push(forget_line)
  }
  for d in descs {
    let (let_line, forget_line) = blood_ctx_reconstruct(
      d.pname,
      d.bt,
      d.kind,
      idx,
    )
    reconstruct.push(let_line)
    if !forget_line.is_empty() {
      forgets.push(forget_line)
    }
    idx = idx + 1
  }
  for line in reconstruct {
    bb.write_string(line)
    bb.write_string("\n")
  }
  if is_class {
    bb.write_string("        let cls = \{svc}.cls()\n")
  }
  bb.write_string("        let err_slot = RaiseErrorSlot { raw: 0u64 }\n")
  let call_args : Array[String] = []
  if is_class {
    call_args.push("cls")
  } else {
    call_args.push("obj")
  }
  for d in descs {
    if d.binder == "mut " {
      call_args.push("mut \{d.pname}")
    } else {
      call_args.push(d.pname)
    }
  }
  call_args.push("mut err_slot")
  bb.write_string(
    "        let result = \{svc}.\{svc_plain}(\{call_args.join(", ")})\n",
  )
  if result_kind == "id" || result_kind == "optid" {
    bb.write_string("        let result_raw: u64 = match result {\n")
    bb.write_string("            .Some(id) => {\n")
    bb.write_string(
      "                let r = objc.Id.raw_value<\{result_inner}>(id)\n",
    )
    bb.write_string(
      "                objc.Id.forget<\{result_inner}>(move id)\n",
    )
    bb.write_string(
      "                r\n            }\n            .None => 0u64\n        }\n",
    )
    bb.write_string("        buf[\{result_idx}] = result_raw\n")
  } else if result_kind == "scalar" {
    bb.write_string(
      "        buf[\{result_idx}] = \{blood_scalar_to_word("result", result_bt, result_kind_str)}\n",
    )
  }
  let mut ridx = if is_class { 0 } else { 1 }
  for d in descs {
    if d.binder == "mut " {
      bb.write_string(
        "        buf[\{ridx}] = \{blood_ctx_word_expr(d.pname, d.bt, d.kind)}\n",
      )
    }
    ridx = ridx + 1
  }
  for line in forgets {
    bb.write_string(line)
    bb.write_string("\n")
  }
  bb.write_string("        buf[\{error_idx}] = err_slot.raw\n")
  bb.write_string(
    "        let _ = RaiseMemSys.copy_out(p, buf, std.ffi.CSize.from_u64(\{nbytes}u64))\n",
  )
  bb.write_string("    }\n}\n\n")
  // Wrapper.
  let needs : Array[String] = []
  let raw_needs : Array[String] = [
    svc, "RaiseHeapSys", "RaiseMemSys", "objc.TryRuntime", "objc.Runtime", "objc.AutoreleasePool",
    str_svc, err_svc, "std.Unsafe",
  ]
  for s in raw_needs {
    if !needs.contains(s) {
      needs.push(s)
    }
  }
  if is_init && !needs.contains("objc.ObjcArc") {
    needs.push("objc.ObjcArc")
  }
  let wparams : Array[String] = []
  if !is_class && !is_init {
    wparams.push("obj: objc.Id<\{marker}>")
  }
  for d in descs {
    wparams.push("\{d.binder}\{d.pname}: \{d.bt}")
  }
  let ret_clause = if wrapper_ret == "()" || wrapper_ret.is_empty() {
    ""
  } else {
    " -> \{wrapper_ret}"
  }
  bb.write_string(
    "pub fn \{blood_escape_keyword(opname)}(\{wparams.join(", ")})\{ret_clause} needs { \{needs.join(", ")} } fails { objc.Exception } {\n",
  )
  let word_exprs : Array[String] = []
  if is_init {
    word_exprs.push("objc.Retained.raw_value<\{marker}>(alloc_handle)")
  } else if !is_class {
    word_exprs.push(
      blood_ctx_word_expr("obj", "objc.Id<\{marker}>", "id:\{marker}"),
    )
  }
  for d in descs {
    word_exprs.push(blood_ctx_word_expr(d.pname, d.bt, d.kind))
  }
  let ctx_fields : Array[String] = []
  let mut cfi = 0
  for e in word_exprs {
    ctx_fields.push("w\{cfi}: \{e}")
    cfi = cfi + 1
  }
  ctx_fields.push("result_raw: 0u64")
  ctx_fields.push("error_raw: 0u64")
  if !is_init {
    bb.write_string("    let ctx = \{ctx_type} { \{ctx_fields.join(", ")} }\n")
  }
  bb.write_string("    let out: Option<std.ffi.Ptr<u8>> = Option.None\n")
  bb.write_string(
    "    if RaiseHeapSys.alloc(mut out, std.ffi.CSize.from_u64(8u64), std.ffi.CSize.from_u64(\{nbytes}u64)) != 0i32 {\n",
  )
  bb.write_string(
    "        fail objc.Exception { name: \"BloodRaiseHeapAlloc\", reason: \"posix_memalign failed\" }\n",
  )
  bb.write_string("    }\n")
  bb.write_string(
    "    let Option.Some(at) = out else { fail objc.Exception { name: \"BloodRaiseHeapAlloc\", reason: \"posix_memalign returned null\" } }\n",
  )
  bb.write_string("    defer RaiseHeapSys.release(at)\n")
  if is_init {
    let alloc_op = blood_raise_op_base(emit_cls, emit_cls, "alloc", opts, false)
    let alloc_disp = blood_escape_keyword(
      blood_fitted_display(state, emit_cls, emit_cls, true, "alloc", alloc_op),
    )
    bb.write_string(
      "    let alloc_handle = \{svc}.\{alloc_disp}(\{svc}.cls())\n",
    )
    bb.write_string("    let ctx = \{ctx_type} { \{ctx_fields.join(", ")} }\n")
  }
  bb.write_string(
    "    std.ffi.MutPtr.from_raw<\{ctx_type}>(at.raw()).write(ctx)\n",
  )
  bb.write_string(
    "    if false { \{blood_escape_keyword("\{opname}_body")}(Option.None) }\n",
  )
  if is_init {
    bb.write_string("    let thrown: Option<objc.Exception> = try {\n")
    bb.write_string(
      "        objc.try_c_fn(\{svc}.\{svc_callback}(), at.raw())?\n",
    )
    bb.write_string("        Option.None\n    } catch {\n")
    bb.write_string(
      "        objc.Exception { name, reason } => Option.Some(objc.Exception { name, reason })\n",
    )
    bb.write_string("    }\n")
    bb.write_string("    if thrown is .Some(exc) {\n")
    bb.write_string("        objc.release<\{marker}>(move alloc_handle)\n")
    bb.write_string("        fail exc\n    }\n")
  } else {
    bb.write_string("    objc.try_c_fn(\{svc}.\{svc_callback}(), at.raw())?\n")
  }
  bb.write_string(
    "    let c = std.ffi.MutPtr.from_raw<\{ctx_type}>(at.raw()).read()\n",
  )
  bb.write_string("    if c.error_raw != 0u64 {\n")
  if is_init {
    bb.write_string(
      "        objc.Retained.forget<\{marker}>(move alloc_handle)\n",
    )
  }
  bb.write_string(
    "        let err_id = objc.Id.from_raw_unchecked<\{err_marker}>(c.error_raw)\n",
  )
  bb.write_string("        let dom = \{err_svc}.\{err_domain_op}(err_id)\n")
  bb.write_string(
    "        let ename = \{str_svc}.\{str_utf8_op}(dom).to_str() ?? \"\"\n",
  )
  bb.write_string("        let desc = \{err_svc}.\{err_desc_op}(err_id)\n")
  bb.write_string(
    "        let reason = \{str_svc}.\{str_utf8_op}(desc).to_str() ?? \"\"\n",
  )
  bb.write_string("        objc.end_autoreleased<objc.NsString>(move dom)\n")
  bb.write_string("        objc.end_autoreleased<objc.NsString>(move desc)\n")
  bb.write_string("        objc.end_autoreleased<\{err_marker}>(move err_id)\n")
  bb.write_string("        fail objc.Exception { name: ename, reason }\n")
  bb.write_string("    }\n")
  let mut widx = if is_class { 0 } else { 1 }
  for d in descs {
    if d.binder == "mut " {
      bb.write_string(
        "    \{d.pname} = \{blood_word_to_scalar("c.w\{widx}", d.bt, d.kind)}\n",
      )
    }
    widx = widx + 1
  }
  if is_init {
    bb.write_string("    if c.result_raw == 0u64 {\n")
    bb.write_string(
      "        objc.Retained.forget<\{marker}>(move alloc_handle)\n",
    )
    bb.write_string(
      "        fail objc.Exception { name: \"BloodRaiseMissingResult\", reason: \"guarded init wrote no result\" }\n",
    )
    bb.write_string("    }\n")
    bb.write_string("    objc.Retained.forget<\{marker}>(move alloc_handle)\n")
    bb.write_string(
      "    objc.Retained.from_raw_unchecked<\{marker}>(c.result_raw)\n",
    )
  } else if result_kind == "id" {
    bb.write_string("    if c.result_raw == 0u64 {\n")
    bb.write_string(
      "        fail objc.Exception { name: \"BloodRaiseMissingResult\", reason: \"guarded call wrote no result\" }\n",
    )
    bb.write_string("    }\n")
    bb.write_string(
      "    objc.Id.from_raw_unchecked<\{result_inner}>(c.result_raw)\n",
    )
  } else if result_kind == "optid" {
    bb.write_string(
      "    if c.result_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<\{result_inner}>(c.result_raw)) }\n",
    )
  } else if result_kind == "scalar" {
    bb.write_string(
      "    \{blood_word_to_scalar("c.result_raw", result_bt, result_kind_str)}\n",
    )
  } else {
    bb.write_string("    ()\n")
  }
  bb.write_string("}\n")
  state.raise_wrappers.push(bb.to_string())
}

///|
/// One pack-bridge out lane (Python `emit_pack_bridge` lane plan):
/// an object out (`Option<Id<T>>` element), a scalar/wrapper out, or an
/// `NSRange` out (two u64 words). `wkind` is the `blood_word_to_scalar`
/// kind (`wrapper:<bt>` or the scalar Blood type itself).
struct BloodBridgeLane {
  kind : String
  bt : String
  wkind : String
  marker : String
  ctype : String
  is_protocol : Bool
}

///|
/// One normal (in) bridge param crossed as u64 word(s): `kind` is a
/// `blood_ctx_kind` result, `"range"` for an `NsRange` param (words
/// `<pname>_location`/`<pname>_length`), else the single word `<pname>`.
struct BloodBridgeParam {
  pname : String
  bt : String
  kind : String
  words : Array[String]
  ctype : String
}

///|
/// Defensive `@<Module>.` prefix strip on a pointee spelling (Python
/// `strip_mod_prefix`). IR spellings from clang do not carry the
/// prefix (that is a MoonBit-codegen qualification); stripping here
/// keeps bridge classification honest if one ever appears.
fn blood_strip_mod_prefix(s : String) -> String {
  if !s.has_prefix("@") {
    return s
  }
  let chars = s.to_array()
  let mut i = 1
  while i < chars.length() {
    let c = chars[i]
    if c == '.' {
      return s[i + 1:].to_owned()
    }
    if !(('A' <= c && c <= 'Z') ||
      ('a' <= c && c <= 'z') ||
      ('0' <= c && c <= '9') ||
      c == '_') {
      return s
    }
    i = i + 1
  }
  s
}

///|
/// Buffer-spelling predicate mirroring `blood_ptr_type` (phase-1 `@ptr`
/// forms stay plain ops; inside a bridge they are unsupported params).
fn blood_is_buffer_spelling(clean : String) -> Bool {
  clean.contains("unichar") ||
  clean.contains("unsigned char") ||
  clean.contains("uint8_t") ||
  clean.contains("UInt8") ||
  clean == "char *" ||
  clean == "const char *"
}

///|
/// Buffer-shaped scalar/struct out lane (never a single slot): the
/// method carries a by-value count/size sibling AND this arg's name is
/// a buffer word or plural (`emit_inout` neighbour heuristic,
/// restricted to lanes). Without a count sibling the name alone does
/// not convict (`updatedRange` stays a lane). Conservative: skipping
/// beats fabricating a one-word slot for a caller buffer.
fn blood_looks_like_bridge_buffer(args : Array[ArgIr], i : Int32) -> Bool {
  let mut has_count = false
  for a in args {
    if is_by_value_int(a) && is_count_word(a.name.to_lower()) {
      has_count = true
    }
  }
  if !has_count {
    return false
  }
  let lower = args[i].name.to_lower()
  if is_count_name(lower) {
    return false
  }
  for
    w in [
      "buf", "data", "bytes", "array", "list", "values", "samples", "points", "table",
      "elements", "items", "vector", "matrix", "component", "pixel", "glyph", "rect",
      "color", "string", "chars", "characters", "advances", "positions", "offsets",
      "indices", "ranges", "lengths", "ptr", "str",
    ] {
    if lower.contains(w) {
      return true
    }
  }
  lower.length() > 2 &&
  lower.has_suffix("s") &&
  !lower.has_suffix("ss") &&
  !lower.has_suffix("us") &&
  !lower.has_suffix("is") &&
  !lower.has_suffix("status")
}

///|
/// Non-`const` struct-pointer arg (`^{...}`): an out lane in IR terms
/// (placement = arg order). `const` struct pointers are inputs and do
/// not trigger a bridge on their own.
fn blood_is_struct_out_arg(a : ArgIr) -> Bool {
  encode_key(a.ty.encode).has_prefix("^{") &&
  !a.ty.encode.has_prefix("r^") &&
  !is_const_spelling(a.ty.spelling)
}

///|
/// Bridge candidacy from IR facts alone: a non-error `id *` out, a
/// struct out, or a double-pointer out — shapes a plain `@objc` op
/// cannot carry. `^?` IMP/block-pointer args exclude candidacy (the
/// pack bridge has no proven word crossing for them); such methods
/// take the plain path, which types `^?` as a raw `Ptr<u8>` word.
fn blood_is_bridge_candidate(meth : MethodIr) -> Bool {
  for a in meth.args {
    if encode_key(a.ty.encode).has_prefix("^?") {
      return false
    }
  }
  for a in meth.args {
    if is_id_out_arg(a) ||
      blood_is_struct_out_arg(a) ||
      encode_key(a.ty.encode).has_prefix("^^") {
      return true
    }
  }
  // BOOL-out pack lanes (round14 S2): a lone non-const `BOOL *`
  // out whose primary return crosses as one word rides the pack
  // bridge as a `(primary, bool)` tuple — Python parity for the
  // fitted `(Bool, Bool)` / `(CGGlyph, Bool)` tuple returns
  // (`fileExistsAtPath:isDirectory:`,
  // `*GlyphAtIndex:isValidIndex:`). Every other scalar out stays
  // a plain mut-out op (Python `Out[T]` fitted params); record
  // primaries cannot cross as one word and never enter here.
  if meth.return_ty.encode.has_prefix("{") {
    return false
  }
  let mut bool_outs = 0
  let mut other_outs = 0
  for a in meth.args {
    if blood_is_bool_out_arg(a) {
      bool_outs = bool_outs + 1
    } else if encode_key(a.ty.encode).has_prefix("^") &&
      !a.ty.encode.has_prefix("r^") &&
      !is_const_spelling(a.ty.spelling) {
      other_outs = other_outs + 1
    }
  }
  bool_outs == 1 && other_outs == 0
}

///|
/// Non-const `BOOL *` out arg (`^B` encode): the pack-bridge bool
/// lane shape (round14 S2). Const-qualified spellings are inputs,
/// never lanes.
fn blood_is_bool_out_arg(a : ArgIr) -> Bool {
  encode_key(a.ty.encode) == "^B" &&
  !a.ty.encode.has_prefix("r^") &&
  !is_const_spelling(a.ty.spelling)
}

///|
/// C type name for a scalar bridge word/lane/local from its encode
/// letter (Python `c_scalar_type` token table, encode-driven here;
/// typedef names like `NSCalendarUnit` widen to `NSUInteger` — same
/// ABI word, spelling delta documented in FINDINGS).
fn blood_c_scalar_type(k : String, bt : String) -> String {
  if bt == "bool" {
    return "BOOL"
  }
  match k {
    "Q" | "L" => "NSUInteger"
    "q" | "l" => "NSInteger"
    "I" => "uint32_t"
    "i" => "int32_t"
    "S" => "uint16_t"
    "s" => "int16_t"
    "d" => "double"
    "f" => "float"
    _ => "uint64_t"
  }
}

///|
/// Struct base name from a `{Name=...}`/`{Name}` encode (leading `_`
/// kept; caller strips it for the `NSRange` test).
fn blood_struct_base_name(pk : String) -> String {
  if !pk.has_prefix("{") {
    return pk
  }
  let inner = pk[1:].to_owned()
  match inner.split_once("=") {
    Some((n, _)) => n.to_owned()
    None =>
      match inner.split_once("}") {
        Some((n, _)) => n.to_owned()
        None => inner
      }
  }
}

///|
/// Object marker inside a Retained/Id (optionally `Option<...>`)
/// primary type; `None` for non-object primaries.
fn blood_optid_marker(bt : String) -> String? {
  if bt.has_prefix("Option<objc.Retained<") && bt.has_suffix(">>") {
    return Some(bt["Option<objc.Retained<".length():bt.length() - 2].to_owned())
  }
  if bt.has_prefix("Option<objc.Id<") && bt.has_suffix(">>") {
    return Some(bt["Option<objc.Id<".length():bt.length() - 2].to_owned())
  }
  if bt.has_prefix("objc.Retained<") && bt.has_suffix(">") {
    return Some(bt["objc.Retained<".length():bt.length() - 1].to_owned())
  }
  if bt.has_prefix("objc.Id<") && bt.has_suffix(">") {
    return Some(bt["objc.Id<".length():bt.length() - 1].to_owned())
  }
  None
}

///|
/// Python `pascal_case(opname) + "Out"` (segment-initial capitals,
/// rest unchanged — `nsstring_...` -> `Nsstring...Out`).
fn blood_bridge_struct_name(opname : String) -> String {
  let buf = StringBuilder()
  for piece in opname.split("_") {
    if piece.is_empty() {
      continue
    }
    let chars = piece.to_array()
    buf.write_char(chars[0].to_ascii_uppercase())
    if chars.length() > 1 {
      buf.write_string(piece[1:].to_owned())
    }
  }
  buf.write_string("Out")
  let mut s = buf.to_string()
  if s.length() > 120 {
    s = "\{s[:110]}_\{s.length()}"
  }
  s
}

///|
/// Word expr for an `Option<Id<T>>` bridge param (Python proven form:
/// `move` scrutinee + `forget` of the borrowed id; the raise ctx form
/// in `blood_ctx_word_expr` borrows instead — bridges use this one).
fn blood_bridge_optid_word(pname : String, kind : String) -> String {
  let m = blood_kind_inner(kind)
  "match move \{pname} { .Some(id) => { let r = objc.Id.raw_value<\{m}>(id); objc.Id.forget<\{m}>(move id); r }, .None => 0u64 }"
}

///|
/// Pack bridge for one non-raise out-shaped method (Python
/// `emit_pack_bridge` port to IR facts). Placement is certain: IR arg
/// order is selector order (colon-count checked below), so lanes land
/// in selector slots by construction — no `.m` pack-body validation is
/// needed or guessed. The C function is deduped by defining class
/// (Python emits one per receiving subclass; the send dispatches on
/// the object, so the defining-class cast is honest for subclasses).
/// Every unsupported shape SKIPs with a precise `bridge:` reason.
fn blood_emit_bridge_method(
  state : BloodState,
  emit_cls : String,
  def_cls : String,
  meth : MethodIr,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
) -> Unit {
  let selector = meth.selector
  if blood_colon_count(selector) != meth.args.length() ||
    selector.contains("::") {
    blood_skip(
      state, emit_cls, selector, "bridge: selector unconfirmed (colon count != arg count)",
    )
    return ()
  }
  let lanes : Array[BloodBridgeLane] = []
  let params : Array[BloodBridgeParam] = []
  let send_exprs : Array[String] = []
  let used_params : Map[String, Bool] = Map([])
  let mut ai = 0
  for a in meth.args {
    let pname = blood_param_name(a.name, ai, used_params)
    let k = encode_key(a.ty.encode)
    if is_id_out_arg(a) {
      let pointee = out_pointee_ty(a.ty)
      let sp = blood_strip_mod_prefix(pointee.spelling)
      let named_ty : TypeIr = { spelling: sp, encode: "@", nullability: None, }
      let (marker, ctype, is_proto) = match
        named_objc_class(named_ty, emit_cls, names, root) {
        Some(n) => (blood_marker(state, n), n, state.protocols.contains(n))
        None => ("objc.AnyObj", "id", false)
      }
      lanes.push({
        kind: "obj",
        bt: "",
        wkind: "",
        marker,
        ctype,
        is_protocol: is_proto,
      })
      send_exprs.push("&o\{lanes.length() - 1}_local")
    } else if k.has_prefix("^^") {
      blood_skip(
        state,
        emit_cls,
        selector,
        "bridge: unmapped out param \{a.ty.spelling}",
      )
      return ()
    } else if k.has_prefix("^{") {
      if a.ty.encode.has_prefix("r^") || is_const_spelling(a.ty.spelling) {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (const struct pointer; phase-2)",
        )
        return ()
      }
      if blood_looks_like_bridge_buffer(meth.args, ai) {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (buffer; phase-2)",
        )
        return ()
      }
      let sname = blood_struct_base_name(k[1:].to_owned())
      let base = if sname.has_prefix("_") {
        sname[1:].to_owned()
      } else {
        sname
      }
      if base != "NSRange" {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: tuple lane \{a.ty.spelling} unsupported (phase-2)",
        )
        return ()
      }
      match blood_struct_type(state, "NSRange", "{_NSRange=QQ}", false) {
        Ok(_) => ()
        Err(_) => ()
      }
      lanes.push({
        kind: "range",
        bt: "NsRange",
        wkind: "",
        marker: "",
        ctype: "NSRange",
        is_protocol: false,
      })
      send_exprs.push("&o\{lanes.length() - 1}_local")
    } else if k.has_prefix("^") {
      if k == "^@" {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported out buffer param \{a.name} (id* buffer; phase-2)",
        )
        return ()
      }
      let pk = k[1:].to_owned()
      let pkey = encode_key(pk)
      if pkey == "v" {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (void*; phase-2)",
        )
        return ()
      }
      if pkey.has_prefix("@?") ||
        pkey == "?" ||
        pkey.has_prefix("(") ||
        pkey.has_prefix("[") ||
        pkey.has_prefix("{") {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unmapped out param \{a.ty.spelling}",
        )
        return ()
      }
      if blood_is_buffer_spelling(clean_objc_spelling(a.ty.spelling)) {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (buffer; phase-2)",
        )
        return ()
      }
      if a.ty.encode.has_prefix("r^") || is_const_spelling(a.ty.spelling) {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (const pointer; phase-2)",
        )
        return ()
      }
      if blood_looks_like_bridge_buffer(meth.args, ai) {
        blood_skip(
          state,
          emit_cls,
          selector,
          "bridge: unsupported param \{a.ty.spelling} (buffer; phase-2)",
        )
        return ()
      }
      let pointee_sp = blood_strip_mod_prefix(out_pointee_ty(a.ty).spelling)
      let pointee_clean = clean_objc_spelling(pointee_sp)
      let mut lane_bt = ""
      let mut lane_wkind = ""
      if opts.enum_wrappers.contains(pointee_clean) {
        let emitted = blood_wrapper_name(pointee_clean)
        state.wrappers_used.set(emitted, true)
        lane_bt = emitted
        lane_wkind = "wrapper:\{emitted}"
      } else {
        match blood_scalar_by_encode(pkey, pointee_sp) {
          Err(_) => {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unmapped out param \{a.ty.spelling}",
            )
            return ()
          }
          Ok(s) => {
            lane_bt = s
            lane_wkind = s
          }
        }
      }
      lanes.push({
        kind: "scalar",
        bt: lane_bt,
        wkind: lane_wkind,
        marker: "",
        ctype: blood_c_scalar_type(pkey, lane_bt),
        is_protocol: false,
      })
      send_exprs.push("&o\{lanes.length() - 1}_local")
    } else {
      match
        blood_type(
          state,
          a.ty,
          Param,
          emit_cls,
          names,
          root,
          opts,
          emit_cls,
          selector,
          Other,
        ) {
        Err(e) => {
          blood_skip(state, emit_cls, selector, e)
          return ()
        }
        Ok((binder, bt)) =>
          if bt == "NsRange" {
            params.push({
              pname,
              bt,
              kind: "range",
              words: ["\{pname}_location", "\{pname}_length"],
              ctype: "NSRange",
            })
            send_exprs.push("a_\{pname}")
          } else if binder == "@ptr " {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (buffer; phase-2)",
            )
            return ()
          } else if bt.has_prefix("objc.ObjcBlock<") {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (block; phase-2)",
            )
            return ()
          } else if bt == "std.ffi.CStr" || bt == "Option<std.ffi.CStr>" {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (CStr; phase-2)",
            )
            return ()
          } else if bt.has_prefix("std.ffi.Ptr") ||
            bt.has_prefix("Option<std.ffi.Ptr") {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (raw pointer; phase-2)",
            )
            return ()
          } else if binder == "move " {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (struct by value; phase-2)",
            )
            return ()
          } else if binder == "mut " {
            blood_skip(
              state,
              emit_cls,
              selector,
              "bridge: unsupported param \{a.ty.spelling} (mut; phase-2)",
            )
            return ()
          } else {
            match blood_ctx_kind(opts, bt) {
              None => {
                blood_skip(
                  state,
                  emit_cls,
                  selector,
                  "bridge: unsupported param \{a.ty.spelling} (blood type \{bt})",
                )
                return ()
              }
              Some(kind) => {
                let ctype = if kind.has_prefix("id:") ||
                  kind.has_prefix("optid:") {
                  "id"
                } else if kind == "cls" {
                  "Class"
                } else if kind == "sel" {
                  "SEL"
                } else if kind.has_prefix("wrapper:") {
                  bt
                } else if bt == "bool" {
                  "BOOL"
                } else if bt == "f64" {
                  "double"
                } else if bt == "f32" {
                  "float"
                } else {
                  blood_c_scalar_type(k, bt)
                }
                params.push({ pname, bt, kind, words: [pname], ctype, })
                send_exprs.push("a_\{pname}")
              }
            }
          }
      }
    }
    ai = ai + 1
  }
  // Primary return (C return word). Object primaries degrade to
  // `Option<Id<T>>` (plain send is +0; Python parity).
  let family = retain_family(selector)
  let ret_base = match meth.return_ty.encode.split_once("\t") {
    Some((b, _)) => b.to_owned()
    None => meth.return_ty.encode
  }
  let ret_k = encode_key(ret_base)
  let mut primary_kind = "unit"
  let mut primary_bt = ""
  let mut primary_marker = ""
  let mut primary_wkind = ""
  let mut primary_ctype = ""
  if ret_k == "v" {
    primary_kind = "unit"
  } else if ret_k.has_prefix("{") {
    blood_skip(
      state, emit_cls, selector, "bridge: record primary return cannot cross as one word",
    )
    return ()
  } else {
    match
      blood_type(
        state,
        meth.return_ty,
        Return,
        emit_cls,
        names,
        root,
        opts,
        emit_cls,
        selector,
        family,
      ) {
      Err(e) => {
        blood_skip(state, emit_cls, selector, e)
        return ()
      }
      Ok((_, bt)) =>
        if bt == "()" {
          primary_kind = "unit"
        } else if blood_optid_marker(bt) is Some(m) {
          primary_kind = "optid"
          primary_bt = bt
          primary_marker = m
          primary_ctype = "id"
        } else if bt == "std.ffi.CStr" ||
          bt == "std.ffi.Ptr<u8>" ||
          bt.has_prefix("Option<std.ffi.") {
          blood_skip(
            state,
            emit_cls,
            selector,
            "bridge: primary return \{bt} unsupported (phase-2)",
          )
          return ()
        } else if bt.has_prefix("objc.ObjcBlock<") {
          blood_skip(
            state, emit_cls, selector, "bridge: primary return block unsupported (phase-2)",
          )
          return ()
        } else if bt.has_prefix("Option<") {
          blood_skip(
            state,
            emit_cls,
            selector,
            "bridge: primary return \{bt} unsupported (phase-2)",
          )
          return ()
        } else {
          match blood_ctx_kind(opts, bt) {
            None => {
              blood_skip(
                state,
                emit_cls,
                selector,
                "bridge: primary return uncrossable type \{bt}",
              )
              return ()
            }
            Some(kind) => {
              primary_kind = "scalar"
              primary_bt = bt
              primary_wkind = kind
              primary_ctype = if kind.has_prefix("wrapper:") {
                // C declaration keeps the ObjC spelling; only the
                // Blood type name is acronym-titled (round12 R4).
                clean_objc_spelling(meth.return_ty.spelling)
              } else if bt == "bool" {
                "BOOL"
              } else {
                blood_c_scalar_type(ret_k, bt)
              }
            }
          }
        }
    }
  }
  // Return components in selector order (IR-native; Python grafts
  // param-outs before tuple extras — documented delta, no MoonBit
  // tuple order exists in IR). Out-only `Option<Id>`-first tuples emit
  // in natural order (Python round-6 tupleopt parity: Blood 0.0.19
  // hand-probes accept `Option<Id<...>>`-first tuples with `>>`/`> >`
  // and if-expr elements, no generic level dropped). Rotation (primary
  // lane last) is retained only when an `Option<Id>` primary exists
  // alongside outs whose first lane is non-object (the IR analog of
  // Python's true-tuple extras, e.g. `attributeAtIndex:effectiveRange:`).
  let comp_types : Array[String] = []
  let comp_exprs : Array[String] = []
  if primary_kind == "scalar" {
    comp_types.push(primary_bt)
    comp_exprs.push(
      blood_word_to_scalar("primary_raw", primary_bt, primary_wkind),
    )
  } else if primary_kind == "optid" {
    comp_types.push("Option<objc.Id<\{primary_marker}>>")
    comp_exprs.push(
      "if primary_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<\{primary_marker}>(primary_raw)) }",
    )
  }
  let mut li = 0
  for lane in lanes {
    if lane.kind == "obj" {
      comp_types.push("Option<objc.Id<\{lane.marker}>>")
      comp_exprs.push(
        "if out.o\{li}_raw == 0u64 { Option.None } else { Option.Some(objc.Id.from_raw_unchecked<\{lane.marker}>(out.o\{li}_raw)) }",
      )
    } else if lane.kind == "range" {
      comp_types.push("NsRange")
      comp_exprs.push(
        "NsRange { location: out.o\{li}_location, length: out.o\{li}_length }",
      )
    } else {
      comp_types.push(lane.bt)
      comp_exprs.push(blood_word_to_scalar("out.o\{li}", lane.bt, lane.wkind))
    }
    li = li + 1
  }
  if comp_types.length() == 0 {
    blood_skip(state, emit_cls, selector, "bridge: no return lanes")
    return ()
  }
  let mut rotate = false
  if comp_types.length() > 1 && comp_types[0].has_prefix("Option<objc.Id<") {
    // `len(comp_types) > 1` with an `Option<Id>` head implies a primary
    // component plus >= 1 lane (`lanes` is non-empty here).
    if primary_kind == "optid" && lanes[0].kind != "obj" {
      rotate = true
    }
  }
  let fin_types : Array[String] = []
  let fin_exprs : Array[String] = []
  let mut ci = if rotate { 1 } else { 0 }
  while ci < comp_types.length() {
    fin_types.push(comp_types[ci])
    fin_exprs.push(comp_exprs[ci])
    ci = ci + 1
  }
  if rotate {
    fin_types.push(comp_types[0])
    fin_exprs.push(comp_exprs[0])
  }
  // Shape signature guards the defining-class C dedupe: an inherited
  // re-emission must classify identically or it skips honestly.
  let sig_parts : Array[String] = []
  sig_parts.push("\{primary_kind}:\{primary_bt}:\{primary_marker}")
  for lane in lanes {
    sig_parts.push("\{lane.kind}:\{lane.bt}:\{lane.wkind}:\{lane.marker}")
  }
  for p in params {
    sig_parts.push("\{p.kind}:\{p.bt}:\{p.pname}:\{p.words.join(",")}")
  }
  let sig = sig_parts.join("|")
  let defop = blood_raise_op_base(def_cls, def_cls, selector, opts, false)
  let symbol = "blood_\{opts.package_name}_\{defop}_bridge"
  match state.bridge_shapes.get(symbol) {
    Some(prev) =>
      if prev != sig {
        blood_skip(
          state, emit_cls, selector, "bridge: inherited shape differs from defining bridge (phase-2)",
        )
        return ()
      }
    None => state.bridge_shapes.set(symbol, sig)
  }
  let mut opname = blood_raise_op_base(emit_cls, def_cls, selector, opts, false)
  while used_ops.contains(opname) {
    opname = "\{opname}_2"
  }
  used_ops.set(opname, true)
  let struct_name = blood_bridge_struct_name(defop)
  let svc = blood_bridge_service_name(emit_cls)
  // --- C typedef + Blood struct + C fn (once per defining symbol) ---
  if !state.bridge_seen.contains(symbol) {
    state.bridge_seen.set(symbol, true)
    let c_fields : Array[String] = []
    let b_fields : Array[String] = []
    let zero_lines : Array[String] = []
    let mut zi = 0
    for lane in lanes {
      if lane.kind == "obj" {
        c_fields.push("  void *o\{zi}_raw;")
        b_fields.push("    pub o\{zi}_raw: u64")
        zero_lines.push("  out->o\{zi}_raw = NULL;")
      } else if lane.kind == "range" {
        c_fields.push("  uint64_t o\{zi}_location;")
        c_fields.push("  uint64_t o\{zi}_length;")
        b_fields.push("    pub o\{zi}_location: u64")
        b_fields.push("    pub o\{zi}_length: u64")
        zero_lines.push("  out->o\{zi}_location = 0;")
        zero_lines.push("  out->o\{zi}_length = 0;")
      } else {
        c_fields.push("  uint64_t o\{zi};")
        b_fields.push("    pub o\{zi}: u64")
        zero_lines.push("  out->o\{zi} = 0;")
      }
      zi = zi + 1
    }
    state.bridge_c_structs.push(
      "typedef struct {\n\{c_fields.join("\n")}\n} Blood\{struct_name};",
    )
    state.bridge_structs_blood.push(
      "@derive(Copy)\n@repr(C)\npub struct \{struct_name} {\n\{b_fields.join("\n")}\n}\n\n",
    )
    let c_params : Array[String] = []
    if !meth.class_method {
      c_params.push("void *obj")
    }
    for p in params {
      for w in p.words {
        if p.kind.has_prefix("id:") ||
          p.kind.has_prefix("optid:") ||
          p.kind == "cls" {
          c_params.push("void *\{w}")
        } else {
          c_params.push("uint64_t \{w}")
        }
      }
    }
    c_params.push("Blood\{struct_name} *out")
    let raw_segs : Array[String] = []
    for pc in selector.split(":") {
      raw_segs.push(pc.to_owned())
    }
    let mut seg_n = raw_segs.length()
    while seg_n > 0 && raw_segs[seg_n - 1].is_empty() {
      seg_n = seg_n - 1
    }
    if seg_n != send_exprs.length() {
      blood_skip(
        state, emit_cls, selector, "bridge: selector unconfirmed (colon count != arg count)",
      )
      return ()
    }
    let send_parts : Array[String] = []
    let mut si = 0
    while si < seg_n {
      send_parts.push("\{raw_segs[si]}:\{send_exprs[si]}")
      si = si + 1
    }
    let recv = if meth.class_method {
      "[\{def_cls} "
    } else if state.protocols.contains(def_cls) {
      "[(id<\{def_cls}>)obj "
    } else {
      "[(\{def_cls} *)obj "
    }
    let send_expr = recv + send_parts.join(" ") + "]"
    let body_lines : Array[String] = []
    body_lines.push("uint64_t \{symbol}(\{c_params.join(", ")}) {")
    for zl in zero_lines {
      body_lines.push(zl)
    }
    body_lines.push("  @try {")
    for p in params {
      if p.kind == "range" {
        body_lines.push(
          "    NSRange a_\{p.pname} = NSMakeRange((NSUInteger)\{p.words[0]}, (NSUInteger)\{p.words[1]});",
        )
      } else if p.kind.has_prefix("id:") || p.kind.has_prefix("optid:") {
        body_lines.push("    id a_\{p.pname} = (id)\{p.words[0]};")
      } else if p.kind == "cls" {
        body_lines.push(
          "    Class a_\{p.pname} = (Class)(uintptr_t)\{p.words[0]};",
        )
      } else if p.kind == "sel" {
        body_lines.push("    SEL a_\{p.pname} = (SEL)(uintptr_t)\{p.words[0]};")
      } else if p.bt == "bool" {
        body_lines.push("    BOOL a_\{p.pname} = (BOOL)(\{p.words[0]} != 0);")
      } else if p.bt == "f64" {
        state.need_bits_f64 = true
        body_lines.push(
          "    double a_\{p.pname} = blood_bits_f64(\{p.words[0]});",
        )
      } else if p.bt == "f32" {
        state.need_bits_f32 = true
        body_lines.push(
          "    float a_\{p.pname} = blood_bits_f32(\{p.words[0]});",
        )
      } else {
        body_lines.push(
          "    \{p.ctype} a_\{p.pname} = (\{p.ctype})\{p.words[0]};",
        )
      }
    }
    let mut oi = 0
    for lane in lanes {
      if lane.kind == "obj" {
        if lane.is_protocol {
          body_lines.push("    id<\{lane.ctype}> o\{oi}_local = nil;")
        } else if lane.ctype == "id" {
          body_lines.push("    id o\{oi}_local = nil;")
        } else {
          body_lines.push("    \{lane.ctype} *o\{oi}_local = nil;")
        }
      } else if lane.kind == "range" {
        body_lines.push("    NSRange o\{oi}_local = NSMakeRange(0, 0);")
      } else if lane.bt == "bool" {
        body_lines.push("    BOOL o\{oi}_local = NO;")
      } else if lane.bt == "f64" {
        body_lines.push("    double o\{oi}_local = 0.0;")
      } else if lane.bt == "f32" {
        body_lines.push("    float o\{oi}_local = 0.0f;")
      } else if lane.wkind.has_prefix("wrapper:") {
        body_lines.push("    \{lane.bt} o\{oi}_local = 0;")
      } else if lane.bt == "i64" ||
        lane.bt == "i32" ||
        lane.bt == "i16" ||
        lane.bt == "i8" {
        body_lines.push("    int64_t o\{oi}_local = 0;")
      } else {
        body_lines.push("    uint64_t o\{oi}_local = 0;")
      }
      oi = oi + 1
    }
    if primary_kind == "unit" {
      body_lines.push("    (void)\{send_expr};")
    } else if primary_kind == "optid" {
      body_lines.push("    id ret_primary = \{send_expr};")
    } else {
      body_lines.push("    \{primary_ctype} ret_primary = \{send_expr};")
    }
    let mut ai2 = 0
    for lane in lanes {
      if lane.kind == "obj" {
        body_lines.push(
          "    out->o\{ai2}_raw = (__bridge void *)o\{ai2}_local;",
        )
      } else if lane.kind == "range" {
        body_lines.push(
          "    out->o\{ai2}_location = (uint64_t)o\{ai2}_local.location;",
        )
        body_lines.push(
          "    out->o\{ai2}_length = (uint64_t)o\{ai2}_local.length;",
        )
      } else if lane.bt == "bool" {
        body_lines.push("    out->o\{ai2} = o\{ai2}_local ? 1u : 0u;")
      } else if lane.bt == "f64" {
        state.need_f64_bits = true
        body_lines.push("    out->o\{ai2} = blood_f64_bits(o\{ai2}_local);")
      } else if lane.bt == "f32" {
        state.need_f32_bits = true
        body_lines.push(
          "    out->o\{ai2} = (uint64_t)blood_f32_bits(o\{ai2}_local);",
        )
      } else {
        body_lines.push("    out->o\{ai2} = (uint64_t)o\{ai2}_local;")
      }
      ai2 = ai2 + 1
    }
    if primary_kind == "unit" {
      body_lines.push("    return 0;")
    } else if primary_kind == "optid" {
      body_lines.push(
        "    return (uint64_t)(uintptr_t)(__bridge void *)ret_primary;",
      )
    } else if primary_bt == "bool" {
      body_lines.push("    return ret_primary ? 1u : 0u;")
    } else if primary_bt == "f64" {
      state.need_f64_bits = true
      body_lines.push("    return blood_f64_bits(ret_primary);")
    } else if primary_bt == "f32" {
      state.need_f32_bits = true
      body_lines.push("    return (uint64_t)blood_f32_bits(ret_primary);")
    } else {
      body_lines.push("    return (uint64_t)ret_primary;")
    }
    body_lines.push("  } @catch (NSException *exception) {")
    body_lines.push("    (void)exception;")
    body_lines.push("    return 0;")
    body_lines.push("  }")
    body_lines.push("}")
    state.bridge_c_fns.push(body_lines.join("\n"))
  }
  state.symbols.set(symbol, true)
  state.bridge_needed = true
  // --- Blood extern op (per receiving class) ---
  let extern_params : Array[String] = []
  let word_exprs : Array[String] = []
  if !meth.class_method {
    extern_params.push("obj_raw: u64")
    let obj_marker = blood_marker(state, emit_cls)
    word_exprs.push("objc.Id.raw_value<\{obj_marker}>(obj)")
  }
  let wparams : Array[String] = []
  if !meth.class_method {
    let obj_marker = blood_marker(state, emit_cls)
    wparams.push("obj: objc.Id<\{obj_marker}>")
  }
  for p in params {
    for w in p.words {
      extern_params.push("\{w}: u64")
    }
    let binder = if p.bt == "NsRange" || p.bt.has_prefix("Option<objc.Id<") {
      "move "
    } else {
      ""
    }
    wparams.push("\{binder}\{p.pname}: \{p.bt}")
    if p.kind == "range" {
      word_exprs.push("\{p.pname}.location")
      word_exprs.push("\{p.pname}.length")
    } else if p.kind.has_prefix("optid:") {
      word_exprs.push(blood_bridge_optid_word(p.pname, p.kind))
    } else {
      word_exprs.push(blood_ctx_word_expr(p.pname, p.bt, p.kind))
    }
  }
  extern_params.push("mut out: \{struct_name}")
  let svc_ops : Array[String] = match state.bridge_svc_ops.get(emit_cls) {
    Some(a) => a
    None => {
      state.bridge_svc_order.push(emit_cls)
      []
    }
  }
  // Bridge service ops strip the receiver prefix, keep `_bridge`
  // (round12 R2; wrapper fn keeps the legacy prefixed name).
  // Display base is the MoonBit fitted name (blood17); `opname` /
  // `defop` stay the symbol/struct basis.
  let svc_bridge_op = blood_escape_keyword(
    blood_unique_svc_op(
      state,
      svc,
      "\{blood_fitted_display(state, emit_cls, def_cls, meth.class_method, selector, opname)}_bridge",
      def_cls,
    ),
  )
  svc_ops.push(
    "    fn \{svc_bridge_op}(\{extern_params.join(", ")}) -> u64 = \"\{symbol}\";",
  )
  state.bridge_svc_ops.set(emit_cls, svc_ops)
  // --- Blood wrapper ---
  let zero_fields : Array[String] = []
  let mut zi2 = 0
  for lane in lanes {
    if lane.kind == "obj" {
      zero_fields.push("o\{zi2}_raw: 0u64")
    } else if lane.kind == "range" {
      zero_fields.push("o\{zi2}_location: 0u64")
      zero_fields.push("o\{zi2}_length: 0u64")
    } else {
      zero_fields.push("o\{zi2}: 0u64")
    }
    zi2 = zi2 + 1
  }
  let (ret_clause, tail) = if fin_types.length() == 1 {
    (" -> \{fin_types[0]}", fin_exprs[0])
  } else {
    let ttypes : Array[String] = []
    for t in fin_types {
      ttypes.push(blood_replace_all(t, ">>", "> >"))
    }
    (" -> (\{ttypes.join(", ")})", "(\{fin_exprs.join(", ")})")
  }
  let call_args : Array[String] = []
  for e in word_exprs {
    call_args.push(e)
  }
  call_args.push("mut out")
  let call_line = if primary_kind == "unit" {
    "    let _ = \{svc}.\{svc_bridge_op}(\{call_args.join(", ")})"
  } else {
    "    let primary_raw = \{svc}.\{svc_bridge_op}(\{call_args.join(", ")})"
  }
  state.bridge_wrappers.push(
    "pub fn \{blood_escape_keyword(opname)}(\{wparams.join(", ")})\{ret_clause} needs { \{svc} } {\n    let out = \{struct_name} { \{zero_fields.join(", ")} }\n\{call_line}\n    \{tail}\n}\n\n",
  )
  let kind_s = if meth.class_method { "class" } else { "instance" }
  let status = if def_cls == emit_cls {
    "emitted-bridge"
  } else {
    "emitted-bridge-inherited"
  }
  blood_coverage_emit_status(
    state, emit_cls, opname, selector, kind_s, def_cls, status,
  )
}

///|
/// Input C-array-of-`id` arg (`ObjectType _Nonnull const[]` spellings,
/// encode `^@`): the caller-owned element buffer of a pointer+count
/// selector. Output buffers (`ObjectType _Nonnull[]`, no `const`)
/// never match — `getObjects:...` stays on the plain skip.
fn blood_is_const_id_array_arg(a : ArgIr) -> Bool {
  encode_key(a.ty.encode) == "^@" &&
  a.ty.spelling.contains("[]") &&
  a.ty.spelling.contains("const")
}

///|
/// Pointer+count candidacy (Python `ArrayView` analog from IR facts):
/// the selector's last piece is exactly `count`, the trailing arg is
/// an integer word, and at least one leading arg is a const `id[]`
/// input array. Sibling params are classified inside the emitter.
fn blood_is_count_bridge_candidate(meth : MethodIr) -> Bool {
  if meth.args.length() < 2 {
    return false
  }
  let pieces : Array[String] = []
  for p in meth.selector.split(":") {
    pieces.push(p.to_owned())
  }
  let mut end = pieces.length()
  while end > 0 && pieces[end - 1].is_empty() {
    end = end - 1
  }
  if end == 0 || pieces[end - 1] != "count" {
    return false
  }
  let last = meth.args[meth.args.length() - 1]
  match encode_key(last.ty.encode) {
    "Q" | "L" | "I" | "q" | "l" => ()
    _ => return false
  }
  let mut i = 0
  while i < meth.args.length() - 1 {
    if blood_is_const_id_array_arg(meth.args[i]) {
      return true
    }
    i = i + 1
  }
  false
}

///|
/// Pointer+count bridge for one method (Python `emit_variadic_bridge`
/// port to IR facts). Pure `@objc` ops cannot carry these (colon-count
/// rule; a slice-of-Id param is likewise refused at access), so the
/// Blood op is a plain extern in `<Marker>Sys` taking `@ptr [u64]`
/// raw element words + trailing `count: u64`, backed by a generated
/// C function forwarding to the `:count:` selector. Class bridges
/// capture the (receiving) class in C via `objc_getClass`, so they
/// take no `cls` param; instance bridges take the receiver.
/// Ownership mirrors the plain path: class factories +0 (`Id`),
/// init +1 (`Retained`). Every unsupported shape SKIPs precisely.
fn blood_emit_count_bridge_method(
  state : BloodState,
  emit_cls : String,
  def_cls : String,
  meth : MethodIr,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
  out : Array[String],
) -> Unit {
  let selector = meth.selector
  if blood_colon_count(selector) != meth.args.length() ||
    selector.contains("::") {
    blood_skip(
      state, emit_cls, selector, "variadic bridge: selector unconfirmed (colon count != arg count)",
    )
    return ()
  }
  let n_arr = meth.args.length() - 1
  let mut ai = 0
  while ai < n_arr {
    if !blood_is_const_id_array_arg(meth.args[ai]) {
      blood_skip(
        state, emit_cls, selector, "variadic bridge: sibling params unsupported (phase-2)",
      )
      return ()
    }
    ai = ai + 1
  }
  let raw_segs : Array[String] = []
  for pc in selector.split(":") {
    raw_segs.push(pc.to_owned())
  }
  let mut seg_n = raw_segs.length()
  while seg_n > 0 && raw_segs[seg_n - 1].is_empty() {
    seg_n = seg_n - 1
  }
  if seg_n != n_arr + 1 || seg_n == 0 || raw_segs[seg_n - 1] != "count" {
    blood_skip(
      state, emit_cls, selector, "variadic bridge: selector/param mismatch",
    )
    return ()
  }
  let is_class = meth.class_method
  let family = retain_family(selector)
  let is_init = !is_class &&
    (match family {
      Init => true
      _ => false
    })
  let marker = blood_marker(state, emit_cls)
  let mut blood_ret = ""
  match
    blood_type(
      state,
      meth.return_ty,
      Return,
      emit_cls,
      names,
      root,
      opts,
      emit_cls,
      selector,
      family,
    ) {
    Err(e) => {
      blood_skip(state, emit_cls, selector, "variadic bridge: return: \{e}")
      return ()
    }
    Ok((_, bt)) =>
      if is_init {
        blood_ret = "objc.Retained<\{marker}>"
      } else if bt.has_prefix("objc.Id<") && bt.has_suffix(">") {
        blood_ret = bt
      } else {
        blood_skip(
          state,
          emit_cls,
          selector,
          "variadic bridge: non-Id return \{bt}",
        )
        return ()
      }
  }
  // Blood param names: receiver seed, then one per array arg (IR arg
  // names), then the trailing count (Python always names it `count`).
  let used_params : Map[String, Bool] = Map([])
  if !is_class {
    used_params.set("obj", true)
  }
  let cnames : Array[String] = []
  let mut bi = 0
  while bi < n_arr {
    cnames.push(blood_param_name(meth.args[bi].name, bi, used_params))
    bi = bi + 1
  }
  let count_name = blood_param_name(
    "count",
    meth.args.length() - 1,
    used_params,
  )
  let mut opname = blood_raise_op_base(emit_cls, def_cls, selector, opts, false)
  while used_ops.contains(opname) {
    opname = "\{opname}_2"
  }
  used_ops.set(opname, true)
  let sym = "blood_\{opts.package_name}_\{opname}"
  // --- C bridge body (once per symbol) ---
  if !state.count_bridge_seen.contains(sym) {
    state.count_bridge_seen.set(sym, true)
    let c_params : Array[String] = []
    if !is_class {
      c_params.push("void *obj")
    }
    for c in cnames {
      c_params.push("void **\{c}")
    }
    c_params.push("int64_t \{count_name}")
    let send_parts : Array[String] = []
    let mut si = 0
    while si < seg_n - 1 {
      send_parts.push("\{raw_segs[si]}:\{cnames[si]}")
      si = si + 1
    }
    send_parts.push("count:(NSUInteger)\{count_name}")
    let recv = if is_class {
      "[objc_getClass(\"\{blood_escape(emit_cls)}\") "
    } else {
      "[(id)obj "
    }
    let send_expr = recv + send_parts.join(" ") + "]"
    state.count_bridge_c_fns.push(
      "void *\{sym}(\{c_params.join(", ")}) {\n  return \{send_expr};\n}",
    )
  }
  state.symbols.set(sym, true)
  state.count_bridge_needed = true
  // --- Blood extern op (in the receiving class service) ---
  let params : Array[String] = []
  if !is_class {
    params.push("obj: objc.Id<\{marker}>")
  }
  for c in cnames {
    params.push("@ptr \{c}: [u64]")
  }
  params.push("\{count_name}: u64")
  out.push(
    "    fn \{blood_escape_keyword(blood_unique_svc_op(state, blood_service_name(emit_cls), blood_fitted_display(state, emit_cls, def_cls, meth.class_method, selector, opname), def_cls))}(\{params.join(", ")}) -> \{blood_ret} = \"\{blood_escape(sym)}\";\n",
  )
  // Synthetic `new_with_objects_count` (round14 S2; Python
  // `emit_variadic_bridge` new_* mode): NSArray's alloc+init
  // composite over the sibling `initWithObjects:count:` bridge —
  // `[[NSArray alloc] initWithObjects:objects count:]`. No
  // selector of its own and no coverage row (Python `new_*`
  // fitted-entry shape); scoped to NSArray, the
  // switch-blocking variadic-tests site.
  if emit_cls == "NSArray" &&
    def_cls == "NSArray" &&
    selector == "initWithObjects:count:" {
    let new_sym = "blood_\{opts.package_name}_nsarray_new_with_objects_count"
    if !state.count_bridge_seen.contains(new_sym) {
      state.count_bridge_seen.set(new_sym, true)
      let new_c_params : Array[String] = []
      for c in cnames {
        new_c_params.push("void **\{c}")
      }
      new_c_params.push("int64_t \{count_name}")
      let new_parts : Array[String] = []
      let mut nsi = 0
      while nsi < seg_n - 1 {
        new_parts.push("\{raw_segs[nsi]}:\{cnames[nsi]}")
        nsi = nsi + 1
      }
      new_parts.push("count:(NSUInteger)\{count_name}")
      state.count_bridge_c_fns.push(
        "void *\{new_sym}(\{new_c_params.join(", ")}) {\n  return [[objc_getClass(\"\{blood_escape(emit_cls)}\") alloc] \{new_parts.join(" ")}];\n}",
      )
    }
    state.symbols.set(new_sym, true)
    state.count_bridge_needed = true
    let new_params : Array[String] = []
    for c in cnames {
      new_params.push("@ptr \{c}: [u64]")
    }
    new_params.push("\{count_name}: u64")
    out.push(
      "    fn new_with_objects_count(\{new_params.join(", ")}) -> \{blood_ret} = \"\{blood_escape(new_sym)}\";\n",
    )
  }
  let kind_s = if is_class { "class" } else { "instance" }
  let status = if def_cls == emit_cls {
    "emitted-bridge"
  } else {
    "emitted-bridge-inherited"
  }
  // Coverage key is the bare service op (this lane's Blood-visible
  // name; the C symbol above still derives from legacy `opname`).
  blood_coverage_emit_status(
    state,
    emit_cls,
    blood_fitted_display(
      state,
      emit_cls,
      def_cls,
      meth.class_method,
      selector,
      opname,
    ),
    selector,
    kind_s,
    def_cls,
    status,
  )
}

///|
/// `bridge.m` source text (empty when no count bridge was emitted).
/// Mirrors the Python header: MRC (no ARC), class-factory (+0)
/// returns are autoreleased, init (+1) returns pass through.
fn blood_bridge_m_source(state : BloodState, blood : BloodOptions) -> String {
  if !state.count_bridge_needed {
    return ""
  }
  let buf = StringBuilder()
  buf.write_string(
    "// GENERATED by emit_blood — do not edit by hand.\n// C bridges for pointer+count (`:count:`) methods: plain-extern ops\n// cannot use @objc for these (selector colon-count rule), so each\n// forwards to the pointer+count selector exactly as phase-1's\n// bridge.m does. Compiled MRC (no ARC): class-factory (+0)\n// returns are autoreleased; init (+1) returns pass through.\n// ConstsSys extern-variable getters follow (Blood has no extern-var\n// form; each getter dlsym-resolves and dereferences its variable,\n// reading absent slice-only symbols as NULL/0).\n",
  )
  buf.write_string("#import <Foundation/Foundation.h>\n")
  if blood.framework != "" && blood.framework != "Foundation" {
    buf.write_string("#import <\{blood.framework}/\{blood.framework}.h>\n")
  }
  buf.write_string(
    "#import <objc/runtime.h>\n#include <stdint.h>\n#include <dlfcn.h>\n\n",
  )
  let all_fns : Array[String] = []
  for f in state.count_bridge_c_fns {
    all_fns.push(f)
  }
  for f in state.const_c_fns {
    all_fns.push(f)
  }
  buf.write_string(all_fns.join("\n\n"))
  buf.write_string("\n")
  buf.to_string()
}

///|
/// `bridge_out.m` source text (empty when no bridge was emitted).
/// Mirrors the Python header/helpers assembly; imports follow the
/// package framework (Foundation always, plus the unit framework).
fn blood_bridge_out_source(state : BloodState, blood : BloodOptions) -> String {
  if !state.bridge_needed {
    return ""
  }
  let buf = StringBuilder()
  buf.write_string("// GENERATED by emit_blood — do not edit by hand.\n")
  buf.write_string(
    "// Pack bridges for tuple-return / object-Out methods. MRC (no -fobjc-arc);\n// @try/@catch lanes: on exception out fields stay zeroed, return word 0.\n",
  )
  buf.write_string("#import <Foundation/Foundation.h>\n")
  if blood.framework != "" && blood.framework != "Foundation" {
    buf.write_string("#import <\{blood.framework}/\{blood.framework}.h>\n")
  }
  buf.write_string("#include <stdint.h>\n#include <stddef.h>\n")
  let helpers : Array[String] = []
  if state.need_bits_f64 {
    helpers.push(
      "static inline double blood_bits_f64(uint64_t w) { union { uint64_t u; double d; } v; v.u = w; return v.d; }",
    )
  }
  if state.need_f64_bits {
    helpers.push(
      "static inline uint64_t blood_f64_bits(double d) { union { uint64_t u; double d; } v; v.d = d; return v.u; }",
    )
  }
  if state.need_bits_f32 {
    helpers.push(
      "static inline float blood_bits_f32(uint64_t w) { union { uint64_t u; float f; } v; v.u = (uint32_t)w; return v.f; }",
    )
  }
  if state.need_f32_bits {
    helpers.push(
      "static inline uint32_t blood_f32_bits(float f) { union { uint64_t u; float f; } v; v.f = f; return (uint32_t)v.u; }",
    )
  }
  for h in helpers {
    buf.write_string(h)
    buf.write_string("\n")
  }
  if helpers.length() > 0 {
    buf.write_string("\n")
  }
  buf.write_string(state.bridge_c_structs.join("\n\n"))
  buf.write_string("\n\n")
  buf.write_string(state.bridge_c_fns.join("\n\n"))
  buf.write_string("\n")
  buf.to_string()
}

///|

///|
/// One `@sym:` extern-variable row: Blood has no extern-var form
/// (probed: `extern let` / service `let` / `@c_symbol` const all
/// refused by the 0.0.19 parser; a direct `fn ... = "VAR"` op binds
/// data as code and is refused at the manifest gate), so eligible
/// rows emit a `ConstsSys` op backed by a generated C getter in
/// `bridge.m` — the proven `void *` -> `Id<...>` ABI of the count
/// bridges for object pointers, encode-mapped C scalar returns for
/// scalars. Getters resolve the variable with `dlsym(RTLD_DEFAULT)`
/// and dereference it (absent -> NULL/0): direct header references
/// fail compilation for slice-unavailable (`API_UNAVAILABLE(macos)`)
/// union rows, which a hard clang error cannot be demoted from
/// (probed); dlsym reads them as nil/0 on slices lacking the symbol.
/// Ownership is always +0 (constants are not released by callers;
/// `Id.forget` consumes the handle). Ineligible rows (struct/
/// union-typed variables, unmappable types) SKIP precisely.
fn blood_emit_sym_const(
  state : BloodState,
  f : FnIr,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
) -> Unit {
  let varname = f.name["@sym:".length():].to_owned()
  if f.args.length() > 0 || !blood_is_ident(varname) {
    blood_skip(
      state,
      "@fn",
      f.name,
      "extern var: unusable pseudo-fn row (args or non-identifier name)",
    )
    return ()
  }
  match
    blood_type(
      state,
      f.return_ty,
      FnReturn,
      "",
      names,
      root,
      opts,
      "",
      f.name,
      Other,
    ) {
    Err(e) => blood_skip(state, "@fn", f.name, "extern var: \{e}")
    Ok((_, bt)) => {
      // `Option<Id<...>>` (unaudited-nullability consts, the string-key
      // majority) crosses the same getter ABI: probed live — a plain
      // extern op returning `Option<Id<NsString>>` over a `void *`
      // getter yields `.Some` for the constant pointer.
      let is_id = (bt.has_prefix("objc.Id<") && bt.has_suffix(">")) ||
        (bt.has_prefix("Option<objc.Id<") && bt.has_suffix(">>"))
      let is_ptr = bt == "std.ffi.Ptr<u8>" || bt == "Option<std.ffi.Ptr<u8>>"
      let is_scalar = blood_is_scalar_bt(bt)
      if !is_id && !is_ptr && !is_scalar {
        blood_skip(state, "@fn", f.name, "extern var: unsupported type \{bt}")
        return ()
      }
      let mut slug = camel_to_snake(varname)
      if slug.is_empty() {
        slug = "sym_const"
      }
      if slug.length() > 120 {
        slug = "\{slug[:110]}_\{slug.length()}"
      }
      if used_ops.contains(slug) {
        let mut n = 2
        let mut cand = "\{slug}_\{n}"
        while used_ops.contains(cand) {
          n = n + 1
          cand = "\{slug}_\{n}"
        }
        slug = cand
      }
      used_ops.set(slug, true)
      let gsym = "blood_\{opts.package_name}_sym_\{slug}"
      let var_esc = blood_escape(varname)
      let getter = if is_scalar {
        let ret_base = match f.return_ty.encode.split_once("\t") {
          Some((b, _)) => b.to_owned()
          None => f.return_ty.encode
        }
        let k = encode_key(ret_base)
        let ct = blood_c_scalar_type(k, bt)
        "\{ct} \{gsym}(void) {\n  \{ct} *p = (\{ct} *)dlsym(RTLD_DEFAULT, \"\{var_esc}\");\n  return p ? *p : (\{ct})0;\n}"
      } else {
        "void * \{gsym}(void) {\n  void **p = (void **)dlsym(RTLD_DEFAULT, \"\{var_esc}\");\n  return p ? *p : (void *)0;\n}"
      }
      state.const_c_fns.push(getter)
      state.symbols.set(gsym, true)
      state.count_bridge_needed = true
      blood_coverage_emit(state, "@fn", slug, f.name, "extern-var", "")
      state.const_ops.push(
        "    fn \{blood_escape_keyword(slug)}() -> \{bt} = \"\{blood_escape(gsym)}\";\n",
      )
    }
  }
}

///|
/// One `FnIr` row (§4.10): pseudo-fns skip precisely by prefix; a real
/// C function emits one plain extern op into `CFnsSys` when every type
/// maps under the `FnParam`/`FnReturn` positions, else it skips with
/// the precise `C function: ...` reason. Op names are the house
/// `camel_to_snake` of the C name, deduplicated with `_2` suffixes in
/// IR order (the slug-stability rule; identifiers are scoped to the
/// service, so no class prefix is needed).
fn blood_emit_fn(
  state : BloodState,
  f : FnIr,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
  sym_used_ops : Map[String, Bool],
) -> Unit {
  if f.name.has_prefix("@sym:") {
    blood_emit_sym_const(state, f, names, root, opts, sym_used_ops)
    return ()
  }
  for
    (prefix, what) in [
      ("@conforms:", "conformance input"),
      ("@opaque:", "opaque typedef input"),
      ("@typedef:", "typedef input"),
    ] {
    if f.name.has_prefix(prefix) {
      blood_skip(state, "@fn", f.name, "pseudo-fn \{prefix} deferred (\{what})")
      return ()
    }
  }
  if f.name.has_prefix("@") {
    blood_skip(state, "@fn", f.name, "pseudo-fn deferred")
    return ()
  }
  for a in f.args {
    if a.ty.spelling.contains("va_list") {
      blood_skip(
        state,
        "@fn",
        f.name,
        "C function: va_list param unsupported (variadic absent from IR)",
      )
      return ()
    }
  }
  let family = if f.returns_retained { Alloc } else { Other }
  let params : Array[String] = []
  let used_params : Map[String, Bool] = Map([])
  let mut ai = 0
  for a in f.args {
    let pname = blood_param_name(a.name, ai, used_params)
    match
      blood_type(
        state,
        a.ty,
        FnParam,
        "",
        names,
        root,
        opts,
        "",
        f.name,
        family,
      ) {
      Err(e) => {
        blood_skip(state, "@fn", f.name, "C function: \{e}")
        return ()
      }
      Ok((binder, bt)) => params.push("\{binder}\{pname}: \{bt}")
    }
    ai = ai + 1
  }
  let ret_text = match
    blood_type(
      state,
      f.return_ty,
      FnReturn,
      "",
      names,
      root,
      opts,
      "",
      f.name,
      family,
    ) {
    Err(e) => {
      blood_skip(state, "@fn", f.name, "C function: \{e}")
      return ()
    }
    Ok((_, bt)) => if bt == "()" { "" } else { " -> \{bt}" }
  }
  let mut op = camel_to_snake(f.name)
  if op.is_empty() {
    op = "fn_op"
  }
  if used_ops.contains(op) {
    let mut n = 2
    let mut cand = "\{op}_\{n}"
    while used_ops.contains(cand) {
      n = n + 1
      cand = "\{op}_\{n}"
    }
    op = cand
  }
  // Same 120-byte identifier cap as method ops (probed Blood limit).
  if op.length() > 120 {
    op = "\{op[:110]}_\{op.length()}"
  }
  while used_ops.contains(op) {
    op = "\{op}_2"
  }
  used_ops.set(op, true)
  state.symbols.set(f.name, true)
  blood_coverage_emit(state, "@fn", op, f.name, "c-function", "")
  state.fn_ops.push(
    "    fn \{blood_escape_keyword(op)}(\{params.join(", ")})\{ret_text} = \"\{blood_escape(f.name)}\";\n",
  )
}

///|
fn blood_emit_method(
  state : BloodState,
  emit_cls : String,
  def_cls : String,
  meth : MethodIr,
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  used_ops : Map[String, Bool],
  out : Array[String],
) -> Unit {
  let selector = meth.selector
  // §4.7: a stripped `NSError **` (the IR form of the MoonBit
  // `raise CocoaError` with a true error marker) routes to the guarded
  // trampoline; no error arg means a plain op — this is also the
  // non-recursive OS-availability-only demotion (avail-only raises in
  // the MoonBit form carry no `NSError **` in IR and stay plain).
  match error_out_index(meth) {
    Some(err_idx) => {
      blood_emit_raise_method(
        state, emit_cls, def_cls, meth, err_idx, names, root, opts, used_ops, out,
      )
      return ()
    }
    None => ()
  }
  // Pointer+count selectors route to the count bridge first (their
  // `const[]` args are inputs, never pack lanes).
  if blood_is_count_bridge_candidate(meth) {
    blood_emit_count_bridge_method(
      state, emit_cls, def_cls, meth, names, root, opts, used_ops, out,
    )
    return ()
  }
  // Non-raise out shapes route to the pack bridge; the `^?`-excluded
  // remainder keeps the plain-path skip below (unchanged bucket).
  if blood_is_bridge_candidate(meth) {
    blood_emit_bridge_method(
      state, emit_cls, def_cls, meth, names, root, opts, used_ops,
    )
    return ()
  }
  for a in meth.args {
    if is_id_out_arg(a) {
      blood_skip(state, emit_cls, selector, "out-param needs C bridge")
      return ()
    }
  }
  let family = retain_family(selector)
  let params : Array[String] = []
  let used_params : Map[String, Bool] = Map([])
  if meth.class_method {
    params.push("cls: objc.ObjcClass")
  } else {
    let marker = blood_marker(state, emit_cls)
    params.push("obj: objc.Id<\{marker}>")
  }
  let mut ai = 0
  for a in meth.args {
    let pname = blood_param_name(a.name, ai, used_params)
    match
      blood_type(
        state,
        a.ty,
        Param,
        emit_cls,
        names,
        root,
        opts,
        emit_cls,
        selector,
        family,
      ) {
      Err(e) => {
        blood_skip(state, emit_cls, selector, e)
        return ()
      }
      Ok((binder, bt)) => params.push("\{binder}\{pname}: \{bt}")
    }
    ai = ai + 1
  }
  let ret_text = match
    blood_type(
      state,
      meth.return_ty,
      Return,
      emit_cls,
      names,
      root,
      opts,
      emit_cls,
      selector,
      family,
    ) {
    Err(e) => {
      blood_skip(state, emit_cls, selector, e)
      return ()
    }
    Ok((_, bt)) => if bt == "()" { "" } else { " -> \{bt}" }
  }
  let mut op_snake = blood_op_snake(selector)
  match opts.renamed_ops.get("\{emit_cls}\t\{selector}") {
    Some(r) => op_snake = camel_to_snake(r)
    None =>
      match opts.renamed_ops.get("\{def_cls}\t\{selector}") {
        Some(r) => op_snake = camel_to_snake(r)
        None => ()
      }
  }
  let mut op = "\{emit_cls.to_lower()}_\{op_snake}"
  if used_ops.contains(op) {
    let alt = "\{op}_\{camel_to_snake(def_cls)}"
    if !used_ops.contains(alt) {
      op = alt
    } else {
      let mut n = 2
      let mut cand = "\{op}_\{n}"
      while used_ops.contains(cand) {
        n = n + 1
        cand = "\{op}_\{n}"
      }
      op = cand
    }
  }
  // Blood identifiers are capped at 128 bytes (probed: full-selector
  // snake names overflow on 6+-piece selectors). Truncate with a length
  // suffix; the collision loop below keeps names unique.
  if op.length() > 120 {
    op = "\{op[:110]}_\{op.length()}"
  }
  while used_ops.contains(op) {
    op = "\{op}_2"
  }
  used_ops.set(op, true)
  state.symbols.set(selector, true)
  let kind = if meth.class_method { "class" } else { "instance" }
  // Service ops strip the receiver prefix (round12 R2); coverage
  // keys follow the Blood-visible bare op on plain/count lanes.
  // Display base is the MoonBit fitted name (blood17); the legacy
  // `op` above stays the dedupe/symbol basis only.
  let svc_op = blood_unique_svc_op(
    state,
    blood_service_name(emit_cls),
    blood_fitted_display(
      state,
      emit_cls,
      def_cls,
      meth.class_method,
      selector,
      op,
    ),
    def_cls,
  )
  blood_coverage_emit(state, emit_cls, svc_op, selector, kind, def_cls)
  out.push(
    "    @objc(\"\{blood_escape(selector)}\")\n    fn \{blood_escape_keyword(svc_op)}(\{params.join(", ")})\{ret_text};\n",
  )
}

///|
/// Emit one service. `cls` may be a foreign-category pseudo-class already
/// rewritten to its owner by the caller.
fn blood_emit_class(
  state : BloodState,
  cls : ClassIr,
  by_name : Map[String, ClassIr],
  names : Map[String, Bool],
  root : String?,
  opts : BloodOptions,
  services : Array[String],
) -> Unit {
  state.symbols.set(cls.name, true)
  let body : Array[String] = []
  body.push(
    "pub extern service \{blood_service_name(cls.name)} {\n    @objc_class(\"\{blood_escape(cls.name)}\")\n    fn cls() -> objc.ObjcClass;\n",
  )
  let used_ops : Map[String, Bool] = Map([])
  let seen : Map[String, Bool] = Map([])
  for m in cls.methods {
    seen.set("\{m.class_method}|\{m.selector}", true)
    blood_emit_method(
      state,
      cls.name,
      cls.name,
      m,
      names,
      root,
      opts,
      used_ops,
      body,
    )
  }
  if opts.emit_inherited {
    let mut cur = cls.super_name
    let mut depth = 0
    while depth < 64 {
      depth = depth + 1
      match cur {
        None => break
        Some(sup) =>
          match by_name.get(sup) {
            None => break
            Some(sup_cls) => {
              for m in sup_cls.methods {
                let key = "\{m.class_method}|\{m.selector}"
                if !seen.contains(key) {
                  seen.set(key, true)
                  blood_emit_method(
                    state,
                    cls.name,
                    sup,
                    m,
                    names,
                    root,
                    opts,
                    used_ops,
                    body,
                  )
                }
              }
              cur = sup_cls.super_name
            }
          }
      }
    }
  }
  body.push("}\n")
  services.push(body.join(""))
}

///|
fn blood_emit_consts(
  state : BloodState,
  constants : Array[ConstIr],
  opts : BloodOptions,
) -> Unit {
  // Wrapper groups first (phase-1 order: wrapper struct + const table).
  let groups : Map[String, Bool] = Map([])
  for c in constants {
    if opts.enum_wrappers.contains(c.group) {
      groups.set(c.group, true)
    }
  }
  for group, _ in groups {
    state.wrappers_used.set(blood_wrapper_name(group), true)
  }
  for c in constants {
    if opts.enum_wrappers.contains(c.group) {
      // Screamed with word splits (`NSUTF8StringEncoding` ->
      // `NS_UTF8_STRING_ENCODING`, round12 R5); dedupe on the
      // emitted name.
      let emitted_name = blood_const_screaming(c.name)
      if state.const_names.contains(emitted_name) ||
        !blood_is_ident(c.name) ||
        c.value < 0 {
        continue
      }
      state.const_names.set(emitted_name, true)
      let wrapper_ty = blood_wrapper_name(c.group)
      state.const_lines.push(
        "pub const \{emitted_name}: \{wrapper_ty} = \{wrapper_ty} { raw: \{c.value}u64 }\n",
      )
    }
  }
  for c in constants {
    if opts.enum_wrappers.contains(c.group) {
      continue
    }
    if c.text != "" {
      blood_skip(state, "@consts", c.name, "string/float const (M0 skip)")
      continue
    }
    // Plain consts scream with word splits too (round12 R5:
    // `NSOrderedAscending` -> `NS_ORDERED_ASCENDING`); dedupe on
    // the emitted name (two ObjC names screaming alike emit once).
    let emitted_name = blood_const_screaming(c.name)
    if emitted_name.is_empty() ||
      state.const_names.contains(emitted_name) ||
      !blood_is_ident(c.name) {
      continue
    }
    state.const_names.set(emitted_name, true)
    // Negative values (bitflags with the sign bit set) must not carry a
    // `u64` literal suffix — Blood rejects out-of-range literals (probed).
    let (ty, suffix) = if c.value < 0 {
      ("i64", "i64")
    } else {
      match c.encode {
        "Q" | "I" | "L" | "S" | "C" => ("u64", "u64")
        _ => ("i64", "i64")
      }
    }
    state.const_lines.push(
      "pub const \{emitted_name}: \{ty} = \{c.value}\{suffix}\n",
    )
  }
}

///|

///|
/// Byte-lexicographic compare. (MoonBit `String <` orders by length
/// first — probed empirically; manifest sorting needs plain byte order
/// to match phase-1's sorted symbols.)
fn blood_str_cmp(a : String, b : String) -> Int32 {
  let ca = a.to_array()
  let cb = b.to_array()
  let n = if ca.length() < cb.length() { ca.length() } else { cb.length() }
  let mut i = 0
  while i < n {
    if ca[i] < cb[i] {
      return -1
    } else if ca[i] > cb[i] {
      return 1
    }
    i = i + 1
  }
  if ca.length() < cb.length() {
    -1
  } else if ca.length() > cb.length() {
    1
  } else {
    0
  }
}

///|
fn blood_sorted_keys(m : Map[String, Bool]) -> Array[String] {
  let out : Array[String] = []
  for k, _ in m {
    out.push(k)
  }
  out.sort_by(fn(a, b) { blood_str_cmp(a, b) })
  out
}

///|
fn blood_sorted_keys_str(m : Map[String, String]) -> Array[String] {
  let out : Array[String] = []
  for k, _ in m {
    out.push(k)
  }
  out.sort_by(fn(a, b) { blood_str_cmp(a, b) })
  out
}

///|
pub fn emit_blood_with_config(
  ir : HeaderIr,
  stub_filename : String,
  config : TranslationConfig,
  blood : BloodOptions,
) -> Result[EmittedBlood, String] {
  HeaderIr::emit_blood_with_config(ir, stub_filename, config, blood)
}

///|
/// Emit Blood bindings from `HeaderIr` (design §4.1): same
/// `config.apply` + grouping passes as the MoonBit emitter, then the
/// Blood pass. `stub_filename` is accepted for symmetry with
/// `emit_with_config` and recorded in the output header.
pub fn HeaderIr::emit_blood_with_config(
  self : HeaderIr,
  stub_filename : String,
  config : TranslationConfig,
  blood : BloodOptions,
) -> Result[EmittedBlood, String] {
  let applied = infer_anon_enum_groups(config.apply(self), config)
  set_option_groups(applied.constants, config)
  set_enum_groups(applied.constants, config)
  let state = blood_state_new()
  let names = class_names_with_methods(applied.classes)
  for k, _ in config.external_class {
    names.set(k, true)
  }
  // MoonBit fitted names for service-op display bases (blood17);
  // computed once over the applied IR before any lane emits.
  blood_fitted_ops_into(state, applied, config, names)
  let root = config.root_class_name()
  let by_name : Map[String, ClassIr] = Map([])
  for c in applied.classes {
    by_name.set(c.name, c)
    if is_protocol_ir(c, config) {
      state.protocols.set(c.name, true)
    }
  }
  let only : Map[String, Bool] = Map([])
  for c in blood.only_classes {
    only.set(c, true)
  }
  // Raise-trampoline prerequisites, computed over the classes this run
  // will actually emit: same-package `NsStringSys`/`NsErrorSys`
  // services (or a declared `foundation` dep for cross-package
  // qualified refs), and an `alloc` op reachable from each class's
  // chain.
  let emitted_names : Map[String, Bool] = Map([])
  for cls in applied.classes {
    if only.is_empty() || only.contains(cls.name) {
      emitted_names.set(cls.name, true)
    }
    match foreign_category_owner(cls.name) {
      Some((owner, _fw)) =>
        if !by_name.contains(owner) && (only.is_empty() || only.contains(owner)) {
          emitted_names.set(owner, true)
        }
      None => ()
    }
  }
  state.has_string_error = emitted_names.contains("NSString") &&
    emitted_names.contains("NSError")
  for cls in applied.classes {
    let mut cur = cls
    let mut depth2 = 0
    while depth2 < 64 {
      depth2 = depth2 + 1
      let mut has_alloc = false
      for m in cur.methods {
        if m.class_method && m.selector == "alloc" {
          has_alloc = true
        }
      }
      if has_alloc {
        state.alloc_classes.set(cls.name, true)
        break
      }
      match cur.super_name {
        None => break
        Some(sup) =>
          match by_name.get(sup) {
            None => break
            Some(sup_cls) => cur = sup_cls
          }
      }
    }
  }
  let services : Array[String] = []
  let ordered = class_emit_order(applied.classes, names, applied)
  for cls in ordered {
    match foreign_category_owner(cls.name) {
      Some((owner, _fw)) =>
        // Foreign category (design §4.9): if the owner is emitted as a
        // normal class here, its methods already merged; otherwise emit
        // on a <Marker>Sys service in this package. M0 keeps it simple:
        // skip when the owner class is present, else emit as owner.
        if by_name.contains(owner) {
          for m in cls.methods {
            blood_skip(
              state,
              cls.name,
              m.selector,
              "category on emitted owner (merged)",
            )
          }
        } else if only.is_empty() || only.contains(owner) {
          blood_emit_class(
            state,
            {
              name: owner,
              super_name: None,
              framework: cls.framework,
              methods: cls.methods,
            },
            by_name,
            names,
            root,
            blood,
            services,
          )
        }
      None =>
        if only.is_empty() || only.contains(cls.name) {
          blood_emit_class(state, cls, by_name, names, root, blood, services)
        }
    }
  }
  blood_emit_consts(state, applied.constants, blood)
  // §4.10 FnIr C functions emit into CFnsSys; `@sym:` rows emit
  // ConstsSys getters; other pseudo-fns and ineligible shapes skip
  // precisely inside `blood_emit_fn`.
  let fn_used_ops : Map[String, Bool] = Map([])
  let sym_used_ops : Map[String, Bool] = Map([])
  for f in applied.functions {
    blood_emit_fn(state, f, names, root, blood, fn_used_ops, sym_used_ops)
  }
  // Assemble gen.blood (phase-1 order: structs, wrappers, consts,
  // markers, services, block makers).
  let buf = StringBuilder()
  buf.write_string("/// GENERATED by emit_blood — do not edit by hand.\n")
  buf.write_string(
    "/// Source: HeaderIr (clang_ir.c via config.apply); BLOOD_SCHEMA=\{BLOOD_SCHEMA}; stub=\{stub_filename}\n",
  )
  buf.write_string(
    "/// Coverage and skip reasons: coverage.json in this package.\n",
  )
  buf.write_string("namespace \{blood.package_name};\n\n")
  for sname in blood_sorted_keys_str(state.structs) {
    match state.structs.get(sname) {
      Some(text) => {
        buf.write_string(text)
        buf.write_string("\n")
      }
      None => ()
    }
  }
  for group in blood_sorted_keys(state.wrappers_used) {
    buf.write_string(
      "/// `\{group}` as a transparent u64 wrapper (generated).\n@derive(Copy)\n@repr(transparent)\npub struct \{group} {\n    priv raw: u64\n}\n\npub fn \{group}.from_raw(raw: u64) -> \{group} {\n    \{group} { raw }\n}\n\npub fn \{group}.raw(enc: \{group}) -> u64 {\n    enc.raw\n}\n\n",
    )
  }
  if state.const_lines.length() > 0 {
    buf.write_string("/// Generated constants.\n")
  }
  for line in state.const_lines {
    buf.write_string(line)
  }
  if state.const_lines.length() > 0 {
    buf.write_string("\n")
  }
  for mname in blood_sorted_keys(state.markers) {
    buf.write_string(
      "/// Marker handle type for generated bindings.\npub struct \{mname} {}\n\n",
    )
  }
  if services.length() > 0 {
    buf.write_string("/// Generated extern services (per-class `@objc` ops).\n")
  }
  for svc in services {
    buf.write_string(svc)
    buf.write_string("\n")
  }
  if state.fn_ops.length() > 0 {
    buf.write_string(
      "/// C functions (`FnIr` extern ops; `^?` fn-pointer/IMP values cross as raw `Ptr<u8>` words).\npub extern service CFnsSys {\n",
    )
    for line in state.fn_ops {
      buf.write_string(line)
    }
    buf.write_string("}\n\n")
  }
  if state.const_ops.length() > 0 {
    buf.write_string(
      "/// Extern variables (`@sym:` rows) via generated C getters in `bridge.m` (handles are +0 constants: consume with `Id.forget`, never release).\npub extern service ConstsSys {\n",
    )
    for line in state.const_ops {
      buf.write_string(line)
    }
    buf.write_string("}\n\n")
  }
  if state.bridge_structs_blood.length() > 0 ||
    state.bridge_svc_order.length() > 0 {
    buf.write_string(
      "/// Pack-bridge out structs and extern services (`bridge_out.m`).\n",
    )
  }
  for bstruct in state.bridge_structs_blood {
    buf.write_string(bstruct)
  }
  for bcls in state.bridge_svc_order {
    buf.write_string(
      "pub extern service \{blood_bridge_service_name(bcls)} {\n",
    )
    match state.bridge_svc_ops.get(bcls) {
      Some(ops) =>
        for line in ops {
          buf.write_string(line)
          buf.write_string("\n")
        }
      None => ()
    }
    buf.write_string("}\n\n")
  }
  if state.bridge_wrappers.length() > 0 {
    buf.write_string(
      "/// Pack-bridge wrappers for tuple-return / object-Out methods (`bridge_out.m`).\n",
    )
    for wrap in state.bridge_wrappers {
      buf.write_string(wrap)
    }
  }
  if state.raise_wrappers.length() > 0 {
    buf.write_string(
      "/// Guarded trampolines for `raise CocoaError` methods (see gen_blood_objc.py).\n/// Roots using these wrappers must `provide { std.Unsafe }`.\n",
    )
    for wrap in state.raise_wrappers {
      buf.write_string(wrap)
      buf.write_string("\n")
    }
  }
  if state.raise_needed {
    buf.write_string(
      "/// Raise-trampoline support: error slot plus heap/mem services.\n@derive(Copy)\n@repr(C)\npub struct RaiseErrorSlot {\n    pub raw: u64\n}\n\npub extern service RaiseHeapSys {\n    fn alloc(mut out: Option<std.ffi.Ptr<u8>>, align: std.ffi.CSize, size: std.ffi.CSize) -> i32 = \"posix_memalign\";\n    fn release(p: std.ffi.Ptr<u8>) = \"free\";\n}\n\npub extern service RaiseMemSys {\n    fn copy_in(@ptr dst: [u64], src: std.ffi.Ptr<u8>, n: std.ffi.CSize) -> std.ffi.MutPtr<u8> = \"memcpy\";\n    fn copy_out(dst: std.ffi.Ptr<u8>, @ptr src: [u64], n: std.ffi.CSize) -> std.ffi.MutPtr<u8> = \"memcpy\";\n}\n\n",
    )
  }
  if state.block_sigs.length() > 0 {
    buf.write_string(
      "/// Block makers: convert a pure Blood closure to an ObjC heap block.\n/// Block bodies must be pure (no service calls); captures are copyable values.\npub extern service BlockMkSys {\n",
    )
    state.symbols.set("_Block_copy", true)
    for sig in state.block_sigs {
      buf.write_string(
        "    @objc_block(\"repeatable\")\n    fn \{blood_maker_name(sig)}(f: \{sig}) -> objc.ObjcBlock<\{sig}>;\n",
      )
    }
    buf.write_string("}\n")
  }
  // Manifest (§4.8): symbols accumulated from the same pass.
  let mbuf = StringBuilder()
  mbuf.write_string("/// GENERATED by emit_blood — do not edit by hand.\n")
  mbuf.write_string("Package {\n")
  mbuf.write_string("    name: \"\{blood_escape(blood.package_name)}\"\n")
  mbuf.write_string("    version: \"0.1.0\"\n")
  mbuf.write_string("    entry: \"\{blood_escape(blood.package_name)}.main\"\n")
  let dep_entries : Array[String] = []
  for d in blood.deps {
    let entry = "Dep { name: \"\{blood_escape(d)}\", allow_ffi: true }"
    if !dep_entries.contains(entry) {
      dep_entries.push(entry)
    }
  }
  mbuf.write_string("    deps: [\{dep_entries.join(", ")}]\n")
  mbuf.write_string("    ffi: Ffi {\n        symbols: [\n")
  for sym in blood_sorted_keys(state.symbols) {
    mbuf.write_string("            \"\{blood_escape(sym)}\",\n")
  }
  mbuf.write_string("        ]\n")
  if state.bridge_needed || state.count_bridge_needed {
    let fw_list = if blood.framework.is_empty() ||
      blood.framework == "Foundation" {
      "\"Foundation\""
    } else {
      "\"\{blood_escape(blood.framework)}\", \"Foundation\""
    }
    let sources = if state.bridge_needed && state.count_bridge_needed {
      "\"bridge_out.m\", \"bridge.m\""
    } else if state.bridge_needed {
      "\"bridge_out.m\""
    } else {
      "\"bridge.m\""
    }
    mbuf.write_string(
      "        macos: Link {\n            c_sources: [\{sources}]\n            frameworks: [\{fw_list}]\n        }\n",
    )
  }
  mbuf.write_string("    }\n}\n")
  let coverage = "[\n  \{state.coverage.join(",\n  ")}\n]\n"
  Ok({
    blood: buf.to_string(),
    manifest: mbuf.to_string(),
    coverage,
    skips: state.skips,
    bridge_out: blood_bridge_out_source(state, blood),
    bridge_m: blood_bridge_m_source(state, blood),
  })
}
