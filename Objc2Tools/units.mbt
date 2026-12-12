///|
/// One header → C stub + `.mbt`. SDK rows come from package
/// `translation-config.toml` (objc2: `framework-crates/<crate>/`).
pub(all) struct TranslateUnit {
  sdk : Bool
  header : String
  source : String
  config : String
  stub : String
  c_out : String
  mbt_out : String
  snippet_out : String
}

///|
fn sdk_import(framework : String, header : String) -> String {
  if framework == "IOSurface" && header == "<IOSurface/IOSurface.h>" {
    "#if __has_include(<IOSurface/IOSurface.h>)\n#import <IOSurface/IOSurface.h>\n#else\n#import <IOSurface/IOSurfaceRef.h>\n#import <IOSurface/IOSurfaceObjC.h>\n#endif\n"
  } else {
    "#import \{header}\n"
  }
}

///|
fn default_stub(pkg : String, crate_name : String) -> String {
  if pkg == "CoreFoundation" {
    "cf.generated"
  } else if pkg == "CoreVideo" {
    "cv.generated"
  } else if pkg == "IOSurface" {
    "iosurface.generated"
  } else if crate_name.has_prefix("objc2-") {
    "\{crate_name[6:].to_owned()}.generated"
  } else {
    "\{pkg}.generated"
  }
}

///|
fn sdk_unit(
  framework : String,
  clang_file : String,
  header_import : String,
  config : String,
  stub : String,
  snippet : String,
) -> TranslateUnit {
  {
    sdk: true,
    header: clang_file,
    source: sdk_import(framework, header_import),
    config,
    stub: "\{stub}.m",
    c_out: "generated/\{framework}/\{stub}.m",
    mbt_out: "generated/\{framework}/\{stub}.mbt",
    snippet_out: snippet,
  }
}

///|
fn package_dir(config_path : String) -> String {
  match config_path.split_once("/") {
    None => config_path
    Some((pkg, _)) => pkg.to_owned()
  }
}

///|
fn unit_from_package_config(config_path : String) -> TranslateUnit? {
  match load_config_file(config_path) {
    Err(_) => None
    Ok(cfg) =>
      match cfg.unit.get("framework") {
        None => None
        Some(framework) => {
          let header_import = match cfg.unit.get("import") {
            None => "<\{framework}/\{framework}.h>"
            Some(s) => s
          }
          let pkg = package_dir(config_path)
          let crate_name = match cfg.unit.get("crate") {
            None => ""
            Some(s) => s
          }
          let stub = match cfg.unit.get("stub") {
            None => default_stub(pkg, crate_name)
            Some(s) => s
          }
          let clang_file = match cfg.unit.get("clang_file") {
            None => "\{framework}.m"
            Some(s) => s
          }
          let u = sdk_unit(
            framework, clang_file, header_import, config_path, stub, "",
          )
          // `usr:os` is not a directory name: write under the package.
          if framework.has_prefix("usr:") {
            Some({
              ..u,
              c_out: "generated/\{pkg}/\{stub}.m",
              mbt_out: "generated/\{pkg}/\{stub}.mbt",
            })
          } else {
            Some(u)
          }
        }
      }
  }
}

///|
/// Clang source for `u` on one SDK slice. A unit importing the default
/// umbrella `<Fw/Fw.h>` that does not exist in that SDK (IOKit,
/// CoreTelephony, OpenGLES ship only individual headers) imports every
/// header under `Headers/` instead, minus toml `module.<name>.skipped`
/// stems / subdirectories (`module.ES2.skipped`, `module.audio.skipped`).
pub fn unit_slice_source(
  u : TranslateUnit,
  cfg : TranslationConfig,
  framework : String,
  sdk : String,
  catalyst : Bool,
) -> String {
  if u.source != sdk_import(framework, "<\{framework}/\{framework}.h>") {
    return u.source
  }
  let headers = sdk_framework_headers(sdk, framework, catalyst)
  if headers.length() == 0 {
    return u.source
  }
  framework_headers_source(framework, headers, cfg)
}

///|
fn framework_headers_source(
  framework : String,
  headers : Array[String],
  cfg : TranslationConfig,
) -> String {
  let buf = StringBuilder()
  for h in headers {
    let first = match h.split_once("/") {
      Some((d, _)) => d.to_owned()
      None => if h.has_suffix(".h") { h[:h.length() - 2].to_owned() } else { h }
    }
    if cfg.module_skipped.get(first).unwrap_or(false) {
      continue
    }
    buf.write_string("#import <\{framework}/\{h}>\n")
  }
  buf.to_string()
}

///|
fn pkg_of(u : TranslateUnit) -> String {
  package_dir(u.config)
}

///|
fn required_sdk(
  u : TranslateUnit,
  sdk_pkgs : Map[String, Bool],
) -> Array[String] {
  let out : Array[String] = []
  match load_config_file(u.config) {
    Err(_) => out
    Ok(cfg) => {
      for p in cfg.dep_packages() {
        if p != "Objc2Runtime" && p != "Objc2Encode" && sdk_pkgs.contains(p) {
          out.push(p)
        }
      }
      out
    }
  }
}

///|
/// Spine tier within satisfied dependencies so root UI/graphics kits
/// (`Foundation`, `QuartzCore`, `UniformTypeIdentifiers`, `Symbols`,
/// `AppKit`, `UIKit`) populate `known` before leaf kits (`AVKit`,
/// `MapKit`, `PhotosUI`, `WebKit`, `CoreData`, `EventKit`).
fn spine_priority(pkg : String) -> Int32 {
  match pkg {
    "CoreFoundation" | "Foundation" | "IOSurface" => 0
    "CoreGraphics"
    | "CoreText"
    | "ImageIO"
    | "QuartzCore"
    | "UniformTypeIdentifiers"
    | "Symbols"
    | "Metal" => 1
    "AppKit" | "UIKit" => 2
    _ => 3
  }
}

///|
/// Bottom-up waves like objc2 `required-crates`, prioritizing spine
/// frameworks ahead of leaf kits once their dependencies are satisfied.
/// Each inner array is a parallelizable wave.
pub fn topo_sdk_waves(
  units : Array[TranslateUnit],
) -> Array[Array[TranslateUnit]] {
  let sdk_pkgs : Map[String, Bool] = Map([])
  let req_cache : Map[String, Array[String]] = Map([])
  for u in units {
    sdk_pkgs.set(pkg_of(u), true)
  }
  let cfgs : Map[String, TranslationConfig] = Map([])
  for u in units {
    match load_config_file(u.config) {
      Ok(c) => cfgs.set(pkg_of(u), c)
      Err(_) => ()
    }
  }
  for u in units {
    let reqs = required_sdk(u, sdk_pkgs)
    for p in toml_external_packages(pkg_of(u), cfgs) {
      if sdk_pkgs.contains(p) && !reqs.contains(p) {
        reqs.push(p)
      }
    }
    if sdk_pkgs.contains("Foundation") &&
      !reqs.contains("Foundation") &&
      implicit_foundation(pkg_of(u), cfgs) {
      reqs.push("Foundation")
    }
    req_cache.set(pkg_of(u), reqs)
  }
  let placed : Map[String, Bool] = Map([])
  let waves : Array[Array[TranslateUnit]] = []
  let mut placed_n = 0
  let mut rounds = 0
  while placed_n < units.length() && rounds < units.length() + 4 {
    rounds = rounds + 1
    let mut best_tier = 99
    for u in units {
      let pkg = pkg_of(u)
      if placed.contains(pkg) {
        continue
      }
      let mut ready = true
      match req_cache.get(pkg) {
        None => ()
        Some(reqs) =>
          for r in reqs {
            if !placed.contains(r) {
              ready = false
            }
          }
      }
      if ready {
        let t = spine_priority(pkg)
        if t < best_tier {
          best_tier = t
        }
      }
    }
    if best_tier < 99 {
      let wave : Array[TranslateUnit] = []
      for u in units {
        let pkg = pkg_of(u)
        if placed.contains(pkg) || spine_priority(pkg) != best_tier {
          continue
        }
        let mut ready = true
        match req_cache.get(pkg) {
          None => ()
          Some(reqs) =>
            for r in reqs {
              if !placed.contains(r) {
                ready = false
              }
            }
        }
        if ready {
          wave.push(u)
        }
      }
      for u in wave {
        placed.set(pkg_of(u), true)
        placed_n = placed_n + 1
      }
      waves.push(wave)
    } else {
      let wave : Array[TranslateUnit] = []
      for u in units {
        let pkg = pkg_of(u)
        if !placed.contains(pkg) {
          wave.push(u)
          placed.set(pkg, true)
          placed_n = placed_n + 1
        }
      }
      if wave.length() != 0 {
        waves.push(wave)
      }
    }
  }
  waves
}

///|
fn topo_sdk(units : Array[TranslateUnit]) -> Array[TranslateUnit] {
  let out : Array[TranslateUnit] = []
  for wave in topo_sdk_waves(units) {
    for u in wave {
      out.push(u)
    }
  }
  out
}

///|
/// Package-name waves for parallel generate (`--print-waves`).
pub fn topo_pkg_waves() -> Array[Array[String]] {
  let sdk : Array[TranslateUnit] = []
  for path in list_translation_configs() {
    match unit_from_package_config(path) {
      None => ()
      Some(u) => sdk.push(u)
    }
  }
  let out : Array[Array[String]] = []
  for wave in topo_sdk_waves(sdk) {
    let names : Array[String] = []
    for u in wave {
      names.push(pkg_of(u))
    }
    out.push(names)
  }
  out
}

///|
fn is_pkg_ident_start(c : Char) -> Bool {
  (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
}

///|
fn is_pkg_ident_cont(c : Char) -> Bool {
  is_pkg_ident_start(c) || (c >= '0' && c <= '9') || c == '_' || c == '-'
}

///|
/// Scan MoonBit source text for `@<Pkg>` references (ignoring `//` comments
/// and string literals), returning unique sorted package names in `valid_pkgs`.
pub fn scan_mbt_pkg_refs(
  text : String,
  self_pkg : String,
  valid_pkgs : Map[String, Bool],
) -> Array[String] {
  let found : Map[String, Bool] = Map([])
  for raw_line in text.split("\n") {
    if !raw_line.contains("@") {
      continue
    }
    let chars = raw_line.to_owned().to_array()
    let mut i = 0
    let mut in_str = false
    while i < chars.length() {
      let c = chars[i]
      if in_str {
        if c == '\\' {
          i = i + 2
        } else {
          if c == '"' {
            in_str = false
          }
          i = i + 1
        }
      } else if c == '"' {
        in_str = true
        i = i + 1
      } else if c == '/' && i + 1 < chars.length() && chars[i + 1] == '/' {
        break
      } else if c == '@' &&
        i + 1 < chars.length() &&
        is_pkg_ident_start(chars[i + 1]) {
        let buf = StringBuilder()
        i = i + 1
        while i < chars.length() && is_pkg_ident_cont(chars[i]) {
          buf.write_char(chars[i])
          i = i + 1
        }
        let name = buf.to_string()
        if name != self_pkg && valid_pkgs.contains(name) {
          found.set(name, true)
        }
      } else {
        i = i + 1
      }
    }
  }
  let out : Array[String] = []
  for k, _ in found {
    out.push(k)
  }
  out.sort()
  out
}

///|
fn push_unique_pkg(
  out : Array[String],
  seen : Map[String, Bool],
  name : String,
) -> Unit {
  if !seen.contains(name) {
    seen.set(name, true)
    out.push(name)
  }
}

///|
/// Compute the ordered `import` package list for `<pkg>/moon.pkg` on `target`.
pub fn compute_pkg_imports(
  pkg : String,
  cfg : TranslationConfig,
  generated_mbt : String,
  handwritten_mbt : String,
  pkg_configs : Map[String, TranslationConfig],
  target : PlatformTarget,
) -> Array[String] {
  let valid_pkgs : Map[String, Bool] = Map([])
  for k, _ in pkg_configs {
    valid_pkgs.set(k, true)
  }
  if pkg_has_moon_pkg("Dispatch") {
    valid_pkgs.set("Dispatch", true)
  }
  let ref_set : Map[String, Bool] = Map([])
  let gen_refs = scan_mbt_pkg_refs(generated_mbt, pkg, valid_pkgs)
  let hw_refs = scan_mbt_pkg_refs(handwritten_mbt, pkg, valid_pkgs)
  for dep in gen_refs {
    ref_set.set(dep, true)
  }
  for dep in hw_refs {
    ref_set.set(dep, true)
  }
  let out : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  seen.set(pkg, true)
  push_unique_pkg(out, seen, "Objc2Runtime")
  for req in cfg.required_packages() {
    if req == "Objc2Runtime" || req == "Objc2Encode" || req == pkg {
      continue
    }
    let supported = match pkg_configs.get(req) {
      None => false
      Some(rcfg) => rcfg.supports_target(target)
    }
    if supported && ref_set.contains(req) {
      push_unique_pkg(out, seen, req)
    }
  }
  for dep in gen_refs {
    push_unique_pkg(out, seen, dep)
  }
  for dep in hw_refs {
    push_unique_pkg(out, seen, dep)
  }
  out
}

///|
/// Render `<pkg>/moon.pkg`, preserving leading `//` comments and handwritten
/// `"native-stub"` entries while updating `import`. No link flags: the module
/// prebuild (`scripts/prebuild.mbtx`) emits per-platform `-framework` flags as
/// `link_configs`, which moon propagates to every executable and test.
pub fn render_target_moon_pkg(
  pkg : String,
  existing_moon_pkg : String,
  default_stub_m : String,
  imports : Array[String],
  lib_refs~ : Array[String] = [],
  debug~ : Bool = false,
) -> String {
  let header_lines : Array[String] = []
  let mut native_stub_line = ""
  let mut stub_cc_flags_line = ""
  let mut allow_exp_line = ""
  let mut in_header = true
  // Handwritten `import { … } for "test"` blocks survive regeneration, and
  // their packages stay out of the main import list.
  let test_imports : Array[String] = []
  // Non-objc2 imports of the main block (`moonbitlang/core/debug` for
  // handwritten `Debug` impls) are handwritten too and survive.
  let extra_imports : Array[String] = []
  let block : Array[String] = []
  let mut in_import = false
  let native_stubs : Array[String] = []
  let mut in_native_stub = false
  for raw in existing_moon_pkg.split("\n") {
    let line = raw.to_owned()
    let trimmed = line.trim().to_owned()
    if in_native_stub {
      if trimmed.has_prefix("]") {
        in_native_stub = false
        if native_stubs.length() > 0 {
          let quoted = native_stubs.map(fn(s) { "\"\{s}\"" }).join(", ")
          native_stub_line = "\"native-stub\": [ \{quoted} ],"
        }
      } else {
        let item = trimmed.trim_end(chars=",").trim(chars="\"").to_owned()
        if !item.is_empty() {
          native_stubs.push(item)
        }
      }
      continue
    }
    if trimmed == "import {" {
      in_import = true
      block.clear()
    } else if in_import && trimmed.has_prefix("}") {
      in_import = false
      if trimmed.contains("for \"test\"") {
        for b in block {
          test_imports.push(b)
        }
      } else {
        for b in block {
          if !b.has_prefix("opraying/objc2/") &&
            !b.has_prefix("objc2/") &&
            !extra_imports.contains(b) {
            extra_imports.push(b)
          }
        }
      }
    } else if in_import {
      let name = trimmed.trim_end(chars=",").trim(chars="\"").to_owned()
      if !name.is_empty() {
        block.push(name)
      }
    }
    if in_header {
      if trimmed.has_prefix("//") {
        header_lines.push(line)
        continue
      } else if trimmed.is_empty() && header_lines.length() == 0 {
        continue
      } else {
        in_header = false
      }
    }
    if trimmed.has_prefix("\"native-stub\":") {
      if trimmed.contains("]") {
        native_stub_line = trimmed
      } else {
        in_native_stub = true
        native_stubs.clear()
      }
    } else if trimmed.has_prefix("\"stub-cc-flags\":") {
      stub_cc_flags_line = trimmed
    } else if trimmed.has_prefix("\"allow-experimental-packages\":") {
      allow_exp_line = trimmed
    }
  }
  if allow_exp_line.is_empty() &&
    extra_imports.contains("moonbitlang/core/async/io") {
    allow_exp_line = "\"allow-experimental-packages\": [ \"moonbitlang/core/async/io\" ],"
  }
  if !allow_exp_line.is_empty() && !allow_exp_line.has_suffix(",") {
    allow_exp_line = "\{allow_exp_line},"
  }
  if debug && !extra_imports.contains("moonbitlang/core/debug") {
    extra_imports.push("moonbitlang/core/debug")
  }
  if header_lines.length() == 0 {
    header_lines.push("// \{pkg}. Failures on unported crates are expected.")
  }
  if native_stub_line.is_empty() {
    native_stub_line = "\"native-stub\": [ \"\{default_stub_m}\" ],"
  }
  if !native_stub_line.has_suffix(",") {
    native_stub_line = "\{native_stub_line},"
  }
  if stub_cc_flags_line.is_empty() && pkg == "Foundation" {
    stub_cc_flags_line = "\"stub-cc-flags\": \"-O2 -DNDEBUG\","
  }
  if !stub_cc_flags_line.is_empty() && !stub_cc_flags_line.has_suffix(",") {
    stub_cc_flags_line = "\{stub_cc_flags_line},"
  }

  let buf = StringBuilder()
  for hl in header_lines {
    buf.write_string(hl)
    buf.write_char('\n')
  }
  // A package the library itself now references moves out of the
  // `for "test"` block into the main imports.
  let test_only = test_imports.filter(fn(t) {
    !lib_refs.iter().any(fn(imp) { t == "opraying/objc2/\{imp}" })
  })
  buf.write_string("\nimport {\n")
  for imp in imports {
    if !test_only.contains("opraying/objc2/\{imp}") {
      buf.write_string("  \"opraying/objc2/\{imp}\",\n")
    }
  }
  for imp in extra_imports {
    buf.write_string("  \"\{imp}\",\n")
  }
  buf.write_string("}\n")
  if test_only.length() > 0 {
    buf.write_string("\nimport {\n")
    for t in test_only {
      buf.write_string("  \"\{t}\",\n")
    }
    buf.write_string("} for \"test\"\n")
  }
  // Generated forwarders call `#deprecated` (Apple SDK) bindings of the
  // same package; consumers still get the warning.
  // moon requires an explicit package kind when `link` is configured.
  if !stub_cc_flags_line.is_empty() {
    buf.write_string("\npkgtype(kind: \"library\")\n")
  }
  buf.write_string(
    "\nsupported_targets = \"native\"\n\nwarnings = \"-deprecated\"\n\noptions(\n",
  )
  if !allow_exp_line.is_empty() {
    buf.write_string("  \{allow_exp_line}\n")
  }
  buf.write_string("  \{native_stub_line}\n")
  if !stub_cc_flags_line.is_empty() {
    buf.write_string("  link: {\n")
    buf.write_string("    \"native\": {\n")
    buf.write_string("      \{stub_cc_flags_line}\n")
    buf.write_string("    },\n")
    buf.write_string("  },\n")
  }
  buf.write_string(")\n")
  buf.to_string()
}

///|
/// On iOS / visionOS / tvOS / Mac Catalyst, `NSGeometry.h` is omitted from
/// `Foundation.framework` (`valueWithPoint:` / `pointValue` live on macOS
/// `NSGeometry.h`, whereas UIKit defines `valueWithCGPoint:` in `UIGeometry`).
/// Bridge those 6 `NSValue` methods via `valueWithBytes:objCType:` and
/// `getValue:size:` so `Foundation/nsgeometry.mbt` works standalone without
/// linking `UIKit`.
pub fn foundation_nsgeometry_ios_c() -> String {
  let s =
    #|
    #|MOONBIT_FFI_EXPORT void *objc2_ios_NSValue_valueWithPoint(double x, double y) {
    #|  double v[2] = { x, y };
    #|  OBJC2_TRY
    #|  id r = ((id (*)(id, SEL, const void *, const char *))objc_msgSend)(
    #|    objc_getClass("NSValue"),
    #|    sel_registerName("valueWithBytes:objCType:"),
    #|    (const void *)v,
    #|    "{CGPoint=dd}"
    #|  );
    #|  return objc2_wrap_returned((void *)r, OBJC2_FAMILY_OTHER);
    #|  OBJC2_END_CATCH_RET(0)
    #|}
    #|
    #|MOONBIT_FFI_EXPORT double objc2_ios_NSValue_pointValue(void *self) {
    #|  double v[2] = { 0.0, 0.0 };
    #|  OBJC2_TRY
    #|  ((void (*)(id, SEL, void *, uintptr_t))objc_msgSend)(
    #|    (id)objc2_unwrap(self),
    #|    sel_registerName("getValue:size:"),
    #|    (void *)v,
    #|    (uintptr_t)sizeof(v)
    #|  );
    #|  objc2_set_lane_f64(1, v[1]);
    #|  return v[0];
    #|  OBJC2_END_CATCH_RET(0.0)
    #|}
    #|
    #|MOONBIT_FFI_EXPORT void *objc2_ios_NSValue_valueWithSize(double w, double h) {
    #|  double v[2] = { w, h };
    #|  OBJC2_TRY
    #|  id r = ((id (*)(id, SEL, const void *, const char *))objc_msgSend)(
    #|    objc_getClass("NSValue"),
    #|    sel_registerName("valueWithBytes:objCType:"),
    #|    (const void *)v,
    #|    "{CGSize=dd}"
    #|  );
    #|  return objc2_wrap_returned((void *)r, OBJC2_FAMILY_OTHER);
    #|  OBJC2_END_CATCH_RET(0)
    #|}
    #|
    #|MOONBIT_FFI_EXPORT double objc2_ios_NSValue_sizeValue(void *self) {
    #|  double v[2] = { 0.0, 0.0 };
    #|  OBJC2_TRY
    #|  ((void (*)(id, SEL, void *, uintptr_t))objc_msgSend)(
    #|    (id)objc2_unwrap(self),
    #|    sel_registerName("getValue:size:"),
    #|    (void *)v,
    #|    (uintptr_t)sizeof(v)
    #|  );
    #|  objc2_set_lane_f64(1, v[1]);
    #|  return v[0];
    #|  OBJC2_END_CATCH_RET(0.0)
    #|}
    #|
    #|MOONBIT_FFI_EXPORT void *objc2_ios_NSValue_valueWithRect(double x, double y, double w, double h) {
    #|  double v[4] = { x, y, w, h };
    #|  OBJC2_TRY
    #|  id r = ((id (*)(id, SEL, const void *, const char *))objc_msgSend)(
    #|    objc_getClass("NSValue"),
    #|    sel_registerName("valueWithBytes:objCType:"),
    #|    (const void *)v,
    #|    "{CGRect={CGPoint=dd}{CGSize=dd}}"
    #|  );
    #|  return objc2_wrap_returned((void *)r, OBJC2_FAMILY_OTHER);
    #|  OBJC2_END_CATCH_RET(0)
    #|}
    #|
    #|MOONBIT_FFI_EXPORT double objc2_ios_NSValue_rectValue(void *self) {
    #|  double v[4] = { 0.0, 0.0, 0.0, 0.0 };
    #|  OBJC2_TRY
    #|  ((void (*)(id, SEL, void *, uintptr_t))objc_msgSend)(
    #|    (id)objc2_unwrap(self),
    #|    sel_registerName("getValue:size:"),
    #|    (void *)v,
    #|    (uintptr_t)sizeof(v)
    #|  );
    #|  objc2_set_lane_f64(1, v[1]);
    #|  objc2_set_lane_f64(2, v[2]);
    #|  objc2_set_lane_f64(3, v[3]);
    #|  return v[0];
    #|  OBJC2_END_CATCH_RET(0.0)
    #|}
    #|
  s
}

///|
pub fn foundation_nsgeometry_ios_mbt() -> String {
  let s =
    #|
    #|///|
    #|extern "C" fn objc2_ios_nsvalue_value_with_point(x : Double, y : Double) -> NullableObject = "objc2_ios_NSValue_valueWithPoint"
    #|
    #|///|
    #|pub fn NSValue::value_with_point(x : Double, y : Double) -> NSValue? {
    #|  NSValue::adopt(objc2_ios_nsvalue_value_with_point(x, y))
    #|}
    #|
    #|///|
    #|#borrow(obj)
    #|extern "C" fn objc2_ios_nsvalue_point_value(obj : Object) -> Double = "objc2_ios_NSValue_pointValue"
    #|
    #|///|
    #|pub fn NSValue::point_value(self : NSValue) -> (Double, Double) {
    #|  let f0 = objc2_ios_nsvalue_point_value(self.as_object())
    #|  (f0, @Objc2Runtime.lane_f64(1))
    #|}
    #|
    #|///|
    #|extern "C" fn objc2_ios_nsvalue_value_with_size(w : Double, h : Double) -> NullableObject = "objc2_ios_NSValue_valueWithSize"
    #|
    #|///|
    #|pub fn NSValue::value_with_size(w : Double, h : Double) -> NSValue? {
    #|  NSValue::adopt(objc2_ios_nsvalue_value_with_size(w, h))
    #|}
    #|
    #|///|
    #|#borrow(obj)
    #|extern "C" fn objc2_ios_nsvalue_size_value(obj : Object) -> Double = "objc2_ios_NSValue_sizeValue"
    #|
    #|///|
    #|pub fn NSValue::size_value(self : NSValue) -> (Double, Double) {
    #|  let f0 = objc2_ios_nsvalue_size_value(self.as_object())
    #|  (f0, @Objc2Runtime.lane_f64(1))
    #|}
    #|
    #|///|
    #|extern "C" fn objc2_ios_nsvalue_value_with_rect(x : Double, y : Double, w : Double, h : Double) -> NullableObject = "objc2_ios_NSValue_valueWithRect"
    #|
    #|///|
    #|pub fn NSValue::value_with_rect(x : Double, y : Double, w : Double, h : Double) -> NSValue? {
    #|  NSValue::adopt(objc2_ios_nsvalue_value_with_rect(x, y, w, h))
    #|}
    #|
    #|///|
    #|#borrow(obj)
    #|extern "C" fn objc2_ios_nsvalue_rect_value(obj : Object) -> Double = "objc2_ios_NSValue_rectValue"
    #|
    #|///|
    #|pub fn NSValue::rect_value(self : NSValue) -> (Double, Double, Double, Double) {
    #|  let f0 = objc2_ios_nsvalue_rect_value(self.as_object())
    #|  (f0, @Objc2Runtime.lane_f64(1), @Objc2Runtime.lane_f64(2), @Objc2Runtime.lane_f64(3))
    #|}
    #|
  s
}

///|
/// Minimal UIKit class shells emitted when generating for a non-UIKit target
/// (`--target macos`) so `UIKit/uikit.mbt` and `UIKit/ui_kit_test.mbt` keep
/// compiling cleanly on macOS.
pub fn uikit_unsupported_stub_mbt() -> String {
  let cfg = TranslationConfig::empty()
  cfg.add_external("NSObject", "Foundation")
  let classes : Array[ClassIr] = [
    {
      name: "UIColor",
      super_name: Some("NSObject"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UIFont",
      super_name: Some("NSObject"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UIImage",
      super_name: Some("NSObject"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UIDevice",
      super_name: Some("NSObject"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UIResponder",
      super_name: Some("NSObject"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UIView",
      super_name: Some("UIResponder"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UILabel",
      super_name: Some("UIView"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UITextField",
      super_name: Some("UIView"),
      framework: "UIKit",
      methods: [],
    },
    {
      name: "UITextView",
      super_name: Some("UIView"),
      framework: "UIKit",
      methods: [],
    },
  ]
  let ir : HeaderIr = { classes, functions: [], constants: [], docs: Map([]), }
  let names : Map[String, Bool] = Map([])
  names.set("NSObject", true)
  for c in classes {
    names.set(c.name, true)
  }
  let buf = StringBuilder()
  buf.write_string("// Generated by objc2 translator. Do not edit.\n")
  buf.write_string("// UIKit stub shells (target does not ship UIKit SDK).\n\n")
  let mut i = 0
  for c in classes {
    if i > 0 {
      buf.write_char('\n')
    }
    buf.write_string(
      emit_class_type(c, names, ir, ir, cfg, Map([]), conformance_map(ir)),
    )
    i = i + 1
  }
  buf.to_string()
}

///|
/// Fixtures always; SDK rows from `*/translation-config.toml`,
/// ordered by `required-crates`.
pub fn translate_units() -> Array[TranslateUnit] {
  let units : Array[TranslateUnit] = [
    {
      sdk: false,
      header: "Objc2Tools/testdata/Tiny.h",
      source: "",
      config: "",
      stub: "tiny.generated.c",
      c_out: "Objc2Tools/testdata/tiny.generated.c",
      mbt_out: "Objc2Tools/testdata/tiny.generated.mbt",
      snippet_out: "Objc2Tools/testdata/tiny.moon.pkg.snippet",
    },
    {
      sdk: false,
      header: "Objc2Tools/testdata/Tiny.h",
      source: "",
      config: "Objc2Tools/testdata/tiny.skip-foo.toml",
      stub: "tiny.generated.c",
      c_out: "Objc2Tools/testdata/tiny.skip-foo.generated.c",
      mbt_out: "Objc2Tools/testdata/tiny.skip-foo.generated.mbt",
      snippet_out: "",
    },
  ]
  let sdk : Array[TranslateUnit] = []
  for path in list_translation_configs() {
    match unit_from_package_config(path) {
      None => ()
      Some(u) => sdk.push(u)
    }
  }
  for u in topo_sdk(sdk) {
    units.push(u)
  }
  units
}

///|
/// Generated `.mbt` names bare `CFType` for CF-style handles. Packages get
/// it through `pub using` (CoreFoundation, or a handwritten `using.mbt`);
/// when neither exists, generation appends this re-export of the runtime's.
pub const CFTYPE_USING : String = "\n///|\n/// Generated code uses `CFType` (see Objc2Tools `needs_cftype_using`).\npub using @Objc2Runtime { type CFType }\n"

///|
/// `true` when `generated_mbt` uses a bare `CFType` and neither the
/// package itself (CoreFoundation) nor its handwritten code brings one in.
pub fn needs_cftype_using(
  pkg : String,
  generated_mbt : String,
  handwritten_mbt : String,
) -> Bool {
  if pkg == "CoreFoundation" || handwritten_mbt.contains("type CFType") {
    return false
  }
  for raw in generated_mbt.split("\n") {
    let line = raw.trim().to_owned()
    if line.has_prefix("//") {
      continue
    }
    let chars = line.to_array()
    let word = "CFType".to_array()
    let mut i = 0
    while i + word.length() <= chars.length() {
      let mut hit = true
      for j in 0..<word.length() {
        if chars[i + j] != word[j] {
          hit = false
          break
        }
      }
      if hit {
        let before_ok = i == 0 ||
          (chars[i - 1] != '.' && !is_ident_cont(chars[i - 1]))
        let after = i + word.length()
        let after_ok = after >= chars.length() || !is_ident_cont(chars[after])
        if before_ok && after_ok {
          return true
        }
      }
      i = i + 1
    }
  }
  false
}
