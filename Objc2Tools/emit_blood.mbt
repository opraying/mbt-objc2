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
/// - `NSError **` methods SKIP (`raise CocoaError: guarded trampoline
///   phase-2`, design §4.7 option A — the phase-1 Python trampolines are
///   an M3 port, not M0). Non-error `T **` outs SKIP
///   (`out-param needs C bridge`, §4.6).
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
pub const BLOOD_SCHEMA : String = "blood1"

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
  state.coverage.push(
    "{\"class\":" +
    blood_json_str(cls_name) +
    ",\"method\":" +
    blood_json_str(op) +
    ",\"selector\":" +
    blood_json_str(selector) +
    ",\"status\":\"emitted\",\"kind\":" +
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
  // §4.7(v1): raise methods skip whole.
  match error_out_index(meth) {
    Some(_) => {
      blood_skip(
        state, emit_cls, selector, "raise CocoaError: guarded trampoline phase-2",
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
