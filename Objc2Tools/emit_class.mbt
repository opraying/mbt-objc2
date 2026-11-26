///|
/// Classes that have at least one method after allowlist/skip.
fn class_names_with_methods(classes : Array[ClassIr]) -> Map[String, Bool] {
  let names : Map[String, Bool] = Map([])
  for cls in classes {
    if cls.methods.length() > 0 {
      names.set(cls.name, true)
    }
  }
  names
}

///|
/// Superclass first so nested `sup` fields typecheck.
fn class_emit_order(
  classes : Array[ClassIr],
  names : Map[String, Bool],
  ir : HeaderIr,
) -> Array[ClassIr] {
  let pending : Array[ClassIr] = []
  for cls in classes {
    if cls.methods.length() > 0 {
      pending.push(cls)
    }
  }
  let ordered : Array[ClassIr] = []
  let placed : Map[String, Bool] = Map([])
  let mut rounds = 0
  while ordered.length() < pending.length() {
    rounds = rounds + 1
    if rounds > pending.length() + 2 {
      for cls in pending {
        if !placed.contains(cls.name) {
          ordered.push(cls)
          placed.set(cls.name, true)
        }
      }
      break
    }
    let mut progress = false
    for cls in pending {
      if placed.contains(cls.name) {
        continue
      }
      let ready = match nearest_emitted_super(cls, names, ir) {
        None => true
        Some(s) => placed.contains(s)
      }
      if ready {
        ordered.push(cls)
        placed.set(cls.name, true)
        progress = true
      }
    }
    if !progress {
      for cls in pending {
        if !placed.contains(cls.name) {
          ordered.push(cls)
          placed.set(cls.name, true)
        }
      }
    }
  }
  ordered
}

///|
/// Walk the IR super chain until an emitted class is found.
fn nearest_emitted_super(
  cls : ClassIr,
  names : Map[String, Bool],
  ir : HeaderIr,
) -> String? {
  walk_emitted_super(cls.super_name, names, ir)
}

///|
fn walk_emitted_super(
  super_name : String?,
  names : Map[String, Bool],
  ir : HeaderIr,
) -> String? {
  match super_name {
    None => None
    Some(s) =>
      if names.contains(s) {
        Some(s)
      } else {
        match ir.class(s) {
          None => None
          Some(sup) => walk_emitted_super(sup.super_name, names, ir)
        }
      }
  }
}

///|
fn trim_trailing_underscore(s : String) -> String {
  let chars = s.to_array()
  let mut n = chars.length()
  while n > 0 && chars[n - 1] == '_' {
    n = n - 1
  }
  if n == chars.length() {
    s
  } else if n == 0 {
    s
  } else {
    s[:n].to_owned()
  }
}

///|
/// `isEqualToString:` → `is_equal_to_string`. Class/instance collision
/// keeps `_cls` (same rule as the C symbol).
fn method_ident(selector : String, cls_suffix : Bool) -> String {
  let snake = trim_trailing_underscore(camel_to_snake(selector_ident(selector)))
  let name = if snake.is_empty() { "m" } else { mbt_safe_ident(snake) }
  if cls_suffix {
    "\{name}_cls"
  } else {
    name
  }
}

///|
fn stub_ident(
  class_name : String,
  selector : String,
  cls_suffix : Bool,
) -> String {
  let name = mbt_fn_name(class_name, selector)
  if cls_suffix {
    "\{name}_cls"
  } else {
    name
  }
}

///|
fn public_method_name(
  config : TranslationConfig,
  class_name : String,
  selector : String,
  cls_suffix : Bool,
) -> String {
  match config.method_renamed.get(item_key(class_name, selector)) {
    Some(name) => if cls_suffix { "\{name}_cls" } else { name }
    None => method_ident(selector, cls_suffix)
  }
}

///|
fn spelling_is_instancetype(spelling : String) -> Bool {
  spelling.has_prefix("instancetype")
}

///|
fn spelling_class_prefix(spelling : String, name : String) -> Bool {
  if !spelling.has_prefix(name) {
    false
  } else if spelling.length() == name.length() {
    true
  } else {
    let c = spelling.to_array()[name.length()]
    !is_ident_cont(c)
  }
}

///|
fn clean_objc_spelling(s : String) -> String {
  let mut cur = s.trim().to_owned()
  while true {
    if cur.has_prefix("const ") {
      cur = cur[6:].trim().to_owned()
    } else if cur.has_prefix("__kindof ") {
      cur = cur[9:].trim().to_owned()
    } else {
      break
    }
  }
  cur
}

///|
/// libdispatch object typedefs (and their ObjC expansion
/// `NSObject<OS_dispatch_x> *`) → the hand-written `Dispatch` handle type.
fn dispatch_handle_class(spelling : String) -> String? {
  match bare_c_spelling(spelling) {
    "dispatch_queue_t"
    | "dispatch_queue_main_t"
    | "dispatch_queue_global_t"
    | "dispatch_queue_serial_t"
    | "dispatch_queue_concurrent_t"
    | "dispatch_queue_serial_executor_t"
    | "dispatch_workloop_t" => Some("DispatchQueue")
    "dispatch_data_t" => Some("DispatchData")
    "dispatch_group_t" => Some("DispatchGroup")
    "dispatch_source_t" => Some("DispatchSource")
    "dispatch_semaphore_t" => Some("DispatchSemaphore")
    "dispatch_io_t" => Some("DispatchIO")
    _ => None
  }
}

///|
/// Handle types of the hand-written `Dispatch` package that generated
/// signatures use for libdispatch objects (`dispatch_handle_class`).
let dispatch_handle_types : Array[String] = [
  "DispatchQueue", "DispatchData", "DispatchGroup", "DispatchSource", "DispatchSemaphore",
  "DispatchIO",
]

///|
/// Make the `Dispatch` handles nameable from `pkg` (every framework
/// package except `Dispatch` itself and the runtime it depends on).
pub fn add_dispatch_externals(cfg : TranslationConfig, pkg : String) -> Unit {
  if pkg == "Dispatch" || pkg == "Objc2Runtime" || pkg == "Objc2Encode" {
    return
  }
  for n in dispatch_handle_types {
    if !cfg.is_external(n) {
      cfg.add_external(n, "Dispatch")
    }
  }
}

///|
/// `instancetype` → receiver class. `NSString *` → `NSString` when that
/// class is emitted here. Bare `id` → configured `root_class` if present.
fn named_objc_class(
  ty : TypeIr,
  self_class : String,
  names : Map[String, Bool],
  root_class : String?,
) -> String? {
  if encode_key(ty.encode) != "@" {
    return None
  }
  let clean = clean_objc_spelling(ty.spelling)
  if !self_class.is_empty() && spelling_is_instancetype(clean) {
    return Some(self_class)
  }
  // `dispatch_queue_t` / `NSObject<OS_dispatch_queue> *` → the Dispatch
  // package's handle, when this unit can name it (`dispatch_externals`).
  match dispatch_handle_class(clean) {
    Some(n) if names.contains(n) => return Some(n)
    _ => ()
  }
  // `id<MTLDevice>` / `id<NSCopying, MTLTexture>`: the first adopted
  // protocol that is an emitted (or dependency) type.
  if clean.has_prefix("id<") {
    match clean.find(">") {
      Some(end) =>
        for p in clean[3:end].split(",") {
          let p = p.trim().to_owned()
          // Value-like Foundation protocols (`id<NSCopying>` dictionary keys)
          // keep the root class: every class adopts them.
          let generic = p == "NSObject" ||
            p == "NSCopying" ||
            p == "NSMutableCopying" ||
            p == "NSCoding" ||
            p == "NSSecureCoding"
          if !generic && names.contains(p) {
            return Some(p)
          }
        }
      None => ()
    }
  }
  let mut best : String? = None
  let mut best_len = 0
  for name, _ in names {
    if spelling_class_prefix(clean, name) && name.length() > best_len {
      best = Some(name)
      best_len = name.length()
    }
  }
  match best {
    Some(n) => Some(n)
    None =>
      match root_class {
        Some(r) => if names.contains(r) { Some(r) } else { None }
        None => None
      }
  }
}

///|
fn public_return_type(ffi_ret : String, class_ret : String?) -> String {
  match class_ret {
    Some(c) =>
      if ffi_ret == "NullableObject" {
        "\{c}?"
      } else if ffi_ret == "Object" {
        c
      } else {
        ffi_ret
      }
    None => if ffi_ret == "NullableObject" { "Object?" } else { ffi_ret }
  }
}

///|
fn wrap_return(
  call : String,
  ffi_ret : String,
  class_ret : String?,
  what~ : String = "object",
) -> String {
  // A non-null (`Object`) result still crosses C as `NullableObject`
  // (`ffi_extern_ret`); nil aborts with "<what> returned nil".
  match class_ret {
    Some(c) =>
      if ffi_ret == "NullableObject" {
        "\{c}::adopt(\{call})"
      } else if ffi_ret == "Object" {
        "\{c}::from_object(@Objc2Runtime.nonnull_object(\{call}, \"\{what}\"))"
      } else {
        call
      }
    None =>
      if ffi_ret == "NullableObject" {
        "@Objc2Runtime.adopt_object(\{call})"
      } else if ffi_ret == "Object" {
        "@Objc2Runtime.nonnull_object(\{call}, \"\{what}\")"
      } else {
        call
      }
  }
}

///|
/// The `extern "C"` result type for a public FFI result type: non-null
/// objects still cross as `NullableObject` so nil is checked, not trusted.
fn ffi_extern_ret(ffi_ret : String) -> String {
  if ffi_ret == "Object" {
    "NullableObject"
  } else {
    ffi_ret
  }
}

///|
/// Emitted supers from nearest to root (`NSNumber` → `NSValue`, `NSObject`).
fn emitted_ancestor_names(
  cls : ClassIr,
  names : Map[String, Bool],
  ir : HeaderIr,
) -> Array[String] {
  let out : Array[String] = []
  let mut cur = nearest_emitted_super(cls, names, ir)
  let mut rounds = 0
  while rounds < 32 {
    rounds = rounds + 1
    match cur {
      None => break
      Some(s) => {
        out.push(s)
        match ir.class(s) {
          None => cur = None
          Some(c) => cur = nearest_emitted_super(c, names, ir)
        }
      }
    }
  }
  out
}

///|
/// Extra upcasts beyond the primary superclass chain: the other platform's
/// superclass chain (`!super:UIControl` from the union) and directly adopted
/// protocols (`!protocol:AXDataAxisDescriptor`) that are emitted here or in
/// a dependency package. Each becomes `as_<name>` via `from_object`.
fn extra_upcast_names(
  cls : ClassIr,
  names : Map[String, Bool],
  raw_ir : HeaderIr,
  ancestors : Array[String],
) -> Array[String] {
  let out : Array[String] = []
  let raw = match raw_ir.class(cls.name) {
    None => return out
    Some(c) => c
  }
  let taken : Map[String, Bool] = Map([])
  taken.set(cls.name.to_lower(), true)
  for a in ancestors {
    taken.set(a.to_lower(), true)
  }
  let push = fn(n : String) {
    if names.contains(n) && !taken.contains(n.to_lower()) {
      taken.set(n.to_lower(), true)
      out.push(n)
    }
  }
  for alt in ir_class_markers(raw, "super") {
    push(alt)
    let mut cur = raw_ir.class(alt)
    let mut rounds = 0
    while rounds < 32 {
      rounds = rounds + 1
      match cur {
        None => break
        Some(c) =>
          match c.super_name {
            None => break
            Some(s) => {
              push(s)
              cur = raw_ir.class(s)
            }
          }
      }
    }
  }
  out
}

///|
/// `@conforms:Class:Proto` pseudo functions (`clang_ir.c`) → class →
/// adopted protocols, in declaration order, deduplicated.
fn conformance_map(ir : HeaderIr) -> Map[String, Array[String]] {
  let out : Map[String, Array[String]] = Map([])
  for f in ir.functions {
    if !f.name.has_prefix("@conforms:") {
      continue
    }
    let rest = f.name["@conforms:".length():].to_owned()
    match rest.split_once(":") {
      None => ()
      Some((cls, _)) => {
        let c = cls.to_owned()
        let p = f.return_ty.spelling
        match out.get(c) {
          Some(xs) => if !xs.contains(p) { xs.push(p) }
          None => out.set(c, [p])
        }
      }
    }
  }
  out
}

///|
/// Protocols adopted by `cls` or a superclass in this IR that are emitted
/// types here (or external): `CALayer` → `CAMediaTiming`.
fn class_protocol_upcasts(
  cls : ClassIr,
  names : Map[String, Bool],
  ir : HeaderIr,
  conforms : Map[String, Array[String]],
  ancestors : Array[String],
) -> Array[String] {
  let out : Array[String] = []
  let mut cur : ClassIr? = Some(cls)
  let mut rounds = 0
  while rounds < 32 {
    rounds = rounds + 1
    match cur {
      None => break
      Some(c) => {
        match conforms.get(c.name) {
          Some(ps) =>
            for p in ps {
              if p != cls.name &&
                p != "NSObject" &&
                names.contains(p) &&
                !ancestors.contains(p) &&
                !out.contains(p) {
                out.push(p)
              }
            }
          None => ()
        }
        cur = match c.super_name {
          None => None
          Some(s) => ir.class(s)
        }
      }
    }
  }
  out
}

///|
fn qualify_is_trait(config : TranslationConfig, name : String) -> String {
  match config.external_class.get(name) {
    None => "Is\{name}"
    Some(pkg) => "@\{pkg}.Is\{name}"
  }
}

///|
fn emit_class_type(
  cls : ClassIr,
  names : Map[String, Bool],
  raw_ir : HeaderIr,
  ir : HeaderIr,
  config : TranslationConfig,
  used_meth : Map[String, Bool],
  conforms : Map[String, Array[String]],
) -> String {
  let buf = StringBuilder()
  ignore(ir)
  ignore(conforms.length())
  // Walk supers in the raw IR: the chain continues through classes owned by
  // other packages (`MXUnitSignalBars` → `NSDimension` → `NSUnit` → `NSObject`).
  let ancestors = emitted_ancestor_names(cls, names, raw_ir)
  buf.write_string("pub struct \{cls.name}(Object)\n\n")
  buf.write_string(
    "pub fn \{cls.name}::from_object(obj : Object) -> \{cls.name} {\n",
  )
  buf.write_string("  \{cls.name}(obj)\n")
  buf.write_string("}\n\n")
  buf.write_string(
    "pub fn \{cls.name}::as_object(self : \{cls.name}) -> Object {\n",
  )
  buf.write_string("  self.0\n")
  buf.write_string("}\n\n")
  for a in ancestors {
    let qa = config.qualify(a)
    buf.write_string(
      "pub fn \{cls.name}::as_\{a.to_lower()}(self : \{cls.name}) -> \{qa} {\n",
    )
    buf.write_string("  \{qa}::from_object(self.0)\n")
    buf.write_string("}\n\n")
  }
  let extras = extra_upcast_names(cls, names, raw_ir, ancestors)
  for x in extras {
    let lower = x.to_lower()
    if used_meth.contains("as_\{lower}") &&
      !used_meth.contains("@upcast:\{lower}") {
      continue
    }
    let qx = config.qualify(x)
    buf.write_string(
      "pub fn \{cls.name}::as_\{lower}(self : \{cls.name}) -> \{qx} {\n",
    )
    buf.write_string("  \{qx}::from_object(self.as_object())\n")
    buf.write_string("}\n\n")
  }
  // `external_class` only holds the dependency closure (main.mbt), so any
  // protocol it names is importable without a cycle.
  for p in class_protocol_upcasts(cls, names, raw_ir, conforms, ancestors) {
    let m = "as_\{p.to_lower()}"
    if used_meth.contains(m) || extras.contains(p) {
      continue
    }
    used_meth.set(m, true)
    let qp = config.qualify(p)
    buf.write_string(
      "pub fn \{cls.name}::\{m}(self : \{cls.name}) -> \{qp} {\n",
    )
    buf.write_string("  \{qp}::from_object(self.as_object())\n")
    buf.write_string("}\n\n")
  }
  buf.write_string(
    "pub fn \{cls.name}::adopt(p : NullableObject) -> \{cls.name}? {\n",
  )
  buf.write_string("  match @Objc2Runtime.adopt_object(p) {\n")
  buf.write_string("    None => None\n")
  buf.write_string("    Some(o) => Some(\{cls.name}::from_object(o))\n")
  buf.write_string("  }\n")
  buf.write_string("}\n\n")
  buf.write_string(
    "pub fn \{cls.name}::static_class() -> @Objc2Runtime.Class? {\n",
  )
  buf.write_string(
    "  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b\"\{cls.name}\"))\n",
  )
  buf.write_string("}\n\n")
  if !used_meth.contains("cast") &&
    config.handwritten_methods.get("\{cls.name}\tcast") != Some(true) {
    buf.write_string(
      "pub fn[S : @Objc2Runtime.ObjCObject] \{cls.name}::cast(x : S) -> \{cls.name}? {\n",
    )
    buf.write_string("  @Objc2Runtime.cast(x)\n")
    buf.write_string("}\n\n")
  }
  buf.write_string(
    "pub impl @Objc2Runtime.ObjCObject for \{cls.name} with as_object(self) {\n",
  )
  buf.write_string("  self.as_object()\n")
  buf.write_string("}\n\n")
  buf.write_string(
    "pub impl @Objc2Runtime.ObjCObject for \{cls.name} with from_object(obj) {\n",
  )
  buf.write_string("  \{cls.name}::from_object(obj)\n")
  buf.write_string("}\n\n")
  buf.write_string(
    "pub impl @Objc2Runtime.ObjCObject for \{cls.name} with static_class() {\n",
  )
  buf.write_string("  \{cls.name}::static_class()\n")
  buf.write_string("}\n\n")
  if !used_meth.contains("tap") &&
    config.handwritten_methods.get("\{cls.name}\ttap") != Some(true) {
    buf.write_string(
      "pub extend \{cls.name} with @Objc2Runtime.ObjCObject::{tap}\n\n",
    )
  }
  buf.write_string("pub impl Eq for \{cls.name} with equal(self, other) {\n")
  buf.write_string(
    "  @Objc2Runtime.object_is_equal(self.as_object(), other.as_object())\n",
  )
  buf.write_string("}\n\n")
  if !used_meth.contains("equal") && !used_meth.contains("not_equal") {
    buf.write_string("pub extend \{cls.name} with Eq::{equal, not_equal}\n\n")
  } else if !used_meth.contains("equal") {
    buf.write_string("pub extend \{cls.name} with Eq::{equal}\n\n")
  } else if !used_meth.contains("not_equal") {
    buf.write_string("pub extend \{cls.name} with Eq::{not_equal}\n\n")
  }
  buf.write_string(
    "pub impl Hash for \{cls.name} with hash_combine(self, hasher) {\n",
  )
  buf.write_string(
    "  hasher.combine_int(@Objc2Runtime.object_hash(self.as_object()))\n",
  )
  buf.write_string("}\n\n")
  if !used_meth.contains("hash_combine") && !used_meth.contains("hash") {
    buf.write_string(
      "pub extend \{cls.name} with Hash::{hash_combine, hash}\n\n",
    )
  } else if !used_meth.contains("hash_combine") {
    buf.write_string("pub extend \{cls.name} with Hash::{hash_combine}\n\n")
  }
  buf.write_string(
    "pub impl Show for \{cls.name} with output(self, logger) {\n",
  )
  buf.write_string(
    "  logger.write_string(@Objc2Runtime.object_description_string(self.as_object()))\n",
  )
  buf.write_string("}\n")
  if !used_meth.contains("output") && !used_meth.contains("to_string") {
    buf.write_string(
      "\npub extend \{cls.name} with Show::{output, to_string}\n",
    )
  } else if !used_meth.contains("to_string") {
    buf.write_string("\npub extend \{cls.name} with Show::{to_string}\n")
  } else if !used_meth.contains("output") {
    buf.write_string("\npub extend \{cls.name} with Show::{output}\n")
  }
  if is_main_thread_class(cls, raw_ir, config) {
    buf.write_string(
      "\npub impl @Objc2Runtime.MainThreadOnly for \{cls.name} with mtm(_self) {\n  @Objc2Runtime.MainThreadMarker::assert_main()\n}\n",
    )
    if !used_meth.contains("mtm") &&
      config.handwritten_methods.get("\{cls.name}\tmtm") != Some(true) {
      buf.write_string(
        "\npub extend \{cls.name} with @Objc2Runtime.MainThreadOnly::{mtm}\n",
      )
    }
    if !used_meth.contains("new_on_main") &&
      config.handwritten_methods.get("\{cls.name}\tnew_on_main") != Some(true) {
      buf.write_string(
        "\npub fn \{cls.name}::new_on_main(mtm : @Objc2Runtime.MainThreadMarker) -> \{cls.name} {\n  @Objc2Runtime.nonnull_result(mtm.new_instance(), \"\{cls.name}::new\")\n}\n",
      )
    }
    if !used_meth.contains("alloc_on_main") &&
      config.handwritten_methods.get("\{cls.name}\talloc_on_main") != Some(true) {
      buf.write_string(
        "\npub fn \{cls.name}::alloc_on_main(mtm : @Objc2Runtime.MainThreadMarker) -> \{cls.name} {\n  @Objc2Runtime.nonnull_result(mtm.alloc(), \"\{cls.name}::alloc\")\n}\n",
      )
    }
  }
  let is_trait = "Is\{cls.name}"
  let as_self = "as_\{cls.name.to_lower()}"
  if !names.contains(is_trait) &&
    !config.is_external(is_trait) &&
    !dispatch_handle_types.contains(cls.name) {
    buf.write_string(
      "\npub(open) trait \{is_trait} {\n  \{as_self}(Self) -> \{cls.name}\n}\n",
    )
    buf.write_string(
      "\npub impl \{is_trait} for \{cls.name} with \{as_self}(self) {\n  self\n}\n",
    )
    if !used_meth.contains(as_self) &&
      config.handwritten_methods.get("\{cls.name}\t\{as_self}") != Some(true) {
      buf.write_string(
        "\npub extend \{cls.name} with \{is_trait}::{\{as_self}}\n",
      )
    }
  }
  for a in ancestors {
    let anc_trait = "Is\{a}"
    if !names.contains(anc_trait) &&
      !config.is_external(anc_trait) &&
      !dispatch_handle_types.contains(a) {
      let qual_is_a = qualify_is_trait(config, a)
      buf.write_string(
        "\npub impl \{qual_is_a} for \{cls.name} with as_\{a.to_lower()}(self) {\n  self.as_\{a.to_lower()}()\n}\n",
      )
    }
  }
  buf.to_string()
}
