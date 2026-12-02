///|
/// Disk cache for clang IR as compact `.hir` (see `hir.mbt`). Apple SDKs
/// rarely change; full generate spends most of its time in
/// `clang_parseTranslationUnit` on a cold cache. Cache key covers schema,
/// header/source, SDK root, triple, catalyst, and `-D` flags.
///
/// Disable: `OBJC2_IR_CACHE=0`. Verbose: `OBJC2_IR_CACHE_LOG=1`.
/// Store: `_cache/clang-ir/v{schema}/….hir` (gitignored).

///|
/// Bump when `HeaderIr` / `.hir` layout or `clang_ir.c` extract shape changes.
pub const IR_CACHE_SCHEMA : String = "hir29"

///|
let ir_cache_hits : Array[Int32] = [0]

///|
let ir_cache_misses : Array[Int32] = [0]

///|
/// Milliseconds spent in parse_header_with_target (cache read + JSON→IR or clang).
let ir_parse_ms : Array[UInt64] = [0UL]

///|
/// Milliseconds spent in merge_union + emit_union / emit_with_config.
let ir_emit_ms : Array[UInt64] = [0UL]

///|
/// Milliseconds spent writing generated outputs + syncing moon.pkg.
let ir_write_ms : Array[UInt64] = [0UL]

///|
/// Sub-phase: disk read of cached IR JSON.
let ir_json_read_ms : Array[UInt64] = [0UL]

///|
/// Sub-phase: `@json.parse` only.
let ir_json_parse_ms : Array[UInt64] = [0UL]

///|
/// Sub-phase: Json → HeaderIr walk.
let ir_json_build_ms : Array[UInt64] = [0UL]

///|
pub fn ir_cache_stats() -> (Int32, Int32) {
  (ir_cache_hits[0], ir_cache_misses[0])
}

///|
pub fn gen_phase_ms() -> (UInt64, UInt64, UInt64) {
  (ir_parse_ms[0], ir_emit_ms[0], ir_write_ms[0])
}

///|
pub fn gen_json_phase_ms() -> (UInt64, UInt64, UInt64) {
  (ir_json_read_ms[0], ir_json_parse_ms[0], ir_json_build_ms[0])
}

///|
pub fn ir_cache_reset_stats() -> Unit {
  ir_cache_hits[0] = 0
  ir_cache_misses[0] = 0
  ir_parse_ms[0] = 0UL
  ir_emit_ms[0] = 0UL
  ir_write_ms[0] = 0UL
  ir_json_read_ms[0] = 0UL
  ir_json_parse_ms[0] = 0UL
  ir_json_build_ms[0] = 0UL
}

///|
pub fn gen_phase_add_json_read_ms(ms : UInt64) -> Unit {
  ir_json_read_ms[0] = ir_json_read_ms[0] + ms
}

///|
pub fn gen_phase_add_json_parse_ms(ms : UInt64) -> Unit {
  ir_json_parse_ms[0] = ir_json_parse_ms[0] + ms
}

///|
pub fn gen_phase_add_json_build_ms(ms : UInt64) -> Unit {
  ir_json_build_ms[0] = ir_json_build_ms[0] + ms
}

///|
pub fn gen_phase_add_parse_ms(ms : UInt64) -> Unit {
  ir_parse_ms[0] = ir_parse_ms[0] + ms
}

///|
pub fn gen_phase_add_emit_ms(ms : UInt64) -> Unit {
  ir_emit_ms[0] = ir_emit_ms[0] + ms
}

///|
pub fn gen_phase_add_write_ms(ms : UInt64) -> Unit {
  ir_write_ms[0] = ir_write_ms[0] + ms
}

///|
fn ir_cache_enabled() -> Bool {
  match @env.get_env_var("OBJC2_IR_CACHE") {
    None => true
    Some(v) => {
      let t = v.to_lower()
      !(t == "0" || t == "false" || t == "off" || t == "no")
    }
  }
}

///|
fn ir_cache_log_enabled() -> Bool {
  match @env.get_env_var("OBJC2_IR_CACHE_LOG") {
    Some(v) => {
      let t = v.to_lower()
      t == "1" || t == "true" || t == "yes" || t == "on"
    }
    None => false
  }
}

///|
pub fn gen_timing_enabled() -> Bool {
  match @env.get_env_var("OBJC2_GEN_TIMING") {
    Some(v) => {
      let t = v.to_lower()
      t == "1" || t == "true" || t == "yes" || t == "on"
    }
    None => false
  }
}

///|
pub fn ir_cache_log(msg : String) -> Unit {
  if ir_cache_log_enabled() {
    println(msg)
  }
}

///|
fn hash_key_material(s : String) -> String {
  // Deterministic xxHash32 pair → stable path segment.
  let h1 = Hasher(seed=0)
  h1.combine_string(s)
  let a = h1.finalize()
  let h2 = Hasher(seed=1)
  h2.combine_string("objc2-ir-cache")
  h2.combine_string(s)
  let b = h2.finalize()
  "\{a}_\{b}"
}

///|
fn sdk_label(sdk_root : String) -> String {
  // `/…/MacOSX27.2.sdk` → `MacOSX27.2.sdk`
  let chars = sdk_root
  let mut i = chars.length()
  let mut slash = -1
  while i > 0 {
    i = i - 1
    if chars[i] == '/' {
      slash = i
      break
    }
  }
  if slash < 0 {
    sdk_root
  } else {
    sdk_root[slash + 1:].to_owned()
  }
}

///|
fn sanitize_path_part(s : String) -> String {
  let buf = StringBuilder()
  for c in s {
    if (c >= 'a' && c <= 'z') ||
      (c >= 'A' && c <= 'Z') ||
      (c >= '0' && c <= '9') ||
      c == '.' ||
      c == '-' ||
      c == '_' {
      buf.write_char(c)
    } else {
      buf.write_char('_')
    }
  }
  let out = buf.to_string()
  if out.is_empty() {
    "x"
  } else {
    out
  }
}

///|
pub fn ir_cache_path(
  filename : String,
  source : String,
  sdk_root : String,
  target_triple : String,
  catalyst : Bool,
  extra_flags_joined : String,
  target_fw~ : String = "",
) -> String {
  let material = StringBuilder()
  material.write_string(IR_CACHE_SCHEMA)
  material.write_char('\n')
  material.write_string(filename)
  material.write_char('\n')
  material.write_string(source)
  material.write_char('\n')
  material.write_string(sdk_root)
  material.write_char('\n')
  material.write_string(target_triple)
  material.write_char('\n')
  material.write_string(if catalyst { "1" } else { "0" })
  material.write_char('\n')
  material.write_string(extra_flags_joined)
  material.write_char('\n')
  material.write_string(target_fw)
  let digest = hash_key_material(material.to_string())
  let sdk = sanitize_path_part(sdk_label(sdk_root))
  let trip = sanitize_path_part(target_triple)
  "_cache/clang-ir/v\{IR_CACHE_SCHEMA}/\{sdk}__\{trip}__\{digest}.hir"
}

///|
/// Try load cached `.hir`. `None` = miss or disabled.
pub fn ir_cache_load_hir(path : String) -> Bytes? {
  if !ir_cache_enabled() {
    return None
  }
  let t0 = @env.now()
  let got = read_bytes_file(path)
  gen_phase_add_json_read_ms(@env.now() - t0)
  got
}

///|
pub fn ir_cache_store_hir(path : String, ir : HeaderIr) -> Unit {
  if !ir_cache_enabled() {
    return
  }
  let bytes = ir.to_hir_bytes()
  match write_bytes_file(path, bytes) {
    Err(e) => ir_cache_log("ir-cache store fail \{path}: \{e}")
    Ok(_) => ir_cache_log("ir-cache store \{path}")
  }
}

///|
pub fn ir_cache_note_hit(path : String) -> Unit {
  ir_cache_hits[0] = ir_cache_hits[0] + 1
  ir_cache_log("ir-cache hit \{path}")
}

///|
pub fn ir_cache_note_miss(path : String) -> Unit {
  ir_cache_misses[0] = ir_cache_misses[0] + 1
  ir_cache_log("ir-cache miss \{path}")
}
