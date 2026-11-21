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
fn chars_slice(chars : Array[Char], from : Int, to : Int) -> String {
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
  Some({ kw, tparams, name, params, tail: chars_slice(chars, i + 1, n) })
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
        (ty == "NSString" || ty == "@Foundation.NSString") => {
        let tv = fresh_tparam(taken)
        let tr = if ty == "NSString" {
          "ToNSString"
        } else {
          "@Foundation.ToNSString"
        }
        bounds.push("\{tv} : \{tr}")
        params.push("\{name} : \{tv}")
        lets.push("  let \{name} = \{name}.to_nsstring()")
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
  m.has_prefix("as_") || m.has_prefix("from_") ||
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
  chars.iter().all(fn(c) {
    (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_'
  })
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
    let (_, p0_ty) = match split_param(h.params[0]) {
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
        Some((n, _)) if n.has_suffix("~") && is_plain_ident(n[:n.length() - 1].to_owned()) =>
          names.push(n)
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
    let self_arg = if nullable { "Some(self)" } else { "self" }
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
