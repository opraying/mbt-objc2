///|
/// Clang type as spelling plus Apple `@encode` string. Nullability is
/// `None` when clang reports invalid/unspecified (primitives, etc.).
#derive(Eq)
pub struct TypeIr {
  spelling : String
  encode : String
  nullability : String?
}

///|
#derive(Eq)
pub struct ArgIr {
  name : String
  ty : TypeIr
}

///|
#derive(Eq)
pub struct MethodIr {
  class_method : Bool
  selector : String
  return_ty : TypeIr
  args : Array[ArgIr]
}

///|
/// C function (CoreFoundation `CFRetain`, etc.). Not an ObjC method.
#derive(Eq)
pub struct FnIr {
  name : String
  framework : String
  return_ty : TypeIr
  args : Array[ArgIr]
  returns_retained : Bool
  returns_not_retained : Bool
}

///|
#derive(Eq)
pub struct ClassIr {
  name : String
  super_name : String?
  framework : String
  methods : Array[MethodIr]
}

///|
/// Clang enum constant (`NS_OPTIONS` / `enum { kFoo = 1 }`) or an
/// object-like integer `#define`. Alias / function-like / float macros
/// stay out.
#derive(Eq)
pub struct ConstIr {
  name : String
  value : Int64
  framework : String
  /// `@encode` letter of an enum constant's integer type (`Q`, `I`, `q`,
  /// …); `""` for `#define`s (published as `Int64`).
  encode : String
  /// Enum typedef / tag (`NSWindowStyleMask`). Empty for anonymous enums
  /// and `#define`s.
  group : String
  /// Clang `flag_enum` (`NS_OPTIONS` / `CF_OPTIONS`). Published as
  /// `Bitflags[group]` instead of a bare integer.
  options : Bool
  /// String (`encode` "*", `#define K "Name"`) or floating (`"d"`,
  /// header `static const CGFloat`) value; `""` for integers.
  text : String
}

///|
/// Clang extract. Classes include `@interface`, `@protocol` (no super),
/// and `@category` methods merged onto the owner. Enum constants and
/// integer `#define`s are `constants`. No typedefs or Blocks-as-types —
/// see `TRANSLATOR.md`.
#derive(Eq)
pub struct HeaderIr {
  classes : Array[ClassIr]
  functions : Array[FnIr]
  constants : Array[ConstIr]
  /// Cleaned Apple doc comments (`doc.mbt`) by item: `class:<Name>`,
  /// `method:<Class> -<sel>` / `method:<Class> +<sel>`, `fn:<Name>`,
  /// `const:<Name>` (enum constants and `@sym:` extern constants).
  docs : Map[String, String]
}

///|
pub extend TypeIr with Eq::{equal, not_equal}

///|
pub extend ArgIr with Eq::{equal, not_equal}

///|
pub extend MethodIr with Eq::{equal, not_equal}

///|
pub extend FnIr with Eq::{equal, not_equal}

///|
pub extend ClassIr with Eq::{equal, not_equal}

///|
pub extend ConstIr with Eq::{equal, not_equal}

///|
pub extend HeaderIr with Eq::{equal, not_equal}

///|
#borrow(filename, source)
extern "C" fn objc2_clang_ir_json(filename : String, source : String) -> String = "objc2_clang_ir_json"

///|
#borrow(filename, source, sdk_root, target_triple, extra_flags)
extern "C" fn objc2_clang_ir_json_with_target(
  filename : String,
  source : String,
  sdk_root : String,
  target_triple : String,
  catalyst : Int32,
  extra_flags : String,
) -> String = "objc2_clang_ir_json_with_target"

///|
#borrow(filename, source, sdk_root, target_triple, extra_flags, target_fw)
extern "C" fn objc2_clang_ir_json_with_target_fw(
  filename : String,
  source : String,
  sdk_root : String,
  target_triple : String,
  catalyst : Int32,
  extra_flags : String,
  target_fw : String,
) -> String = "objc2_clang_ir_json_with_target_fw"

///|
extern "C" fn objc2_host_arch() -> String = "objc2_host_arch"

///|
extern "C" fn objc2_sdk_root() -> String = "objc2_sdk_root"

///|
#borrow(sdk_name)
extern "C" fn objc2_sdk_root_for(sdk_name : String) -> String = "objc2_sdk_root_for"

///|
#borrow(sdk_root)
extern "C" fn objc2_sdk_dev_frameworks_dir(sdk_root : String) -> String = "objc2_sdk_dev_frameworks_dir"

///|
#borrow(sdk_root, framework)
extern "C" fn objc2_sdk_framework_link_kind(
  sdk_root : String,
  framework : String,
  catalyst : Int32,
) -> Int32 = "objc2_sdk_framework_link_kind"

///|
#borrow(dir)
extern "C" fn objc2_read_pkg_handwritten_mbt(dir : String) -> String = "objc2_read_pkg_handwritten_mbt"

///|
extern "C" fn objc2_list_translation_configs() -> String = "objc2_list_translation_configs"

///|
#borrow(dir)
extern "C" fn objc2_pkg_has_moon_pkg(dir : String) -> Int32 = "objc2_pkg_has_moon_pkg"

///|
#borrow(dir)
extern "C" fn objc2_pkg_has_test_mbt(dir : String) -> Int32 = "objc2_pkg_has_test_mbt"

///|
/// Package dirs in cwd that contain `translation-config.toml`, sorted.
pub fn list_translation_configs() -> Array[String] {
  let raw = objc2_list_translation_configs()
  let out : Array[String] = []
  if raw.is_empty() {
    return out
  }
  for p in raw.split("\n") {
    let path = p.to_owned()
    if !path.is_empty() {
      out.push(path)
    }
  }
  out
}

///|
pub fn pkg_has_moon_pkg(dir : String) -> Bool {
  objc2_pkg_has_moon_pkg(dir) != 0
}

///|
pub fn pkg_has_test_mbt(dir : String) -> Bool {
  objc2_pkg_has_test_mbt(dir) != 0
}

///|
/// Xcode / Command Line Tools SDK (`SDKROOT`, `OBJC2_SDKROOT`, or `xcrun`).
/// Empty on Cloud (no Apple SDK).
pub fn sdk_root() -> String? {
  let s = objc2_sdk_root()
  if s.is_empty() {
    None
  } else {
    Some(s)
  }
}

///|
/// Host CPU architecture reported to Clang (`"arm64"` or `"x86_64"`).
pub fn host_arch() -> String {
  objc2_host_arch()
}

///|
/// Resolve an Apple SDK path by `xcrun` SDK name (`macosx`, `iphoneos`,
/// `iphonesimulator`, `xros`, `xrsimulator`, `appletvos`, `appletvsimulator`).
pub fn sdk_root_for(sdk_name : String) -> String? {
  let s = objc2_sdk_root_for(sdk_name)
  if s.is_empty() {
    None
  } else {
    Some(s)
  }
}

///|
/// Resolve `<Platform>/Developer/Library/Frameworks` next to `sdk_root`
/// (used for `XCTest` / `XCUIAutomation`).
pub fn sdk_dev_frameworks_dir(sdk_root : String) -> String? {
  let s = objc2_sdk_dev_frameworks_dir(sdk_root)
  if s.is_empty() {
    None
  } else {
    Some(s)
  }
}

///|
#borrow(sdk_root, framework)
extern "C" fn objc2_framework_headers(
  sdk_root : String,
  framework : String,
  catalyst : Int32,
) -> String = "objc2_framework_headers"

///|
/// Every header under `<framework>.framework/Headers` (relative, sorted)
/// when the framework has **no** umbrella `<Fw/Fw.h>`; empty otherwise.
pub fn sdk_framework_headers(
  sdk_root : String,
  framework : String,
  catalyst : Bool,
) -> Array[String] {
  let raw = objc2_framework_headers(
    sdk_root,
    framework,
    if catalyst {
      1
    } else {
      0
    },
  )
  let out : Array[String] = []
  for line in raw.split("\n") {
    if !line.is_empty() {
      out.push(line.to_owned())
    }
  }
  out
}

///|
/// Linkability kind of `<framework>.framework` in `sdk_root`:
/// `0` = absent or header-only, `1` = system framework,
/// `2` = developer framework (`XCTest`), `3` = Mac Catalyst `iOSSupport`.
pub fn sdk_framework_link_kind(
  sdk_root : String,
  framework : String,
  catalyst : Bool,
) -> Int32 {
  objc2_sdk_framework_link_kind(
    sdk_root,
    framework,
    if catalyst {
      1
    } else {
      0
    },
  )
}

///|
/// Concatenate all non-generated `*.mbt` files in `dir/`.
pub fn read_pkg_handwritten_mbt(dir : String) -> String {
  objc2_read_pkg_handwritten_mbt(dir)
}

///|
#borrow(path)
extern "C" fn objc2_read_utf8_file(path : String) -> String = "objc2_read_utf8_file"

///|
#borrow(path)
extern "C" fn objc2_file_exists_nonempty(path : String) -> Int32 = "objc2_file_exists_nonempty"

///|
#borrow(path)
extern "C" fn objc2_file_fnv1a(path : String) -> String = "objc2_file_fnv1a"

///|
#borrow(path)
extern "C" fn objc2_file_size(path : String) -> Int64 = "objc2_file_size"

///|
pub fn file_exists_nonempty(path : String) -> Bool {
  objc2_file_exists_nonempty(path) != 0
}

///|
#borrow(path, contents)
extern "C" fn objc2_write_utf8_file(path : String, contents : String) -> Int32 = "objc2_write_utf8_file"

///|
#borrow(link_path, target)
extern "C" fn objc2_ensure_symlink(
  link_path : String,
  target : String,
) -> Int32 = "objc2_ensure_symlink"

///|
/// Read a UTF-8 file from the module root (translator tests' cwd).
pub fn read_utf8_file(path : String) -> Result[String, String] {
  let s = objc2_read_utf8_file(path)
  if s.is_empty() {
    Err("cannot read \{path}")
  } else {
    Ok(s)
  }
}

///|
/// Write a UTF-8 file (overwrite) from the module root.
pub fn write_utf8_file(
  path : String,
  contents : String,
) -> Result[Unit, String] {
  if objc2_write_utf8_file(path, contents) != 0 {
    Err("cannot write \{path}")
  } else {
    Ok(())
  }
}

///|
/// Ensure `link_path` is a symlink pointing to `target` (replacing a regular
/// file or mismatched symlink).
fn ensure_symlink(link_path : String, target : String) -> Result[Unit, String] {
  if objc2_ensure_symlink(link_path, target) != 0 {
    Err("cannot symlink \{link_path} -> \{target}")
  } else {
    Ok(())
  }
}

///|
/// Parse an ObjC header (contents, or a path if `source` is empty) via libclang.
pub fn parse_header(
  filename : String,
  source : String,
) -> Result[HeaderIr, String] {
  parse_header_with_target(filename, source, "", "", false, [])
}

///|
/// Parse an ObjC header against a specific Apple SDK and Clang `-target` triple.
/// Hits `_cache/clang-ir/` when enabled (see `ir_cache.mbt`).
pub fn parse_header_with_target(
  filename : String,
  source : String,
  sdk_root : String,
  target_triple : String,
  catalyst : Bool,
  extra_flags : Array[String],
  target_fw~ : String = "",
) -> Result[HeaderIr, String] {
  let joined = StringBuilder()
  let mut i = 0
  for f in extra_flags {
    if i > 0 {
      joined.write_char('\n')
    }
    joined.write_string(f)
    i = i + 1
  }
  let flags = joined.to_string()
  // A file parse (empty `source`) keys on the file's contents so editing a
  // fixture header invalidates its cached IR.
  let key_source = if source.is_empty() {
    match read_utf8_file(filename) {
      Ok(text) => text
      Err(_) => source
    }
  } else {
    source
  }
  let cache_path = ir_cache_path(
    filename,
    key_source,
    sdk_root,
    target_triple,
    catalyst,
    flags,
    target_fw~,
  )
  let t0 = @env.now()
  match ir_cache_load_hir(cache_path) {
    Some(cached) => {
      let t_hir = @env.now()
      match HeaderIr::from_hir_bytes(cached) {
        Ok(ir) => {
          ir_cache_note_hit(cache_path)
          gen_phase_add_json_build_ms(@env.now() - t_hir)
          gen_phase_add_parse_ms(@env.now() - t0)
          return Ok(ir)
        }
        Err(e) => ir_cache_log("ir-cache stale \{cache_path}: \{e}")
      }
    }
    None => ()
  }
  let json = if sdk_root.is_empty() &&
    target_triple.is_empty() &&
    !catalyst &&
    flags.is_empty() &&
    target_fw.is_empty() {
    objc2_clang_ir_json(filename, source)
  } else if target_fw.is_empty() {
    objc2_clang_ir_json_with_target(
      filename,
      source,
      sdk_root,
      target_triple,
      if catalyst {
        1
      } else {
        0
      },
      flags,
    )
  } else {
    objc2_clang_ir_json_with_target_fw(
      filename,
      source,
      sdk_root,
      target_triple,
      if catalyst {
        1
      } else {
        0
      },
      flags,
      target_fw,
    )
  }
  match HeaderIr::from_json_text(json) {
    Err(e) => {
      gen_phase_add_parse_ms(@env.now() - t0)
      Err(e)
    }
    Ok(ir) => {
      ir_cache_note_miss(cache_path)
      ir_cache_store_hir(cache_path, ir)
      gen_phase_add_parse_ms(@env.now() - t0)
      Ok(ir)
    }
  }
}

///|
/// Parse a header on disk. `LIBCLANG_PATH` must point at libclang.
pub fn parse_header_file(path : String) -> Result[HeaderIr, String] {
  parse_header(path, "")
}

///|
/// Raw JSON from libclang (includes `error` on failure).
pub fn ir_json(filename : String, source : String) -> String {
  objc2_clang_ir_json(filename, source)
}

///|
pub fn HeaderIr::from_json_text(text : String) -> Result[HeaderIr, String] {
  let t_parse = @env.now()
  let json = @json.parse(text) catch { err => return Err(err.to_string()) }
  gen_phase_add_json_parse_ms(@env.now() - t_parse)
  let t_build = @env.now()
  let result = match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) =>
      match obj.get("error") {
        Some(String(msg)) => Err(msg)
        Some(_) => Err("error field is not a string")
        None => classes_from_object(obj)
      }
  }
  gen_phase_add_json_build_ms(@env.now() - t_build)
  result
}

///|
fn json_object(json : Json) -> Result[Map[String, Json], String] {
  match json {
    Object(m) => Ok(m)
    _ => Err("expected object")
  }
}

///|
fn json_array(json : Json) -> Result[Array[Json], String] {
  match json {
    Array(a) => Ok(a)
    _ => Err("expected array")
  }
}

///|
fn req(obj : Map[String, Json], key : String) -> Result[Json, String] {
  match obj.get(key) {
    Some(v) => Ok(v)
    None => Err("missing \{key}")
  }
}

///|
fn req_string(obj : Map[String, Json], key : String) -> Result[String, String] {
  match req(obj, key) {
    Err(e) => Err(e)
    Ok(String(s)) => Ok(s)
    Ok(_) => Err("\{key} is not a string")
  }
}

///|
fn classes_from_object(obj : Map[String, Json]) -> Result[HeaderIr, String] {
  match req(obj, "classes") {
    Err(e) => Err(e)
    Ok(j) =>
      match json_array(j) {
        Err(e) => Err(e)
        Ok(cs) => {
          let classes : Array[ClassIr] = []
          for c in cs {
            match class_from_json(c) {
              Err(e) => return Err(e)
              Ok(cls) => classes.push(cls)
            }
          }
          let functions = match functions_from_object(obj) {
            Err(e) => return Err(e)
            Ok(fs) => fs
          }
          let constants = match constants_from_object(obj) {
            Err(e) => return Err(e)
            Ok(cs) => cs
          }
          Ok({ classes, functions, constants, docs: docs_from_object(obj), })
        }
      }
  }
}

///|
fn parse_i64_text(s : String) -> Result[Int64, String] {
  let chars = s.to_array()
  if chars.length() == 0 {
    return Err("empty int")
  }
  let mut i = 0
  let mut neg = false
  if chars[0] == '-' {
    neg = true
    i = 1
    if chars.length() == 1 {
      return Err("bad int")
    }
  }
  let mut n : Int64 = 0L
  while i < chars.length() {
    let c = chars[i]
    if c < '0' || c > '9' {
      return Err("bad int \{s}")
    }
    n = n * 10L + (c.to_int() - 48).to_int64()
    i = i + 1
  }
  if neg {
    Ok(0L - n)
  } else {
    Ok(n)
  }
}

///|
fn constants_from_object(
  obj : Map[String, Json],
) -> Result[Array[ConstIr], String] {
  match obj.get("constants") {
    None => Ok([])
    Some(j) =>
      match json_array(j) {
        Err(e) => Err(e)
        Ok(cs) => {
          let constants : Array[ConstIr] = []
          for c in cs {
            match const_from_json(c) {
              Err(e) => return Err(e)
              Ok(k) => constants.push(k)
            }
          }
          Ok(constants)
        }
      }
  }
}

///|
fn const_from_json(json : Json) -> Result[ConstIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let name = match req_string(obj, "name") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let value = match req_string(obj, "value") {
        Err(e) => return Err(e)
        Ok(s) =>
          match parse_i64_text(s) {
            Err(e) => return Err(e)
            Ok(n) => n
          }
      }
      let framework = match obj.get("framework") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad framework")
      }
      let encode = match obj.get("encode") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad const encode")
      }
      let group = match obj.get("group") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad const group")
      }
      let options = match obj.get("options") {
        None | Some(Null) => false
        Some(True) => true
        Some(False) => false
        Some(_) => return Err("bad const options")
      }
      let text = match obj.get("text") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad const text")
      }
      Ok({ name, value, framework, encode, group, options, text, })
    }
  }
}

///|
fn functions_from_object(
  obj : Map[String, Json],
) -> Result[Array[FnIr], String] {
  match obj.get("functions") {
    None => Ok([])
    Some(j) =>
      match json_array(j) {
        Err(e) => Err(e)
        Ok(fs) => {
          let functions : Array[FnIr] = []
          for f in fs {
            match function_from_json(f) {
              Err(e) => return Err(e)
              Ok(fn_) => functions.push(fn_)
            }
          }
          Ok(functions)
        }
      }
  }
}

///|
fn function_from_json(json : Json) -> Result[FnIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let name = match req_string(obj, "name") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let return_ty = match req(obj, "return") {
        Err(e) => return Err(e)
        Ok(j) =>
          match type_from_json(j) {
            Err(e) => return Err(e)
            Ok(t) => result_type(t)
          }
      }
      let args_j = match req(obj, "args") {
        Err(e) => return Err(e)
        Ok(j) => j
      }
      let raw_args = match json_array(args_j) {
        Err(e) => return Err(e)
        Ok(a) => a
      }
      let args : Array[ArgIr] = []
      for a in raw_args {
        match arg_from_json(a) {
          Err(e) => return Err(e)
          Ok(arg) => args.push(arg)
        }
      }
      let framework = match obj.get("framework") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad framework")
      }
      let returns_retained = match obj.get("returns_retained") {
        None | Some(Null) | Some(False) => false
        Some(True) => true
        Some(_) => return Err("bad returns_retained")
      }
      let returns_not_retained = match obj.get("returns_not_retained") {
        None | Some(Null) | Some(False) => false
        Some(True) => true
        Some(_) => return Err("bad returns_not_retained")
      }
      Ok({
        name,
        framework,
        return_ty,
        args,
        returns_retained,
        returns_not_retained,
      })
    }
  }
}

///|
fn class_from_json(json : Json) -> Result[ClassIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let name = match req_string(obj, "name") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let super_name = match obj.get("super") {
        None | Some(Null) => None
        Some(String(s)) => Some(s)
        Some(_) => return Err("bad super")
      }
      let framework = match obj.get("framework") {
        None | Some(Null) => ""
        Some(String(s)) => s
        Some(_) => return Err("bad framework")
      }
      let methods_j = match req(obj, "methods") {
        Err(e) => return Err(e)
        Ok(j) => j
      }
      let ms = match json_array(methods_j) {
        Err(e) => return Err(e)
        Ok(a) => a
      }
      let methods : Array[MethodIr] = []
      for m in ms {
        match method_from_json(m) {
          Err(e) => return Err(e)
          Ok(meth) => methods.push(meth)
        }
      }
      Ok({ name, super_name, framework, methods, })
    }
  }
}

///|
fn method_from_json(json : Json) -> Result[MethodIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let kind = match req_string(obj, "kind") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let class_method = match kind {
        "class" => true
        "instance" => false
        _ => return Err("bad method kind")
      }
      let selector = match req_string(obj, "selector") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let return_ty = match req(obj, "return") {
        Err(e) => return Err(e)
        Ok(j) =>
          match type_from_json(j) {
            Err(e) => return Err(e)
            Ok(t) => result_type(t)
          }
      }
      let args_j = match req(obj, "args") {
        Err(e) => return Err(e)
        Ok(j) => j
      }
      let raw_args = match json_array(args_j) {
        Err(e) => return Err(e)
        Ok(a) => a
      }
      let args : Array[ArgIr] = []
      for a in raw_args {
        match arg_from_json(a) {
          Err(e) => return Err(e)
          Ok(arg) => args.push(arg)
        }
      }
      Ok({ class_method, selector, return_ty, args, })
    }
  }
}

///|
fn arg_from_json(json : Json) -> Result[ArgIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let name = match req_string(obj, "name") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      match req(obj, "type") {
        Err(e) => Err(e)
        Ok(j) =>
          match type_from_json(j) {
            Err(e) => Err(e)
            Ok(ty) => Ok({ name, ty: arg_type(ty), })
          }
      }
    }
  }
}

///|
fn type_from_json(json : Json) -> Result[TypeIr, String] {
  match json_object(json) {
    Err(e) => Err(e)
    Ok(obj) => {
      let spelling = match req_string(obj, "spelling") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let encode = match req_string(obj, "encode") {
        Err(e) => return Err(e)
        Ok(s) => s
      }
      let nullability = match obj.get("nullability") {
        None | Some(Null) => None
        Some(String(s)) => Some(s)
        Some(_) => return Err("bad nullability")
      }
      Ok({ spelling, encode: char_int_encode(spelling, encode), nullability, })
    }
  }
}

///|
/// Result nullability is kept as written: `nonnull` (incl. `NS_ASSUME_NONNULL`
/// regions) object results publish `T` and a nil result aborts with
/// "<Class>::<sel> returned nil" (Swift trap semantics); `nullable` and
/// unspecified results stay `T?`. Argument nullability is
/// kept for objects and pointers: `nullable` `id` / CF / named-opaque
/// arguments become `T?`, and a nullable `const T *` struct pointer is an
/// `Option` of the flattened tuple; a nullable `const char *` stays `Bytes`
/// (non-null ones are `String`). Scalars drop it.
fn arg_type(t : TypeIr) -> TypeIr {
  let k = encode_key(t.encode)
  if k == "@" || k.has_prefix("^") || k == "*" || k == ":" {
    t
  } else {
    { ..t, nullability: None, }
  }
}

///|
fn result_type(t : TypeIr) -> TypeIr {
  t
}

///|
/// `BOOL` / `Boolean` / `DarwinBoolean` (and anything named `…Bool`) are
/// truth values; every other `c` / `C` (`char`, `int8_t`, `UInt8`, an
/// `int8_t`-backed enum) is a small integer.
fn is_bool_spelling(spelling : String) -> Bool {
  let s = spelling.trim(chars=" ").to_owned()
  let s = if s.has_prefix("const ") { s[6:].to_owned() } else { s }
  let l = s.to_lower()
  // `GLboolean` / `DarwinBoolean` / `Boolean` / `BOOL` / `_Bool`
  l.has_suffix("bool") || l.has_suffix("boolean")
}

///|
/// Small integers encoded `c` / `C` are re-encoded as `s` / `S` so they
/// reach MoonBit as `Int` instead of `Bool` (which kept only 0 / 1). ABI-safe
/// on every Apple target: clang extends 8-bit arguments (caller) and return
/// values (callee) to 32 bits, so a 16/32-bit slot carries the same value.
fn char_int_encode(spelling : String, encode : String) -> String {
  let k = encode_key(encode)
  // `Boolean *` (unsigned char) encodes as a C string `*`: it is a pointer
  // to one truth value (`CFHostGetAddressing(…, Boolean *hasBeenResolved)`).
  if k == "*" {
    match spelling.find("*") {
      Some(star) => {
        let base = spelling[:star].trim().to_owned()
        let base = if base.has_prefix("const ") {
          base[6:].trim().to_owned()
        } else {
          base
        }
        if is_bool_spelling(base) {
          let prefix = encode[:encode.length() - 1].to_owned()
          return prefix + "^C"
        }
      }
      None => ()
    }
  }
  // Both become `s` (`Int` publicly): `S` is kept for genuine 16-bit
  // unsigned values (`unichar`), which publish as `UInt16`.
  if (k == "c" || k == "C") && !is_bool_spelling(spelling) {
    let prefix = encode[:encode.length() - 1].to_owned()
    prefix + "s"
  } else {
    encode
  }
}

///|
pub fn HeaderIr::class(self : HeaderIr, name : String) -> ClassIr? {
  for c in self.classes {
    if c.name == name {
      return Some(c)
    }
  }
  None
}

///|
pub fn HeaderIr::function(self : HeaderIr, name : String) -> FnIr? {
  for f in self.functions {
    if f.name == name {
      return Some(f)
    }
  }
  None
}

///|
pub fn HeaderIr::constant(self : HeaderIr, name : String) -> ConstIr? {
  for c in self.constants {
    if c.name == name {
      return Some(c)
    }
  }
  None
}
