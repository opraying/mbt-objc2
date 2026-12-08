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
/// Set when the declaration carries a platform-less `deprecated` attribute
/// (`DEPRECATED_ATTRIBUTE`, `__deprecated_msg(…)`).
fn depall_doc_key(key : String) -> String {
  "depall:\{key}"
}

///|
/// First `API_DEPRECATED("…", …)` / `deprecated("…")` message.
fn depmsg_doc_key(key : String) -> String {
  "depmsg:\{key}"
}

///|
/// `translation-config.toml` platforms of the package being emitted
/// (`macos`, `ios`, …). A declaration is deprecated outright only when it
/// is deprecated on each of these that it is available on.
let active_pkg_platforms : Ref[Array[String]] = { val: [], }

///|
pub fn set_avail_pkg_platforms(platforms : Array[String]) -> Unit {
  active_pkg_platforms.val = platforms
}

///|
/// Doc key (`class:…`, `method:…`, `fn:…`) → platforms whose slice
/// declares it, and the platforms that have a slice at all. A declaration a
/// parsed slice lacks (`#if TARGET_OS_OSX`, a macOS-only header) is not
/// available there, whatever its attributes leave unsaid.
let active_presence : Ref[Map[String, Array[String]]] = { val: Map([]), }

///|
let active_presence_platforms : Ref[Array[String]] = { val: [], }

///|
pub fn set_avail_presence(slices : Array[SliceIr]) -> Unit {
  let m : Map[String, Array[String]] = Map([])
  let plats : Array[String] = []
  fn add(k : String, p : String) {
    match m.get(k) {
      Some(a) => if !a.contains(p) { a.push(p) }
      None => m.set(k, [p])
    }
  }
  for s in slices {
    let p = s.target.config_key()
    if !plats.contains(p) {
      plats.push(p)
    }
    for c in s.ir.classes {
      add(doc_key_class(c.name), p)
      for meth in c.methods {
        add(doc_key_method(c.name, meth.class_method, meth.selector), p)
      }
    }
    for f in s.ir.functions {
      if doc_key_fn_entry(f.name) is Some(k) {
        add(k, p)
      }
    }
  }
  active_presence.val = m
  active_presence_platforms.val = plats
}

///|
/// `API_TO_BE_DEPRECATED` is version 100000: announced, not yet deprecated.
const AVAIL_TO_BE_DEPRECATED : Int32 = 10000000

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
    match ma.get(p) {
      None => ma.set(p, e)
      // A slice whose target clang reports the declaration deprecated on
      // carries the deprecation the other slice's attribute lost.
      Some(o) => if o.dep == 0 && e.dep != 0 { ma.set(p, { ..o, dep: e.dep, }) }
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
  /// Deprecated in the SDK (any version), from `API_DEPRECATED` & co.
  sdk_dep : SdkDep?
}

///|
/// SDK deprecation of one declaration.
struct SdkDep {
  /// Deprecated on every package platform the declaration is available
  /// on: the binding gets `#deprecated`. Otherwise doc text only.
  full : Bool
  /// `macOS 10.14`, … (empty for a platform-less `deprecated`).
  platforms : Array[String]
  /// Deprecated above the deployment floor (`macOS 27.0`): doc only.
  later : Array[String]
  message : String?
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
  let mut depall = docs.contains(depall_doc_key(key))
  let mut depmsg = docs.get(depmsg_doc_key(key))
  match container {
    Some(ck) => {
      // A member of a deprecated class is deprecated with it.
      let cls = match docs.get(avail_doc_key(ck)) {
        Some(t) => parse_avail(t)
        None => Map([])
      }
      for p, e in cls {
        match own.get(p) {
          None => own.set(p, e)
          Some(o) => {
            let intro = if e.intro > o.intro { e.intro } else { o.intro }
            let dep = if o.dep == 0 { e.dep } else { o.dep }
            own.set(p, { ..o, intro, dep, })
          }
        }
      }
      if docs.contains(depall_doc_key(ck)) {
        depall = true
      }
      if depmsg is None {
        depmsg = docs.get(depmsg_doc_key(ck))
      }
    }
    None => ()
  }
  if own.is_empty() && !depall {
    return None
  }
  // Members the emitter adds to a class (inherited `+load`, `-init`) have no
  // slice entry of their own: they live where the class does.
  let present = match active_presence.val.get(key) {
    Some(p) => Some(p)
    None =>
      match container {
        Some(ck) => active_presence.val.get(ck)
        None => None
      }
  }
  avail_req_of(own, depall~, depmsg~, present~)
}

///|
/// SDK deprecation against the package platforms (`active_pkg_platforms`;
/// the declaration's own platforms when unset). Mac Catalyst follows iOS.
fn sdk_dep_of(
  own : Map[String, AvailEntry],
  depall : Bool,
  depmsg : String?,
  present : Array[String]?,
) -> SdkDep? {
  let pkg = active_pkg_platforms.val
  let floor = min_os()
  let plats : Array[String] = []
  // Deprecated above the deployment floor: clang (and Xcode) stay quiet
  // while the package still supports systems where it is current.
  let later : Array[String] = []
  let mut dep_n = 0
  let mut live_n = 0
  for i, p in avail_platforms {
    if p == "maccatalyst" {
      continue
    }
    let in_pkg = if pkg.is_empty() { own.contains(p) } else { pkg.contains(p) }
    if !in_pkg {
      continue
    }
    // Absent from this platform's slice: not available there.
    if present is Some(ps) &&
      !ps.contains(p) &&
      active_presence_platforms.val.contains(p) {
      continue
    }
    match own.get(p) {
      Some(e) if e.unavail => continue
      Some(e) if e.dep > floor[i] && e.dep < AVAIL_TO_BE_DEPRECATED => {
        later.push("\{avail_display[i]} \{version_text(e.dep)}")
        live_n = live_n + 1
      }
      Some(e) if e.dep > 0 && e.dep < AVAIL_TO_BE_DEPRECATED => {
        dep_n = dep_n + 1
        // Version 1: clang reports it deprecated, the attribute has no version.
        plats.push(
          if e.dep == 1 {
            avail_display[i]
          } else {
            "\{avail_display[i]} \{version_text(e.dep)}"
          },
        )
      }
      _ => if depall { dep_n = dep_n + 1 } else { live_n = live_n + 1 }
    }
  }
  if dep_n == 0 && later.is_empty() {
    return None
  }
  let message = match depmsg {
    Some(m) => {
      let m = m.replace_all(old="\n", new=" ").trim().to_owned()
      if m.is_empty() {
        None
      } else {
        Some(m)
      }
    }
    None => None
  }
  Some({ full: dep_n > 0 && live_n == 0, platforms: plats, later, message, })
}

///|
/// `Deprecated (SDK): macOS 10.14, iOS 12.0. Use Metal.` — the doc line
/// `apply_sdk_deprecations` turns into `#deprecated`; a partial
/// deprecation reads `Deprecated on …` and stays doc-only.
fn SdkDep::doc(self : SdkDep) -> String {
  let msg = match self.message {
    Some(m) => if m.has_suffix(".") { " \{m}" } else { " \{m}." }
    None => ""
  }
  let plats = self.platforms.join(", ")
  let later = if self.later.is_empty() {
    ""
  } else {
    "Deprecated in \{self.later.join(", ")}, newer than the minimum OS (no warning while older systems are supported)."
  }
  if self.platforms.is_empty() && !self.full {
    "\{later}\{msg}"
  } else if self.full {
    if plats.is_empty() && msg.is_empty() {
      "\{SDK_DEPRECATED_DOC}."
    } else if plats.is_empty() {
      "\{SDK_DEPRECATED_DOC}:\{msg}"
    } else {
      "\{SDK_DEPRECATED_DOC}: \{plats}.\{msg}"
    }
  } else {
    let later = if later.is_empty() { "" } else { " \{later}" }
    "Deprecated on \{plats}; still current on the other platforms.\{later}\{msg}"
  }
}

///|
const SDK_DEPRECATED_DOC : String = "Deprecated (SDK)"

///|
fn avail_req_of(
  own : Map[String, AvailEntry],
  depall~ : Bool = false,
  depmsg~ : String? = None,
  present~ : Array[String]? = None,
) -> AvailReq? {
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
  let sdk_dep = sdk_dep_of(own, depall, depmsg, present)
  if !any && deprecated is None && sdk_dep is None {
    return None
  }
  Some({ need, deprecated, sdk_dep, })
}

///|
fn AvailReq::guarded(self : AvailReq) -> Bool {
  self.need.iter().any(fn(v) { v != 0 })
}

///|
/// `Since macOS 15.0, iOS 18.0 (floor macOS 14.0, iOS 17.0) …` doc text.
fn AvailReq::doc(self : AvailReq) -> String? {
  match self.sdk_dep {
    Some(d) => join_doc(self.since_doc(), Some(d.doc()))
    None => self.since_doc()
  }
}

///|
fn AvailReq::since_doc(self : AvailReq) -> String? {
  if !self.guarded() {
    return match self.deprecated {
      Some(d) if self.sdk_dep is None =>
        Some("Deprecated: \{d} (at or below the minimum OS).")
      _ => None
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
    Some(d) if self.sdk_dep is None => Some("\{line}\nDeprecated: \{d}.")
    _ => Some(line)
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
/// Turn each `/// Deprecated (SDK): …` doc line (`SdkDep::doc`, full
/// deprecations only) into a `#deprecated("Apple SDK: …")` attribute on the
/// public function it documents. Runs last, after the idiom passes that
/// look for their own `#deprecated` forwarding wrappers.
pub fn apply_sdk_deprecations(text : String) -> String {
  if !text.contains(SDK_DEPRECATED_DOC) {
    return text
  }
  inherit_new_with_deprecations(mark_sdk_deprecations(text))
}

///|
/// `T::new_with_x` (`emit_new_with`: "`T::alloc()` then `T::init_with_x`")
/// carries its initializer's `#deprecated("Apple SDK: …")`.
fn inherit_new_with_deprecations(text : String) -> String {
  let lines = text.split("\n").map(fn(l) { l.to_owned() }).to_array()
  let dep : Map[String, String] = Map([])
  for i, l in lines {
    guard is_pub_fn_header(l) && parse_fn_header(l) is Some(h) else { continue }
    let mut j = i - 1
    while j >= 0 && lines[j].has_prefix("#") && !lines[j].has_prefix("#|") {
      if lines[j].has_prefix("#deprecated(\"Apple SDK: ") {
        dep.set(h.name, lines[j])
      }
      j = j - 1
    }
  }
  if dep.is_empty() {
    return text
  }
  let out : Array[String] = []
  let mut target : String? = None
  for l in lines {
    if l.has_prefix("/// `") && l.contains("::alloc()` then `") {
      match l.rev_find(" then `") {
        Some(k) => {
          let rest = l[k + 7:].to_owned()
          target = match rest.find("`") {
            Some(e) => Some(rest[:e].to_owned())
            None => None
          }
        }
        None => ()
      }
    } else if l == "///|" {
      target = None
    } else if is_pub_fn_header(l) {
      let prev_dep = match out.last() {
        Some(p) => p.has_prefix("#deprecated(")
        None => false
      }
      if !prev_dep && target is Some(t) && dep.get(t) is Some(attr) {
        out.push(attr)
      }
      target = None
    }
    out.push(l)
  }
  out.join("\n")
}

///|
fn mark_sdk_deprecations(text : String) -> String {
  let out = StringBuilder()
  let mut pending : String? = None
  let mut has_dep = false
  let mut first = true
  for line in text.split("\n") {
    let l = line.to_owned()
    if !first {
      out.write_char('\n')
    }
    first = false
    if l == "///|" {
      pending = None
      has_dep = false
    } else if l.has_prefix("///") {
      let t = l[3:].trim().to_owned()
      if t.has_prefix(SDK_DEPRECATED_DOC) {
        let rest = t[SDK_DEPRECATED_DOC.length():].to_owned()
        let rest = if rest.has_prefix(":") { rest[1:].to_owned() } else { rest }
        let rest = rest.trim().to_owned()
        pending = Some(
          if rest.is_empty() || rest == "." {
            "deprecated."
          } else {
            rest
          },
        )
      }
    } else if l.has_prefix("#deprecated(") {
      has_dep = true
    } else if l.has_prefix("#") {
      ()
    } else {
      if is_pub_fn_header(l) && !has_dep && pending is Some(m) {
        out.write_string(
          "#deprecated(\"\{mbt_string_escape("Apple SDK: \{m}")}\")\n",
        )
      }
      pending = None
      has_dep = false
    }
    out.write_string(l)
  }
  out.to_string()
}

///|
/// `deprecated = "…"` in `translation-config.toml`: Apple deprecated the
/// whole framework but clang does not report it (`API_AVAILABLE(ios(16))
/// API_DEPRECATED(…, ios(16, 27))` keeps only the first attribute). Every
/// public function without its own `#deprecated` gets one.
pub fn apply_pkg_deprecation(text : String, message : String) -> String {
  let attr = "#deprecated(\"\{mbt_string_escape("Apple SDK: \{message}")}\")"
  let lines = text.split("\n").map(fn(l) { l.to_owned() }).to_array()
  let out : Array[String] = []
  for i, l in lines {
    if is_pub_fn_header(l) {
      let mut j = i - 1
      let mut has = false
      while j >= 0 && lines[j].has_prefix("#") && !lines[j].has_prefix("#|") {
        if lines[j].has_prefix("#deprecated(") {
          has = true
        }
        j = j - 1
      }
      if !has {
        out.push(attr)
      }
    }
    out.push(l)
  }
  out.join("\n")
}

///|
fn is_pub_fn_header(l : String) -> Bool {
  l.has_prefix("pub fn ") ||
  l.has_prefix("pub fn[") ||
  l.has_prefix("pub async fn ") ||
  l.has_prefix("pub extern \"C\" fn ")
}

///|
fn mbt_string_escape(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    match c {
      '\\' => buf.write_string("\\\\")
      '"' => buf.write_string("\\\"")
      '\n' | '\r' | '\t' => buf.write_char(' ')
      _ => buf.write_char(c)
    }
  }
  buf.to_string()
}

///|
/// `Since:` line for a class type introduced above the floor (no guard:
/// its members need an instance; on older systems the class is absent),
/// plus its SDK deprecation. The type itself gets no `#deprecated` (every
/// signature naming it would warn); its members inherit the deprecation.
fn class_avail_doc(docs : Map[String, String], name : String) -> String? {
  guard avail_req(docs, doc_key_class(name), None) is Some(r) else {
    return None
  }
  let dep_doc = match r.sdk_dep {
    Some(d) =>
      Some(d.doc().replace(old=SDK_DEPRECATED_DOC, new="Deprecated in the SDK"))
    None => None
  }
  guard r.guarded() else { return dep_doc }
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
  join_doc(
    Some(
      "Since: \{since.join(", ")} (floor \{floors.join(", ")}); absent on older systems (`static_class()` is `None`).",
    ),
    dep_doc,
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
