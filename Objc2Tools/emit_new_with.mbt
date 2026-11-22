///|
/// `void *` C-function argument: `Bytes` for a buffer, `Ptr` for a
/// context / refcon, else unchanged (`CFType`).
fn raw_void_ptr_mbt(a : ArgIr) -> String? {
  let sp = a.ty.spelling.trim(chars=" ").to_owned()
  if a.ty.encode != "^v" || sp != "void *" {
    return None
  }
  let n = a.name.to_lower()
  let buffer = [
    "ptr", "buf", "data", "bytes", "value", "out", "dest", "result", "storage",
    "mem",
  ]
  let context = ["context", "refcon", "userdata", "clientdata", "info"]
  if context.iter().any(fn(w) { n.contains(w) }) {
    Some("@Objc2Runtime.Ptr")
  } else if buffer.iter().any(fn(w) { n.contains(w) }) {
    Some("Bytes")
  } else {
    // `void *surface` / `void *inEvent`: often a CF object; unchanged.
    None
  }
}

///|
/// Split a parameter list at top-level commas (`(Double, Double)` and
/// `Bitflags[A, B]` stay whole).
fn split_top_commas(s : String) -> Array[String] {
  let out : Array[String] = []
  let buf = StringBuilder()
  let mut depth = 0
  for c in s {
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
    }
    if c == ',' && depth == 0 {
      out.push(buf.to_string().trim(chars=" ").to_owned())
      buf.reset()
    } else {
      buf.write_char(c)
    }
  }
  let last = buf.to_string().trim(chars=" ").to_owned()
  if !last.is_empty() {
    out.push(last)
  }
  out
}

///|
/// `alloc` + `init…` in one call, like Swift's `NSMenuItem(title:action:keyEquivalent:)`:
/// for each published `Cls::init_with_x(self : Cls, …) -> Cls` emit
/// `Cls::new_with_x(…) -> Cls` (`Cls?` when the init is failable). Only
/// when the class publishes `alloc()` and the name is free.
fn new_with_chunks(
  cls : String,
  chunks : Array[String],
  used : Map[String, Bool],
) -> Array[String] {
  let out : Array[String] = []
  let alloc_sig = "pub fn \{cls}::alloc() -> \{cls}"
  let alloc_opt = chunks.iter().any(fn(ch) { ch.contains(alloc_sig + "? {") })
  if !alloc_opt && !chunks.iter().any(fn(ch) { ch.contains(alloc_sig + " {") }) {
    return out
  }
  let head = "pub fn \{cls}::init_"
  let self_p = "(self : \{cls}"
  for ch in chunks {
    for line in ch.split("\n") {
      let line = line.to_owned()
      if !line.has_prefix(head) {
        continue
      }
      let name_start = "pub fn \{cls}::".length()
      let open = match line.find("(") {
        Some(i) => i
        None => continue
      }
      let name = line[name_start:open].to_owned()
      let rest = line[open:].to_owned()
      if !rest.has_prefix(self_p) {
        continue
      }
      let close = match rest.rev_find(") -> ") {
        Some(i) => i
        None => continue
      }
      let params_s = rest[self_p.length():close].to_owned()
      let params_s = if params_s.has_prefix(",") {
        params_s[1:].to_owned()
      } else if params_s.is_empty() {
        params_s
      } else {
        continue
      }
      let ret = rest[close + 5:].to_owned()
      let ret = if ret.has_suffix(" {") {
        ret[:ret.length() - 2].to_owned()
      } else {
        continue
      }
      let ret_opt = ret.has_prefix("\{cls}?")
      if !ret_opt && ret != cls && !ret.has_prefix("\{cls} ") {
        continue
      }
      let new_name = "new" + name[4:].to_owned()
      if used.contains(new_name) {
        continue
      }
      let params = split_top_commas(params_s)
      let args : Array[String] = []
      let mut ok = true
      for p in params {
        match p.find(" : ") {
          Some(i) => args.push(p[:i].to_owned())
          None => ok = false
        }
      }
      if !ok {
        continue
      }
      used.set(new_name, true)
      let sig_params = params.join(", ")
      let body = if !alloc_opt {
        "  \{cls}::\{name}(\{(["\{cls}::alloc()"] + args).join(", ")})\n"
      } else if ret_opt {
        "  match \{cls}::alloc() {\n    None => None\n    Some(objc2_allocated) => \{cls}::\{name}(\{(["objc2_allocated"] + args).join(", ")})\n  }\n"
      } else {
        "  \{cls}::\{name}(\{(["@Objc2Runtime.nonnull_result(\{cls}::alloc(), \"\{cls}::alloc\")"] + args).join(", ")})\n"
      }
      out.push(
        "///|\n/// `\{cls}::alloc()` then `\{cls}::\{name}`.\npub fn \{cls}::\{new_name}(\{sig_params}) -> \{ret} {\n\{body}}\n",
      )
      break
    }
  }
  out
}