///|
fn[T] die(msg : String) -> T {
  println("error: \{msg}")
  abort(msg)
}

///|
fn load_config(toml_path : String) -> TranslationConfig {
  let text = if toml_path.is_empty() {
    ""
  } else {
    match read_utf8_file(toml_path) {
      Err(e) => die(e)
      Ok(s) => s
    }
  }
  match parse_config(text) {
    Err(e) => die(e)
    Ok(cfg) => {
      if !toml_path.is_empty() {
        match read_utf8_file(cargo_toml_beside(toml_path)) {
          Ok(cargo) => cfg.note_cargo_toml(cargo)
          Err(_) => ()
        }
      }
      cfg
    }
  }
}

///|
fn write_out(path : String, contents : String) -> Unit {
  match write_utf8_file(path, contents) {
    Err(e) => die(e)
    Ok(_) => println("wrote \{path}")
  }
}

///|
fn write_out_if_changed(path : String, contents : String) -> Unit {
  match read_utf8_file(path) {
    Ok(prev) if prev == contents => ()
    _ => write_out(path, contents)
  }
}

///|
/// `--blood-out <dir>` (Phase 2): when set, each SDK unit additionally
/// emits Blood bindings (`emit_blood_with_config`, emit_blood.mbt) into
/// `<dir>/{gen.blood,package.blood,coverage.json}` as a sibling pass
/// after `emit_union`. Default empty = MoonBit generation only, unchanged.
/// While set, the run/emit stamp fast-paths are bypassed so the Blood
/// output is always regenerated (blood-stamp try-skip is M1).
let blood_out_dir : Ref[String] = Ref("")

///|
fn emit_blood_sibling(
  ir : HeaderIr,
  u : TranslateUnit,
  cfg : TranslationConfig,
  pkg : String,
  framework : String,
) -> Bool {
  let dir = blood_out_dir.val
  if dir.is_empty() {
    return true
  }
  // Deps mirror phase-1 `spec.package.deps`: `bloodobjc` always,
  // `foundation` when this unit's required crates include it
  // (AppKit/UIKit) — that dep legalizes cross-package raise refs
  // and lands in the emitted `package.blood`.
  let opts = {
    ..BloodOptions::new(pkg.to_lower(), framework),
    deps: blood_deps_for_config(cfg),
  }
  match ir.emit_blood_with_config(u.stub, cfg, opts) {
    Err(e) => {
      println("fail: \{u.c_out}: blood emit \{e}")
      false
    }
    Ok(out) => {
      for
        (name, contents) in [
          ("gen.blood", out.blood),
          ("package.blood", out.manifest),
          ("coverage.json", out.coverage),
        ] {
        match write_utf8_file("\{dir}/\{name}", contents) {
          Err(e) => die(e)
          Ok(_) => ()
        }
      }
      if !out.bridge_out.is_empty() {
        match write_utf8_file("\{dir}/bridge_out.m", out.bridge_out) {
          Err(e) => die(e)
          Ok(_) => ()
        }
      }
      if !out.bridge_m.is_empty() {
        match write_utf8_file("\{dir}/bridge.m", out.bridge_m) {
          Err(e) => die(e)
          Ok(_) => ()
        }
      }
      blood_stamp_store(pkg, "\{framework}\n\{u.stub}")
      println(
        "blood: \{pkg} wrote \{dir}/gen.blood skips=\{out.skips.length()}",
      )
      true
    }
  }
}

///|
/// Resolve `--target <platform>` / `--target=<platform>` / `-t <platform>`
/// from CLI args, falling back to `OBJC2_TARGET` and defaulting to `MacOS`.
pub fn parse_cli_target(
  args : Array[String],
  env_target : String?,
) -> Result[PlatformTarget, String] {
  let mut i = 1
  let mut raw_target : String? = None
  while i < args.length() {
    let arg = args[i]
    if arg == "--target" || arg == "-t" {
      if i + 1 >= args.length() {
        return Err("\{arg} requires a platform name")
      }
      raw_target = Some(args[i + 1])
      i = i + 2
    } else if arg.has_prefix("--target=") {
      raw_target = Some(arg[9:].to_owned())
      i = i + 1
    } else {
      i = i + 1
    }
  }
  match raw_target {
    Some(s) => PlatformTarget::parse(s)
    None =>
      match env_target {
        Some(s) =>
          if s.trim().is_empty() {
            Ok(MacOS)
          } else {
            PlatformTarget::parse(s)
          }
        None => Ok(MacOS)
      }
  }
}

///|
/// Preserve existing `opaques.generated.mbt` entries when slicing a non-macOS
/// SDK so checked-in `*/using.mbt` imports keep resolving across targets.
fn seed_existing_opaques(text : String, opaques : Map[String, Bool]) -> Unit {
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    if line.has_prefix("pub type ") {
      let name = opaque_raw(line[9:].trim().to_owned())
      if !name.is_empty() && !opaques.contains(name) {
        opaques.set(name, false)
      }
    } else if line.has_prefix("pub fn ") {
      let rest = line[7:].to_owned()
      match rest.split_once("::as_cftype(") {
        Some((name, _)) => {
          let n = opaque_raw(name.trim().to_owned())
          if !n.is_empty() {
            opaques.set(n, true)
          }
        }
        None =>
          // `pub fn CVPixelBuffer::as_cvbuffer(self : CVPixelBuffer) -> CVBuffer {`
          match (rest.split_once("::as_"), rest.split_once(") -> ")) {
            (Some((sub, _)), Some((_, tail))) => {
              let s = sub.trim().to_owned()
              let b = tail.trim_end(chars=" {").to_owned()
              let b = match b.rev_find(".") {
                Some(i) => b[i + 1:].to_owned()
                None => b
              }
              if !s.is_empty() &&
                !b.is_empty() &&
                b != "Ptr" &&
                b != "CFType" &&
                is_opaque_type_name(b) {
                opaques.set(
                  opaque_super_key(opaque_raw(s), opaque_raw(b)),
                  true,
                )
              }
            }
            _ => ()
          }
      }
    }
  }
}

///|
fn sync_pkg_moon_pkg(
  u : TranslateUnit,
  cfg : TranslationConfig,
  emitted_mbt : String,
  target : PlatformTarget,
  pkg_configs : Map[String, TranslationConfig],
) -> Unit {
  let pkg = pkg_of(u)
  if pkg.is_empty() || !pkg_has_moon_pkg(pkg) {
    return
  }
  let moon_pkg_path = "\{pkg}/moon.pkg"
  let existing = match read_utf8_file(moon_pkg_path) {
    Err(_) => ""
    Ok(s) => s
  }
  let emitted_mbt = match read_utf8_file(opaques_path(pkg)) {
    Ok(o) => emitted_mbt + "\n" + o
    Err(_) => emitted_mbt
  }
  let handwritten = read_pkg_handwritten_mbt(pkg)
  let imports = compute_pkg_imports(
    pkg, cfg, emitted_mbt, handwritten, pkg_configs, target,
  )
  let valid : Map[String, Bool] = Map([])
  for k, _ in pkg_configs {
    valid.set(k, true)
  }
  // Packages the generated library itself references (not just tests).
  let lib_refs = scan_mbt_pkg_refs(emitted_mbt, pkg, valid)
  // Enum newtypes (`emit_enum_structs`) extend `@debug.Debug`.
  let debug = emitted_mbt.contains("with @debug.Debug::")
  let rendered = render_target_moon_pkg(
    pkg,
    existing,
    u.stub,
    imports,
    lib_refs~,
    debug~,
  )
  if rendered != existing {
    write_out(moon_pkg_path, rendered)
  }
}

///|
fn translate_fixture_unit(
  u : TranslateUnit,
  known : Map[String, String],
  opaques : Map[String, Bool],
) -> Bool {
  let ir = match parse_header(u.header, u.source) {
    Err(e) => die("\{u.header}: \{e}")
    Ok(x) => x
  }
  note_named_opaques(ir, opaques)
  let cfg = load_config(u.config)
  for k, v in known {
    if known_base(k) == k {
      cfg.add_external(k, v)
    }
  }
  let out = match emit_with_config(ir, u.stub, cfg) {
    Err(e) => die("\{u.header}: \{e}")
    Ok(x) => x
  }
  for s in out.skips {
    println("warn: \{u.c_out}: \{s}")
  }
  if out.skips.length() != 0 {
    println(
      "warn: \{u.c_out}: skipped \{out.skips.length()} (translator cannot emit)",
    )
  }
  write_out_if_changed(u.c_out, out.c)
  write_out_if_changed(u.mbt_out, out.mbt)
  if !u.snippet_out.is_empty() {
    write_out_if_changed(u.snippet_out, out.native_stub)
  }
  true
}

///|
/// One SDK slice to parse against: platform, SDK path, Clang triple.
struct Slice {
  target : PlatformTarget
  sdk : String
  triple : String
}

///|
/// Frameworks that ship only in the iOS *device* SDK (AVSystemRouting,
/// MediaSetup: no Simulator slice) get an extra `ios` (device) slice for
/// their unit only, so they are bound instead of emitting an empty stub.
/// Their C functions are absent on the primary slices and so resolve at run
/// time (`weak_fns`); classes are runtime lookups anyway.
fn with_device_fallback(
  slices : Array[Slice],
  cfg : TranslationConfig,
  framework : String,
) -> Array[Slice] {
  if slices.length() < 2 || !cfg.supports_target(IOS) {
    return slices
  }
  for s in slices {
    if s.target == IOS ||
      sdk_framework_link_kind(s.sdk, framework, s.target.is_catalyst()) != 0 {
      return slices
    }
  }
  match sdk_root_for(IOS.sdk_name()) {
    None => slices
    Some(sdk) =>
      if sdk_framework_link_kind(sdk, framework, false) == 0 {
        slices
      } else {
        let out = slices.copy()
        out.push({ target: IOS, sdk, triple: IOS.clang_target(host_arch()), })
        out
      }
  }
}

///|
extern "C" fn objc2_fork() -> Int32 = "objc2_fork"

///|
extern "C" fn objc2_wait_any() -> Int32 = "objc2_wait_any"

///|
extern "C" fn objc2_exit_now(code : Int32) -> Unit = "objc2_exit_now"

///|
/// Named opaques of an emit-stamp-skipped unit, from the (cached) IR.
/// Also persists `_cache/emit-stamps/<Pkg>.opaques` so future skips do not
/// re-decode `.hir` files.
fn note_unit_opaques(
  u : TranslateUnit,
  slices : Array[Slice],
  cfg : TranslationConfig,
  opaques : Map[String, Bool],
) -> Unit {
  let pkg = pkg_of(u)
  if emit_opaques_sidecar_load(pkg, opaques) {
    return
  }
  let framework = match cfg.unit.get("framework") {
    Some(f) => f
    None => pkg
  }
  let slices = with_device_fallback(slices, cfg, framework)
  let irs : Array[HeaderIr] = []
  let unit_opaques : Map[String, Bool] = Map([])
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
    let target_fw = match cfg.unit.get("framework") {
      Some(fw) => fw
      None => ""
    }
    match
      parse_header_with_target(
        u.header,
        unit_slice_source(u, cfg, framework, s.sdk, s.target.is_catalyst()),
        s.sdk,
        s.triple,
        s.target.is_catalyst(),
        defines,
        target_fw~,
      ) {
      Err(_) => ()
      Ok(ir) => {
        note_named_opaques(ir, unit_opaques)
        irs.push(ir)
      }
    }
  }
  for k, v in unit_opaques {
    if v || !opaques.contains(k) {
      opaques.set(k, v)
    }
  }
  let unit_fws = opaque_typedef_frameworks(irs)
  for n, fw in unit_fws {
    note_opaque_decl_fw(n, fw)
  }
  emit_opaques_sidecar_store(pkg, unit_opaques, unit_fws)
}

///|
fn translate_sdk_unit(
  u : TranslateUnit,
  slices : Array[Slice],
  pkg_configs : Map[String, TranslationConfig],
  known : Map[String, String],
  opaques : Map[String, Bool],
  skip_moon_pkg : Bool,
  wave_of : Map[String, Int32],
) -> Bool {
  reset_method_selectors()
  let pkg = pkg_of(u)
  let cfg = load_config(u.config)
  if !pkg.is_empty() {
    cfg.note_handwritten_mbt(read_pkg_handwritten_mbt(pkg))
  }
  // Only classes from the dependency closure (required-crates + Cargo
  // deps): deterministic across serial / partial / `-j`, and imports derived
  // from those references cannot form a cycle.
  // Plus any package in a strictly earlier topo wave (`WKWebView : UIView`
  // on iOS though objc2's WebKit crate has no UIKit dep): every such import
  // points at an earlier wave, so the import graph stays acyclic, and serial
  // / `-j` agree (a `-j` wave only sees earlier waves).
  let closure = dep_closure(pkg, pkg_configs)
  let my_wave = wave_of.get(pkg).unwrap_or(0)
  let owners = known_owners_for(known, closure, fn(v) {
    match wave_of.get(v) {
      Some(w) => w < my_wave
      None => false
    }
  })
  for k, v in owners {
    cfg.add_external(k, v)
  }
  if pkg_has_moon_pkg("Dispatch") {
    add_dispatch_externals(cfg, pkg)
  }
  let framework = match cfg.unit.get("framework") {
    Some(f) => f
    None => pkg
  }
  let slices = with_device_fallback(slices, cfg, framework)
  let primary = slices[0].target
  let parsed : Array[SliceIr] = []
  let mut absent_somewhere = false
  for s in slices {
    let fw_in_sdk = sdk_framework_link_kind(
        s.sdk,
        framework,
        s.target.is_catalyst(),
      ) !=
      0
    let supported = cfg.supports_target(s.target)
    if !supported && !fw_in_sdk {
      absent_somewhere = true
      continue
    }
    let defines = if supported { cfg.header_defines() } else { [] }
    let target_fw = match cfg.unit.get("framework") {
      Some(fw) => fw
      None => ""
    }
    match
      parse_header_with_target(
        u.header,
        unit_slice_source(u, cfg, framework, s.sdk, s.target.is_catalyst()),
        s.sdk,
        s.triple,
        s.target.is_catalyst(),
        defines,
        target_fw~,
      ) {
      Err(e) => {
        println("fail: \{u.c_out}: parse (\{s.target.name()}) \{e}")
        return false
      }
      Ok(ir) => parsed.push({ target: s.target, ir, })
    }
  }
  if parsed.length() == 0 {
    let empty_ir : HeaderIr = {
      classes: [],
      functions: [],
      constants: [],
      docs: Map([]),
    }
    let t_emit = @env.now()
    let out = match emit_with_config(empty_ir, u.stub, cfg) {
      Err(e) => {
        println("fail: \{u.c_out}: emit stub \{e}")
        return false
      }
      Ok(x) => x
    }
    gen_phase_add_emit_ms(@env.now() - t_emit)
    let mbt_out = if pkg == "UIKit" {
      uikit_unsupported_stub_mbt()
    } else {
      out.mbt
    }
    let t_write = @env.now()
    write_out(u.c_out, out.c)
    write_out(u.mbt_out, mbt_out)
    if !skip_moon_pkg {
      sync_pkg_moon_pkg(u, cfg, mbt_out, primary, pkg_configs)
    }
    gen_phase_add_write_ms(@env.now() - t_write)
    emit_opaques_sidecar_store(pkg, Map([]), Map([]))
    return true
  }
  let unit_opaques : Map[String, Bool] = Map([])
  for p in parsed {
    note_named_opaques(p.ir, unit_opaques)
  }
  for k, v in unit_opaques {
    if v || !opaques.contains(k) {
      opaques.set(k, v)
    }
  }
  let unit_fws = opaque_typedef_frameworks(parsed.map(fn(p) { p.ir }))
  for n, fw in unit_fws {
    note_opaque_decl_fw(n, fw)
  }
  emit_opaques_sidecar_store(pkg, unit_opaques, unit_fws)
  // A class declared in this unit's own framework headers belongs to this
  // package, whatever a stale `known` map says. `generate -j` seeds
  // `known` from the previous generated/ tree; a class another package once
  // emitted (or a first-come tie in that scan) must not make this package
  // treat its own class as external and drop it (QuartzCore lost CALayer).
  for p in parsed {
    for c in p.ir.classes {
      if c.framework == framework {
        match cfg.external_class.get(c.name) {
          Some(other) if other != pkg => cfg.external_class.remove(c.name)
          _ => ()
        }
      }
    }
  }
  let primary_slices = slices
    .filter(fn(s) { s.target == MacOS || s.target == IOSSim })
    .map(fn(s) { s.target })
  for name in partial_functions(parsed, primary_slices) {
    cfg.weak_fns.set(name, true)
  }
  // The framework is missing from a whole SDK slice (IOSurface / Metal on
  // watchOS): no C function of it may reach the linker as an undefined
  // symbol, or every package that imports this one (AVFoundation) fails to
  // link there. Resolved at run time like weak_fns, but not guarded: calling
  // one on a platform without the framework is a programming error and
  // aborts with the symbol name (`objc2_symbol_missing`).
  if absent_somewhere {
    for p in parsed {
      for f in p.ir.functions {
        if !f.name.has_prefix("@") && !cfg.weak_fns.contains(f.name) {
          cfg.absent_fns.set(f.name, true)
        }
      }
    }
  }
  cfg.doc_links = true
  let t_emit = @env.now()
  set_avail_pkg_platforms(cfg.platforms.keys().collect())
  set_avail_presence(parsed.map(fn(p) { { target: p.target, ir: p.ir, } }))
  let un = merge_union(parsed, framework)
  // Introduced above the deployment floor: no strong link reference (dyld
  // would refuse to load the binary on the floor OS); resolved at run time
  // behind the `require_os` guard.
  for f in un.ir.functions {
    if fn_avail_req(un.ir.docs, f) is Some(r) && r.guarded() {
      cfg.weak_fns.set(f.name, true)
    }
  }
  for n in un.notes {
    println("warn: \{u.c_out}: \{n}")
  }
  let (ir, out) = match emit_union(un, u.stub, cfg, parsed[0].target) {
    Err(e) => {
      println("fail: \{u.c_out}: emit \{e}")
      return false
    }
    Ok((ir, out, notes)) => {
      for n in notes {
        println("warn: \{u.c_out}: \{n}")
      }
      (ir, out)
    }
  }
  let emit_dt = @env.now() - t_emit
  gen_phase_add_emit_ms(emit_dt)
  if emit_dt >= 200UL && gen_timing_enabled() {
    println(
      "timing emit_ms=\{emit_dt} pkg=\{pkg} mbt_bytes=\{out.mbt.length()} c_bytes=\{out.c.length()}",
    )
  }
  // Phase 2 sibling pass: Blood emission from the same union IR.
  // No-op (and no stamp interaction) unless `--blood-out` was given.
  if !emit_blood_sibling(ir, u, cfg, pkg, framework) {
    return false
  }
  for s in out.skips {
    println("warn: \{u.c_out}: \{s}")
  }
  if out.skips.length() != 0 {
    println(
      "warn: \{u.c_out}: skipped \{out.skips.length()} (translator cannot emit)",
    )
  }
  let (c_text, mbt_text) = if pkg == "Foundation" &&
    !out.mbt.contains("pub fn NSValue::value_with_point(") {
    (
      "\{out.c}\{foundation_nsgeometry_ios_c()}",
      "\{out.mbt}\{foundation_nsgeometry_ios_mbt()}",
    )
  } else {
    (out.c, out.mbt)
  }
  let handwritten = read_pkg_handwritten_mbt(pkg)
  let mbt_text = if needs_cftype_using(pkg, mbt_text, handwritten) {
    "\{mbt_text}\{CFTYPE_USING}"
  } else {
    mbt_text
  }
  let mbt_text = rewrite_error_methods(mbt_text, handwritten)
  let mbt_text = rewrite_completion_names(mbt_text, handwritten)
  let mbt_text = add_object_handles(mbt_text, handwritten, cfg.typedef_renamed)
  let mbt_text = rewrite_trailing_optionals(mbt_text)
  let mbt_text = add_labelled_forms(mbt_text, handwritten)
  let mbt_text = add_cf_receiver_methods(pkg, mbt_text, handwritten)
  let mbt_text = add_available_twins(mbt_text, handwritten)
  let mbt_text = rewrite_nsstring_returns(mbt_text, cfg)
  let mbt_text = rewrite_nsstring_params(mbt_text)
  let mbt_text = rewrite_cftype_params(mbt_text)
  let mbt_text = localize_pkg_refs(pkg, mbt_text)
  let mbt_text = apply_sdk_deprecations(mbt_text)
  let mbt_text = match cfg.unit.get("deprecated") {
    Some(m) => apply_pkg_deprecation(mbt_text, m)
    None => mbt_text
  }
  let t_write = @env.now()
  write_out(u.c_out, c_text)
  write_out(u.mbt_out, mbt_text)
  if !u.snippet_out.is_empty() {
    write_out(u.snippet_out, out.native_stub)
  }
  for name in cfg.own_emitted_classes(ir) {
    known_add(known, name, pkg)
  }
  if !skip_moon_pkg {
    sync_pkg_moon_pkg(u, cfg, mbt_text, primary, pkg_configs)
  }
  gen_phase_add_write_ms(@env.now() - t_write)
  true
}

///|
/// `--only A,B` (or `-p A`, repeatable) → package names to regenerate;
/// empty → all. `--with-deps` also regenerates their `required-crates` closure.
pub fn parse_cli_only(args : Array[String]) -> (Array[String], Bool) {
  let out : Array[String] = []
  let mut with_deps = false
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    let raw = if (arg == "--only" || arg == "-p") && i + 1 < args.length() {
      i = i + 1
      Some(args[i])
    } else if arg.has_prefix("--only=") {
      Some(arg[7:].to_owned())
    } else {
      if arg == "--with-deps" {
        with_deps = true
      }
      None
    }
    match raw {
      Some(list) =>
        for part in list.split(",") {
          let p = part.trim().to_owned()
          let p = if p.has_prefix("opraying/objc2/") {
            p[15:].to_owned()
          } else if p.has_prefix("objc2/") {
            p[6:].to_owned()
          } else {
            p
          }
          if !p.is_empty() && !out.contains(p) {
            out.push(p)
          }
        }
      None => ()
    }
    i = i + 1
  }
  (out, with_deps)
}

///|
/// `only` plus, when `with_deps`, every package reachable through
/// `required-crates` (SDK packages only).
pub fn only_closure(
  only : Array[String],
  with_deps : Bool,
  pkg_configs : Map[String, TranslationConfig],
) -> Map[String, Bool] {
  let sel : Map[String, Bool] = Map([])
  let work : Array[String] = []
  for p in only {
    work.push(p)
  }
  while work.pop() is Some(p) {
    if sel.contains(p) {
      continue
    }
    sel.set(p, true)
    if with_deps {
      match pkg_configs.get(p) {
        Some(cfg) =>
          for d in cfg.required_packages() {
            if pkg_configs.contains(d) && !sel.contains(d) {
              work.push(d)
            }
          }
        None => ()
      }
    }
  }
  sel
}

///|
/// Class names an already-generated package owns (`pub struct X` in its
/// `.generated.mbt`), so a partial run sees the same `known` map as a full
/// one without re-parsing that package's headers.
pub fn generated_owned_classes(mbt : String) -> Array[String] {
  let out : Array[String] = []
  for raw in mbt.split("\n") {
    // `pub(all) struct`: enum newtypes (`emit_enum_structs`).
    let rest = if raw.has_prefix("pub struct ") {
      Some(raw[11:].to_owned())
    } else if raw.has_prefix("pub(all) struct ") {
      Some(raw[16:].to_owned())
    } else {
      None
    }
    // `pub enum G {}`: option-group phantoms (`options:G`).
    if raw.has_prefix("pub enum ") && raw.has_suffix(" {}") {
      let g = raw[9:raw.length() - 3].to_owned()
      if !g.is_empty() && g.iter().all(is_ident_cont) {
        out.push(options_known_key(g))
      }
      continue
    }
    if rest is Some(rest) {
      let buf = StringBuilder()
      for c in rest {
        if is_ident_cont(c) {
          buf.write_char(c)
        } else {
          break
        }
      }
      let name = buf.to_string()
      if !name.is_empty() {
        out.push(name)
      }
    }
  }
  out
}

///|
/// Platforms merged by a plain `moon run Objc2Tools` (union generation).
/// The first slice wins naming ties; see `merge_slices`.
pub fn default_union_targets() -> Array[PlatformTarget] {
  [MacOS, IOSSim, TvOSSim, VisionOSSim, WatchOSSim]
}

///|
/// `--slices macos,ios-sim` → union over those; `--target X` (or
/// `--target=X`, `-t X`) → that single slice (old per-platform output);
/// neither → `default_union_targets()`. `OBJC2_TARGET` is a *build*
/// setting (scripts/prebuild.mbtx) and does not affect generation.
pub fn parse_cli_slices(
  args : Array[String],
) -> Result[Array[PlatformTarget], String] {
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    let raw = if arg == "--slices" {
      if i + 1 >= args.length() {
        return Err("--slices requires a comma-separated platform list")
      }
      Some(args[i + 1])
    } else if arg.has_prefix("--slices=") {
      Some(arg[9:].to_owned())
    } else {
      None
    }
    match raw {
      Some(list) => {
        let out : Array[PlatformTarget] = []
        for part in list.split(",") {
          let p = part.trim().to_owned()
          if p.is_empty() {
            continue
          }
          match PlatformTarget::parse(p) {
            Err(e) => return Err(e)
            Ok(t) => if !out.contains(t) { out.push(t) }
          }
        }
        if out.length() == 0 {
          return Err("--slices: empty platform list")
        }
        return Ok(out)
      }
      None => ()
    }
    i = i + 1
  }
  let has_target = args
    .iter()
    .any(fn(a) { a == "--target" || a == "-t" || a.has_prefix("--target=") })
  if has_target {
    match parse_cli_target(args, None) {
      Err(e) => Err(e)
      Ok(t) => Ok([t])
    }
  } else {
    Ok(default_union_targets())
  }
}

///|
fn cli_flag(args : Array[String], name : String) -> Bool {
  for a in args {
    if a == name {
      return true
    }
  }
  false
}

///|
fn cli_opt(args : Array[String], name : String) -> String? {
  let mut i = 1
  while i < args.length() {
    let a = args[i]
    if a == name && i + 1 < args.length() {
      return Some(args[i + 1])
    }
    if a.has_prefix("\{name}=") {
      return Some(a[name.length() + 1:].to_owned())
    }
    i = i + 1
  }
  None
}

///|
fn parse_cli_jobs(args : Array[String]) -> Int32 {
  let raw = match cli_opt(args, "--jobs") {
    Some(s) => Some(s)
    None => cli_opt(args, "-j")
  }
  match raw {
    None => 1
    Some(s) => {
      let mut v = 0
      for ch in s {
        if ch >= '0' && ch <= '9' {
          v = v * 10 + (ch.to_int() - '0'.to_int())
        } else {
          return 1
        }
      }
      if v < 1 {
        1
      } else {
        v
      }
    }
  }
}

///|
fn main {
  ir_cache_reset_stats()
  emit_stamp_reset_stats()
  let args = @env.args()
  let jobs = parse_cli_jobs(args)
  if cli_flag(args, "--readmes") {
    println("readmes \{write_package_readmes()}")
    return
  }
  if cli_flag(args, "--print-waves") {
    let mut wi = 0
    for wave in topo_pkg_waves() {
      println("wave\{wi}:\{wave.join(",")}")
      wi = wi + 1
    }
    return
  }
  match cli_opt(args, "--write-known") {
    None => ()
    Some(path) => {
      let known : Map[String, String] = Map([])
      fill_known_from_generated(known)
      write_known_file(path, known)
      let mut n = 0
      for _, _ in known {
        n = n + 1
      }
      println("wrote known \{path} entries=\{n}")
      return
    }
  }
  let skip_opaques = cli_flag(args, "--skip-opaques")
  let skip_moon_pkg = cli_flag(args, "--skip-moon-pkg")
  blood_out_dir.val = cli_opt(args, "--blood-out").unwrap_or("")
  let known_file = cli_opt(args, "--known-file")
  let targets = match parse_cli_slices(args) {
    Err(e) => die(e)
    Ok(t) => t
  }
  let (only, with_deps) = parse_cli_only(args)
  let partial = only.length() != 0
  load_opaque_table()
  load_doc_links()
  let slices : Array[Slice] = []
  let names : Array[String] = []
  for t in targets {
    names.push(t.name())
    match sdk_root_for(t.sdk_name()) {
      None => println("skip slice \{t.name()}: no \{t.sdk_name()} SDK")
      Some(sdk) => {
        let triple = t.clang_target(host_arch())
        println("slice \{t.name()} triple=\{triple} SDK=\{sdk}")
        slices.push({ target: t, sdk, triple, })
      }
    }
  }
  let label = names.join(",")
  let units = translate_units()
  if !partial &&
    !skip_opaques &&
    !skip_moon_pkg &&
    known_file is None &&
    slices.length() != 0 &&
    blood_out_dir.val.is_empty() &&
    run_stamp_try_skip(slices, units) {
    println(
      "generate slices=\{label} ok=\{units.length()} fail=0 skip=0 reused=0 ir-cache hit=0 miss=0 emit-stamp skip=\{units.length()} (run-stamp fast path)",
    )
    return
  }
  let pkg_configs : Map[String, TranslationConfig] = Map([])
  for path in list_translation_configs() {
    pkg_configs.set(package_dir(path), load_config(path))
  }
  for p in only {
    if !pkg_configs.contains(p) {
      die("--only: no package \{p} (no \{p}/translation-config.toml)")
    }
  }
  let selected = only_closure(only, with_deps, pkg_configs)
  let wave_of : Map[String, Int32] = Map([])
  for wi, wave in topo_pkg_waves() {
    for p in wave {
      wave_of.set(p, wi)
    }
  }
  let known : Map[String, String] = Map([])
  match known_file {
    Some(path) => load_known_file(path, known)
    None => ()
  }
  let opaques : Map[String, Bool] = Map([])
  // Always seed so emit-stamp skips do not drop named opaques from prior runs.
  if !skip_opaques {
    for p in opaque_file_pkgs(pkg_configs) {
      match read_utf8_file(opaques_path(p)) {
        Err(_) => ()
        Ok(existing_opaques) => seed_existing_opaques(existing_opaques, opaques)
      }
    }
  }
  let mut ok = 0
  let mut failed = 0
  let mut skipped = 0
  let mut reused = 0
  let mut emitted_any = false
  if jobs > 1 && !partial && slices.length() != 0 {
    let unit_by_pkg : Map[String, TranslateUnit] = Map([])
    let fixture_units : Array[TranslateUnit] = []
    for u in units {
      if u.sdk {
        unit_by_pkg.set(pkg_of(u), u)
      } else {
        fixture_units.push(u)
      }
    }
    for u in fixture_units {
      ignore(translate_fixture_unit(u, known, opaques))
      ok = ok + 1
    }
    for wave in topo_pkg_waves() {
      let todo : Array[(TranslateUnit, TranslationConfig)] = []
      for pkg in wave {
        let u = match unit_by_pkg.get(pkg) {
          Some(u) => u
          None => continue
        }
        let cfg = match pkg_configs.get(pkg) {
          Some(c) => c
          None => load_config(u.config)
        }
        if blood_out_dir.val.is_empty() &&
          emit_stamp_try_skip(u, slices, cfg, known) {
          if !file_exists_nonempty("\{pkg}/README.md") {
            write_package_readme(pkg)
          }
          if !skip_opaques {
            note_unit_opaques(u, slices, cfg, opaques)
          }
          if !skip_moon_pkg &&
            (emitted_any || !file_exists_nonempty("\{pkg}/moon.pkg")) {
            match read_utf8_file(u.mbt_out) {
              Ok(text) =>
                sync_pkg_moon_pkg(u, cfg, text, slices[0].target, pkg_configs)
              Err(_) => ()
            }
          }
          ok = ok + 1
        } else {
          todo.push((u, cfg))
        }
      }
      if todo.length() > 0 {
        emitted_any = true
      }
      if todo.length() == 1 {
        let (u, cfg) = todo[0]
        if translate_sdk_unit(
            u, slices, pkg_configs, known, opaques, skip_moon_pkg, wave_of,
          ) {
          write_package_readme(pkg_of(u))
          emit_stamp_store(u, slices, cfg)
          ok = ok + 1
        } else {
          failed = failed + 1
        }
      } else if todo.length() > 1 {
        ensure_doc_links_loaded()
        // Schedule heaviest packages first (LPT) so large frameworks (AppKit,
        // UIKit, Foundation) do not straggle at the end of a wave, while
        // keeping `todo` in deterministic wave order for post-wave collection.
        let fork_order = todo.copy()
        fork_order.sort_by(fn(a, b) {
          let sa = objc2_file_size(a.0.mbt_out)
          let sb = objc2_file_size(b.0.mbt_out)
          if sb > sa {
            1
          } else if sb < sa {
            -1
          } else {
            0
          }
        })
        let mut active = 0
        let mut wave_fails = 0
        for item in fork_order {
          while active >= jobs {
            let rc = objc2_wait_any()
            if rc != 0 {
              wave_fails = wave_fails + 1
            }
            active = active - 1
          }
          let (u, cfg) = item
          let pid = objc2_fork()
          if pid == 0 {
            let unit_ok = translate_sdk_unit(
              u, slices, pkg_configs, known, opaques, skip_moon_pkg, wave_of,
            )
            if unit_ok {
              write_package_readme(pkg_of(u))
              emit_stamp_store(u, slices, cfg)
              objc2_exit_now(0)
            } else {
              objc2_exit_now(1)
            }
          } else if pid > 0 {
            active = active + 1
            // fork failed: fall back to inline
          } else if translate_sdk_unit(
              u, slices, pkg_configs, known, opaques, skip_moon_pkg, wave_of,
            ) {
            write_package_readme(pkg_of(u))
            emit_stamp_store(u, slices, cfg)
          } else {
            wave_fails = wave_fails + 1
          }
        }
        while active > 0 {
          let rc = objc2_wait_any()
          if rc != 0 {
            wave_fails = wave_fails + 1
          }
          active = active - 1
        }
        failed = failed + wave_fails
        // Collect generated classes and opaques sidecars in parent (moon.pkg
        // was already synced per-package in each worker).
        for item in todo {
          let (u, cfg) = item
          let pkg = pkg_of(u)
          match read_utf8_file(u.mbt_out) {
            Ok(text) => {
              for name in generated_owned_classes(text) {
                known_add(known, name, pkg)
              }
              if !skip_opaques {
                note_unit_opaques(u, slices, cfg, opaques)
              }
              ok = ok + 1
            }
            Err(_) => ()
          }
        }
      }
    }
  } else {
    let mut known_loaded = known_file is Some(_)
    for u in units {
      if u.sdk && partial && !selected.contains(pkg_of(u)) {
        reused = reused + 1
        continue
      }
      if !u.sdk && partial {
        continue
      }
      if u.sdk {
        if slices.length() == 0 {
          println("skip SDK generate \{u.header}: no SDK for \{label}")
          skipped = skipped + 1
        } else {
          let cfg = match pkg_configs.get(pkg_of(u)) {
            Some(c) => c
            None => load_config(u.config)
          }
          if blood_out_dir.val.is_empty() &&
            emit_stamp_try_skip(u, slices, cfg, known) {
            let pkg = pkg_of(u)
            if !file_exists_nonempty("\{pkg}/README.md") {
              write_package_readme(pkg)
            }
            if !skip_opaques {
              note_unit_opaques(u, slices, cfg, opaques)
            }
            if !skip_moon_pkg &&
              (emitted_any || !file_exists_nonempty("\{pkg}/moon.pkg")) {
              match read_utf8_file(u.mbt_out) {
                Ok(text) =>
                  sync_pkg_moon_pkg(u, cfg, text, slices[0].target, pkg_configs)
                Err(_) => ()
              }
            }
            ok = ok + 1
          } else {
            if partial && !known_loaded {
              known_loaded = true
              if file_exists_nonempty("_cache/known.tsv") {
                load_known_file("_cache/known.tsv", known)
              } else {
                fill_known_from_generated(known)
              }
            }
            if translate_sdk_unit(
                u, slices, pkg_configs, known, opaques, skip_moon_pkg, wave_of,
              ) {
              emitted_any = true
              write_package_readme(pkg_of(u))
              emit_stamp_store(u, slices, cfg)
              ok = ok + 1
            } else {
              failed = failed + 1
            }
          }
        }
      } else {
        ignore(translate_fixture_unit(u, known, opaques))
        ok = ok + 1
      }
    }
  }
  if slices.length() != 0 && !skip_opaques && !(partial && !emitted_any) {
    let written = write_opaque_files(opaques, pkg_configs)
    // Owner packages' imports now cover their opaques file too.
    if !skip_moon_pkg {
      for u in units {
        if u.sdk && written.contains(pkg_of(u)) {
          match read_utf8_file(u.mbt_out) {
            Ok(text) =>
              sync_pkg_moon_pkg(
                u,
                match pkg_configs.get(pkg_of(u)) {
                  Some(c) => c
                  None => load_config(u.config)
                },
                text,
                slices[0].target,
                pkg_configs,
              )
            Err(_) => ()
          }
        }
      }
    }
    if !partial && (emitted_any || !file_exists_nonempty(OPAQUE_OWNERS_PATH)) {
      update_opaque_table(opaques, pkg_configs, wave_of)
    }
  }
  if failed == 0 &&
    !partial &&
    !skip_opaques &&
    !skip_moon_pkg &&
    known_file is None &&
    slices.length() != 0 {
    write_known_file("_cache/known.tsv", known)
    run_stamp_store(slices, units)
  }
  let (hits, misses) = ir_cache_stats()
  let stamp_skips = emit_stamp_skip_count()
  let (parse_ms, emit_ms, write_ms) = gen_phase_ms()
  let (json_read_ms, json_parse_ms, json_build_ms) = gen_json_phase_ms()
  println(
    "generate slices=\{label} ok=\{ok} fail=\{failed} skip=\{skipped} reused=\{reused} ir-cache hit=\{hits} miss=\{misses} emit-stamp skip=\{stamp_skips}",
  )
  println(
    "generate timing parse_ms=\{parse_ms} emit_ms=\{emit_ms} write_ms=\{write_ms}",
  )
  println(
    "generate ir timing read_ms=\{json_read_ms} json_parse_ms=\{json_parse_ms} hir_build_ms=\{json_build_ms}",
  )
  if failed != 0 {
    abort("generate: \{failed} unit(s) failed")
  }
}
