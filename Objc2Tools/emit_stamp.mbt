///|
/// Skip emit/write when inputs are unchanged since the last successful
/// generate for that package. Stamp covers emit schema, IR cache schema,
/// translation-config + handwritten sources, and the ir-cache paths for
/// each active slice (so a clang IR schema bump busts stamps).
///
/// Sidecar: `_cache/emit-stamps/<Pkg>.stamp` (gitignored via `_cache/`).

///|
/// Bump when emitter output shape changes without an IR schema bump.
pub const EMIT_SCHEMA : String = "140"

///|
let emit_stamp_skips : Array[Int] = [0]

///|
pub fn emit_stamp_skip_count() -> Int {
  emit_stamp_skips[0]
}

///|
pub fn emit_stamp_reset_stats() -> Unit {
  emit_stamp_skips[0] = 0
}

///|
fn emit_stamp_path(pkg : String) -> String {
  "_cache/emit-stamps/\{pkg}.stamp"
}

///|
fn emit_opaques_sidecar_path(pkg : String) -> String {
  "_cache/emit-stamps/\{pkg}.opaques"
}

///|
fn emit_classes_sidecar_path(pkg : String) -> String {
  "_cache/emit-stamps/\{pkg}.classes"
}

///|
pub fn emit_classes_sidecar_store(
  pkg : String,
  classes : Array[String],
) -> Unit {
  if pkg.is_empty() {
    return
  }
  let body = if classes.length() == 0 { "-" } else { classes.join("\n") }
  ignore(write_utf8_file(emit_classes_sidecar_path(pkg), body))
}

///|
pub fn emit_classes_sidecar_load(
  pkg : String,
  known : Map[String, String],
) -> Bool {
  if pkg.is_empty() {
    return false
  }
  match read_utf8_file(emit_classes_sidecar_path(pkg)) {
    Err(_) => false
    Ok(text) => {
      for raw in text.split("\n") {
        let name = raw.trim().to_owned()
        if !name.is_empty() && name != "-" {
          known_add(known, name, pkg)
        }
      }
      true
    }
  }
}

///|
pub fn emit_opaques_sidecar_store(
  pkg : String,
  unit_opaques : Map[String, Bool],
  unit_fws : Map[String, String],
) -> Unit {
  if pkg.is_empty() {
    return
  }
  let buf = StringBuilder()
  for k, v in unit_opaques {
    buf.write_string(if v { "O1\t" } else { "O0\t" })
    buf.write_string(k)
    buf.write_char('\n')
  }
  for n, fw in unit_fws {
    buf.write_string("F\t")
    buf.write_string(n)
    buf.write_char('\t')
    buf.write_string(fw)
    buf.write_char('\n')
  }
  ignore(write_utf8_file(emit_opaques_sidecar_path(pkg), buf.to_string()))
}

///|
pub fn emit_opaques_sidecar_load(
  pkg : String,
  opaques : Map[String, Bool],
) -> Bool {
  if pkg.is_empty() {
    return false
  }
  match read_utf8_file(emit_opaques_sidecar_path(pkg)) {
    Err(_) => false
    Ok(text) => {
      for line in text.split("\n") {
        if line.is_empty() {
          continue
        }
        if line.has_prefix("O1\t") {
          opaques.set(line[3:].to_owned(), true)
        } else if line.has_prefix("O0\t") {
          let k = line[3:].to_owned()
          if !opaques.contains(k) {
            opaques.set(k, false)
          }
        } else if line.has_prefix("F\t") {
          let rest = line[2:].to_owned()
          match rest.find("\t") {
            Some(i) =>
              note_opaque_decl_fw(rest[:i].to_owned(), rest[i + 1:].to_owned())
            None => ()
          }
        }
      }
      true
    }
  }
}

///|
fn run_stamp_path() -> String {
  "_cache/run.stamp"
}

///|
/// Top-level digest covering a full generate run so a warm no-op exits in <0.2s
/// without re-reading `.generated.mbt` or `.hir` caches.
pub fn run_stamp_digest(
  slices : Array[Slice],
  units : Array[TranslateUnit],
) -> String? {
  let buf = StringBuilder()
  buf.write_string("emit=")
  buf.write_string(EMIT_SCHEMA)
  buf.write_char('\n')
  buf.write_string("ir=")
  buf.write_string(IR_CACHE_SCHEMA)
  buf.write_char('\n')
  buf.write_string("minos=")
  buf.write_string(min_os_text())
  buf.write_char('\n')
  buf.write_string("doclinks=")
  buf.write_string(current_doc_links_digest())
  buf.write_char('\n')
  buf.write_string("opaques=\n")
  buf.write_string(current_opaque_table_text())
  buf.write_char('\n')
  for s in slices {
    buf.write_string("slice=")
    buf.write_string(s.target.name())
    buf.write_char('|')
    buf.write_string(s.sdk)
    buf.write_char('|')
    buf.write_string(s.triple)
    buf.write_char('\n')
  }
  for u in units {
    if !u.sdk {
      continue
    }
    let pkg = pkg_of(u)
    if pkg.is_empty() {
      continue
    }
    if !file_exists_nonempty(u.mbt_out) || !file_exists_nonempty(u.c_out) {
      return None
    }
    let st = match read_utf8_file(emit_stamp_path(pkg)) {
      Ok(s) => s
      Err(_) => return None
    }
    let cfg_text = match read_utf8_file(u.config) {
      Ok(s) => s
      Err(_) => return None
    }
    let hw = read_pkg_handwritten_mbt(pkg)
    buf.write_string("pkg=")
    buf.write_string(pkg)
    buf.write_char('|')
    buf.write_string(st)
    buf.write_char('\n')
    buf.write_string(cfg_text)
    buf.write_char('\n')
    buf.write_string(hw)
    buf.write_char('\n')
  }
  Some(emit_stamp_digest(buf.to_string()))
}

///|
pub fn run_stamp_try_skip(
  slices : Array[Slice],
  units : Array[TranslateUnit],
) -> Bool {
  match run_stamp_digest(slices, units) {
    None => false
    Some(d) =>
      match read_utf8_file(run_stamp_path()) {
        Ok(prev) => prev == d
        Err(_) => false
      }
  }
}

///|
pub fn run_stamp_store(
  slices : Array[Slice],
  units : Array[TranslateUnit],
) -> Unit {
  match run_stamp_digest(slices, units) {
    Some(d) => ignore(write_utf8_file(run_stamp_path(), d))
    None => ()
  }
}

///|
fn join_defines(defines : Array[String]) -> String {
  let buf = StringBuilder()
  let mut i = 0
  for d in defines {
    if i > 0 {
      buf.write_char('\n')
    }
    buf.write_string(d)
    i = i + 1
  }
  buf.to_string()
}

///|
fn slice_ir_paths(
  u : TranslateUnit,
  slices : Array[Slice],
  cfg : TranslationConfig,
) -> Array[String] {
  let pkg = pkg_of(u)
  let framework = match cfg.unit.get("framework") {
    Some(f) => f
    None => pkg
  }
  let out : Array[String] = []
  let slices = with_device_fallback(slices, cfg, framework)
  for s in slices {
    let fw_in_sdk = sdk_framework_link_kind(
        s.sdk,
        framework,
        s.target.is_catalyst(),
      ) !=
      0
    let supported = cfg.supports_target(s.target)
    if !supported && !fw_in_sdk {
      continue
    }
    let defines = if supported { cfg.header_defines() } else { [] }
    out.push(
      ir_cache_path(
        u.header,
        unit_slice_source(u, cfg, framework, s.sdk, s.target.is_catalyst()),
        s.sdk,
        s.triple,
        s.target.is_catalyst(),
        join_defines(defines),
      ),
    )
  }
  out
}

///|
/// Material hashed into the stamp (deterministic; no filesystem probes).
pub fn emit_stamp_material(
  u : TranslateUnit,
  slices : Array[Slice],
  cfg : TranslationConfig,
  handwritten : String,
  config_text : String,
) -> String {
  let pkg = pkg_of(u)
  let framework = match cfg.unit.get("framework") {
    Some(f) => f
    None => pkg
  }
  let buf = StringBuilder()
  buf.write_string("emit=")
  buf.write_string(EMIT_SCHEMA)
  buf.write_char('\n')
  buf.write_string("ir=")
  buf.write_string(IR_CACHE_SCHEMA)
  buf.write_char('\n')
  buf.write_string("minos=")
  buf.write_string(min_os_text())
  buf.write_char('\n')
  buf.write_string("doclinks=")
  buf.write_string(current_doc_links_digest())
  buf.write_char('\n')
  buf.write_string("opaques=\n")
  buf.write_string(current_opaque_table_text())
  buf.write_char('\n')
  buf.write_string("pkg=")
  buf.write_string(pkg)
  buf.write_char('\n')
  buf.write_string("framework=")
  buf.write_string(framework)
  buf.write_char('\n')
  buf.write_string("stub=")
  buf.write_string(u.stub)
  buf.write_char('\n')
  buf.write_string("header=")
  buf.write_string(u.header)
  buf.write_char('\n')
  buf.write_string("source=\n")
  buf.write_string(u.source)
  buf.write_char('\n')
  buf.write_string("config=\n")
  buf.write_string(config_text)
  buf.write_char('\n')
  buf.write_string("handwritten=\n")
  buf.write_string(handwritten)
  buf.write_char('\n')
  buf.write_string("slices=\n")
  let slices = with_device_fallback(slices, cfg, framework)
  for s in slices {
    let fw_in_sdk = sdk_framework_link_kind(
        s.sdk,
        framework,
        s.target.is_catalyst(),
      ) !=
      0
    let supported = cfg.supports_target(s.target)
    if !supported && !fw_in_sdk {
      buf.write_string("skip:")
      buf.write_string(s.target.name())
      buf.write_char('\n')
      continue
    }
    let defines = if supported { cfg.header_defines() } else { [] }
    let path = ir_cache_path(
      u.header,
      unit_slice_source(u, cfg, framework, s.sdk, s.target.is_catalyst()),
      s.sdk,
      s.triple,
      s.target.is_catalyst(),
      join_defines(defines),
    )
    buf.write_string(s.target.name())
    buf.write_char('|')
    buf.write_string(if supported { "1" } else { "0" })
    buf.write_char('|')
    buf.write_string(path)
    buf.write_char('\n')
  }
  buf.to_string()
}

///|
pub fn emit_stamp_digest(material : String) -> String {
  let h1 = Hasher(seed=0)
  h1.combine_string(material)
  let a = h1.finalize()
  let h2 = Hasher(seed=2)
  h2.combine_string("objc2-emit-stamp")
  h2.combine_string(material)
  let b = h2.finalize()
  "\{a}_\{b}"
}

///|
fn ir_cache_files_present(paths : Array[String]) -> Bool {
  for p in paths {
    if !file_exists_nonempty(p) {
      return false
    }
  }
  true
}

///|
/// `true` if outputs + IR cache are present and the stamp matches.
pub fn emit_stamp_try_skip(
  u : TranslateUnit,
  slices : Array[Slice],
  cfg : TranslationConfig,
  known : Map[String, String],
) -> Bool {
  let pkg = pkg_of(u)
  if pkg.is_empty() {
    return false
  }
  if !file_exists_nonempty(u.mbt_out) || !file_exists_nonempty(u.c_out) {
    return false
  }
  let ir_paths = slice_ir_paths(u, slices, cfg)
  // Empty ir_paths: package unsupported on these slices (e.g. WatchKit on
  // macos+ios-sim) — still stamp-skip the empty stub if digest matches.
  if ir_paths.length() != 0 && !ir_cache_files_present(ir_paths) {
    return false
  }
  let config_text = match read_utf8_file(u.config) {
    Ok(t) => t
    Err(_) => return false
  }
  let handwritten = read_pkg_handwritten_mbt(pkg)
  let digest = emit_stamp_digest(
    emit_stamp_material(u, slices, cfg, handwritten, config_text),
  )
  match read_utf8_file(emit_stamp_path(pkg)) {
    Err(_) => false
    Ok(prev) => {
      if prev != digest {
        false
      } else if emit_classes_sidecar_load(pkg, known) {
        emit_stamp_skips[0] = emit_stamp_skips[0] + 1
        ir_cache_log("emit-stamp skip \{pkg}")
        true
      } else {
        match read_utf8_file(u.mbt_out) {
          Err(_) => false
          Ok(text) => {
            let classes = generated_owned_classes(text)
            for name in classes {
              known_add(known, name, pkg)
            }
            emit_classes_sidecar_store(pkg, classes)
            emit_stamp_skips[0] = emit_stamp_skips[0] + 1
            ir_cache_log("emit-stamp skip \{pkg}")
            true
          }
        }
      }
    }
  }
}

///|
pub fn emit_stamp_store(
  u : TranslateUnit,
  slices : Array[Slice],
  cfg : TranslationConfig,
) -> Unit {
  let pkg = pkg_of(u)
  if pkg.is_empty() {
    return
  }
  let config_text = match read_utf8_file(u.config) {
    Ok(t) => t
    Err(_) => return
  }
  let handwritten = read_pkg_handwritten_mbt(pkg)
  let digest = emit_stamp_digest(
    emit_stamp_material(u, slices, cfg, handwritten, config_text),
  )
  match read_utf8_file(u.mbt_out) {
    Ok(text) => emit_classes_sidecar_store(pkg, generated_owned_classes(text))
    Err(_) => ()
  }
  match write_utf8_file(emit_stamp_path(pkg), digest) {
    Err(e) => ir_cache_log("emit-stamp store fail \{pkg}: \{e}")
    Ok(_) => ir_cache_log("emit-stamp store \{pkg}")
  }
}