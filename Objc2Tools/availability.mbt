///|
/// Minimum deployment target ("floor") per Apple platform and the SDK
/// availability attributes (`API_AVAILABLE` / `API_DEPRECATED`) the clang
/// extract records under `avail:<doc key>` (`clang_ir.c` `emit_avail`).
///
/// The floor comes from `scripts/min-os.env` (`OBJC2_MIN_MACOS=14.0` …),
/// overridable per run by the same environment variables. A member
/// introduced above the floor on some platform gets a `/// Since …` doc
/// line, `raise @Objc2Runtime.CocoaError` and a first-statement
/// `@Objc2Runtime.require_os(…)` guard; C functions are weak (`weak_fns`).

///|
/// Platform order of every per-platform array here and of
/// `@Objc2Runtime.require_os`.
let avail_platforms : Array[String] = [
  "macos", "ios", "tvos", "watchos", "visionos", "maccatalyst",
]

///|
let avail_display : Array[String] = [
  "macOS", "iOS", "tvOS", "watchOS", "visionOS", "Mac Catalyst",
]

///|
let avail_env_keys : Array[String] = [
  "OBJC2_MIN_MACOS", "OBJC2_MIN_IOS", "OBJC2_MIN_TVOS", "OBJC2_MIN_WATCHOS", "OBJC2_MIN_VISIONOS",
  "OBJC2_MIN_MACCATALYST",
]

///|
/// Defaults when `scripts/min-os.env` is missing (consumer SDK without it).
let avail_default_floor : Array[String] = [
  "14.0", "17.0", "17.0", "10.0", "1.0", "17.0",
]

///|
/// `"15.4"` / `"15.4.1"` → `150401`; 0 when malformed.
fn pack_version(s : String) -> Int32 {
  let parts = s.trim().split(".").to_array()
  if parts.length() == 0 || parts.length() > 3 {
    return 0
  }
  let mut out = 0
  for i in 0..<3 {
    let v = if i < parts.length() {
      let p = parts[i].to_owned()
      let mut n = 0
      if p.is_empty() {
        return 0
      }
      for c in p {
        if c < '0' || c > '9' {
          return 0
        }
        n = n * 10 + (c.to_int() - '0'.to_int())
      }
      n
    } else {
      0
    }
    out = out * 100 + v
  }
  out
}

///|
/// `150401` → `"15.4.1"`, `150000` → `"15.0"`.
fn version_text(v : Int32) -> String {
  let major = v / 10000
  let minor = v / 100 % 100
  let patch = v % 100
  if patch == 0 {
    "\{major}.\{minor}"
  } else {
    "\{major}.\{minor}.\{patch}"
  }
}

///|
/// `KEY=VALUE` lines of `scripts/min-os.env` (`#` comments, optional
/// `export`, `${VAR:-default}` takes the default).
fn parse_min_os_env(text : String) -> Map[String, String] {
  let out : Map[String, String] = Map([])
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    if line.is_empty() || line.has_prefix("#") {
      continue
    }
    let line = if line.has_prefix("export ") {
      line[7:].to_owned()
    } else {
      line
    }
    guard line.find("=") is Some(eq) else { continue }
    let key = line[:eq].trim().to_owned()
    let mut val = line[eq + 1:].trim().to_owned()
    if val.has_prefix("\"") && val.has_suffix("\"") && val.length() >= 2 {
      val = val[1:val.length() - 1].to_owned()
    }
    // `${OBJC2_MIN_MACOS:-14.0}` → `14.0`
    if val.has_prefix("${") && val.has_suffix("}") {
      match val.find(":-") {
        Some(d) => val = val[d + 2:val.length() - 1].to_owned()
        None => continue
      }
    }
    out.set(key, val)
  }
  out
}

///|
/// Packed floor per platform (`avail_platforms` order).
fn load_min_os() -> Array[Int32] {
  let file = objc2_read_utf8_file("scripts/min-os.env")
  let vals = parse_min_os_env(file)
  let out : Array[Int32] = []
  for i, key in avail_env_keys {
    let text = match @env.get_env_var(key) {
      Some(v) if pack_version(v) > 0 => v
      _ =>
        match vals.get(key) {
          Some(v) if pack_version(v) > 0 => v
          _ => avail_default_floor[i]
        }
    }
    out.push(pack_version(text))
  }
  out
}

///|
let min_os_cache : Ref[Array[Int32]?] = Ref(None)

///|
/// The floors this run generates for (cached).
fn min_os() -> Array[Int32] {
  match min_os_cache.val {
    Some(v) => v
    None => {
      let v = load_min_os()
      min_os_cache.val = Some(v)
      v
    }
  }
}

///|
/// Tests and the emit stamp: `macos=14.0;ios=17.0;…`.
fn min_os_text() -> String {
  let parts : Array[String] = []
  for i, v in min_os() {
    parts.push("\{avail_platforms[i]}=\{version_text(v)}")
  }
  parts.join(";")
}

///|
/// One platform's availability attribute.
struct AvailEntry {
  intro : Int32
  dep : Int32
  unavail : Bool
}

///|
fn avail_int(s : String) -> Int32 {
  let mut n = 0
  for c in s {
    if c < '0' || c > '9' {
      return 0
    }
    n = n * 10 + (c.to_int() - '0'.to_int())
  }
  n
}

///|
fn avail_doc_key(key : String) -> String {
  "avail:\{key}"
}

///|
/// `macos=150000,0,0;ios=…` → per-platform entries.
fn parse_avail(text : String) -> Map[String, AvailEntry] {
  let out : Map[String, AvailEntry] = Map([])
  for tok in text.split(";") {
    let tok = tok.to_owned()
    guard tok.find("=") is Some(eq) else { continue }
    let plat = tok[:eq].to_owned()
    let nums = tok[eq + 1:].to_owned().split(",").to_array()
    guard nums.length() == 3 else { continue }
    let ints = nums.map(fn(s) { avail_int(s.to_owned()) })
    out.set(plat, { intro: ints[0], dep: ints[1], unavail: ints[2] != 0, })
  }
  out
}

///|
fn avail_text(m : Map[String, AvailEntry]) -> String {
  let parts : Array[String] = []
  for p in avail_platforms {
    match m.get(p) {
      Some(e) => {
        let u = if e.unavail { 1 } else { 0 }
        parts.push("\{p}=\{e.intro},\{e.dep},\{u}")
      }
      None => ()
    }
  }
  parts.join(";")
}

///|
/// Union of two slices' `avail:` values: a platform keeps the first
/// slice's entry; platforms only the second names are added (the tvOS slice
/// is the one that carries clang's tvOS entry inferred from `ios(…)`).
fn merge_avail(a : String, b : String) -> String {
  if a == b || b.is_empty() {
    return a
  }
  if a.is_empty() {
    return b
  }
  let ma = parse_avail(a)
  let mb = parse_avail(b)
  for p, e in mb {
    if !ma.contains(p) {
      ma.set(p, e)
    }
  }
  avail_text(ma)
}

///|
/// iOS → watchOS version (`SDKSettings.json` map): iOS 18.x is watchOS
/// 11.x; from 26 the numbers match. 0 stays 0.
fn ios_to_watchos(v : Int32) -> Int32 {
  let major = v / 10000
  if v == 0 || major >= 26 {
    v
  } else if major <= 9 {
    20000
  } else {
    v - 70000
  }
}

///|
/// iOS → visionOS version: iOS 17.x and below is visionOS 1.0, 18.x is
/// 2.x; from 26 the numbers match. 0 stays 0.
fn ios_to_visionos(v : Int32) -> Int32 {
  let major = v / 10000
  if v == 0 || major >= 26 {
    v
  } else if major <= 17 {
    10000
  } else {
    v - 160000
  }
}

///|
/// What a member needs above the floor.
struct AvailReq {
  /// Packed version per platform (`avail_platforms` order); 0 = the floor
  /// already has it.
  need : Array[Int32]
  /// Deprecated at the floor on every platform that has it.
  deprecated : String?
}

///|
/// Availability of doc key `key`, raised to `container`'s (the class the
/// member is emitted on), against the floor.
fn avail_req(
  docs : Map[String, String],
  key : String,
  container : String?,
) -> AvailReq? {
  let own = match docs.get(avail_doc_key(key)) {
    Some(t) => parse_avail(t)
    None => Map([])
  }
  match container {
    Some(ck) =>
      match docs.get(avail_doc_key(ck)) {
        Some(t) =>
          for p, e in parse_avail(t) {
            match own.get(p) {
              None => own.set(p, e)
              Some(o) =>
                if e.intro > o.intro {
                  own.set(p, { ..o, intro: e.intro, })
                }
            }
          }
        None => ()
      }
    None => ()
  }
  if own.is_empty() {
    return None
  }
  avail_req_of(own)
}

///|
fn avail_req_of(own : Map[String, AvailEntry]) -> AvailReq? {
  let floor = min_os()
  // Clang's implicit platforms: an `ios(…)` attribute with no tvOS /
  // watchOS / visionOS one also governs those (tvOS same version, watchOS
  // and visionOS through the SDK version map); upstream libclang does not
  // always materialize them, so infer here.
  match own.get("ios") {
    Some(i) if !i.unavail && i.intro > 0 => {
      if !own.contains("tvos") {
        own.set("tvos", { ..i, dep: i.dep, })
      }
      if !own.contains("watchos") {
        own.set("watchos", {
          intro: ios_to_watchos(i.intro),
          dep: ios_to_watchos(i.dep),
          unavail: false,
        })
      }
      if !own.contains("visionos") {
        own.set("visionos", {
          intro: ios_to_visionos(i.intro),
          dep: ios_to_visionos(i.dep),
          unavail: false,
        })
      }
    }
    _ => ()
  }
  let need : Array[Int32] = []
  let mut any = false
  for i, p in avail_platforms {
    // Mac Catalyst inherits iOS availability unless it names its own.
    let e = match own.get(p) {
      Some(e) => Some(e)
      None => if p == "maccatalyst" { own.get("ios") } else { None }
    }
    let v = match e {
      Some(e) if !e.unavail && e.intro > floor[i] => e.intro
      _ => 0
    }
    if v != 0 {
      any = true
    }
    need.push(v)
  }
  // Deprecated at the floor everywhere it is available.
  let dep_parts : Array[String] = []
  let mut all_dep = true
  let mut seen = 0
  for i, p in avail_platforms {
    guard own.get(p) is Some(e) else { continue }
    if e.unavail || p == "maccatalyst" {
      continue
    }
    seen = seen + 1
    if e.dep > 0 && e.dep <= floor[i] {
      dep_parts.push("\{avail_display[i]} \{version_text(e.dep)}")
    } else {
      all_dep = false
    }
  }
  let deprecated = if all_dep && seen > 0 && dep_parts.length() > 0 {
    Some(dep_parts.join(", "))
  } else {
    None
  }
  if !any && deprecated is None {
    return None
  }
  Some({ need, deprecated, })
}

///|
fn AvailReq::guarded(self : AvailReq) -> Bool {
  self.need.iter().any(fn(v) { v != 0 })
}

///|
/// `Since macOS 15.0, iOS 18.0 (floor macOS 14.0, iOS 17.0) …` doc text.
fn AvailReq::doc(self : AvailReq) -> String? {
  if !self.guarded() {
    return match self.deprecated {
      Some(d) => Some("Deprecated: \{d} (at or below the minimum OS).")
      None => None
    }
  }
  let floor = min_os()
  let since : Array[String] = []
  let floors : Array[String] = []
  for i, v in self.need {
    if v == 0 {
      continue
    }
    // Mac Catalyst repeats iOS unless it differs.
    if i == 5 && self.need[1] == v {
      continue
    }
    since.push("\{avail_display[i]} \{version_text(v)}")
    floors.push("\{avail_display[i]} \{version_text(floor[i])}")
  }
  let line = "Since: \{since.join(", ")} (floor \{floors.join(", ")}); older systems raise CocoaError (is_unavailable())."
  match self.deprecated {
    Some(d) => Some("\{line}\nDeprecated: \{d}.")
    None => Some(line)
  }
}

///|
fn join_doc(a : String?, b : String?) -> String? {
  match (a, b) {
    (None, x) | (x, None) => x
    (Some(x), Some(y)) => Some("\{x}\n\n\{y}")
  }
}

///|
/// Add the `require_os` guard to every public function in `chunk`:
/// `raise @Objc2Runtime.CocoaError` on its header (unless it already
/// raises) and the guard as its first statement. Headers are one line
/// ending in `{`; a `pub extern "C" fn` binding to an `objc2_*` stub
/// becomes a guarded `pub fn` over a private extern (`guard_extern`).
fn guard_chunk(chunk : String, req : AvailReq?) -> String {
  guard req is Some(r) && r.guarded() else { return chunk }
  let args = r.need.map(fn(v) { v.to_string() }).join(", ")
  let lines = chunk.split("\n").map(fn(l) { l.to_owned() }).to_array()
  let out = StringBuilder()
  let mut changed = false
  let mut skip = false
  for i, l in lines {
    if skip {
      skip = false
      continue
    }
    let is_hdr = (l.has_prefix("pub fn") || l.has_prefix("pub async fn")) &&
      l.has_suffix(" {")
    // A direct `pub extern` (an `objc2_*` stub binding), with or without
    // a `#borrow` line: the guarded wrapper takes its place (and its doc
    // comment), the private extern follows.
    let (attr, ext) = if l.has_prefix("#borrow(") &&
      i + 1 < lines.length() &&
      lines[i + 1].has_prefix("pub extern \"C\" fn ") {
      (Some(l), Some(lines[i + 1]))
    } else if l.has_prefix("pub extern \"C\" fn ") {
      (None, Some(l))
    } else {
      (None, None)
    }
    if ext is Some(e) && guard_extern(e, args) is Some((wrapper, private)) {
      out.write_string(wrapper)
      out.write_string("\n\n///|\n")
      if attr is Some(a) {
        out.write_string(a)
        out.write_char('\n')
        skip = true
      }
      out.write_string(private)
      changed = true
      if i + (if skip { 2 } else { 1 }) < lines.length() {
        out.write_char('\n')
      }
      continue
    }
    if is_hdr {
      let name = match parse_fn_header(l) {
        Some(h) => h.name
        None => "?"
      }
      let hdr = if l.contains(" raise ") {
        l
      } else {
        "\{l[:l.length() - 2]} raise @Objc2Runtime.CocoaError {"
      }
      out.write_string(hdr)
      out.write_string("\n  @Objc2Runtime.require_os(\"\{name}\", \{args})")
      changed = true
    } else {
      out.write_string(l)
    }
    if i + 1 < lines.length() {
      out.write_char('\n')
    }
  }
  if changed {
    out.to_string()
  } else {
    chunk
  }
}

///|
fn fn_avail_req(docs : Map[String, String], f : FnIr) -> AvailReq? {
  avail_req(docs, doc_key_fn(f.name), None)
}

///|
/// Header docs + `Since:` line + Apple documentation link (last line) for a C function.
fn fn_avail_doc(on : Bool, docs : Map[String, String], f : FnIr) -> String? {
  let key = doc_key_fn(f.name)
  let summary = join_doc(
    docs.get(key),
    match fn_avail_req(docs, f) {
      Some(r) => r.doc()
      None => None
    },
  )
  if on {
    with_link(summary, doc_link_path(key))
  } else {
    summary
  }
}

///|
/// Guard a weak C function (`config.weak_fns`) with `@Objc2Runtime.require_symbol`
/// so calling it on an unsupported slice raises `CocoaError` (`is_unavailable() == true`)
/// instead of hitting the zero-returning C fallback.
fn guard_weak_symbol(chunk : String, c_name : String) -> String {
  let lines = chunk.split("\n").map(fn(l) { l.to_owned() }).to_array()
  let out = StringBuilder()
  let mut changed = false
  for i, l in lines {
    let is_hdr = (l.has_prefix("pub fn") || l.has_prefix("pub async fn")) &&
      l.has_suffix(" {")
    if is_hdr {
      let name = match parse_fn_header(l) {
        Some(h) => h.name
        None => c_name
      }
      let hdr = if l.contains(" raise ") {
        l
      } else {
        "\{l[:l.length() - 2]} raise @Objc2Runtime.CocoaError {"
      }
      out.write_string(hdr)
      out.write_string(
        "\n  @Objc2Runtime.require_symbol(\"\{name}\", b\"\{c_name}\")",
      )
      changed = true
    } else {
      out.write_string(l)
    }
    if i + 1 < lines.length() {
      out.write_char('\n')
    }
  }
  if changed {
    out.to_string()
  } else {
    chunk
  }
}

///|
/// The status error model (`apply_error_model`) wraps a guarded C function
/// as `x_status` (raw code, `raise CocoaError` from the guard) plus `x`
/// raising `StatusError`: `x` then raises either, so it is declared with
/// a plain `raise` (`Error`); catch `StatusError` / `CocoaError` there.
fn guard_status_forms(
  chunks : Array[String],
  req : AvailReq?,
  weak~ : Bool = false,
) -> Array[String] {
  let need = weak || (req is Some(r) && r.guarded())
  guard need else { return chunks }
  chunks.map(fn(ch) {
    ch.replace_all(old=" raise @Objc2Runtime.StatusError {", new=" raise {")
  })
}

///|
/// `Since:` line for a class type introduced above the floor: no guard
/// (its members need an instance); on older systems the class is absent.
fn class_avail_doc(docs : Map[String, String], name : String) -> String? {
  guard avail_req(docs, doc_key_class(name), None) is Some(r) && r.guarded() else {
    return None
  }
  let floor = min_os()
  let since : Array[String] = []
  let floors : Array[String] = []
  for i, v in r.need {
    if v == 0 || (i == 5 && r.need[1] == v) {
      continue
    }
    since.push("\{avail_display[i]} \{version_text(v)}")
    floors.push("\{avail_display[i]} \{version_text(floor[i])}")
  }
  Some(
    "Since: \{since.join(", ")} (floor \{floors.join(", ")}); absent on older systems (`static_class()` is `None`).",
  )
}

///|
/// `pub extern "C" fn name(params) -> R = "sym"` (a direct binding to the
/// C stub) → a private `extern` plus a guarded `pub fn name` forwarding to
/// it. An attribute line above (`#borrow`) stays on the extern.
fn guard_extern(line : String, args : String) -> (String, String)? {
  let rest = line["pub extern \"C\" fn ".length():].to_owned()
  guard rest.find("(") is Some(open) else { return None }
  let name = rest[:open].to_owned()
  guard rest.rev_find(" = \"") is Some(eq) else { return None }
  let sig = rest[open:eq].to_owned() // `(params) -> R` / `(params)`
  let sym = rest[eq:].to_owned() // ` = "sym"`
  guard sig.rev_find(")") is Some(close) else { return None }
  let params_text = sig[1:close].to_owned()
  let ret = sig[close + 1:].trim().to_owned() // `-> R` or ``
  let names : Array[String] = []
  let mut depth = 0
  let cur = StringBuilder()
  let parts : Array[String] = []
  for c in params_text {
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
    }
    if c == ',' && depth == 0 {
      parts.push(cur.to_string())
      cur.reset()
    } else {
      cur.write_char(c)
    }
  }
  if !cur.to_string().trim().is_empty() {
    parts.push(cur.to_string())
  }
  for p in parts {
    match p.find(":") {
      Some(k) => names.push(p[:k].trim().to_owned())
      None => return None
    }
  }
  let inner = "objc2_guarded_\{name}"
  let ret_part = if ret.is_empty() { " -> Unit" } else { " \{ret}" }
  Some(
    (
      "pub fn \{name}(\{params_text})\{ret_part} raise @Objc2Runtime.CocoaError {\n  @Objc2Runtime.require_os(\"\{name}\", \{args})\n  \{inner}(\{names.join(", ")})\n}",
      "extern \"C\" fn \{inner}(\{params_text})\{if ret.is_empty() { "" } else { " " + ret }}\{sym}",
    ),
  )
}

///|
/// Extract `@Objc2Runtime.require_os("...", a, b, c, d, e, f)` args from a line.
fn extract_require_os_args(line : String) -> String? {
  let marker = "@Objc2Runtime.require_os(\""
  guard line.find(marker) is Some(i) else { return None }
  let rest = line[i + marker.length():].to_owned()
  guard rest.find("\", ") is Some(q) else { return None }
  let after = rest[q + 3:].to_owned()
  guard after.find(")") is Some(close) else { return None }
  Some(after[:close].to_owned())
}

///|
/// Extract `@Objc2Runtime.require_symbol("...", b"sym")` symbol literal from a line.
fn extract_require_symbol_arg(line : String) -> String? {
  let marker = "@Objc2Runtime.require_symbol(\""
  guard line.find(marker) is Some(i) else { return None }
  let rest = line[i + marker.length():].to_owned()
  guard rest.find("\", ") is Some(q) else { return None }
  let after = rest[q + 3:].to_owned()
  guard after.find(")") is Some(close) else { return None }
  Some(after[:close].to_owned())
}

///|
/// Emit `<name>_available() -> Bool` for every `require_os` / `require_symbol` guarded
/// public function in `text` (skipping `#deprecated` forwarding wrappers and deduplicating).
pub fn add_available_twins(text : String, handwritten : String) -> String {
  if !text.contains("@Objc2Runtime.require_os(") &&
    !text.contains("@Objc2Runtime.require_symbol(") {
    return text
  }
  let lines : Array[String] = text
    .split("\n")
    .map(fn(s) { s.to_owned() })
    .to_array()
  let taken : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  note_defined_methods(handwritten, taken)
  let os_cond_by_fn : Map[String, String] = Map([])
  let added = StringBuilder()
  for i in 0..<lines.length() {
    let line = lines[i]
    if !(line.has_prefix("pub fn") || line.has_prefix("pub async fn")) ||
      !line.has_suffix("{") {
      continue
    }
    if i > 0 && lines[i - 1].has_prefix("#deprecated(") {
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => continue
    }
    let mut os_args : String? = None
    let mut sym_arg : String? = None
    let mut j = i + 1
    while j < lines.length() && lines[j] != "}" {
      if os_args is None {
        os_args = extract_require_os_args(lines[j])
      }
      if sym_arg is None {
        sym_arg = extract_require_symbol_arg(lines[j])
      }
      j = j + 1
    }
    let cond = match (os_args, sym_arg) {
      (Some(a), Some(s)) =>
        "@Objc2Runtime.os_available(\{a}) && @Objc2Runtime.symbol_available(\{s})"
      (Some(a), None) => "@Objc2Runtime.os_available(\{a})"
      (None, Some(s)) => "@Objc2Runtime.symbol_available(\{s})"
      (None, None) => continue
    }
    os_cond_by_fn.set(h.name, cond)
    let avail_name = "\{h.name}_available"
    if taken.contains(avail_name) {
      continue
    }
    taken.set(avail_name, true)
    added.write_string(
      "\n///|\n/// Whether `\{h.name}` is available on the running OS.\npub fn \{avail_name}() -> Bool {\n  \{cond}\n}\n",
    )
  }
  // Also emit `<Cls>::new_with_*_available()` when its `init_*` target is guarded.
  for i in 0..<lines.length() {
    let line = lines[i]
    if !line.has_prefix("pub fn ") ||
      !line.contains("::new_with_") ||
      !line.has_suffix("{") {
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => continue
    }
    let avail_name = "\{h.name}_available"
    if taken.contains(avail_name) {
      continue
    }
    if i + 1 < lines.length() {
      let body = lines[i + 1].trim().to_owned()
      match body.split_once("(") {
        Some((callee, _)) =>
          match os_cond_by_fn.get(callee.to_owned()) {
            Some(cond) => {
              taken.set(avail_name, true)
              added.write_string(
                "\n///|\n/// Whether `\{h.name}` is available on the running OS.\npub fn \{avail_name}() -> Bool {\n  \{cond}\n}\n",
              )
            }
            None => ()
          }
        None => ()
      }
    }
  }
  if added.is_empty() {
    text
  } else {
    "\{text}\{added.to_string()}"
  }
}
