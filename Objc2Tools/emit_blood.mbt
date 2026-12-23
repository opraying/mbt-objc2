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
///   `@objc` op carrying a trailing `mut error_slot: RaiseErrSlot`, an
///   `@c_symbol` `_cb` accessor, a word-packed ctx struct, an `@c_fn`
///   body calling the plain op under `RaiseMem`, and a `fails
///   { objc.Exception }` wrapper (alloc outside the guard for `init`
///   families; failed init forgets the alloc placeholder, success
///   returns the `Retained` result word). Eligibility mirrors Python
///   where IR carries the fact: the `NSError **` is the true error
///   marker (`error_out_index`); availability-only raises have no such
///   arg in IR and demote to plain ops. Multi-`Id`-param raises,
///   inherited raises, non-trailing error slots, uncrossable ctx
///   params/returns, and missing same-package
///   `GenNSString`/`GenNSError` SKIP with precise reasons (never guess
///   a selector). Non-error `T **` outs SKIP (`out-param needs C
///   bridge`, §4.6).
/// - `FnIr` C functions SKIP (M2, §4.10); pseudo-fns (`@sym:` etc.) SKIP.
/// - Enums/bitflags collapse to scalars (§4.5), except groups named in
///   `BloodOptions.enum_wrappers` (seeded: `NSStringEncoding`, mirroring
///   phase-1's transparent wrapper + const table).
/// - Inherited methods are re-emitted per subclass (§4.9 default),
///   selector+kind deduped.
///
/// Output shape mirrors phase-1 `gen.blood` (`pub extern service Gen<C>`
/// with `cls_<lower>` + `<class>_<snake>` ops) so diffs stay meaningful.
/// Op-name derivation differs from phase-1 by design: snake is derived
/// from the IR selector, not from generated MoonBit method names.

///|
/// Bump when Blood emitter output shape changes. Independent of
/// `EMIT_SCHEMA` (emit_stamp.mbt) so Blood tweaks never bust MoonBit
/// stamps, and vice versa. Folded into `<Pkg>.blood-stamp` files only.
pub const BLOOD_SCHEMA : String = "blood2"

///|
#derive(Eq)
pub struct EmittedBlood {
  blood : String
  manifest : String
  coverage : String
  skips : Array[String]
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
    emit_inherited: true,
    only_classes: [],
    return_overrides: ro,
    enum_wrappers: ew,
    renamed_ops: Map([]),
  }
}

///|
#derive(Eq)
enum BloodPos {
  Param
  Return
  BlockArg
  BlockRet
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
  /// `GenNSString` + `GenNSError` will both be emitted in this package
  /// (same-package trampoline requirement, Python parity).
  mut has_string_error : Bool
  /// Classes whose superclass chain (in this IR) carries an `alloc`
  /// class method — required for guarded `init` trampolines.
  alloc_classes : Map[String, Bool]
  /// Own methods of the raw (pre-`apply`) IR, keyed
  /// `"{cls}|{class_method}|{selector}"`. `config.apply` materializes
  /// inherited methods onto subclasses, so own-vs-inherited for the
  /// raise skiplist must be judged against the raw IR.
  own_methods : Map[String, Bool]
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
    own_methods: Map([]),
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
/// Phase-1 marker naming: `NS` prefix becomes `Ns`, well-known acronyms
/// normalised the way phase-1 wrote them (`NSUUID` -> `NsUuid`,
/// `NSJSONSerialization` -> `NsJsonSerialization`, `NSURL` -> `NsUrl`).
fn blood_marker_name(class_name : String) -> String {
  if class_name.has_prefix("NS") && class_name.length() > 2 {
    let rest = class_name[2:].to_owned()
    let rest = blood_replace_all(rest, "UUID", "Uuid")
    let rest = blood_replace_all(rest, "JSON", "Json")
    let rest = blood_replace_all(rest, "URL", "Url")
    let rest = blood_replace_all(rest, "XML", "Xml")
    "Ns\{rest}"
  } else {
    class_name
  }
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
fn blood_struct_type(
  state : BloodState,
  spelling : String,
  base_encode : String,
) -> Result[String, String] {
  match @Objc2Encode.Encoding::parse(base_encode) {
    Err(_) => Err("struct encode unparsed: \{base_encode}")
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
        Return => "Option<\{ty}>"
        Param | BlockArg | BlockRet => ty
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
    state.wrappers_used.set(clean, true)
    return Ok(("", clean))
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
      Return =>
        Ok(("", blood_wrap_option("std.ffi.Ptr<u8>", ty.nullability, BlockRet)))
      Param | BlockArg =>
        Ok(("", blood_wrap_option("std.ffi.CStr", ty.nullability, pos)))
      BlockRet => Ok(("", "std.ffi.CStr"))
    }
  } else if k.has_prefix("{") {
    match blood_struct_type(state, ty.spelling, k) {
      Err(e) => Err(e)
      Ok(name) =>
        match pos {
          Param | BlockArg => Ok(("move ", name))
          Return | BlockRet => Ok(("", name))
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
  if pk == "@" {
    // `id *` out slots (error slots are handled at method level).
    return Err("out-param needs C bridge")
  }
  if pk.has_prefix("@?") || pk == "?" {
    return Err("unsupported encode \{k}")
  }
  if pk.has_prefix("{") {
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
    Return | BlockRet => Ok(("", "std.ffi.Ptr<u8>"))
    Param | BlockArg =>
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
/// Maker name for a block signature string (deterministic; phase-1 used
/// type-token names — M0 uses a compressed token form, documented delta).
fn blood_maker_name(sig : String) -> String {
  let buf = StringBuilder()
  buf.write_string("mk_")
  let mut n = 0
  for c in sig.to_array() {
    if ('A' <= c && c <= 'Z') ||
      ('a' <= c && c <= 'z') ||
      ('0' <= c && c <= '9') ||
      c == '_' {
      buf.write_char(c)
      n = n + 1
    } else if c == ' ' {
      // drop spaces (mut bool -> mutbool via the space drop)
      ()
    } else {
      buf.write_char('_')
      n = n + 1
    }
  }
  let mut s = buf.to_string()
  // Collapse runs of `_` textually cheap: leave as-is (stable, readable).
  if s.has_suffix("_") {
    s = s[:s.length() - 1].to_owned()
  }
  if s.length() > 120 {
    s = "\{s[:110]}_\{s.length()}"
  }
  s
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
  if opts.enum_wrappers.contains(bt) {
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
/// the `_plain`/`_cb`/`_body` suffixes and the ctx type stay inside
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
  // Inherited raises are skiplisted (Python bulk-probe parity): the
  // trampoline is emitted once, on the defining class only. Judged
  // against the raw IR (`own_methods`), because `config.apply`
  // materializes inherited methods onto subclasses.
  let own_key = "\{emit_cls}|\{meth.class_method}|\{selector}"
  if def_cls != emit_cls || !state.own_methods.contains(own_key) {
    blood_skip(
      state, emit_cls, selector, "raise: inherited trampoline not duplicated per subclass",
    )
    return ()
  }
  if !state.has_string_error {
    blood_skip(
      state, emit_cls, selector, "raise: trampoline needs GenNSString/GenNSError in same package",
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
      state, emit_cls, selector, "raise: NSError** not in last position (trailing RaiseErrSlot only)",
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
  // Probed lowering refusal: plain ops with >= 2 non-receiver `Id`
  // params are refused inside `@c_fn` bodies (Python parity).
  let mut id_params = 0
  for d in descs {
    if d.bt.has_prefix("objc.Id<") || d.bt.has_prefix("Option<objc.Id<") {
      id_params = id_params + 1
    }
  }
  if id_params >= 2 {
    blood_skip(
      state, emit_cls, selector, "raise: multiple Id params - body lowering refused (probed)",
    )
    return ()
  }
  let mut opname = blood_raise_op_base(emit_cls, def_cls, selector, opts, true)
  while used_ops.contains(opname) || used_ops.contains("\{opname}_plain") {
    opname = "\{opname}_2"
  }
  let plain_name = "\{opname}_plain"
  used_ops.set(opname, true)
  used_ops.set(plain_name, true)
  let ctx_type = blood_ctx_type_name(opname)
  let body_symbol = "blood_\{opts.package_name}_\{opname}"
  let svc = "Gen\{emit_cls}"
  let err_marker = blood_marker(state, "NSError")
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
  plain_params.push("mut error_slot: RaiseErrSlot")
  let plain_ret_text = if plain_ret.is_empty() {
    ""
  } else {
    " -> \{plain_ret}"
  }
  out.push(
    "    @objc(\"\{blood_escape(selector)}\")\n    fn \{plain_name}(\{plain_params.join(", ")})\{plain_ret_text};\n    @c_symbol(\"\{blood_escape(body_symbol)}\")\n    fn \{opname}_cb() -> std.ffi.CFn<fn(Option<std.ffi.Ptr<u8>>) -> ()>;\n",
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
    "pub fn \{opname}_body(ctx: Option<std.ffi.Ptr<u8>>) needs { \{svc}, RaiseMem } {\n",
  )
  bb.write_string("    let .Some(p) = ctx else { return }\n")
  bb.write_string("    if p.raw() == 0u64 { return }\n")
  bb.write_string("    let buf: [u64; \{word_total}] = [\{zeros.join(", ")}]\n")
  bb.write_string(
    "    let _ = RaiseMem.copy_in(buf, p, std.ffi.CSize.from_u64(\{nbytes}u64))\n",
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
    bb.write_string("        let cls = \{svc}.cls_\{emit_cls.to_lower()}()\n")
  }
  bb.write_string("        let err_slot = RaiseErrSlot { raw: 0u64 }\n")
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
    "        let result = \{svc}.\{plain_name}(\{call_args.join(", ")})\n",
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
    "        let _ = RaiseMem.copy_out(p, buf, std.ffi.CSize.from_u64(\{nbytes}u64))\n",
  )
  bb.write_string("    }\n}\n\n")
  // Wrapper.
  let needs : Array[String] = []
  let raw_needs : Array[String] = [
    svc, "RaiseHeap", "RaiseMem", "objc.TryRuntime", "objc.Runtime", "objc.AutoreleasePool",
    "GenNSString", "GenNSError", "std.Unsafe",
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
    "pub fn \{opname}(\{wparams.join(", ")})\{ret_clause} needs { \{needs.join(", ")} } fails { objc.Exception } {\n",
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
    "    if RaiseHeap.alloc(mut out, std.ffi.CSize.from_u64(8u64), std.ffi.CSize.from_u64(\{nbytes}u64)) != 0i32 {\n",
  )
  bb.write_string(
    "        fail objc.Exception { name: \"BloodRaiseHeapAlloc\", reason: \"posix_memalign failed\" }\n",
  )
  bb.write_string("    }\n")
  bb.write_string(
    "    let Option.Some(at) = out else { fail objc.Exception { name: \"BloodRaiseHeapAlloc\", reason: \"posix_memalign returned null\" } }\n",
  )
  bb.write_string("    defer RaiseHeap.release(at)\n")
  if is_init {
    let alloc_op = blood_raise_op_base(emit_cls, emit_cls, "alloc", opts, false)
    bb.write_string(
      "    let alloc_handle = \{svc}.\{alloc_op}(\{svc}.cls_\{emit_cls.to_lower()}())\n",
    )
    bb.write_string("    let ctx = \{ctx_type} { \{ctx_fields.join(", ")} }\n")
  }
  bb.write_string(
    "    std.ffi.MutPtr.from_raw<\{ctx_type}>(at.raw()).write(ctx)\n",
  )
  bb.write_string("    if false { \{opname}_body(Option.None) }\n")
  if is_init {
    bb.write_string("    let thrown: Option<objc.Exception> = try {\n")
    bb.write_string("        objc.try_c_fn(\{svc}.\{opname}_cb(), at.raw())?\n")
    bb.write_string("        Option.None\n    } catch {\n")
    bb.write_string(
      "        objc.Exception { name, reason } => Option.Some(objc.Exception { name, reason })\n",
    )
    bb.write_string("    }\n")
    bb.write_string("    if thrown is .Some(exc) {\n")
    bb.write_string("        objc.release<\{marker}>(move alloc_handle)\n")
    bb.write_string("        fail exc\n    }\n")
  } else {
    bb.write_string("    objc.try_c_fn(\{svc}.\{opname}_cb(), at.raw())?\n")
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
  bb.write_string("        let dom = GenNSError.nserror_domain(err_id)\n")
  bb.write_string(
    "        let ename = GenNSString.nsstring_utf8_string(dom).to_str() ?? \"\"\n",
  )
  bb.write_string(
    "        let desc = GenNSError.nserror_localized_description(err_id)\n",
  )
  bb.write_string(
    "        let reason = GenNSString.nsstring_utf8_string(desc).to_str() ?? \"\"\n",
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
  blood_coverage_emit(state, emit_cls, op, selector, kind, def_cls)
  out.push(
    "    @objc(\"\{blood_escape(selector)}\")\n    fn \{op}(\{params.join(", ")})\{ret_text};\n",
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
    "pub extern service Gen\{cls.name} {\n    @objc_class(\"\{blood_escape(cls.name)}\")\n    fn cls_\{cls.name.to_lower()}() -> objc.ObjcClass;\n",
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
    state.wrappers_used.set(group, true)
  }
  for c in constants {
    if opts.enum_wrappers.contains(c.group) {
      if state.const_names.contains(c.name) ||
        !blood_is_ident(c.name) ||
        c.value < 0 {
        continue
      }
      state.const_names.set(c.name, true)
      state.const_lines.push(
        "pub const \{c.name}: \{c.group} = \{c.group} { raw: \{c.value}u64 }\n",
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
    if state.const_names.contains(c.name) || !blood_is_ident(c.name) {
      continue
    }
    state.const_names.set(c.name, true)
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
    state.const_lines.push("pub const \{c.name}: \{ty} = \{c.value}\{suffix}\n")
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
  let root = config.root_class_name()
  let by_name : Map[String, ClassIr] = Map([])
  for c in applied.classes {
    by_name.set(c.name, c)
  }
  let only : Map[String, Bool] = Map([])
  for c in blood.only_classes {
    only.set(c, true)
  }
  // Raise-trampoline prerequisites, computed over the classes this run
  // will actually emit: same-package `GenNSString`/`GenNSError`
  // services, and an `alloc` op reachable from each class's chain.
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
  for cls in self.classes {
    for m in cls.methods {
      state.own_methods.set("\{cls.name}|\{m.class_method}|\{m.selector}", true)
    }
    match foreign_category_owner(cls.name) {
      Some((owner, _fw)) =>
        for m in cls.methods {
          state.own_methods.set(
            "\{owner}|\{m.class_method}|\{m.selector}",
            true,
          )
        }
      None => ()
    }
  }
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
        // on a Gen<Owner> service in this package. M0 keeps it simple:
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
  // §4.10 FnIr ops are M2; record honestly instead of dropping silently.
  for f in applied.functions {
    blood_skip(state, "@fn", f.name, "C function deferred to M2 (§4.10)")
  }
  // Assemble gen.blood (phase-1 order: structs, wrappers, consts,
  // markers, services, block makers).
  let buf = StringBuilder()
  buf.write_string(
    "/// GENERATED by emit_blood (Objc2Tools prototype) — do not edit.\n",
  )
  buf.write_string(
    "/// Source: HeaderIr (clang_ir.c via config.apply); BLOOD_SCHEMA=\{BLOOD_SCHEMA}; stub=\{stub_filename}\n",
  )
  buf.write_string("namespace \{blood.package_name}\n\n")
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
      "/// `\{group}` as a transparent u64 wrapper (generated).\n@repr(transparent)\n@derive(Copy)\npub struct \{group} {\n    priv raw: u64\n}\n\npub fn \{group}.from_raw(raw: u64) -> \{group} {\n    \{group} { raw }\n}\n\npub fn \{group}.raw(enc: \{group}) -> u64 {\n    enc.raw\n}\n\n",
    )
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
  for svc in services {
    buf.write_string(svc)
    buf.write_string("\n")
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
      "@derive(Copy)\n@repr(C)\npub struct RaiseErrSlot {\n    pub raw: u64\n}\n\npub extern service RaiseHeap {\n    fn alloc(mut out: Option<std.ffi.Ptr<u8>>, align: std.ffi.CSize, size: std.ffi.CSize) -> i32 = \"posix_memalign\";\n    fn release(p: std.ffi.Ptr<u8>) = \"free\";\n}\n\npub extern service RaiseMem {\n    fn copy_in(@ptr dst: [u64], src: std.ffi.Ptr<u8>, n: std.ffi.CSize) -> std.ffi.MutPtr<u8> = \"memcpy\";\n    fn copy_out(dst: std.ffi.Ptr<u8>, @ptr src: [u64], n: std.ffi.CSize) -> std.ffi.MutPtr<u8> = \"memcpy\";\n}\n\n",
    )
  }
  if state.block_sigs.length() > 0 {
    buf.write_string(
      "/// Block makers: convert a pure Blood closure to an ObjC heap block.\n/// Block bodies must be pure (no service calls); captures are copyable values.\npub extern service BlockMkGen {\n",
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
  mbuf.write_string(
    "/// GENERATED by emit_blood (Objc2Tools prototype) — do not edit.\n",
  )
  mbuf.write_string("Package {\n")
  mbuf.write_string("    name: \"\{blood_escape(blood.package_name)}\"\n")
  mbuf.write_string("    version: \"0.1.0\"\n")
  mbuf.write_string("    entry: \"\{blood_escape(blood.package_name)}.main\"\n")
  mbuf.write_string(
    "    deps: [Dep { name: \"bloodobjc\", allow_ffi: true }]\n",
  )
  mbuf.write_string("    ffi: Ffi {\n        symbols: [\n")
  for sym in blood_sorted_keys(state.symbols) {
    mbuf.write_string("            \"\{blood_escape(sym)}\",\n")
  }
  mbuf.write_string("        ]\n    }\n}\n")
  let coverage = "[\n  \{state.coverage.join(",\n  ")}\n]\n"
  Ok({
    blood: buf.to_string(),
    manifest: mbuf.to_string(),
    coverage,
    skips: state.skips,
  })
}
