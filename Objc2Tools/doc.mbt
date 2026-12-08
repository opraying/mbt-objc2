///|
/// Apple header doc comments → MoonBit `///` lines.
///
/// `clang_ir.c` copies libclang's raw comment text (`/** */`, `/*! */`, `///`)
/// into the IR JSON as `"doc"`; `HeaderIr::from_json_text` cleans it
/// (`clean_doc`) into `HeaderIr.docs`, keyed by `doc_key_*`. Emit puts the
/// cleaned lines right before the documented public item (`with_doc`).

///|
/// Longest doc kept, in lines (longer ones end with `…`).
const DOC_MAX_LINES : Int32 = 40

///|
fn doc_key_class(name : String) -> String {
  "class:\{name}"
}

///|
fn doc_key_method(
  cls : String,
  class_method : Bool,
  selector : String,
) -> String {
  let sign = if class_method { "+" } else { "-" }
  "method:\{cls} \{sign}\{selector}"
}

///|
fn doc_key_fn(name : String) -> String {
  "fn:\{name}"
}

///|
fn doc_key_const(name : String) -> String {
  "const:\{name}"
}

///|
/// Doc key of an IR function entry: `fn:<Name>`, or `const:<Name>` for an
/// `@sym:` extern constant; other pseudo entries (`@typedef:`, …) have none.
fn doc_key_fn_entry(name : String) -> String? {
  if name.has_prefix("@sym:") {
    Some(doc_key_const(name[5:].to_owned()))
  } else if name.has_prefix("@") {
    None
  } else {
    Some(doc_key_fn(name))
  }
}

///|
fn doc_is_space(c : Char) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn doc_ltrim_chars(cs : Array[Char]) -> Array[Char] {
  let mut i = 0
  while i < cs.length() && doc_is_space(cs[i]) {
    i = i + 1
  }
  cs[i:].to_owned()
}

///|
fn doc_rtrim_chars(cs : Array[Char]) -> Array[Char] {
  let mut n = cs.length()
  while n > 0 && doc_is_space(cs[n - 1]) {
    n = n - 1
  }
  cs[0:n].to_owned()
}

///|
fn doc_starts(cs : Array[Char], p : String) -> Bool {
  let ps = p.to_array()
  if ps.length() > cs.length() {
    return false
  }
  for i, c in ps {
    if cs[i] != c {
      return false
    }
  }
  true
}

///|
/// One raw comment line without its comment markers: `/**`, `/*!`, `/**<`, `*/`,
/// `///`, `//!`, `///<` and a leading `*` gutter. Keeps the text's own
/// indentation.
fn doc_strip_markers(line : Array[Char]) -> Array[Char] {
  let mut cs = doc_rtrim_chars(line)
  let mut lead = doc_ltrim_chars(cs)
  // Closing `*/` (also `**/`).
  if lead.length() >= 2 &&
    lead[lead.length() - 1] == '/' &&
    lead[lead.length() - 2] == '*' {
    let mut n = lead.length() - 2
    while n > 0 && lead[n - 1] == '*' && (n == 1 || lead[n - 2] != '/') {
      n = n - 1
    }
    lead = doc_rtrim_chars(lead[0:n].to_owned())
    cs = lead
  }
  let prefixes = [
    "/**<", "/*!<", "///<", "//!<", "/**", "/*!", "/*", "///", "//!", "//",
  ]
  for p in prefixes {
    if doc_starts(lead, p) {
      return lead[p.length():].to_owned()
    }
  }
  // Gutter: ` * text` → ` text`; a banner of `*`s is empty.
  if lead.length() > 0 && lead[0] == '*' {
    if lead.iter().all(fn(c) { c == '*' }) {
      return []
    }
    return lead[1:].to_owned()
  }
  cs
}

///|
/// HeaderDoc tags naming the declaration itself (`@function CFFoo`) or carrying
/// availability: the whole line goes.
fn doc_drop_tag(tag : String) -> Bool {
  match tag {
    "function"
    | "method"
    | "class"
    | "protocol"
    | "category"
    | "enum"
    | "constant"
    | "const"
    | "typedef"
    | "struct"
    | "define"
    | "defined"
    | "header"
    | "group"
    | "name"
    | "functiongroup"
    | "var"
    | "property"
    | "availability"
    | "updated"
    | "indexgroup"
    | "framework"
    | "ignore"
    | "interface"
    | "superclass"
    | "classdesign"
    | "coclass"
    | "helper"
    | "helps"
    | "instancesize"
    | "ownership"
    | "performance"
    | "security"
    | "copyright"
    | "version"
    | "since"
    | "unsorted"
    | "related"
    | "namespace" => true
    _ => false
  }
}

///|
/// Leading `@tag` / `\tag` of a trimmed line and the rest (trimmed).
fn doc_split_tag(cs : Array[Char]) -> (String, String)? {
  if cs.length() < 2 || !(cs[0] == '@' || cs[0] == '\\') {
    return None
  }
  let mut i = 1
  while i < cs.length() &&
        ((cs[i] >= 'a' && cs[i] <= 'z') || (cs[i] >= 'A' && cs[i] <= 'Z')) {
    i = i + 1
  }
  if i == 1 {
    return None
  }
  // `\n` etc. inside prose is not a tag; only known Doxygen `\` tags.
  let tag = String::from_array(cs[1:i]).to_lower()
  if cs[0] == '\\' &&
    !(tag
    is ("brief"
    | "param"
    | "return"
    | "returns"
    | "result"
    | "discussion"
    | "deprecated"
    | "note"
    | "see")) {
    return None
  }
  if i < cs.length() && !doc_is_space(cs[i]) && cs[i] != ':' {
    return None
  }
  let rest = if i < cs.length() && cs[i] == ':' {
    cs[i + 1:].to_owned()
  } else {
    cs[i:].to_owned()
  }
  Some((tag, String::from_array(doc_rtrim_chars(doc_ltrim_chars(rest)))))
}

///|
/// Clean a raw Apple doc comment into plain lines: no comment markers or
/// gutters, common indentation removed, HeaderDoc tags rewritten
/// (`@abstract`/`@brief` dropped, `@discussion` → paragraph break,
/// `@param n t` → ``- `n`: t`` under `Parameters:`, `@result`/`@return(s)` →
/// `Returns: …`, `@deprecated` → `Deprecated: …`, declaration / availability
/// tags dropped, other tags lose their keyword). Blank runs collapse to one,
/// at most `DOC_MAX_LINES` lines. Empty when nothing is left.
pub fn clean_doc(raw : String) -> Array[String] {
  // Markers off, per line.
  let stripped : Array[Array[Char]] = []
  let mut cur : Array[Char] = []
  for c in raw {
    if c == '\n' || c == '\r' {
      stripped.push(doc_strip_markers(cur))
      cur = []
    } else if c == '\t' {
      cur.push(' ')
      cur.push(' ')
    } else if c.to_int() < 0x20 || c.to_int() == 0x7f {
      continue
    } else {
      cur.push(c)
    }
  }
  stripped.push(doc_strip_markers(cur))
  // A block comment's first line follows `/**` directly: trimmed on its own.
  let block_first = stripped.length() > 1 &&
    !doc_starts(doc_ltrim_chars(raw.to_array()), "//")
  // Common indentation (first line is right after `/**` / `/*!`: own rule).
  let mut indent = -1
  for i, l in stripped {
    let t = doc_ltrim_chars(l)
    if t.length() == 0 {
      continue
    }
    if i == 0 && block_first {
      continue
    }
    let n = l.length() - t.length()
    if indent < 0 || n < indent {
      indent = n
    }
  }
  if indent < 0 {
    indent = 0
  }
  let lines : Array[String] = []
  let mut in_param = false
  let mut params_open = false
  for i, l in stripped {
    let body = if i == 0 && block_first {
      doc_ltrim_chars(l)
    } else if l.length() >= indent {
      l[indent:].to_owned()
    } else {
      doc_ltrim_chars(l)
    }
    let body = doc_rtrim_chars(body)
    let trimmed = doc_ltrim_chars(body)
    if trimmed.length() == 0 {
      in_param = false
      lines.push("")
      continue
    }
    match doc_split_tag(trimmed) {
      None =>
        if in_param {
          lines.push("  " + String::from_array(trimmed))
        } else {
          params_open = false
          lines.push(String::from_array(body))
        }
      Some((tag, rest)) => {
        in_param = false
        match tag {
          "abstract" | "brief" | "textblock" | "code" | "endcode" | "link" =>
            if !rest.is_empty() {
              lines.push(rest)
            }
          "discussion" => {
            params_open = false
            lines.push("")
            if !rest.is_empty() {
              lines.push(rest)
            }
          }
          "param" | "field" => {
            let rs = rest.to_array()
            let mut j = 0
            while j < rs.length() && !doc_is_space(rs[j]) {
              j = j + 1
            }
            if j == 0 {
              continue
            }
            let pname = String::from_array(rs[0:j])
            let ptext = String::from_array(doc_ltrim_chars(rs[j:].to_owned()))
            if !params_open {
              lines.push("")
              lines.push("Parameters:")
              params_open = true
            }
            if ptext.is_empty() {
              lines.push("- `\{pname}`")
            } else {
              lines.push("- `\{pname}`: \{ptext}")
            }
            in_param = true
          }
          "result" | "return" | "returns" => {
            params_open = false
            lines.push("")
            lines.push(
              if rest.is_empty() {
                "Returns:"
              } else {
                "Returns: \{rest}"
              },
            )
          }
          "deprecated" => {
            params_open = false
            lines.push("")
            lines.push(
              if rest.is_empty() {
                "Deprecated."
              } else {
                "Deprecated: \{rest}"
              },
            )
          }
          _ =>
            if doc_drop_tag(tag) {
              ()
            } else if !rest.is_empty() {
              params_open = false
              lines.push(rest)
            }
        }
      }
    }
  }
  // Collapse blank runs, trim both ends, cap.
  let out : Array[String] = []
  for l in lines {
    if l.is_empty() && (out.length() == 0 || out[out.length() - 1].is_empty()) {
      continue
    }
    out.push(l)
  }
  while out.length() > 0 && out[out.length() - 1].is_empty() {
    ignore(out.pop())
  }
  if out.length() > DOC_MAX_LINES {
    let capped = out[0:DOC_MAX_LINES].to_owned()
    while capped.length() > 0 && capped[capped.length() - 1].is_empty() {
      ignore(capped.pop())
    }
    capped.push("…")
    return capped
  }
  out
}

///|
/// `clean_doc` joined with `\n` (the form `HeaderIr.docs` stores).
fn clean_doc_text(raw : String) -> String {
  let buf = StringBuilder()
  for i, l in clean_doc(raw) {
    if i > 0 {
      buf.write_char('\n')
    }
    buf.write_string(l)
  }
  buf.to_string()
}

///|
/// Insert `text` (cleaned, `\n`-separated) as `/// ` lines right before the
/// first public item of an emitted chunk (`pub fn`, `pub async fn`, `pub extern`,
/// `pub const`, `pub let`, `pub struct`, …), above any attributes and emitter
/// doc lines already on it. Private `extern "C" fn` stubs get nothing; a chunk
/// without a public item is unchanged.
fn with_doc(chunk : String, text : String?) -> String {
  let text = match text {
    None => return chunk
    Some(t) => t
  }
  if text.is_empty() {
    return chunk
  }
  let lines : Array[String] = []
  for l in chunk.split("\n") {
    lines.push(l.to_owned())
  }
  let mut at = -1
  for i, l in lines {
    if l.has_prefix("pub ") || l.has_prefix("pub(") {
      at = i
      break
    }
  }
  if at < 0 {
    return chunk
  }
  while at > 0 &&
        (
          lines[at - 1].has_prefix("#") ||
          (lines[at - 1].has_prefix("///") && !lines[at - 1].has_prefix("///|"))
        ) {
    at = at - 1
  }
  let buf = StringBuilder()
  for i, l in lines {
    if i == at {
      for d in text.split("\n") {
        if d.is_empty() {
          buf.write_string("///\n")
        } else {
          buf.write_string("/// ")
          buf.write_string(d.to_owned())
          buf.write_char('\n')
        }
      }
    }
    buf.write_string(l)
    if i + 1 < lines.length() {
      buf.write_char('\n')
    }
  }
  buf.to_string()
}

///|
/// Docs of one JSON IR object (`{classes, functions, constants}`): every
/// `"doc"` field, cleaned, under its `doc_key_*`. Malformed entries are
/// skipped (the strict parse already reported them).
fn docs_from_object(obj : Map[String, Json]) -> Map[String, String] {
  let docs : Map[String, String] = Map([])
  fn note(key : String, o : Map[String, Json]) -> Unit {
    if o.get("avail") is Some(String(av)) && !av.is_empty() {
      let k = avail_doc_key(key)
      if !docs.contains(k) {
        docs.set(k, av)
      }
    }
    if o.get("depall") is Some(Number(n, ..)) && n != 0.0 {
      docs.set(depall_doc_key(key), "1")
    }
    if o.get("depmsg") is Some(String(m)) && !m.trim().is_empty() {
      let k = depmsg_doc_key(key)
      if !docs.contains(k) {
        docs.set(k, m.trim().to_owned())
      }
    }
    match o.get("doc") {
      Some(String(raw)) => {
        let t = clean_doc_text(raw)
        if !t.is_empty() && !docs.contains(key) {
          docs.set(key, t)
        }
      }
      _ => ()
    }
  }
  if obj.get("classes") is Some(Array(cs)) {
    for c in cs {
      guard c is Object(co) else { continue }
      guard co.get("name") is Some(String(cname)) else { continue }
      note(doc_key_class(cname), co)
      if co.get("methods") is Some(Array(ms)) {
        for m in ms {
          guard m is Object(mo) else { continue }
          guard mo.get("selector") is Some(String(sel)) else { continue }
          let class_method = mo.get("kind") is Some(String("class"))
          note(doc_key_method(cname, class_method, sel), mo)
        }
      }
    }
  }
  if obj.get("functions") is Some(Array(fs)) {
    for f in fs {
      guard f is Object(fo) else { continue }
      guard fo.get("name") is Some(String(name)) else { continue }
      if doc_key_fn_entry(name) is Some(key) {
        note(key, fo)
      }
    }
  }
  if obj.get("constants") is Some(Array(ks)) {
    for k in ks {
      guard k is Object(ko) else { continue }
      guard ko.get("name") is Some(String(name)) else { continue }
      note(doc_key_const(name), ko)
    }
  }
  docs
}

///|
/// `a`'s docs plus `b`'s keys `a` lacks (first slice wins).
fn merge_docs(
  a : Map[String, String],
  b : Map[String, String],
) -> Map[String, String] {
  if b.is_empty() {
    return a
  }
  let out : Map[String, String] = Map([])
  for k, v in a {
    out.set(k, v)
  }
  for k, v in b {
    match out.get(k) {
      None => out.set(k, v)
      Some(old) => if k.has_prefix("avail:") { out.set(k, merge_avail(old, v)) }
    }
  }
  out
}
