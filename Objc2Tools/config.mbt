///|
/// Target Apple platform slice for SDK header translation and `moon.pkg` linking.
#derive(Eq)
pub(all) enum PlatformTarget {
  MacOS
  IOS
  IOSSim
  VisionOS
  VisionOSSim
  TvOS
  TvOSSim
  WatchOS
  WatchOSSim
  MacCatalyst
}

///|
pub extend PlatformTarget with Eq::{equal, not_equal}

///|
/// Parse `--target <platform>` CLI / env value.
pub fn PlatformTarget::parse(raw : String) -> Result[PlatformTarget, String] {
  match raw.trim().to_lower() {
    "macos" | "macosx" => Ok(MacOS)
    "ios" | "iphoneos" => Ok(IOS)
    "ios-sim" | "iphonesimulator" | "ios-simulator" => Ok(IOSSim)
    "visionos" | "xros" => Ok(VisionOS)
    "visionos-sim" | "xrsimulator" | "visionos-simulator" => Ok(VisionOSSim)
    "tvos" | "appletvos" => Ok(TvOS)
    "tvos-sim" | "appletvsimulator" | "tvos-simulator" => Ok(TvOSSim)
    "watchos" | "watchos-device" => Ok(WatchOS)
    "watchos-sim" | "watchsimulator" | "watchos-simulator" => Ok(WatchOSSim)
    "maccatalyst" | "catalyst" | "macabi" => Ok(MacCatalyst)
    other =>
      Err(
        "unknown target '\{other}' (expected macos, ios, ios-sim, visionos, visionos-sim, tvos, tvos-sim, watchos, watchos-sim, maccatalyst)",
      )
  }
}

///|
pub fn PlatformTarget::name(self : PlatformTarget) -> String {
  match self {
    MacOS => "macos"
    IOS => "ios"
    IOSSim => "ios-sim"
    VisionOS => "visionos"
    VisionOSSim => "visionos-sim"
    TvOS => "tvos"
    TvOSSim => "tvos-sim"
    WatchOS => "watchos"
    WatchOSSim => "watchos-sim"
    MacCatalyst => "maccatalyst"
  }
}

///|
/// `xcrun --sdk <sdk_name>` identifier.
pub fn PlatformTarget::sdk_name(self : PlatformTarget) -> String {
  match self {
    MacOS | MacCatalyst => "macosx"
    IOS => "iphoneos"
    IOSSim => "iphonesimulator"
    VisionOS => "xros"
    VisionOSSim => "xrsimulator"
    TvOS => "appletvos"
    TvOSSim => "appletvsimulator"
    WatchOS => "watchos"
    WatchOSSim => "watchsimulator"
  }
}

///|
/// Key in `translation-config.toml` (`macos`, `ios`, `visionos`, `tvos`, `maccatalyst`).
pub fn PlatformTarget::config_key(self : PlatformTarget) -> String {
  match self {
    MacOS => "macos"
    IOS | IOSSim => "ios"
    VisionOS | VisionOSSim => "visionos"
    TvOS | TvOSSim => "tvos"
    WatchOS | WatchOSSim => "watchos"
    MacCatalyst => "maccatalyst"
  }
}

///|
pub fn PlatformTarget::is_catalyst(self : PlatformTarget) -> Bool {
  match self {
    MacCatalyst => true
    _ => false
  }
}

///|
/// Clang `-target <triple>` for this platform slice. Device SDKs are `arm64`;
/// desktop/simulator/Catalyst targets follow `arch` (`arm64` or `x86_64`).
pub fn PlatformTarget::clang_target(
  self : PlatformTarget,
  arch : String,
) -> String {
  let a = if arch.is_empty() { "arm64" } else { arch }
  // Deployment floor (`scripts/min-os.env`): clang's availability answers
  // and the PCH match what `scripts/apple-cc/cc` compiles for.
  let f = min_os().map(version_text)
  match self {
    MacOS => "\{a}-apple-macos\{f[0]}"
    IOS => "arm64-apple-ios\{f[1]}"
    IOSSim => "\{a}-apple-ios\{f[1]}-simulator"
    VisionOS => "arm64-apple-xros\{f[4]}"
    VisionOSSim => "\{a}-apple-xros\{f[4]}-simulator"
    TvOS => "arm64-apple-tvos\{f[2]}"
    TvOSSim => "\{a}-apple-tvos\{f[2]}-simulator"
    WatchOS => "arm64-apple-watchos\{f[3]}"
    WatchOSSim => "\{a}-apple-watchos\{f[3]}-simulator"
    MacCatalyst => "\{a}-apple-ios\{f[5]}-macabi"
  }
}

///|
/// `translation-config.toml` enrichment. Keys match objc2
/// (`framework`, `crate`, `required-crates`, `*.skipped`, rename,
/// nullability). The package directory is the `@` alias.
/// Default is emit-all. Only `skipped = true` drops an item.
/// `unsafe = true` is ignored (no Rust safe/unsafe split).
/// Keep memory-unsafe / `va_list` / bitfield skips. Do not use skip to
/// hide a missing trampoline — add the ABI in `trampoline.mbt` instead.
/// See `TRANSLATOR.md`.
pub struct TranslationConfig {
  allowlist : Map[String, Bool]
  class_skipped : Map[String, Bool]
  method_skipped : Map[String, Bool]
  fn_skipped : Map[String, Bool]
  /// `module.<name>.skipped`: header stems / subdirectories left out when
  /// a framework without an umbrella header is imported header by header.
  module_skipped : Map[String, Bool]
  method_renamed : Map[String, String]
  /// `typedef.<name>.renamed`: objc2's type name for a C typedef
  /// (`nw_connection_t` → `NWConnection`), used by `add_object_handles`.
  typedef_renamed : Map[String, String]
  method_unsafe : Map[String, Bool]
  /// `class.<Name>.subclassable = true`: emit `Name::subclass` and typed
  /// `Name::on_*` overrides (`emit_impl.mbt`).
  class_subclassable : Map[String, Bool]
  return_nullability : Map[String, String]
  arg_nullability : Map[String, String]
  root_class : Map[String, String]
  struct_fields : Map[String, Array[String]]
  unit : Map[String, String]
  platforms : Map[String, String]
  clang_flags : Array[String]
  required_crates : Array[String]
  /// `objc2-*` crates from the package's `Cargo.toml` `[dependencies]`
  /// (optional ones included). objc2 lists every crate whose types a
  /// framework's headers mention there, so this is the cross-package type
  /// closure; Cargo forbids cycles, so imports derived from it cannot cycle.
  cargo_crates : Array[String]
  /// toml `external.<Class>.module = "<Pkg>.<Header>"` → `Pkg`.
  toml_external : Map[String, String]
  external_class : Map[String, String]
  main_thread_only : Map[String, Bool]
  handwritten_methods : Map[String, Bool]
  /// `Class.selector` keys that must use a long-tail C stub (no shared
  /// trampoline): platform-variant methods from union generation.
  long_tail : Map[String, Bool]
  /// C functions missing from at least one union slice (`API_UNAVAILABLE`,
  /// or a framework that one SDK lacks). They never bind the Apple symbol
  /// from MoonBit: the `.m` stub resolves them with `dlsym` on first call
  /// (`objc2_weak_symbol`) and returns a zero result where they are absent,
  /// so one generated tree links on every platform.
  weak_fns : Map[String, Bool]
  /// C functions of a framework missing from a whole union SDK slice:
  /// dlsym-resolved, abort when absent (not guarded). See main.mbt.
  absent_fns : Map[String, Bool]
  /// `fn.<name>.arguments.<i>.direction = "in"`: a `T **` the caller fills
  /// (an array of pointers), not an out-param slot. Key `name\ti`.
  fn_arg_in : Map[String, Bool]
  /// When false, `emit_with_config` skips MoonBit facade text (C only).
  /// Used by `emit_union` for the alternate platform slice.
  mut emit_mbt : Bool
  /// Append developer.apple.com links (`doc_links.mbt`). SDK units only, so
  /// fixture goldens do not depend on the gitignored link table.
  mut doc_links : Bool
  /// Bridge `NSString *` returns to `String` / `String?` (`[strings]` config).
  mut strings_bridged : Bool
  strings_skip : Map[String, Bool]
}

///|
pub fn TranslationConfig::empty() -> TranslationConfig {
  {
    allowlist: {},
    class_skipped: {},
    method_skipped: {},
    fn_skipped: {},
    module_skipped: {},
    method_renamed: {},
    typedef_renamed: {},
    class_subclassable: {},
    method_unsafe: {},
    return_nullability: {},
    arg_nullability: {},
    root_class: {},
    struct_fields: {},
    unit: {},
    platforms: {},
    clang_flags: [],
    required_crates: [],
    cargo_crates: [],
    toml_external: {},
    external_class: {},
    main_thread_only: {},
    handwritten_methods: {},
    long_tail: {},
    weak_fns: {},
    absent_fns: {},
    fn_arg_in: {},
    emit_mbt: true,
    doc_links: false,
    strings_bridged: true,
    strings_skip: {},
  }
}

///|
/// Parse objc2 `translation-config.toml`. Unknown keys/values are
/// ignored so we can copy those files as-is. Skiplist: `*.skipped`.
pub fn parse_config(text : String) -> Result[TranslationConfig, String] {
  let cfg = TranslationConfig::empty()
  let mut n = 0
  let mut pending = ""
  let mut pending_line = 0
  let mut section = ""
  for raw in text.split("\n") {
    n = n + 1
    let line = strip_comment(raw.to_owned())
    if line.is_empty() {
      continue
    }
    if pending.is_empty() && line.has_prefix("[") && line.has_suffix("]") {
      section = line[1:line.length() - 1].trim().to_owned()
      continue
    }
    let combined = if pending.is_empty() {
      pending_line = n
      if section == "strings" && !line.has_prefix("strings.") {
        "strings.\{line}"
      } else {
        line
      }
    } else {
      "\{pending} \{line}"
    }
    if array_value_open(combined) {
      pending = combined
      continue
    }
    pending = ""
    match apply_line(cfg, combined) {
      Err(_) => ()
      Ok(_) => ()
    }
  }
  if !pending.is_empty() {
    return Err("line \{pending_line}: unterminated array")
  }
  Ok(cfg)
}

///|
fn array_value_open(line : String) -> Bool {
  match line.split_once("=") {
    None => false
    Some((_, v)) => {
      let val = v.trim().to_owned()
      val.has_prefix("[") && !val.has_suffix("]")
    }
  }
}

///|
/// Drop `skipped` items and apply nullability / rename. Default is emit-all.
/// Optional `allowlist` still narrows (translator tests). Otherwise copy
/// `+new` / other class methods from the root class onto subclasses
/// (`CAMetalLayer.new` lives on `NSObject`).
pub fn TranslationConfig::apply(
  self : TranslationConfig,
  ir : HeaderIr,
) -> HeaderIr {
  let sdk_scoped = self.sdk_scoped(ir)
  let classes : Array[ClassIr] = []
  let emit_objc = self.emit_objc_classes()
  for cls in ir.classes {
    if !emit_objc {
      continue
    }
    if cls.name.has_prefix("_") {
      continue
    }
    if !self.belongs(cls.framework, sdk_scoped) {
      continue
    }
    if self.is_external(cls.name) {
      // A stale `known` map (`-j` over a non-empty `generated/`) can name
      // another package for one of this framework's own classes; the
      // header's framework wins.
      let own = match self.unit.get("framework") {
        Some(fw) => sdk_scoped && cls.framework == fw
        None => false
      }
      if own {
        self.external_class.remove(cls.name)
      } else {
        continue
      }
    }
    match self.class_skipped.get(cls.name) {
      Some(true) => continue
      _ => ()
    }
    let methods : Array[MethodIr] = []
    // Foreign-category entries `Owner(Framework)` use the owner's toml keys.
    let key_name = match foreign_category_owner(cls.name) {
      Some((owner, _)) => owner
      None => cls.name
    }
    for meth in cls.methods {
      if is_ir_marker(meth.selector) || is_nszone_method(meth) {
        continue
      }
      if self.should_emit(key_name, meth.selector) {
        methods.push(self.enrich_method(key_name, meth))
      }
    }
    classes.push({
      name: cls.name,
      super_name: cls.super_name,
      framework: cls.framework,
      methods,
    })
  }
  if self.allowlist.contains(ALLOWLIST_SET) {
    inherit_allowlisted(self, ir, classes)
  } else {
    inherit_protocol_class_methods(self, ir, classes)
    inherit_root_class_methods(self, ir, classes)
  }
  let functions : Array[FnIr] = []
  for f in ir.functions {
    if self.belongs(f.framework, sdk_scoped) &&
      self.should_emit_function(f.name) {
      functions.push(self.mark_input_ptr_arrays(normalize_void_ptr_args(f)))
    }
  }
  let constants : Array[ConstIr] = []
  for c in ir.constants {
    match self.fn_skipped.get(c.name) {
      Some(true) => continue
      _ => ()
    }
    if self.belongs(c.framework, sdk_scoped) {
      match snake_group_pascal(c.group) {
        Some(p) => {
          renamed_enum_groups.val.insert(p)
          constants.push({ ..c, group: p, })
        }
        None => constants.push(c)
      }
    }
  }
  { classes, functions, constants, docs: ir.docs, }
}

///|
fn inherit_allowlisted(
  cfg : TranslationConfig,
  ir : HeaderIr,
  classes : Array[ClassIr],
) -> Unit {
  if !cfg.allowlist.contains(ALLOWLIST_SET) {
    return
  }
  for k, v in cfg.allowlist {
    if k == ALLOWLIST_SET || !v {
      continue
    }
    match k.split_once(".") {
      None => continue
      Some((cls_name, selector)) => {
        let cls_name = cls_name.to_owned()
        let selector = selector.to_owned()
        match class_by_name(classes, cls_name) {
          None => continue
          Some(cls) =>
            if !class_has_selector(cls, selector) {
              match find_method_in_supers(ir, cls.super_name, selector) {
                None => ()
                Some(meth) =>
                  if !is_nszone_method(meth) {
                    cls.methods.push(cfg.enrich_method(cls_name, meth))
                  }
              }
            }
        }
      }
    }
  }
}

///|
fn is_nszone_type(ty : TypeIr) -> Bool {
  ty.encode.contains("_NSZone") || ty.spelling.contains("NSZone")
}

///|
/// Skip ARC-obsolete `NSZone *` methods (`allocWithZone:`, `copyWithZone:`,
/// `mutableCopyWithZone:`, etc.) that otherwise bloat every class with raw
/// `@Objc2Runtime.Ptr` parameters.
fn is_nszone_method(meth : MethodIr) -> Bool {
  meth.selector == "allocWithZone:" ||
  meth.selector == "copyWithZone:" ||
  meth.selector == "mutableCopyWithZone:" ||
  is_nszone_type(meth.return_ty) ||
  meth.args.iter().any(fn(a) { is_nszone_type(a.ty) })
}

///|
/// IR metadata entries (`!init` = unavailable on that slice,
/// `!protocol:NSCopying`, `!super:UIControl`). Never emitted as methods.
fn is_ir_marker(selector : String) -> Bool {
  selector.has_prefix("!")
}

///|
/// `!protocol:<Name>` entries of a raw IR class (adopted protocols).
fn ir_class_markers(cls : ClassIr, kind : String) -> Array[String] {
  let out : Array[String] = []
  let prefix = "!\{kind}:"
  for m in cls.methods {
    if m.selector.has_prefix(prefix) {
      let n = m.selector[prefix.length():].to_owned()
      if !out.contains(n) {
        out.push(n)
      }
    }
  }
  out
}

///|
/// A non-const `T **` is lifted into the result (`es_client_t **client`).
/// Input arrays of pointers are not: `in…` / `io…` names with non-null
/// inner pointers (`AudioBufferList * _Nonnull * _Nonnull
/// ioOutputBufferLists`, `BNNSNDArrayDescriptor *_Nonnull *_Nonnull
/// in_delta`), and `fn.<name>.arguments.<i>.direction = "in"`. They are
/// re-spelled `const …` so `is_out_param` passes them through as a
/// pointer (the C prototype comes from the encode, not the spelling).
fn TranslationConfig::mark_input_ptr_arrays(
  self : TranslationConfig,
  f : FnIr,
) -> FnIr {
  let mut changed = false
  let args = f.args.mapi(fn(i, a) {
    if !is_out_param(a.ty) {
      return a
    }
    let pinned = self.fn_arg_in.get("\{f.name}\t\{i}") is Some(true)
    match release_slot_pointee(f.name, a) {
      Some(ty) => {
        changed = true
        active_handle_slots.val.insert("\{f.name}\t\{i}")
        return { ..a, ty, }
      }
      None => ()
    }
    if pinned || is_input_ptr_array_name(a) {
      changed = true
      { ..a, ty: { ..a.ty, spelling: "const \{a.ty.spelling}", }, }
    } else {
      a
    }
  })
  if changed {
    { ..f, args, }
  } else {
    f
  }
}

///|
/// `(fn, arg index)` of handle slots rewritten by `release_slot_pointee`:
/// the C wrapper takes the handle and passes `&handle`.
let active_handle_slots : Ref[Set[String]] = { val: Set([]), }

///|
/// Release-style C functions take the handle *slot* so they can clear it
/// (`gss_release_oid_set(OM_uint32 *, gss_OID_set *)`,
/// `UCDisposeCollator(CollatorRef *)`, `ATSFontIteratorRelease(ATSFontIterator *)`).
/// That is not an out-param: MoonBit passes the handle itself. Returns the
/// handle type (one `*` less) when `a` is such a slot of an opaque handle.
fn release_slot_pointee(fn_name : String, a : ArgIr) -> TypeIr? {
  let lower = fn_name.to_lower()
  let releases = lower.contains("release") ||
    lower.contains("dispose") ||
    lower.contains("destroy") ||
    lower.contains("delete") ||
    lower.contains("free")
  if !releases || !is_out_param(a.ty) || is_stripped_out(a) {
    return None
  }
  let k = a.ty.encode
  if !k.has_prefix("^^") {
    return None
  }
  let mut s = a.ty.spelling
  for
    q in [
      "_Nonnull", "_Nullable", "_Null_unspecified", "__nonnull", "__nullable",
    ] {
    s = s.replace_all(old=q, new="")
  }
  let s = s.trim().to_owned()
  if !s.has_suffix("*") {
    return None
  }
  let pointee = s[:s.length() - 1].trim().to_owned()
  if pointee.is_empty() || pointee.contains("*") {
    return None
  }
  Some({ spelling: pointee, encode: k[1:].to_owned(), nullability: None, })
}

///|
fn is_input_ptr_array_name(a : ArgIr) -> Bool {
  let compact = a.ty.spelling.replace_all(old=" ", new="")
  let inner_nonnull = compact.contains("*_Nonnull*") ||
    compact.contains("*__nonnull*")
  inner_nonnull &&
  (
    a.name.has_prefix("in_") ||
    has_dir_prefix(a.name, "in") ||
    has_dir_prefix(a.name, "io")
  )
}

///|
/// Raw `void *` / `const void *` C arguments. Data buffers (`inDataPtr`,
/// `outData`, `dst` / `src`, `baseaddr`) take `Bytes` like other scalar
/// pointers (re-typed as `UInt8 *`); a `void *…Out` in a `Copy` function
/// (`VTSessionCopyProperty` `propertyValueOut`) is a CF out-slot
/// (re-typed `CFTypeRef *`). Other `void *` (`refCon`, `context`, CF
/// collection `value`s) keep `CFType`: they carry opaque pointers.
fn normalize_void_ptr_args(f : FnIr) -> FnIr {
  if f.name.has_prefix("@") {
    return f
  }
  let mut changed = false
  let args = f.args.map(fn(a) {
    let sp = a.ty.spelling.trim()
    let k = a.ty.encode
    let is_void = (sp == "void *" && k == "^v") ||
      (sp == "const void *" && (k == "r^v" || k == "^v"))
    if !is_void {
      return a
    }
    let lower = a.name.to_lower()
    let data_like = lower.contains("data") ||
      lower.contains("buf") ||
      lower.contains("byte") ||
      lower == "dst" ||
      lower == "src" ||
      lower.has_prefix("dst") ||
      lower.has_prefix("src") ||
      lower.contains("baseaddr") ||
      lower.contains("bitmap") ||
      lower.contains("pixels")
    let cf_out = sp == "void *" &&
      f.name.contains("Copy") &&
      (
        a.name.has_suffix("Out") ||
        (a.name.has_prefix("out") && a.name.length() > 3)
      )
    if data_like {
      changed = true
      let enc = if sp.has_prefix("const") { "r^C" } else { "^C" }
      let spelling = if sp.has_prefix("const") {
        "const UInt8 *"
      } else {
        "UInt8 *"
      }
      {
        name: a.name,
        ty: { spelling, encode: enc, nullability: a.ty.nullability, },
      }
    } else if cf_out {
      changed = true
      {
        name: a.name,
        ty: {
          spelling: "CFTypeRef *",
          encode: "^^v",
          nullability: a.ty.nullability,
        },
      }
    } else {
      a
    }
  })
  // A struct / union return cannot be composed with a typed scalar out
  // (struct-pointer out machinery), so a trailing `bool *` there stays a
  // caller-owned 1-byte buffer (`GLKMatrix4Invert(m, &isInvertible)`).
  let k0 = f.return_ty.encode
  if (k0.has_prefix("{") || k0.has_prefix("(")) && args_have_scalar_out(args) {
    for i in 0..<args.length() {
      if scalar_out_split(args, i) is Some(_) {
        let a = args[i]
        if a.ty.encode == "^B" || a.ty.encode == "^c" || a.ty.encode == "^C" {
          changed = true
          args[i] = {
            name: a.name,
            ty: {
              spelling: "UInt8 *",
              encode: "^C",
              nullability: a.ty.nullability,
            },
          }
        }
      }
    }
  }
  if changed {
    { ..f, args, }
  } else {
    f
  }
}

///|
fn class_by_name(classes : Array[ClassIr], name : String) -> ClassIr? {
  for c in classes {
    if c.name == name {
      return Some(c)
    }
  }
  None
}

///|
fn class_has_selector(cls : ClassIr, selector : String) -> Bool {
  for m in cls.methods {
    if m.selector == selector {
      return true
    }
  }
  false
}

///|
fn find_method_in_supers(
  ir : HeaderIr,
  super_name : String?,
  selector : String,
) -> MethodIr? {
  match super_name {
    None => None
    Some(name) =>
      match ir.class(name) {
        None => None
        Some(cls) => {
          for m in cls.methods {
            if m.selector == selector {
              return Some(m)
            }
          }
          find_method_in_supers(ir, cls.super_name, selector)
        }
      }
  }
}

///|
/// Allowlist entries for C functions are the bare symbol (`CFRetain`),
/// not `Class.selector`.
fn TranslationConfig::should_emit_function(
  self : TranslationConfig,
  name : String,
) -> Bool {
  let lookup = if name.has_prefix("@sym:") { name[5:].to_owned() } else { name }
  match self.fn_skipped.get(lookup) {
    Some(true) => return false
    _ => ()
  }
  if self.allowlist.contains(ALLOWLIST_SET) {
    match self.allowlist.get(lookup) {
      Some(true) => true
      _ => false
    }
  } else {
    true
  }
}

///|
fn TranslationConfig::should_emit(
  self : TranslationConfig,
  class_name : String,
  selector : String,
) -> Bool {
  match self.class_skipped.get(class_name) {
    Some(true) => return false
    _ => ()
  }
  let key = item_key(class_name, selector)
  match self.method_skipped.get(key) {
    Some(true) => return false
    _ => ()
  }
  if self.allowlist.contains(ALLOWLIST_SET) {
    match self.allowlist.get(allowlist_key(class_name, selector)) {
      Some(true) => true
      _ => false
    }
  } else {
    true
  }
}

///|
fn TranslationConfig::enrich_method(
  self : TranslationConfig,
  class_name : String,
  meth : MethodIr,
) -> MethodIr {
  let key = item_key(class_name, meth.selector)
  let return_ty = override_nullability(
    meth.return_ty,
    self.return_nullability.get(key),
  )
  // `- (id)init…` / `+ (id)new…` return the receiver's class (Clang's
  // related-result-type inference); type them like `instancetype`.
  let family = retain_family(meth.selector)
  let return_ty = if encode_key(return_ty.encode) == "@" &&
    return_ty.spelling.trim() == "id" &&
    (
      (!meth.class_method && family is Init) ||
      (meth.class_method && family is New)
    ) {
    { ..return_ty, spelling: "instancetype", }
  } else {
    return_ty
  }
  // Unannotated `-init…` / `+new…` / `+alloc` (NSObject.h is not audited)
  // are non-null like Swift's `init()`; an explicit `nullable` (failable
  // `init?`) or a toml `return.nullability` pin wins.
  let return_ty = if encode_key(return_ty.encode) == "@" &&
    return_ty.nullability is None &&
    (
      (!meth.class_method && family is Init) ||
      (meth.class_method && (family is New || family is Alloc))
    ) {
    { ..return_ty, nullability: Some("nonnull"), }
  } else {
    return_ty
  }
  let args : Array[ArgIr] = []
  let mut i = 0
  for a in meth.args {
    let ty = override_nullability(
      a.ty,
      self.arg_nullability.get("\{key}\t\{i}"),
    )
    args.push({ name: a.name, ty, })
    i = i + 1
  }
  { class_method: meth.class_method, selector: meth.selector, return_ty, args, }
}

///|
fn override_nullability(ty : TypeIr, n : String?) -> TypeIr {
  match n {
    None => ty
    Some(s) =>
      { spelling: ty.spelling, encode: ty.encode, nullability: Some(s), }
  }
}

///|
const ALLOWLIST_SET : String = "*allowlist*"

///|
fn item_key(class_name : String, selector : String) -> String {
  "\{class_name}\t\{selector}"
}

///|
fn allowlist_key(class_name : String, selector : String) -> String {
  "\{class_name}.\{selector}"
}

///|
fn strip_comment(line : String) -> String {
  let chars = line.to_array()
  let mut in_str = false
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if in_str {
      if c == '\\' {
        i = i + 1
        if i < chars.length() {
          i = i + 1
        }
      } else {
        if c == '"' {
          in_str = false
        }
        i = i + 1
      }
    } else if c == '"' {
      in_str = true
      i = i + 1
    } else if c == '#' {
      return String::from_array(chars[0:i]).trim().to_owned()
    } else {
      i = i + 1
    }
  }
  line.trim().to_owned()
}

///|
fn apply_line(cfg : TranslationConfig, line : String) -> Result[Unit, String] {
  match line.split_once("=") {
    None => Err("expected key = value")
    Some((k, v)) => {
      let key = k.trim().to_owned()
      let val = v.trim().to_owned()
      match parse_dotted_key(key) {
        Err(e) => Err(e)
        Ok(segs) =>
          match parse_value(val) {
            Err(e) => Err(e)
            Ok(value) => apply_key(cfg, segs, value)
          }
      }
    }
  }
}

///|
priv enum TomlVal {
  Bool(Bool)
  Str(String)
  List(Array[String])
}

///|
fn parse_dotted_key(s : String) -> Result[Array[String], String] {
  let chars = s.to_array()
  let segs : Array[String] = []
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '"' {
      i = i + 1
      let buf = StringBuilder()
      let mut closed = false
      while i < chars.length() {
        let c = chars[i]
        if c == '\\' {
          i = i + 1
          if i >= chars.length() {
            return Err("unterminated escape in key")
          }
          buf.write_char(chars[i])
          i = i + 1
        } else if c == '"' {
          closed = true
          i = i + 1
          break
        } else {
          buf.write_char(c)
          i = i + 1
        }
      }
      if !closed {
        return Err("unterminated quoted key")
      }
      segs.push(buf.to_string())
      if i < chars.length() {
        if chars[i] != '.' {
          return Err("expected '.' after quoted key")
        }
        i = i + 1
        if i >= chars.length() {
          return Err("trailing '.' in key")
        }
      }
    } else {
      let buf = StringBuilder()
      while i < chars.length() && chars[i] != '.' {
        buf.write_char(chars[i])
        i = i + 1
      }
      let seg = buf.to_string()
      if seg == "" {
        return Err("empty key segment")
      }
      segs.push(seg)
      if i < chars.length() {
        i = i + 1
        if i >= chars.length() {
          return Err("trailing '.' in key")
        }
      }
    }
  }
  if segs.length() == 0 {
    Err("empty key")
  } else {
    Ok(segs)
  }
}

///|
fn parse_value(s : String) -> Result[TomlVal, String] {
  if s == "true" {
    Ok(Bool(true))
  } else if s == "false" {
    Ok(Bool(false))
  } else if s.has_prefix("\"") {
    match parse_quoted(s) {
      Err(e) => Err(e)
      Ok(v) => Ok(Str(v))
    }
  } else if s.has_prefix("[") {
    match parse_string_array(s) {
      Err(e) => Err(e)
      Ok(v) => Ok(List(v))
    }
  } else {
    Err("unsupported value \{s}")
  }
}

///|
fn parse_quoted(s : String) -> Result[String, String] {
  let chars = s.to_array()
  if chars.length() == 0 || chars[0] != '"' {
    return Err("expected string")
  }
  let buf = StringBuilder()
  let mut i = 1
  while i < chars.length() {
    let c = chars[i]
    if c == '\\' {
      i = i + 1
      if i >= chars.length() {
        return Err("unterminated escape")
      }
      buf.write_char(toml_unescape(chars[i]))
      i = i + 1
    } else if c == '"' {
      if i != chars.length() - 1 {
        return Err("trailing contents after string")
      }
      return Ok(buf.to_string())
    } else {
      buf.write_char(c)
      i = i + 1
    }
  }
  Err("unterminated string")
}

///|
fn parse_string_array(s : String) -> Result[Array[String], String] {
  let chars = s.to_array()
  if chars.length() == 0 || chars[0] != '[' {
    return Err("expected array")
  }
  if chars[chars.length() - 1] != ']' {
    return Err("unterminated array")
  }
  let inner = String::from_array(chars[1:chars.length() - 1]).trim().to_owned()
  let out : Array[String] = []
  if inner.is_empty() {
    return Ok(out)
  }
  let mut i = 0
  let inner_chars = inner.to_array()
  while i < inner_chars.length() {
    while i < inner_chars.length() && is_ws(inner_chars[i]) {
      i = i + 1
    }
    if i >= inner_chars.length() {
      break
    }
    if inner_chars[i] != '"' {
      return Err("array values must be strings")
    }
    let buf = StringBuilder()
    i = i + 1
    let mut closed = false
    while i < inner_chars.length() {
      let c = inner_chars[i]
      if c == '\\' {
        i = i + 1
        if i >= inner_chars.length() {
          return Err("unterminated escape")
        }
        buf.write_char(inner_chars[i])
        i = i + 1
      } else if c == '"' {
        closed = true
        i = i + 1
        break
      } else {
        buf.write_char(c)
        i = i + 1
      }
    }
    if !closed {
      return Err("unterminated string in array")
    }
    out.push(buf.to_string())
    while i < inner_chars.length() && is_ws(inner_chars[i]) {
      i = i + 1
    }
    if i >= inner_chars.length() {
      break
    }
    if inner_chars[i] != ',' {
      return Err("expected ',' in array")
    }
    i = i + 1
  }
  Ok(out)
}

///|
fn is_ws(c : Char) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn apply_key(
  cfg : TranslationConfig,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  if segs.length() == 0 {
    return Err("empty key")
  }
  if segs[0] == "allowlist" {
    match value {
      List(items) => {
        cfg.allowlist.set(ALLOWLIST_SET, true)
        for item in items {
          cfg.allowlist.set(item, true)
        }
        Ok(())
      }
      _ => Err("allowlist must be an array of strings")
    }
  } else if segs[0] == "required-crates" {
    match value {
      List(items) => {
        for item in items {
          cfg.required_crates.push(item)
        }
        Ok(())
      }
      _ => Err("required-crates must be an array of strings")
    }
  } else if segs[0] == "external" && segs.length() == 3 && segs[2] == "module" {
    // `external.ARSession.module = "ARKit.ARSession"`: objc2's explicit
    // cross-crate type (package = first segment).
    match value {
      Str(s) => {
        let pkg = match s.split_once(".") {
          Some((p, _)) => p.to_owned()
          None => s
        }
        cfg.toml_external.set(segs[1], pkg)
        Ok(())
      }
      _ => Ok(())
    }
  } else if segs[0] == "fn" {
    apply_fn_key(cfg, segs, value)
  } else if segs[0] == "module" {
    if segs.length() == 3 && segs[2] == "skipped" {
      match value {
        Bool(b) => cfg.module_skipped.set(segs[1], b)
        _ => ()
      }
    }
    Ok(())
  } else if segs[0] == "static" || segs[0] == "const" {
    if segs.length() == 3 && segs[2] == "skipped" {
      match value {
        Bool(b) => {
          cfg.fn_skipped.set(segs[1], b)
          Ok(())
        }
        _ => Ok(())
      }
    } else {
      Ok(())
    }
  } else if segs[0] == "protocol" {
    apply_protocol_key(cfg, segs, value)
  } else if segs[0] == "root_class" {
    match value {
      Str(s) => {
        cfg.root_class.set("root", s)
        Ok(())
      }
      _ => Err("root_class must be a string")
    }
  } else if segs.length() == 1 && is_unit_key(segs[0]) {
    match value {
      Str(s) => {
        cfg.unit.set(segs[0], s)
        Ok(())
      }
      _ => Err("\{segs[0]} must be a string")
    }
  } else if segs.length() == 1 && is_platform_key(segs[0]) {
    match value {
      Str(s) => {
        cfg.platforms.set(segs[0], s)
        Ok(())
      }
      Bool(true) => {
        cfg.platforms.set(segs[0], "true")
        Ok(())
      }
      _ => Ok(())
    }
  } else if segs.length() == 1 && segs[0] == "flags" {
    match value {
      List(items) => {
        for item in items {
          cfg.clang_flags.push(item)
        }
        Ok(())
      }
      _ => Ok(())
    }
  } else if segs[0] == "typedef" {
    if segs.length() == 3 && segs[2] == "renamed" {
      match value {
        Str(s) => cfg.typedef_renamed.set(segs[1], s)
        _ => ()
      }
    }
    Ok(())
  } else if segs[0] == "struct" {
    apply_struct_key(cfg, segs, value)
  } else if segs[0] == "class" {
    apply_class_key(cfg, segs, value)
  } else if segs[0] == "strings" {
    if segs.length() == 2 && segs[1] == "bridged" {
      match value {
        Bool(b) => cfg.strings_bridged = b
        _ => ()
      }
    } else if segs.length() == 2 && segs[1] == "return" {
      match value {
        Str("nsstring") => cfg.strings_bridged = false
        Str("string") => cfg.strings_bridged = true
        _ => ()
      }
    } else if segs.length() == 2 && (segs[1] == "skip" || segs[1] == "raw") {
      match value {
        List(items) =>
          for item in items {
            cfg.strings_skip.set(item, true)
          }
        _ => ()
      }
    }
    Ok(())
  } else {
    Ok(())
  }
}

///|
fn apply_struct_key(
  cfg : TranslationConfig,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  if segs.length() == 3 && segs[2] == "fields" {
    match value {
      List(items) => {
        cfg.struct_fields.set(segs[1], items)
        Ok(())
      }
      _ => Err("struct fields must be an array of strings")
    }
  } else {
    Err("unsupported struct key")
  }
}

///|
fn apply_class_key(
  cfg : TranslationConfig,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  if segs.length() < 2 {
    return Err("class key needs a name")
  }
  let name = segs[1]
  if segs.length() == 3 && segs[2] == "skipped" {
    match value {
      Bool(b) => {
        cfg.class_skipped.set(name, b)
        Ok(())
      }
      _ => Err("skipped must be a bool")
    }
  } else if segs.length() == 3 && segs[2] == "subclassable" {
    match value {
      Bool(b) => {
        cfg.class_subclassable.set(name, b)
        Ok(())
      }
      _ => Err("subclassable must be a bool")
    }
  } else if segs.length() == 3 && segs[2] == "main-thread-only" {
    match value {
      Bool(b) => {
        cfg.main_thread_only.set(name, b)
        Ok(())
      }
      _ => Ok(())
    }
  } else if segs.length() >= 4 && segs[2] == "methods" {
    apply_method_key(cfg, name, segs, value)
  } else {
    Err("unsupported class key")
  }
}

///|
fn apply_method_key(
  cfg : TranslationConfig,
  class_name : String,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  let selector = segs[3]
  let key = item_key(class_name, selector)
  if segs.length() == 5 {
    match segs[4] {
      "skipped" =>
        match value {
          Bool(b) => {
            cfg.method_skipped.set(key, b)
            Ok(())
          }
          _ => Err("skipped must be a bool")
        }
      "renamed" =>
        match value {
          Str(s) => {
            cfg.method_renamed.set(key, s)
            Ok(())
          }
          _ => Err("renamed must be a string")
        }
      "unsafe" =>
        match value {
          Bool(b) => {
            cfg.method_unsafe.set(key, b)
            Ok(())
          }
          _ => Err("unsafe must be a bool")
        }
      _ => Err("unsupported method key \{segs[4]}")
    }
  } else if segs.length() == 6 &&
    segs[4] == "return" &&
    segs[5] == "nullability" {
    match value {
      Str(s) =>
        match check_nullability(s) {
          Err(e) => Err(e)
          Ok(_) => {
            cfg.return_nullability.set(key, s)
            Ok(())
          }
        }
      _ => Err("nullability must be a string")
    }
  } else if segs.length() == 7 &&
    segs[4] == "arguments" &&
    segs[6] == "nullability" {
    match value {
      Str(s) =>
        match check_nullability(s) {
          Err(e) => Err(e)
          Ok(_) => {
            cfg.arg_nullability.set("\{key}\t\{segs[5]}", s)
            Ok(())
          }
        }
      _ => Err("nullability must be a string")
    }
  } else {
    Err("unsupported method key")
  }
}

///|
/// Record handwritten `ClassName::method_name` definitions in `<pkg>/*.mbt`
/// so generated companion methods never collide with handwritten covers.
pub fn TranslationConfig::note_handwritten_mbt(
  self : TranslationConfig,
  text : String,
) -> Unit {
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    let rest = if line.has_prefix("pub async fn") {
      line[12:].to_owned()
    } else if line.has_prefix("pub fn") {
      line[6:].to_owned()
    } else if line.has_prefix("async fn") {
      line[8:].to_owned()
    } else if line.has_prefix("fn") {
      line[2:].to_owned()
    } else {
      continue
    }
    // `pub fn[T : Bound] Cls::m(`: drop the type-parameter list.
    let rest = if rest.has_prefix("[") {
      match rest.find("] ") {
        Some(i) => rest[i + 2:].trim().to_owned()
        None => continue
      }
    } else if rest.has_prefix(" ") {
      rest.trim().to_owned()
    } else {
      continue
    }
    match rest.split_once("::") {
      None => ()
      Some((cls_raw, after_cc)) => {
        let cls_name = cls_raw.trim().to_owned()
        match after_cc.to_owned().split_once("(") {
          None => ()
          Some((meth_raw, _)) => {
            let meth_name = meth_raw.trim().to_owned()
            if !cls_name.is_empty() && !meth_name.is_empty() {
              self.handwritten_methods.set("\{cls_name}\t\{meth_name}", true)
            }
          }
        }
      }
    }
  }
}

///|
fn TranslationConfig::root_class_name(self : TranslationConfig) -> String? {
  match self.root_class.get("root") {
    Some(s) => Some(s)
    None => Some("NSObject")
  }
}

///|
fn is_unit_key(s : String) -> Bool {
  s == "framework" ||
  s == "import" ||
  s == "stub" ||
  s == "clang_file" ||
  s == "crate" ||
  // `"fixed-array"`: numeric pointers bind zero-copy (`emit_numeric.mbt`).
  s == "numeric_buffers" ||
  // Whole framework deprecated where clang cannot see it (`apply_pkg_deprecation`).
  s == "deprecated"
}

///|
fn is_platform_key(s : String) -> Bool {
  s == "macos" ||
  s == "ios" ||
  s == "tvos" ||
  s == "watchos" ||
  s == "visionos" ||
  s == "maccatalyst" ||
  s == "gnustep"
}

///|
/// Whether this package declares support for `target` in `translation-config.toml`.
/// Configs with no platform entries (e.g. test fixtures) are always supported.
pub fn TranslationConfig::supports_target(
  self : TranslationConfig,
  target : PlatformTarget,
) -> Bool {
  if self.platforms.length() == 0 {
    true
  } else {
    self.platforms.contains(target.config_key())
  }
}

///|
/// Public-header unlock defines from `flags = [...]` (`ARKit`, `PassKit`,
/// `CompositorServices`). Excludes `OS_OBJECT_USE_OBJC=0` and hardcoded `-target`.
pub fn TranslationConfig::header_defines(
  self : TranslationConfig,
) -> Array[String] {
  let out : Array[String] = []
  for f in self.clang_flags {
    if f == "-DUSE_ARKIT_PUBLIC_HEADERS=1" || f == "-DPK_USE_PUBLIC_PASSKIT=1" {
      out.push(f)
    }
  }
  out
}

///|
/// objc2 crate name → MoonBit package dir (`objc2-app-kit` → `AppKit`,
/// `objc2` → `Objc2Runtime`). Apple packages use the framework name so
/// the alias is `@AppKit`. Our runtime/encode/tools packages use PascalCase
/// (`Objc2Runtime`) like Apple dirs — no kebab `@objc2-runtime`.
pub fn crate_package(crate_name : String) -> String {
  if crate_name == "objc2" {
    "Objc2Runtime"
  } else if crate_name == "objc2-encode" {
    "Objc2Encode"
  } else {
    match apple_package(crate_name) {
      Some(pkg) => pkg
      None =>
        if crate_name.has_prefix("objc2-") {
          crate_name[6:].to_owned()
        } else {
          crate_name
        }
    }
  }
}

///|
fn apply_fn_key(
  cfg : TranslationConfig,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  if segs.length() == 3 && segs[2] == "skipped" {
    match value {
      Bool(b) => {
        cfg.fn_skipped.set(segs[1], b)
        Ok(())
      }
      _ => Err("fn skipped must be a bool")
    }
  } else if segs.length() == 5 &&
    segs[2] == "arguments" &&
    segs[4] == "direction" {
    match value {
      Str("in") => {
        cfg.fn_arg_in.set("\{segs[1]}\t\{segs[3]}", true)
        Ok(())
      }
      _ => Err("fn argument direction must be \"in\"")
    }
  } else {
    Err("unsupported fn key")
  }
}

///|
fn apply_protocol_key(
  cfg : TranslationConfig,
  segs : Array[String],
  value : TomlVal,
) -> Result[Unit, String] {
  if segs.length() == 3 && segs[2] == "skipped" {
    match value {
      Bool(b) => {
        cfg.class_skipped.set(segs[1], b)
        Ok(())
      }
      _ => Err("protocol skipped must be a bool")
    }
  } else if segs.length() == 3 && segs[2] == "main-thread-only" {
    match value {
      Bool(b) => {
        cfg.main_thread_only.set(segs[1], b)
        Ok(())
      }
      _ => Ok(())
    }
  } else if segs.length() >= 4 && segs[2] == "methods" {
    apply_method_key(cfg, segs[1], segs, value)
  } else {
    Err("unsupported protocol key")
  }
}

///|
/// `NSUserActivity(AppClip)` → `("NSUserActivity", "AppClip")`: a category
/// declared in another framework than its class (`clang_ir.c`).
fn foreign_category_owner(name : String) -> (String, String)? {
  if !name.has_suffix(")") {
    return None
  }
  match name.split_once("(") {
    None => None
    Some((owner, rest)) => {
      let fw = rest.to_owned()
      Some((owner.to_owned(), fw[:fw.length() - 1].to_owned()))
    }
  }
}

///|
/// Class methods / class properties of adopted protocols
/// (`+supportsSecureCoding` from `NSSecureCoding`) on the conforming class:
/// protocols of the class and its superclasses, following protocol
/// inheritance (`@conforms:` IR lines). Protocol entries themselves and
/// foreign-category entries (`Owner(Framework)`) are left alone.
fn inherit_protocol_class_methods(
  cfg : TranslationConfig,
  ir : HeaderIr,
  classes : Array[ClassIr],
) -> Unit {
  let conforms = conformance_map(ir)
  if conforms.is_empty() {
    return
  }
  for cls in classes {
    if cls.name.contains("(") {
      continue
    }
    let protos : Array[String] = []
    let mut cur : String? = Some(cls.name)
    let mut rounds = 0
    while rounds < 32 {
      rounds = rounds + 1
      match cur {
        None => break
        Some(n) => {
          match conforms.get(n) {
            Some(ps) =>
              for p in ps {
                if !protos.contains(p) {
                  protos.push(p)
                }
              }
            None => ()
          }
          cur = match ir.class(n) {
            Some(c) => c.super_name
            None => None
          }
        }
      }
    }
    // Protocol inheritance (NSSecureCoding : NSCoding).
    let mut i = 0
    while i < protos.length() && i < 256 {
      match conforms.get(protos[i]) {
        Some(ps) =>
          for p in ps {
            if !protos.contains(p) {
              protos.push(p)
            }
          }
        None => ()
      }
      i = i + 1
    }
    for p in protos {
      if p == cls.name || p == "NSObject" {
        continue
      }
      match ir.class(p) {
        None => ()
        Some(proto) =>
          // Only protocol entries (no superclass) contribute.
          if proto.super_name is None {
            for meth in proto.methods {
              if meth.class_method &&
                !is_ir_marker(meth.selector) &&
                !(match ir.class(cls.name) {
                  Some(raw) => class_has_selector(raw, "!" + meth.selector)
                  None => false
                }) &&
                encode_key(meth.return_ty.encode) != "^?" &&
                !is_nszone_method(meth) &&
                !class_has_selector(cls, meth.selector) &&
                cfg.should_emit(cls.name, meth.selector) {
                cls.methods.push(cfg.enrich_method(cls.name, meth))
              }
            }
          }
      }
    }
  }
}

///|
/// `init`, `initWithFoo:` (not `initialize` / `initialValue`).
fn is_init_family_selector(sel : String) -> Bool {
  if !sel.has_prefix("init") {
    return false
  }
  let chars = sel.to_array()
  chars.length() == 4 || chars[4] == ':' || chars[4].is_ascii_uppercase()
}

///|
/// Class methods (factories, `+new`) and instance `-init…` returning
/// `instancetype` of every superclass in the IR, copied onto the subclass
/// unless it declares or marks them unavailable.
fn inherit_root_class_methods(
  cfg : TranslationConfig,
  ir : HeaderIr,
  classes : Array[ClassIr],
) -> Unit {
  for cls in classes {
    let raw = ir.class(cls.name)
    let mut cur = cls.super_name
    let mut rounds = 0
    while rounds < 32 {
      rounds = rounds + 1
      match cur {
        None => break
        Some(super_name) =>
          match ir.class(super_name) {
            None => break
            Some(sup) => {
              for meth in sup.methods {
                // Inherited copies of methods the translator can never emit
                // (`+instanceMethodForSelector:` returns an `IMP`) would
                // only repeat the root class's skip on every subclass.
                // Instance `-init…` returning `instancetype` are inherited too
                // (`TVTopShelfSectionedItem::init_with_identifier` from
                // `TVTopShelfItem`), typed as the subclass.
                let inherited_init = !meth.class_method &&
                  is_init_family_selector(meth.selector) &&
                  spelling_is_instancetype(
                    clean_objc_spelling(meth.return_ty.spelling),
                  )
                if (meth.class_method || inherited_init) &&
                  !is_ir_marker(meth.selector) &&
                  !(raw is Some(rc) &&
                  class_has_selector(rc, "!\{meth.selector}")) &&
                  encode_key(meth.return_ty.encode) != "^?" &&
                  !is_nszone_method(meth) &&
                  !class_has_selector(cls, meth.selector) &&
                  cfg.should_emit(cls.name, meth.selector) {
                  cls.methods.push(cfg.enrich_method(cls.name, meth))
                }
              }
              cur = sup.super_name
            }
          }
      }
    }
  }
}

///|
/// True when clang tagged at least one entity with a `.framework` path
/// (real SDK). Testdata / sdk-stubs have empty framework on every item.
fn TranslationConfig::sdk_scoped(
  self : TranslationConfig,
  ir : HeaderIr,
) -> Bool {
  match self.unit.get("framework") {
    None => false
    Some(_) => {
      for cls in ir.classes {
        if !cls.framework.is_empty() {
          return true
        }
      }
      for f in ir.functions {
        if !f.framework.is_empty() {
          return true
        }
      }
      false
    }
  }
}

///|
/// Entity whose header lives in `<Framework>.framework`. Empty
/// (testdata / sdk-stubs) belongs unless this is an SDK parse — then
/// libc / usr/include decls are dropped. Matches objc2: a crate does
/// not re-emit types from another framework's headers.
fn TranslationConfig::belongs(
  self : TranslationConfig,
  framework : String,
  sdk_scoped : Bool,
) -> Bool {
  if framework.is_empty() {
    !sdk_scoped
  } else {
    match self.unit.get("framework") {
      None => true
      Some(want) => framework == want
    }
  }
}

///|
fn TranslationConfig::emit_objc_classes(self : TranslationConfig) -> Bool {
  match self.unit.get("framework") {
    Some("CoreFoundation") | Some("IOSurface") => false
    _ => true
  }
}

///|
pub fn TranslationConfig::is_external(
  self : TranslationConfig,
  name : String,
) -> Bool {
  self.external_class.contains(name)
}

///|
pub fn TranslationConfig::qualify(
  self : TranslationConfig,
  name : String,
) -> String {
  match self.external_class.get(name) {
    None => name
    Some(pkg) => "@\{pkg}.\{name}"
  }
}

///|
pub fn TranslationConfig::add_external(
  self : TranslationConfig,
  class_name : String,
  pkg : String,
) -> Unit {
  self.external_class.set(class_name, pkg)
}

///|
pub fn TranslationConfig::required_packages(
  self : TranslationConfig,
) -> Array[String] {
  let out : Array[String] = []
  for c in self.required_crates {
    out.push(crate_package(c))
  }
  out
}

///|
/// Record `objc2-*` keys of the `[dependencies]` table in `Cargo.toml`.
pub fn TranslationConfig::note_cargo_toml(
  self : TranslationConfig,
  text : String,
) -> Unit {
  let mut in_deps = false
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    if line.has_prefix("[") {
      // `[dependencies]` and `[target.'cfg(…)'.dependencies]` (AppKit's
      // QuartzCore / CoreData deps are macOS-target only).
      in_deps = line == "[dependencies]" || line.has_suffix(".dependencies]")
      continue
    }
    if !in_deps {
      continue
    }
    match line.split_once("=") {
      None => ()
      Some((k, _)) => {
        let key = k.trim().to_owned()
        if key.has_prefix("objc2-") && !self.cargo_crates.contains(key) {
          self.cargo_crates.push(key)
        }
      }
    }
  }
}

///|
/// `required-crates` plus `Cargo.toml` crates, as package names.
pub fn TranslationConfig::dep_packages(
  self : TranslationConfig,
) -> Array[String] {
  let out : Array[String] = []
  for c in self.required_crates {
    let p = crate_package(c)
    if !out.contains(p) {
      out.push(p)
    }
  }
  for c in self.cargo_crates {
    let p = crate_package(c)
    if !out.contains(p) {
      out.push(p)
    }
  }
  out
}

///|
/// `Cargo.toml` next to a package's `translation-config.toml`.
fn cargo_toml_beside(toml_path : String) -> String {
  match toml_path.rev_find("/") {
    None => "Cargo.toml"
    Some(i) => "\{toml_path[:i].to_owned()}/Cargo.toml"
  }
}

///|
/// Packages named by toml `external.*.module` that may be imported from
/// `pkg` without a cycle (their own closure does not reach `pkg`).
pub fn toml_external_packages(
  pkg : String,
  pkg_configs : Map[String, TranslationConfig],
) -> Array[String] {
  let out : Array[String] = []
  match pkg_configs.get(pkg) {
    None => ()
    Some(cfg) =>
      for _, p in cfg.toml_external {
        let back = match pkg_configs.get(p) {
          Some(pc) => pc.toml_external.values().any(fn(x) { x == pkg })
          None => false
        }
        if p != pkg &&
          pkg_configs.contains(p) &&
          !out.contains(p) &&
          !back &&
          !dep_closure(p, pkg_configs).contains(pkg) {
          out.push(p)
        }
      }
  }
  out
}

///|
/// Transitive `dep_packages` closure of `pkg` (excluding `pkg`).
pub fn dep_closure(
  pkg : String,
  pkg_configs : Map[String, TranslationConfig],
) -> Map[String, Bool] {
  let seen : Map[String, Bool] = Map([])
  let stack = [pkg]
  while stack.pop() is Some(p) {
    match pkg_configs.get(p) {
      None => ()
      Some(cfg) =>
        for d in cfg.dep_packages() {
          if d != pkg && !seen.contains(d) {
            seen.set(d, true)
            stack.push(d)
          }
        }
    }
  }
  if implicit_foundation(pkg, pkg_configs) {
    seen.set("Foundation", true)
    for d, _ in dep_closure("Foundation", pkg_configs) {
      if d != pkg {
        seen.set(d, true)
      }
    }
  }
  seen
}

///|
/// Every package outside Foundation's own closure may name Foundation
/// classes (NSObject root methods return `NSString`) even when its crate
/// lists no `objc2-foundation` dependency (AppTrackingTransparency).
pub fn implicit_foundation(
  pkg : String,
  pkg_configs : Map[String, TranslationConfig],
) -> Bool {
  pkg != "Foundation" &&
  pkg_configs.contains("Foundation") &&
  !dep_closure("Foundation", pkg_configs).contains(pkg)
}

///|
/// Classes this unit will emit (skiplist applied, required crates excluded).
pub fn TranslationConfig::own_emitted_classes(
  self : TranslationConfig,
  ir : HeaderIr,
) -> Array[String] {
  let applied = self.apply(ir)
  let out : Array[String] = []
  for cls in applied.classes {
    if cls.methods.length() > 0 {
      out.push(cls.name)
    }
  }
  // Enum newtypes (`emit_enum_structs`) resolve across packages like classes.
  for c in applied.constants {
    if is_enum_const(c) && !out.contains(c.group) {
      out.push(c.group)
    }
    // Option groups under `options:<Group>` (emit_typed_scalar.mbt).
    if is_options_const(c) && !out.contains(options_known_key(c.group)) {
      out.push(options_known_key(c.group))
    }
  }
  out
}

///|
pub fn load_config_file(path : String) -> Result[TranslationConfig, String] {
  match read_utf8_file(path) {
    Err(e) => Err(e)
    Ok(text) =>
      match parse_config(text) {
        Err(e) => Err(e)
        Ok(cfg) => {
          match read_utf8_file(cargo_toml_beside(path)) {
            Ok(cargo) => cfg.note_cargo_toml(cargo)
            Err(_) => ()
          }
          Ok(cfg)
        }
      }
  }
}

///|
fn check_nullability(s : String) -> Result[Unit, String] {
  if s == "nullable" || s == "nonnull" {
    Ok(())
  } else {
    Err("nullability must be \"nullable\" or \"nonnull\"")
  }
}

///|
/// TOML basic-string escape: `\n` / `\t` / `\r`; `\"` and `\\` are themselves.
fn toml_unescape(c : Char) -> Char {
  match c {
    'n' => '\n'
    't' => '\t'
    'r' => '\r'
    _ => c
  }
}
