///|
/// developer.apple.com page per Objective-C symbol, from the gitignored
/// `Objc2Tools/doc-links.tsv` (`scripts/fetch-doc-links.py`: Apple's public
/// navigator index, symbol names and paths only). Every emitted item whose
/// doc key is in the table gets an "Apple documentation" link after its
/// header comment. Without the file nothing changes.
pub const DOC_LINKS_PATH : String = "Objc2Tools/doc-links.tsv"

///|
let doc_links : Ref[Map[String, String]] = Ref(Map([]))

///|
let doc_links_digest : Ref[String] = Ref("none")

///|
let doc_links_loaded : Ref[Bool] = Ref(true)

///|
pub fn set_doc_links(m : Map[String, String], digest : String) -> Unit {
  doc_links.val = m
  doc_links_digest.val = digest
  doc_links_loaded.val = true
}

///|
/// `key\tpath` lines (`#` comments) → map; digest = count + FNV-1a of text.
pub fn parse_doc_links(text : String) -> (Map[String, String], String) {
  let m : Map[String, String] = Map([])
  let mut h = 0x811c9dc5U
  for i in 0..<text.length() {
    h = (h ^ text[i].to_int().reinterpret_as_uint()) * 0x01000193U
  }
  for line in text.split("\n") {
    if line.is_empty() || line.has_prefix("#") {
      continue
    }
    match line.find("\t") {
      Some(i) => m.set(line[:i].to_owned(), line[i + 1:].to_owned())
      None => ()
    }
  }
  (m, "\{m.length()}:\{h}")
}

///|
fn parse_doc_links_map_only(text : String) -> Map[String, String] {
  let m : Map[String, String] = Map([])
  for line in text.split("\n") {
    if line.is_empty() || line.has_prefix("#") {
      continue
    }
    match line.find("\t") {
      Some(i) => m.set(line[:i].to_owned(), line[i + 1:].to_owned())
      None => ()
    }
  }
  m
}

///|
/// Compute digest cheaply in C; defer parsing the 13MB table until first emit.
pub fn load_doc_links() -> Unit {
  let d = objc2_file_fnv1a(DOC_LINKS_PATH)
  if d.is_empty() {
    doc_links.val = Map([])
    doc_links_digest.val = "none"
    doc_links_loaded.val = true
  } else {
    doc_links.val = Map([])
    doc_links_digest.val = d
    doc_links_loaded.val = false
  }
}

///|
/// Ensure the doc-links map is parsed (call once before fork so workers share it CoW).
pub fn ensure_doc_links_loaded() -> Unit {
  if doc_links_loaded.val {
    return
  }
  doc_links_loaded.val = true
  match read_utf8_file(DOC_LINKS_PATH) {
    Ok(text) => doc_links.val = parse_doc_links_map_only(text)
    Err(_) => doc_links.val = Map([])
  }
}

///|
/// Emit-stamp material: a changed table re-emits.
pub fn current_doc_links_digest() -> String {
  doc_links_digest.val
}

///|
fn lower_first(s : String) -> String {
  if s.is_empty() {
    return s
  }
  let a = s.to_array()
  let c = a[0]
  let lc = if c >= 'A' && c <= 'Z' {
    (c.to_int() + 32).unsafe_to_char()
  } else {
    c
  }
  a[0] = lc
  String::from_array(a)
}

///|
/// Page path for a doc key. Methods fall back to the property they access:
/// `-title` / `-isHidden` / `-setTitle:` → `prop:NSWindow title`.
fn doc_link_path(key : String) -> String? {
  ensure_doc_links_loaded()
  match doc_links.val.get(key) {
    Some(p) => return Some(p)
    None => ()
  }
  if !key.has_prefix("method:") {
    return None
  }
  let rest = key[7:].to_owned()
  let sp = match rest.find(" ") {
    Some(i) => i
    None => return None
  }
  let cls = rest[:sp].to_owned()
  let sel = rest[sp + 2:].to_owned()
  let candidates : Array[String] = []
  if sel.has_prefix("set") && sel.has_suffix(":") && sel.length() > 4 &&
    !sel[:sel.length() - 1].contains(":") {
    candidates.push(lower_first(sel[3:sel.length() - 1].to_owned()))
  } else if !sel.contains(":") {
    candidates.push(sel)
    if sel.has_prefix("is") && sel.length() > 2 {
      candidates.push(lower_first(sel[2:].to_owned()))
    }
  }
  for c in candidates {
    match doc_links.val.get("prop:\{cls} \{c}") {
      Some(p) => return Some(p)
      None => ()
    }
  }
  None
}

///|
/// Method docs; the link falls back to the superclasses this unit knows,
/// then `NSObject` (inherited `+alloc` / `-description` copies).
fn method_docs_and_link(
  on : Bool,
  docs : Map[String, String],
  supers : Map[String, String],
  cls : String,
  class_method : Bool,
  sel : String,
) -> String? {
  let key = doc_key_method(cls, class_method, sel)
  if !on {
    return docs.get(key)
  }
  let mut path = doc_link_path(key)
  let mut c = supers.get(cls)
  let mut hops = 0
  while path is None && hops < 32 {
    match c {
      Some(s) => {
        path = doc_link_path(doc_key_method(s, class_method, sel))
        c = supers.get(s)
      }
      None => {
        path = doc_link_path(doc_key_method("NSObject", class_method, sel))
        break
      }
    }
    hops = hops + 1
  }
  with_link(docs.get(key), path)
}

///|
fn with_link(text : String?, path : String?) -> String? {
  match path {
    None => text
    Some(p) => {
      let link = "[Apple documentation](https://developer.apple.com/documentation/\{p})"
      match text {
        Some(t) if !t.is_empty() => Some("\{t}\n\n\{link}")
        _ => Some(link)
      }
    }
  }
}

///|
/// Header doc text for `key` plus its Apple documentation link.
fn docs_and_link(on : Bool, docs : Map[String, String], key : String) -> String? {
  if !on {
    return docs.get(key)
  }
  with_link(docs.get(key), doc_link_path(key))
}