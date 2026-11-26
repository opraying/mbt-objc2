///|
/// Shorter name for a sync Cocoa `…error:` method: `Type::write_to_url_error`
/// → `Type::write_to_url`, `Type::check_resource_is_reachable_and_return_error`
/// → `Type::check_resource_is_reachable` (Swift drops the `error:` label too).
fn error_method_stem(name : String) -> String? {
  let (ty, m) = match name.split_once("::") {
    Some((a, b)) => (a.to_owned(), b.to_owned())
    None => return None
  }
  let stem = if m.has_suffix("_and_return_error") {
    m[:m.length() - 17].to_owned()
  } else if m.has_suffix("_error") {
    m[:m.length() - 6].to_owned()
  } else {
    return None
  }
  if !is_plain_ident(stem) ||
    is_mbt_reserved(stem) ||
    is_opaque_builtin_method(stem) ||
    stem.has_suffix("_") {
    return None
  }
  Some("\{ty}::\{stem}")
}

///|
fn is_ident_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') ||
  (c >= 'A' && c <= 'Z') ||
  (c >= '0' && c <= '9') ||
  c == '_'
}

///|
/// Replaces every `Type::method` token of `text` that `renames` maps, in
/// one scan (whole tokens only: `Type::m_raw` is not `Type::m`).
pub fn rename_method_tokens(
  text : String,
  renames : Map[String, String],
) -> String {
  if renames.is_empty() {
    return text
  }
  for old, new_name in renames {
    match active_method_selectors.val.get(old) {
      Some(sel) => active_method_selectors.val.set(new_name, sel)
      None => ()
    }
  }
  let chars = text.to_array()
  let n = chars.length()
  let out = StringBuilder()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if !is_ident_char(c) || (i > 0 && is_ident_char(chars[i - 1])) {
      out.write_char(c)
      i = i + 1
      continue
    }
    let mut j = i
    while j < n && is_ident_char(chars[j]) {
      j = j + 1
    }
    if j + 2 < n &&
      chars[j] == ':' &&
      chars[j + 1] == ':' &&
      is_ident_char(chars[j + 2]) {
      let mut k = j + 2
      while k < n && is_ident_char(chars[k]) {
        k = k + 1
      }
      let tok = chars_slice(chars, i, k)
      match renames.get(tok) {
        Some(r) => out.write_string(r)
        None => out.write_string(tok)
      }
      i = k
    } else {
      out.write_string(chars_slice(chars, i, j))
      i = j
    }
  }
  out.to_string()
}

///|
/// Index of the closing `}` line of the top-level function whose header is
/// `lines[start]`.
fn fn_body_end(lines : Array[String], start : Int32) -> Int32? {
  for k in (start + 1)..<lines.length() {
    if lines[k] == "}" {
      return Some(k)
    }
    if lines[k].has_prefix("///|") {
      return None
    }
  }
  None
}

///|
/// The function at `start` raises only because of its deployment-floor
/// guard (`require_os`, availability.mbt), not an `NSError **`: neither the
/// `null_result` convention nor the `_error` rename applies.
fn guard_only_raise(lines : Array[String], start : Int32, end : Int32) -> Bool {
  let mut guarded = false
  for k in start..<end {
    let l = lines[k]
    if l.contains("@Objc2Runtime.check_nserror()") {
      return false
    }
    if l.contains("@Objc2Runtime.require_os(") {
      guarded = true
    }
  }
  guarded
}

///|
const COCOA_RAISE_OPT : String = "? raise @Objc2Runtime.CocoaError {"

///|
/// Cocoa `NSError **` methods (`error_model`'s Objective-C counterpart):
///
/// - A sync method returning a nullable object raises on `nil` and returns
///   the object (`-> T raise CocoaError`, Swift's `null_result`): the body's
///   `value` becomes `@Objc2Runtime.nil_result(value)`; wrappers whose
///   result is such a call (`_raw` forms, `new_with_…`) follow.
/// - A sync raising `Type::m_error` / `Type::m_and_return_error` is renamed
///   `Type::m` when that name is free (generated or hand-written), and every
///   reference in the package follows.
pub fn rewrite_error_methods(text : String, handwritten : String) -> String {
  if !text.contains("@Objc2Runtime.CocoaError") {
    return text
  }
  let lines : Array[String] = text
    .split("\n")
    .map(fn(s) { s.to_owned() })
    .to_array()
  let converted : Map[String, Bool] = Map([])
  // Headers still `T? raise` with a body ending in a plain call.
  let pending : Array[(Int32, Int32, String)] = []
  for i in 0..<lines.length() {
    let line = lines[i]
    if !line.has_prefix("pub fn") || !line.has_suffix(COCOA_RAISE_OPT) {
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => continue
    }
    let end = match fn_body_end(lines, i) {
      Some(e) => e
      None => continue
    }
    if end < i + 2 || guard_only_raise(lines, i, end) {
      continue
    }
    let last = lines[end - 1]
    let ok = if last == "  value" &&
      lines[end - 2] == "  @Objc2Runtime.check_nserror()" {
      lines[end - 1] = "  @Objc2Runtime.nil_result(value)"
      true
    } else if last.has_prefix("  objc2_untyped.map(") {
      lines[end - 1] = "  @Objc2Runtime.nil_result(\{last.trim()})"
      true
    } else {
      pending.push((i, end, h.name))
      false
    }
    if ok {
      lines[i] = line[:line.length() - COCOA_RAISE_OPT.length()].to_owned() +
        " raise @Objc2Runtime.CocoaError {"
      converted.set(h.name, true)
    }
  }
  let mut changed = true
  while changed {
    changed = false
    for p in pending {
      let (i, end, name) = p
      if converted.contains(name) {
        continue
      }
      // `new_with_…`: `match Cls::alloc() { None => None; Some(a) => Cls::init_…(a, …) }`.
      let alloc_init = end >= i + 4 &&
        lines[end - 3] == "    None => None" &&
        lines[end - 2].has_prefix("    Some(objc2_allocated) => ")
      let last = if alloc_init {
        lines[end - 2]["    Some(objc2_allocated) => ".length():].to_owned()
      } else {
        lines[end - 1].trim().to_owned()
      }
      let callee = match last.split_once("(") {
        Some((c, _)) => {
          let c = c.to_owned()
          match c.find(".") {
            Some(d) if c.has_prefix("@") => c[d + 1:].to_owned()
            _ => c
          }
        }
        None => continue
      }
      if converted.contains(callee) {
        if alloc_init {
          lines[end - 3] = "    None => @Objc2Runtime.nil_result(None)"
        }
        let line = lines[i]
        lines[i] = line[:line.length() - COCOA_RAISE_OPT.length()].to_owned() +
          " raise @Objc2Runtime.CocoaError {"
        converted.set(name, true)
        changed = true
      }
    }
  }
  let taken : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  note_defined_methods(handwritten, taken)
  let renames : Map[String, String] = Map([])
  for li, line in lines {
    if !line.has_prefix("pub fn") ||
      !line.has_suffix(" raise @Objc2Runtime.CocoaError {") {
      continue
    }
    match fn_body_end(lines, li) {
      Some(end) if guard_only_raise(lines, li, end) => continue
      _ => ()
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => continue
    }
    match error_method_stem(h.name) {
      Some(stem) if !taken.contains(stem) && !renames.contains(h.name) => {
        taken.set(stem, true)
        renames.set(h.name, stem)
      }
      _ => ()
    }
  }
  rename_method_tokens(lines.join("\n"), renames)
}

///|
/// `Type::open_url_configuration_completion_handler(url, cfg, handler)` →
/// `Type::open_url_configuration(…)` (and its `_raw` Block form), matching
/// the `open_url_configuration_async` companion: the closure is the last
/// argument either way. Kept when the shorter name is taken (`AVPlayer::
/// seek_to_time` vs `seek_to_time_completion_handler`).
pub fn rewrite_completion_names(text : String, handwritten : String) -> String {
  if !text.contains("_completion") && !text.contains("_reply") {
    return text
  }
  let taken : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  note_defined_methods(handwritten, taken)
  let renames : Map[String, String] = Map([])
  let raw_forms : Array[String] = []
  for raw in text.split("\n") {
    let line = raw.to_owned()
    if !line.has_prefix("pub fn") ||
      !(line.contains("_completion") || line.contains("_reply")) {
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => continue
    }
    let (ty, m) = match h.name.split_once("::") {
      Some((a, b)) => (a.to_owned(), b.to_owned())
      None => continue
    }
    if m.has_suffix("_raw") {
      raw_forms.push(h.name)
      continue
    }
    let last = match h.params.last() {
      Some(p) => p
      None => continue
    }
    if !last.contains("->") {
      continue
    }
    let stem = strip_completion_suffix(m)
    if stem == m ||
      !is_plain_ident(stem) ||
      is_mbt_reserved(stem) ||
      is_opaque_builtin_method(stem) ||
      stem.has_suffix("_") ||
      stem == "init" ||
      stem == "new" {
      continue
    }
    let new_name = "\{ty}::\{stem}"
    if taken.contains(new_name) || taken.contains("\{new_name}_raw") {
      continue
    }
    taken.set(new_name, true)
    renames.set(h.name, new_name)
  }
  for name in raw_forms {
    let base = name[:name.length() - 4].to_owned()
    match renames.get(base) {
      Some(new_base) => {
        taken.set("\{new_base}_raw", true)
        renames.set(name, "\{new_base}_raw")
      }
      None => ()
    }
  }
  rename_method_tokens(text, renames)
}
