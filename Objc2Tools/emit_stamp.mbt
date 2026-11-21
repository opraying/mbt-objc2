///|
/// Skip emit/write when inputs are unchanged since the last successful
/// generate for that package. Stamp covers emit schema, IR cache schema,
/// translation-config + handwritten sources, and the ir-cache paths for
/// each active slice (so a clang IR schema bump busts stamps).
///
/// Sidecar: `_cache/emit-stamps/<Pkg>.stamp` (gitignored via `_cache/`).

///|
/// Bump when emitter output shape changes without an IR schema bump.
pub const EMIT_SCHEMA : String = "80"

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
  match read_utf8_file(u.mbt_out) {
    Err(_) => return false
    Ok(_) => ()
  }
  match read_utf8_file(u.c_out) {
    Err(_) => return false
    Ok(_) => ()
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
      } else {
        match read_utf8_file(u.mbt_out) {
          Err(_) => false
          Ok(text) => {
            for name in generated_owned_classes(text) {
              known_add(known, name, pkg)
            }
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
  match write_utf8_file(emit_stamp_path(pkg), digest) {
    Err(e) => ir_cache_log("emit-stamp store fail \{pkg}: \{e}")
    Ok(_) => ir_cache_log("emit-stamp store \{pkg}")
  }
}