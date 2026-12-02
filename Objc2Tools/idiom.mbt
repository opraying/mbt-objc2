///|
/// Post-emit idiom passes over one package's finished MoonBit text (run by
/// `translate_unit` just before `localize_pkg_refs`, so types are still
/// `@Pkg.Name` qualified). Both only read single-line `pub fn` headers,
/// which every emitter writes.
///
/// - `rewrite_nsstring_params`: `ToNSString` trait bounds instead of
///   non-optional `NSString` parameters (no `NSString::of` at call sites).
/// - `add_cf_receiver_methods`: receiver-method forms of C functions whose
///   first parameter is a named CF opaque this package owns
///   (`cg_context_fill_rect(Some(ctx), r)` → `ctx.fill_rect(r)`).

///|
/// A single-line `pub [async ]fn[<tparams>] <name>(<params>)<tail>` header.
priv struct FnHeader {
  /// `pub fn` or `pub async fn`.
  kw : String
  tparams : String
  name : String
  params : Array[String]
  tail : String
}

///|
fn chars_slice(chars : Array[Char], from : Int32, to : Int32) -> String {
  let buf = StringBuilder()
  for i in from..<to {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
fn parse_fn_header(line : String) -> FnHeader? {
  let kw = if line.has_prefix("pub fn") {
    "pub fn"
  } else if line.has_prefix("pub async fn") {
    "pub async fn"
  } else {
    return None
  }
  if !line.has_suffix("{") {
    return None
  }
  let chars = line.to_array()
  let n = chars.length()
  let mut i = kw.length()
  let mut tparams = ""
  if i < n && chars[i] == '[' {
    let start = i + 1
    let mut depth = 0
    while i < n {
      if chars[i] == '[' {
        depth = depth + 1
      } else if chars[i] == ']' {
        depth = depth - 1
        if depth == 0 {
          break
        }
      }
      i = i + 1
    }
    if i >= n {
      return None
    }
    tparams = chars_slice(chars, start, i)
    i = i + 1
  }
  if i >= n || chars[i] != ' ' {
    return None
  }
  i = i + 1
  let name_start = i
  while i < n && chars[i] != '(' {
    i = i + 1
  }
  if i >= n {
    return None
  }
  let name = chars_slice(chars, name_start, i)
  let params : Array[String] = []
  let cur = StringBuilder()
  let mut depth = 1
  i = i + 1
  while i < n {
    let c = chars[i]
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
      if depth == 0 {
        break
      }
    }
    if c == ',' && depth == 1 {
      params.push(cur.to_string().trim().to_owned())
      cur.reset()
    } else {
      cur.write_char(c)
    }
    i = i + 1
  }
  if i >= n {
    return None
  }
  let last = cur.to_string().trim().to_owned()
  if !last.is_empty() {
    params.push(last)
  }
  Some({ kw, tparams, name, params, tail: chars_slice(chars, i + 1, n), })
}

///|
/// `(name, type)` of one `name : Type` parameter.
fn split_param(p : String) -> (String, String)? {
  match p.split_once(" : ") {
    None => None
    Some((a, b)) => Some((a.trim().to_owned(), b.trim().to_owned()))
  }
}

///|
/// Type-parameter names already bound in `tparams` (`T : Bound, U`).
fn tparam_names(tparams : String) -> Map[String, Bool] {
  let out : Map[String, Bool] = Map([])
  for part in tparams.split(",") {
    let p = part.trim().to_owned()
    let name = match p.split_once(":") {
      None => p
      Some((a, _)) => a.trim().to_owned()
    }
    if !name.is_empty() {
      out.set(name, true)
    }
  }
  out
}

///|
fn fresh_tparam(taken : Map[String, Bool]) -> String {
  let mut n = 1
  while true {
    let cand = if n == 1 { "S" } else { "S\{n}" }
    if !taken.contains(cand) {
      taken.set(cand, true)
      return cand
    }
    n = n + 1
  }
  "S"
}

///|
/// The rewritten header (plus its `let` re-binding lines) when `line` is a
/// `pub fn` header with at least one non-optional `NSString` parameter.
fn nsstring_header(line : String) -> String? {
  if !line.contains("NSString") {
    return None
  }
  let h = match parse_fn_header(line) {
    None => return None
    Some(h) => h
  }
  let taken = tparam_names(h.tparams)
  let bounds : Array[String] = []
  let params : Array[String] = []
  let lets : Array[String] = []
  for p in h.params {
    match split_param(p) {
      Some((name, ty)) if name != "self" &&
        !name.has_suffix("?") &&
        (ty == "NSString" || ty == "@Foundation.NSString") => {
        let tv = fresh_tparam(taken)
        let tr = if ty == "NSString" {
          "ToNSString"
        } else {
          "@Foundation.ToNSString"
        }
        bounds.push("\{tv} : \{tr}")
        params.push("\{name} : \{tv}")
        let bind = if name.has_suffix("~") {
          name[:name.length() - 1].to_owned()
        } else {
          name
        }
        lets.push("  let \{bind} = \{bind}.to_nsstring()")
      }
      _ => params.push(p)
    }
  }
  if bounds.is_empty() {
    return None
  }
  let tp = if h.tparams.is_empty() {
    bounds.join(", ")
  } else {
    "\{h.tparams}, \{bounds.join(", ")}"
  }
  Some(
    "\{h.kw}[\{tp}] \{h.name}(\{params.join(", ")})\{h.tail}\n\{lets.join("\n")}",
  )
}

///|
/// Split a `pub fn` / `pub async fn` tail (` -> ... {`) when the return type
/// is `NSString` / `@Foundation.NSString` (or `?`). Returns `(is_opt, new_tail)`.
fn nsstring_return_tail(tail : String) -> (Bool, String)? {
  let trimmed = tail.trim().to_owned()
  if !trimmed.has_prefix("-> ") || !trimmed.has_suffix("{") {
    return None
  }
  let after_arrow = trimmed[3:trimmed.length() - 1].trim().to_owned()
  let (ret_ty, raise_part) = match after_arrow.find(" raise") {
    Some(i) => (after_arrow[:i].trim().to_owned(), after_arrow[i:].to_owned())
    None => (after_arrow, "")
  }
  if ret_ty == "NSString" || ret_ty == "@Foundation.NSString" {
    Some((false, " -> String\{raise_part} {"))
  } else if ret_ty == "NSString?" || ret_ty == "@Foundation.NSString?" {
    Some((true, " -> String?\{raise_part} {"))
  } else {
    None
  }
}

///|
fn should_bridge_nsstring_return(
  fn_name : String,
  config : TranslationConfig,
) -> Bool {
  if config.strings_skip.contains(fn_name) {
    return false
  }
  match active_method_selectors.val.get(fn_name) {
    Some(sel) =>
      match fn_name.split_once("::") {
        Some((cls, _)) =>
          if config.strings_skip.contains("\{cls}.\{sel}") {
            return false
          }
        None => ()
      }
    None => ()
  }
  match fn_name.split_once("::") {
    Some((cls, meth)) => {
      if meth == "as_nsstring" ||
        meth == "from_object" ||
        meth == "adopt" ||
        meth == "cast" {
        return false
      }
      if cls == "NSString" {
        if meth == "alloc" ||
          meth == "alloc_with_zone" ||
          meth == "new" ||
          meth == "new_on_main" ||
          meth == "alloc_on_main" ||
          meth == "copy_with_zone" ||
          meth == "mutable_copy_with_zone" ||
          meth == "init" ||
          meth.has_prefix("init_") ||
          meth.has_prefix("new_with_") {
          return false
        }
      }
      true
    }
    None => true
  }
}

///|
/// Rewrite a 0-arg `NSString *` instance getter emitted via `msg_send_id_object`
/// directly onto `msg_send_str` / `msg_send_str_nonnull`, bypassing the
/// intermediate `Object` wrapper, `NSString::from_object`, and `.map(...)`.
fn fast_nsstring_getter_body(
  body_lines : Array[String],
  is_opt : Bool,
) -> Array[String]? {
  let guards : Array[String] = []
  let mut idx = 0
  while idx < body_lines.length() {
    let t = body_lines[idx].trim().to_owned()
    if t.has_prefix("@Objc2Runtime.require_os(") ||
      t.has_prefix("@Objc2Runtime.require_symbol(") {
      guards.push(body_lines[idx])
      idx = idx + 1
    } else {
      break
    }
  }
  let rem = body_lines.length() - idx
  if is_opt {
    if rem != 4 {
      return None
    }
    let l0 = body_lines[idx].trim().to_owned()
    let l1 = body_lines[idx + 1].trim().to_owned()
    let l2 = body_lines[idx + 2].trim().to_owned()
    let l3 = body_lines[idx + 3].trim().to_owned()
    let pfx = "match @Objc2Runtime.msg_send_id_object("
    let sfx = ") {"
    if !l0.has_prefix(pfx) ||
      !l0.has_suffix(sfx) ||
      l1 != "None => None" ||
      l3 != "}" {
      return None
    }
    if l2 != "Some(o) => Some(NSString::from_object(o))" &&
      l2 != "Some(o) => Some(@Foundation.NSString::from_object(o))" {
      return None
    }
    let args = l0[pfx.length():l0.length() - sfx.length()].to_owned()
    guards.push("  @Objc2Runtime.msg_send_str(\{args})")
    return Some(guards)
  }
  if rem != 1 {
    return None
  }
  let l0 = body_lines[idx].trim().to_owned()
  let pfx = if l0.has_prefix(
      "NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_object(",
    ) {
    "NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_object("
  } else if l0.has_prefix(
      "@Foundation.NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_object(",
    ) {
    "@Foundation.NSString::from_object(@Objc2Runtime.nonnull_result(@Objc2Runtime.msg_send_id_object("
  } else {
    return None
  }
  if !l0.has_suffix("))") {
    return None
  }
  let n = l0.length()
  let mut pos = pfx.length()
  let mut depth = 1
  let mut in_str = false
  let mut esc = false
  while pos < n && depth > 0 {
    let c = l0[pos]
    if in_str {
      if esc {
        esc = false
      } else if c == '\\' {
        esc = true
      } else if c == '"' {
        in_str = false
      }
    } else if c == '"' {
      in_str = true
    } else if c == '(' {
      depth = depth + 1
    } else if c == ')' {
      depth = depth - 1
      if depth == 0 {
        break
      }
    }
    pos = pos + 1
  }
  if depth != 0 || pos >= n - 2 {
    return None
  }
  let args = l0[pfx.length():pos].to_owned()
  let rest = l0[pos + 1:n - 2].trim().to_owned()
  if !rest.has_prefix(",") {
    return None
  }
  let what = rest[1:].trim().to_owned()
  if !what.has_prefix("\"") || !what.has_suffix("\"") {
    return None
  }
  guards.push("  @Objc2Runtime.msg_send_str_nonnull(\{args}, \{what})")
  Some(guards)
}

///|
/// Bridge `NSString` / `NSString?` return types of generated `pub fn` and
/// `pub async fn` items to `String` / `String?` (Swift bridging), keeping
/// `NSString` constructors/upcasts and `[strings]` escape-hatch entries intact.
pub fn rewrite_nsstring_returns(
  text : String,
  config : TranslationConfig,
) -> String {
  if !config.strings_bridged || !text.contains("NSString") {
    return text
  }
  let lines : Array[String] = text
    .split("\n")
    .map(fn(s) { s.to_owned() })
    .to_array()
  let converted : Map[String, Bool] = Map([])
  for line in lines {
    if !(line.has_prefix("pub fn") || line.has_prefix("pub async fn")) ||
      !line.has_suffix("{") {
      continue
    }
    match parse_fn_header(line) {
      Some(h) =>
        match nsstring_return_tail(h.tail) {
          Some(_) if should_bridge_nsstring_return(h.name, config) =>
            converted.set(h.name, true)
          _ => ()
        }
      None => ()
    }
  }
  if converted.is_empty() {
    return text
  }
  let out : Array[String] = []
  let mut i = 0
  while i < lines.length() {
    let line = lines[i]
    if !(line.has_prefix("pub fn") || line.has_prefix("pub async fn")) ||
      !line.has_suffix("{") {
      out.push(line)
      i = i + 1
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) if converted.contains(h.name) => h
      _ => {
        out.push(line)
        i = i + 1
        continue
      }
    }
    let (is_opt, new_tail) = nsstring_return_tail(h.tail).unwrap()
    let mut end = i + 1
    while end < lines.length() && lines[end] != "}" {
      end = end + 1
    }
    if end >= lines.length() {
      out.push(line)
      i = i + 1
      continue
    }
    let tp = if h.tparams.is_empty() { "" } else { "[\{h.tparams}]" }
    out.push("\{h.kw}\{tp} \{h.name}(\{h.params.join(", ")})\{new_tail}")
    let is_dep_fwd = i > 0 && lines[i - 1].has_prefix("#deprecated(")
    let is_cf_fwd = i >= 2 && lines[i - 2].has_prefix("/// Method form of `")
    let raw_callee = "\{h.name}_raw("
    let body_text = lines[i + 1:end]
      .iter()
      .map(fn(s) { s })
      .collect()
      .join("\n")
    let is_raw_fwd = converted.contains("\{h.name}_raw") &&
      body_text.contains(raw_callee)
    let is_cf_callee_fwd = if is_cf_fwd && end == i + 2 {
      match lines[i + 1].trim().to_owned().split_once("(") {
        Some((callee, _)) => converted.contains(callee.to_owned())
        None => false
      }
    } else {
      false
    }
    if is_dep_fwd || is_raw_fwd || is_cf_callee_fwd {
      for k in (i + 1)..<end {
        out.push(lines[k])
      }
    } else if fast_nsstring_getter_body(
        lines[i + 1:end].iter().map(fn(s) { s }).collect(),
        is_opt,
      )
      is Some(fast_lines) {
      for line in fast_lines {
        out.push(line)
      }
    } else if end == i + 2 {
      let expr = lines[i + 1].trim().to_owned()
      if is_opt {
        out.push(
          "  (\{expr}).map(fn(objc2_s) { @Objc2Runtime.nsstring_to_string(objc2_s.as_object()) })",
        )
      } else {
        out.push("  @Objc2Runtime.nsstring_to_string((\{expr}).as_object())")
      }
    } else if is_opt {
      out.push("  ({")
      for k in (i + 1)..<end {
        out.push("  \{lines[k]}")
      }
      out.push(
        "  }).map(fn(objc2_s) { @Objc2Runtime.nsstring_to_string(objc2_s.as_object()) })",
      )
    } else {
      out.push("  @Objc2Runtime.nsstring_to_string({")
      for k in (i + 1)..<end {
        out.push("  \{lines[k]}")
      }
      out.push("  }.as_object())")
    }
    out.push("}")
    i = end + 1
  }
  out.join("\n")
}

///|
/// Every non-optional `NSString` parameter of an emitted `pub fn` becomes a
/// type parameter bounded by `ToNSString` (`String`, `NSString`,
/// `NSMutableString`, …), so `w.set_title("Hi")` needs no `NSString::of`.
/// The body first re-binds the parameter as an `NSString`
/// (`let title = title.to_nsstring()`), so the rest of the emitted body is
/// unchanged. `NSString?` stays as is (`None` would leave the type
/// parameter unresolved at call sites). `pub async fn` headers too.
pub fn rewrite_nsstring_params(text : String) -> String {
  if !text.contains("NSString") {
    return text
  }
  let out = StringBuilder()
  let mut first = true
  for raw in text.split("\n") {
    if !first {
      out.write_char('\n')
    }
    first = false
    let line = raw.to_owned()
    match nsstring_header(line) {
      None => out.write_string(line)
      Some(s) => out.write_string(s)
    }
  }
  out.to_string()
}

///|
/// Methods every named opaque already has (`opaques.generated.mbt`), or that
/// `Eq` / `Hash` / `Show` give it.
fn is_opaque_builtin_method(m : String) -> Bool {
  m.has_prefix("as_") ||
  m.has_prefix("from_") ||
  m.has_prefix("try_from_") ||
  m == "equal" ||
  m == "not_equal" ||
  m == "hash" ||
  m == "hash_combine" ||
  m == "output" ||
  m == "to_string" ||
  // Manual refcounting stays a free function: a `ctx.release()` method
  // next to `CFRetained` ownership invites double releases.
  m == "retain" ||
  m == "release"
}

///|
/// `Type::method` names defined by `pub fn` / `fn` lines of `text`.
fn note_defined_methods(text : String, into : Map[String, Bool]) -> Unit {
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    let rest = if line.has_prefix("pub fn") {
      line[6:].to_owned()
    } else if line.has_prefix("fn") {
      line[2:].to_owned()
    } else {
      continue
    }
    // Drop a leading type-parameter list (`pub fn[T : Bound] Type::m(`).
    let rest = if rest.has_prefix("[") {
      match rest.find("]") {
        Some(i) => rest[i + 1:].to_owned()
        None => continue
      }
    } else {
      rest
    }
    match rest.split_once("(") {
      None => ()
      Some((head, _)) => {
        let head = head.trim().to_owned()
        let head = match head.rev_find(".") {
          Some(i) => head[i + 1:].to_owned()
          None => head
        }
        if head.contains("::") {
          into.set(head, true)
        }
      }
    }
  }
}

///|
fn is_plain_ident(s : String) -> Bool {
  let chars = s.to_array()
  if chars.is_empty() {
    return false
  }
  let c0 = chars[0]
  if !((c0 >= 'a' && c0 <= 'z') || c0 == '_') {
    return false
  }
  chars
  .iter()
  .all(fn(c) { (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' })
}

///|
/// For each `pub fn <type_snake>_<rest>(<p> : @<pkg>.<Type>[?], …)` in
/// `text` where `Type` is a named opaque `pkg` owns, append
/// `pub fn Type::<rest>(self : Type, …)` forwarding to it (`Some(self)`
/// for a nullable first parameter). A leading `get_` is dropped
/// (`cg_image_get_width` → `CGImage::width`) unless that name is taken.
/// The longest owned type prefix wins (`cg_color_space_*` belongs to
/// `CGColorSpace`, never `CGColor`). Names already defined on the type
/// (generated, handwritten, opaque builtins) are never shadowed.
pub fn add_cf_receiver_methods(
  pkg : String,
  text : String,
  handwritten : String,
) -> String {
  let owned : Map[String, String] = Map([])
  for name, p in opaque_table.val {
    if p == pkg {
      let id = opaque_ident(name)
      owned.set(id, camel_to_snake(id))
    }
  }
  if owned.is_empty() {
    return text
  }
  let taken : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  note_defined_methods(handwritten, taken)
  let qual = "@\{pkg}."
  let added = StringBuilder()
  let doc : Array[String] = []
  for raw in text.split("\n") {
    let line = raw.to_owned()
    if line.has_prefix("///") && line != "///|" {
      doc.push(line)
      continue
    }
    let line_doc = doc.copy()
    doc.clear()
    // A direct `pub extern "C" fn` binding forwards like a `pub fn`.
    let line = match parse_pub_extern(line) {
      Some((name, params, tail)) =>
        match tail.split_once(" = ") {
          Some((ret, _)) => "pub fn \{name}(\{params})\{ret.to_owned()} {"
          None => line
        }
      None => line
    }
    if !line.has_prefix("pub fn") {
      continue
    }
    let h = match parse_fn_header(line) {
      None => continue
      Some(h) => h
    }
    if h.kw != "pub fn" || h.name.contains("::") || h.params.is_empty() {
      continue
    }
    // Raw `_status` forms of raising status functions stay free functions.
    if h.name.has_suffix("_status") &&
      text.contains("pub fn \{h.name[:h.name.length() - 7]}(") {
      continue
    }
    let (p0_name, p0_ty) = match split_param(h.params[0]) {
      None => continue
      Some(x) => x
    }
    let (bare, nullable) = if p0_ty.has_suffix("?") {
      (p0_ty[:p0_ty.length() - 1].to_owned(), true)
    } else {
      (p0_ty, false)
    }
    if !bare.has_prefix(qual) {
      continue
    }
    let ty = bare[qual.length():].to_owned()
    let snake = match owned.get(ty) {
      None => continue
      Some(s) => s
    }
    let prefix = "\{snake}_"
    if !h.name.has_prefix(prefix) {
      continue
    }
    let mut longer = false
    for _, s in owned {
      if s.length() > snake.length() && h.name.has_prefix("\{s}_") {
        longer = true
        break
      }
    }
    if longer {
      continue
    }
    let names : Array[String] = []
    let mut ok = true
    for p in h.params[1:] {
      match split_param(p) {
        Some((n, _)) if is_plain_ident(n) => names.push(n)
        // `name~ : T` (labelled) forwards as `name~`.
        Some((n, _)) if n.has_suffix("~") &&
          is_plain_ident(n[:n.length() - 1].to_owned()) => names.push(n)
        // `name? : T` (optional labelled) forwards as `name?=name`.
        Some((n, _)) if n.has_suffix("?") &&
          is_plain_ident(n[:n.length() - 1].to_owned()) => {
          let base = n[:n.length() - 1].to_owned()
          names.push("\{base}?=\{base}")
        }
        _ => ok = false
      }
    }
    if !ok {
      continue
    }
    let rest = h.name[prefix.length():].to_owned()
    let cands = if rest.has_prefix("get_") && rest.length() > 4 {
      [rest[4:].to_owned(), rest]
    } else {
      [rest]
    }
    let mut meth = ""
    for c in cands {
      if is_plain_ident(c) &&
        !is_mbt_reserved(c) &&
        !is_opaque_builtin_method(c) &&
        !taken.contains("\{ty}::\{c}") {
        meth = c
        break
      }
    }
    if meth.is_empty() {
      continue
    }
    taken.set("\{ty}::\{meth}", true)
    let self_arg = if p0_name.has_suffix("?") {
      let base = p0_name[:p0_name.length() - 1].to_owned()
      "\{base}=self"
    } else if nullable {
      "Some(self)"
    } else {
      "self"
    }
    let params = ["self : \{bare}"]
    for p in h.params[1:] {
      params.push(p)
    }
    let args = [self_arg]
    for n in names {
      args.push(n)
    }
    let tp = if h.tparams.is_empty() { "" } else { "[\{h.tparams}]" }
    added.write_string("\n///|\n/// Method form of `\{h.name}`.\n")
    for d in line_doc {
      added.write_string("\{d}\n")
    }
    added.write_string(
      "pub fn\{tp} \{bare}::\{meth}(\{params.join(", ")})\{h.tail}\n  \{h.name}(\{args.join(", ")})\n}\n",
    )
  }
  if added.is_empty() {
    text
  } else {
    "\{text}\{added.to_string()}"
  }
}

///|
fn is_cftype_param_ty(ty : String) -> Bool {
  ty == "CFType" || ty == "@Objc2Runtime.CFType"
}

///|
/// CoreFoundation types with a `CFMutable…` subtype (`CoreFoundation/upcast.mbt`
/// defines `AsCFArray`, … for both).
let cf_mutable_bases : Array[String] = [
  "Array", "Bag", "Set", "Data", "String", "BitVector", "Dictionary", "CharacterSet",
  "AttributedString",
]

///|
/// `(bound, conversion method)` for a parameter type the CF passes generalize.
fn cf_param_bound(ty : String) -> (String, String)? {
  if is_cftype_param_ty(ty) {
    return Some(("@Objc2Runtime.IsCFType", "as_cftype"))
  }
  let (q, bare) = if ty.has_prefix("@CoreFoundation.") {
    ("@CoreFoundation.", ty["@CoreFoundation.".length():].to_owned())
  } else {
    ("", ty)
  }
  if bare.has_prefix("CF") && cf_mutable_bases.contains(bare[2:].to_owned()) {
    Some(("\{q}As\{bare}", "as_\{bare.to_lower()}"))
  } else {
    None
  }
}

///|
/// Rewritten header plus re-binding lines when the `pub fn` header has a
/// non-optional `CFType` parameter (not `self`).
fn cftype_header(line : String) -> String? {
  if !line.contains("CF") {
    return None
  }
  let h = match parse_fn_header(line) {
    None => return None
    Some(h) => h
  }
  let taken = tparam_names(h.tparams)
  let bounds : Array[String] = []
  let params : Array[String] = []
  let lets : Array[String] = []
  for p in h.params {
    match split_param(p) {
      Some((name, ty)) if name != "self" &&
        !name.has_suffix("?") &&
        cf_param_bound(ty) is Some(_) => {
        let (bound, conv) = cf_param_bound(ty).unwrap()
        let tv = fresh_tparam(taken)
        bounds.push("\{tv} : \{bound}")
        params.push("\{name} : \{tv}")
        let bind = if name.has_suffix("~") {
          name[:name.length() - 1].to_owned()
        } else {
          name
        }
        lets.push("  let \{bind} = \{bind}.\{conv}()")
      }
      _ => params.push(p)
    }
  }
  if bounds.is_empty() {
    return None
  }
  let tp = if h.tparams.is_empty() {
    bounds.join(", ")
  } else {
    "\{h.tparams}, \{bounds.join(", ")}"
  }
  Some(
    "\{h.kw}[\{tp}] \{h.name}(\{params.join(", ")})\{h.tail}\n\{lets.join("\n")}",
  )
}

///|
/// `pub extern "C" fn name(params) -> R = "sym"` split into
/// `(name, params, ret_tail_before_eq)`; `None` for other lines.
fn parse_pub_extern(line : String) -> (String, String, String)? {
  let pre = "pub extern \"C\" fn "
  if !line.has_prefix(pre) {
    return None
  }
  let rest = line[pre.length():].to_owned()
  let (name, after) = match rest.split_once("(") {
    None => return None
    Some((a, b)) => (a.to_owned(), b.to_owned())
  }
  if !is_plain_ident(name) {
    return None
  }
  // Find the matching close paren of the parameter list.
  let chars = after.to_array()
  let mut depth = 1
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
      if depth == 0 {
        break
      }
    }
    i = i + 1
  }
  if i >= chars.length() {
    return None
  }
  let params = chars_slice(chars, 0, i)
  let tail = chars_slice(chars, i + 1, chars.length())
  Some((name, params, tail))
}

///|
/// Non-optional `CFType` parameters of emitted `pub fn`s (and `pub extern
/// "C" fn`s, which get a private extern plus a `pub fn` wrapper) become
/// type parameters bounded by `@Objc2Runtime.IsCFType`, so every typed CF
/// value (`CFString`, `CGImage`, `CVPixelBuffer`, …) passes where C takes
/// a `CFTypeRef` (`cf_get_type_id(s)`, `cf_equal(a, b)`) without
/// `as_cftype()`. `CFType?` stays (a bare `None` would leave the type
/// parameter unresolved).
pub fn rewrite_cftype_params(text : String) -> String {
  if !text.contains("CF") {
    return text
  }
  let lines = text.split("\n").map(fn(s) { s.to_owned() }).collect()
  let out : Array[String] = []
  for k, line in lines {
    match cftype_header(line) {
      Some(s) => {
        out.push(s)
        continue
      }
      None => ()
    }
    match parse_pub_extern(line) {
      None => out.push(line)
      Some((name, params, tail)) => {
        let ps = split_top_commas(params)
        let has_cf = ps
          .iter()
          .any(fn(p) {
            match split_param(p) {
              Some((n, ty)) => n != "self" && cf_param_bound(ty) is Some(_)
              None => false
            }
          })
        let ret = match tail.split_once(" = ") {
          Some((r, _)) => r.trim().to_owned()
          None => ""
        }
        if !has_cf || ps.iter().any(fn(p) { split_param(p) is None }) {
          out.push(line)
          continue
        }
        // Move the doc block above (and any attributes) to the wrapper.
        let docs : Array[String] = []
        let mut j = out.length() - 1
        let attrs : Array[String] = []
        while j >= 0 && out[j].has_prefix("#") {
          attrs.push(out[j])
          j = j - 1
        }
        while j >= 0 && out[j].has_prefix("///") && out[j] != "///|" {
          docs.push(out[j])
          j = j - 1
        }
        if docs.length() > 0 {
          // Drop the docs from `out`, keep the attributes.
          for _ in 0..<(docs.length() + attrs.length()) {
            out.pop() |> ignore
          }
          attrs.rev_in_place()
          for a in attrs {
            out.push(a)
          }
          docs.rev_in_place()
        }
        let inner = "objc2_cfp_\{name}"
        out.push("extern \"C\" fn \{inner}(\{params})\{tail}")
        out.push("")
        out.push("///|")
        for d in docs {
          out.push(d)
        }
        let args = ps.map(fn(p) {
          match split_param(p) {
            Some((n, _)) => n
            None => p
          }
        })
        let ret_s = if ret.is_empty() { "" } else { " \{ret}" }
        match cftype_header("pub fn \{name}(\{params})\{ret_s} {") {
          Some(h) => out.push(h)
          None => out.push("pub fn \{name}(\{params})\{ret_s} {")
        }
        out.push("  \{inner}(\{args.join(", ")})")
        out.push("}")
        ignore(k)
      }
    }
  }
  out.join("\n")
}
