///|
/// Typed method implementations for classes declared from MoonBit
/// (`@Objc2Runtime.ClassDecl`): every protocol instance method, and every
/// instance method of a `class.X.subclassable` class, whose SDK encoding
/// has an IMP trampoline gets
/// `pub fn P::on_<method>(decl, f : (P, typed args) -> R) -> ClassDecl`.
/// The selector and shape come from the method's IR, never handwritten.

///|
/// `Methods::add_*` builder for a shape: return kind (`v` `B` `@` `q` `d`)
/// and argument kinds (`@` id, `q` 64-bit integer, `d` double, `R` CGRect,
/// `S` CGSize).
fn impl_add_fn(ret : Char, args : String) -> String? {
  match (ret, args) {
    ('v', "") => Some("add_void")
    ('v', "@") => Some("add_void_id")
    ('v', "@@") => Some("add_void_id_id")
    ('v', "@@@") => Some("add_void_id_id_id")
    ('v', "@q") => Some("add_void_id_i64")
    ('v', "@@q") => Some("add_void_id_id_i64")
    ('v', "@@@q") => Some("add_void_id_id_id_i64")
    ('v', "@d") => Some("add_void_id_f64")
    ('v', "R") => Some("add_void_rect")
    ('v', "@R") => Some("add_void_id_rect")
    ('v', "S") => Some("add_void_size")
    ('v', "@S") => Some("add_void_id_size")
    ('B', "") => Some("add_bool")
    ('B', "@") => Some("add_bool_id")
    ('B', "@@") => Some("add_bool_id_id")
    ('@', "") => Some("add_id")
    ('@', "@") => Some("add_id_id")
    ('@', "@@") => Some("add_id_id_id")
    ('@', "@q") => Some("add_id_id_i64")
    ('@', "@@q") => Some("add_id_id_id_i64")
    ('q', "") => Some("add_i64")
    ('q', "@") => Some("add_i64_id")
    ('q', "@q") => Some("add_i64_id_i64")
    ('d', "@q") => Some("add_f64_id_i64")
    _ => None
  }
}

///|
/// Kind of one argument / return encode: `@` `q` (`Q` for unsigned)
/// `d` `R` `S` `B` `v`; `None` when no trampoline lane fits.
fn impl_kind(encode : String) -> Char? {
  let k = encode_key(encode)
  if k == "@" {
    Some('@')
  } else if k == "q" {
    Some('q')
  } else if k == "Q" {
    Some('Q')
  } else if k == "d" {
    Some('d')
  } else if k == "B" || k == "c" {
    Some('B')
  } else if k == "v" {
    Some('v')
  } else if k.has_prefix("{CGRect=") {
    Some('R')
  } else if k.has_prefix("{CGSize=") {
    Some('S')
  } else {
    None
  }
}

///|
fn impl_obj_type(
  ty : TypeIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> String {
  match named_objc_class(ty, "", names, config.root_class_name()) {
    Some(c) => config.qualify(c)
    None => "Object"
  }
}

///|
/// The `on_*` hook for `meth` of `owner` (`None` when its shape has no
/// trampoline, or for class methods and +1 families).
fn emit_impl_hook(
  owner : String,
  is_protocol : Bool,
  meth : MethodIr,
  hook : String,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> String? {
  if meth.class_method || !(retain_family(meth.selector) is Other) {
    return None
  }
  let ret = match impl_kind(meth.return_ty.encode) {
    Some(k) if k != 'R' && k != 'S' => k
    _ => return emit_inv_hook(owner, is_protocol, meth, hook, names, config)
  }
  let kinds : Array[Char] = []
  for a in meth.args {
    match impl_kind(a.ty.encode) {
      Some(k) if k != 'B' && k != 'v' => kinds.push(k)
      _ => return emit_inv_hook(owner, is_protocol, meth, hook, names, config)
    }
  }
  let shape = StringBuilder()
  for k in kinds {
    shape.write_char(if k == 'Q' { 'q' } else { k })
  }
  let ret_shape = if ret == 'Q' { 'q' } else { ret }
  let add_fn = match impl_add_fn(ret_shape, shape.to_string()) {
    Some(f) => f
    None => return emit_inv_hook(owner, is_protocol, meth, hook, names, config)
  }
  let lam : Array[String] = ["me"]
  let tys : Array[String] = [owner]
  let conv : Array[String] = ["\{owner}::from_object(me)"]
  let guards : Array[String] = []
  let default = match ret {
    'v' => "return"
    'B' => "return false"
    '@' => "return None"
    'q' | 'Q' => "return 0L"
    _ => "return 0.0"
  }
  for i, k in kinds {
    let v = "a\{i}"
    match k {
      '@' => {
        lam.push(v)
        let t = impl_obj_type(meth.args[i].ty, names, config)
        let nullable = meth.args[i].ty.nullability == Some("nullable")
        if nullable {
          tys.push("\{t}?")
          conv.push(
            if t == "Object" {
              v
            } else {
              "\{v}.map(fn(x) { \{t}::from_object(x) })"
            },
          )
        } else {
          tys.push(t)
          guards.push("      guard \{v} is Some(\{v}) else { \{default} }")
          conv.push(if t == "Object" { v } else { "\{t}::from_object(\{v})" })
        }
      }
      'q' | 'Q' if typed_scalar_of(
          meth.args[i].ty.encode,
          meth.args[i].ty.spelling,
        )
        is Some(ts) => {
        lam.push(v)
        tys.push(ts.pub_ty())
        conv.push(ts.from_i64(v))
      }
      'q' => {
        lam.push(v)
        tys.push("Int64")
        conv.push(v)
      }
      'Q' => {
        lam.push(v)
        tys.push("UInt64")
        conv.push("\{v}.reinterpret_as_uint64()")
      }
      'd' => {
        lam.push(v)
        tys.push("Double")
        conv.push(v)
      }
      'R' => {
        lam.push("\{v}x, \{v}y, \{v}w, \{v}h")
        tys.push("@CoreFoundation.CGRect")
        conv.push("@CoreFoundation.CGRect::new(\{v}x, \{v}y, \{v}w, \{v}h)")
      }
      _ => {
        lam.push("\{v}w, \{v}h")
        tys.push("@CoreFoundation.CGSize")
        conv.push("@CoreFoundation.CGSize::new(\{v}w, \{v}h)")
      }
    }
  }
  let call = "f(\{conv.join(", ")})"
  let ret_ts = typed_scalar_of(meth.return_ty.encode, meth.return_ty.spelling)
  let (ret_ty, body) = match ret {
    'q' | 'Q' if ret_ts is Some(ts) => (ts.pub_ty(), ts.to_i64(call))
    'v' => ("Unit", call)
    'B' => ("Bool", call)
    '@' => {
      let t = impl_obj_type(meth.return_ty, names, config)
      ("\{t}?", "\{call}.map(fn(x) { x.as_object() })")
    }
    'q' => ("Int64", call)
    'Q' => ("UInt64", "\{call}.reinterpret_as_int64()")
    _ => ("Double", call)
  }
  let conform = if is_protocol { ".conform(\"\{owner}\")" } else { "" }
  let what = if is_protocol { "protocol" } else { "override of" }
  let lines = [
    "///|",
    "/// Implement `-\{meth.selector}` (\{what} `\{owner}`) on the class `decl`",
    "/// declares; selector and `@encode` from the SDK. A `nil` for a non-null",
    "/// argument skips `f`.",
    "pub fn \{owner}::\{hook}(decl : @Objc2Runtime.ClassDecl, f : (\{tys.join(", ")}) -> \{ret_ty}) -> @Objc2Runtime.ClassDecl {",
    "  decl\{conform}.with_methods(fn(m) {",
    "    m.\{add_fn}(\"\{meth.selector}\", fn(\{lam.join(", ")}) {",
  ]
  for g in guards {
    lines.push(g)
  }
  lines.push("      \{body}")
  lines.push("    })")
  lines.push("  })")
  lines.push("}")
  Some(lines.join("\n"))
}

///|
/// `C::subclass(name)` for a `class.C.subclassable` class.
fn emit_subclass_fn(owner : String) -> String {
  "///|\n/// Declare a MoonBit subclass of `\{owner}` named `name`; add overrides with\n/// `\{owner}::on_*` (and protocol `on_*`), then `instance()`.\npub fn \{owner}::subclass(name : String) -> @Objc2Runtime.ClassDecl {\n  @Objc2Runtime.ClassDecl::deriving(name, \{owner}::static_class())\n}"
}

///|
/// `C::subclass_anonymous()` for a `class.C.subclassable` class.
fn emit_subclass_anonymous_fn(owner : String) -> String {
  "///|\n/// Declare an anonymous MoonBit subclass of `\{owner}`; identical override\n/// sets share one canonical Objective-C class (zero per-instance class leak).\npub fn \{owner}::subclass_anonymous() -> @Objc2Runtime.ClassDecl {\n  @Objc2Runtime.ClassDecl::deriving_anonymous(\{owner}::static_class())\n}"
}

///|
/// `P::implement(configure)` for an Objective-C `@protocol`.
fn emit_protocol_implement_fn(owner : String) -> String {
  "///|\n/// Create an anonymous `NSObject` conforming to `\{owner}` configured with\n/// `\{owner}::on_*` hooks. Identical hook sets share one canonical Objective-C\n/// class (exact `-respondsToSelector:` with zero per-instance class allocation).\npub fn \{owner}::implement(\n  configure : (@Objc2Runtime.ClassDecl) -> @Objc2Runtime.ClassDecl,\n) -> \{owner} {\n  let decl = configure(@Objc2Runtime.ClassDecl::anonymous().conform(\"\{owner}\"))\n  \{owner}::from_object(\n    @Objc2Runtime.nonnull_result(decl.instance(), \"\{owner}::implement\"),\n  )\n}"
}

///|
/// `@protocol` IR: no superclass and not a root class.
fn is_protocol_ir(cls : ClassIr, config : TranslationConfig) -> Bool {
  cls.super_name is None &&
  cls.name != "NSObject" &&
  cls.name != "NSProxy" &&
  config.root_class_name() != Some(cls.name)
}

///|
/// `on_*` hooks (and `subclass` / `subclass_anonymous` / `implement`) for one
/// emitted class / protocol. Names are taken after the class's own methods,
/// never shadowing one.
fn impl_hook_chunks(
  cls : ClassIr,
  pending : Array[(MethodIr, String)],
  used_meth : Map[String, Bool],
  names : Map[String, Bool],
  config : TranslationConfig,
) -> Array[String] {
  let out : Array[String] = []
  let is_protocol = is_protocol_ir(cls, config)
  let subclassable = config.class_subclassable.get(cls.name) == Some(true)
  if !is_protocol && !subclassable {
    return out
  }
  if subclassable && !used_meth.contains("subclass") {
    used_meth.set("subclass", true)
    out.push(emit_subclass_fn(cls.name))
  }
  if subclassable &&
    !used_meth.contains("subclass_anonymous") &&
    config.handwritten_methods.get("\{cls.name}\tsubclass_anonymous") !=
    Some(true) {
    used_meth.set("subclass_anonymous", true)
    out.push(emit_subclass_anonymous_fn(cls.name))
  }
  if is_protocol &&
    !used_meth.contains("implement") &&
    config.handwritten_methods.get("\{cls.name}\timplement") != Some(true) {
    used_meth.set("implement", true)
    out.push(emit_protocol_implement_fn(cls.name))
  }
  // Short names first (`on_number_of_rows_in_section`), long form when the
  // short one collides inside this owner.
  let short_count : Map[String, Int32] = Map([])
  let shorts = pending.map(fn(item) {
    let s = impl_short_name(item.0, item.1)
    short_count.set(s, short_count.get(s).unwrap_or(0) + 1)
    s
  })
  let long_names : Map[String, Bool] = Map([])
  for item in pending {
    long_names.set(item.1, true)
  }
  // Shorter still: the fewest leading selector pieces (after the sender)
  // that no other hook of this owner shares, Swift-style
  // (`tableView:willDisplayCell:forRowAtIndexPath:` → `will_display_cell`,
  // `URLSession:task:didSendBodyData:…` → `task_did_send_body_data`).
  let prefixes = pending.map(fn(item) { impl_piece_prefixes(item.0) })
  let prefix_count : Map[String, Int32] = Map([])
  for ps in prefixes {
    for p in ps {
      prefix_count.set(p, prefix_count.get(p).unwrap_or(0) + 1)
    }
  }
  for i, item in pending {
    let (meth, long) = item
    let s = shorts[i]
    let short = if s != long &&
      short_count.get(s) == Some(1) &&
      !long_names.contains(s) &&
      !used_meth.contains("on_\{s}") {
      s
    } else {
      long
    }
    let pick = prefixes[i]
      .iter()
      .find_first(fn(p) {
        p.length() < short.length() &&
        prefix_count.get(p) == Some(1) &&
        short_count.get(p) is None &&
        !long_names.contains(p) &&
        !used_meth.contains("on_\{p}")
      })
    let name = match pick {
      Some(p) => p
      None => short
    }
    let hook = "on_\{name}"
    if used_meth.contains(hook) {
      continue
    }
    match emit_impl_hook(cls.name, is_protocol, meth, hook, names, config) {
      Some(code) => {
        used_meth.set(hook, true)
        out.push(code)
      }
      None => ()
    }
  }
  out
}

///|
/// First segment of an IR encode (Block encodes carry their signature after
/// a tab), type qualifiers dropped.
fn inv_encode(encode : String) -> String {
  let k = encode_key(encode)
  let first = match k.split("\t").next() {
    Some(s) => s.to_owned()
    None => k
  }
  let mut i = 0
  let chars = first.to_array()
  while i < chars.length() && "rnNoORVA".contains_char(chars[i]) {
    i = i + 1
  }
  chars_slice(chars, i, chars.length())
}

///|
/// MoonBit type and `Invocation` read of a scalar argument / result kind;
/// `None` when unsupported. `(type, read(i), to_int64(v))`.
fn inv_scalar(
  enc : String,
) -> (String, (String) -> String, (String) -> String)? {
  match enc {
    "B" | "c" =>
      Some(
        (
          "Bool",
          fn(i) { "inv.arg_bool(\{i})" },
          fn(v) { "if \{v} { 1L } else { 0L }" },
        ),
      )
    "q" | "l" => Some(("Int64", fn(i) { "inv.arg_int(\{i})" }, fn(v) { v }))
    "Q" | "L" =>
      Some(
        (
          "UInt64",
          fn(i) { "inv.arg_uint(\{i})" },
          fn(v) { "\{v}.reinterpret_as_int64()" },
        ),
      )
    "i" | "s" =>
      Some(
        (
          "Int",
          fn(i) { "inv.arg_int(\{i}).to_int()" },
          fn(v) { "\{v}.to_int64()" },
        ),
      )
    "I" | "S" | "C" =>
      Some(
        (
          "UInt",
          fn(i) { "inv.arg_int(\{i}).to_int().reinterpret_as_uint()" },
          fn(v) { "\{v}.to_uint64().reinterpret_as_int64()" },
        ),
      )
    "d" => Some(("Double", fn(i) { "inv.arg_double(\{i})" }, fn(v) { v }))
    "f" =>
      Some(
        (
          "Float",
          fn(i) { "Float::from_double(inv.arg_double(\{i}))" },
          fn(v) { v },
        ),
      )
    _ => None
  }
}

///|
/// A Block argument as a MoonBit closure over a `block_call_*` helper:
/// `(closure type, wrap(block_var))`; `None` when no helper fits.
fn inv_block_closure(
  ty : TypeIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, (String) -> String)? {
  let (ret, bargs) = match parse_block_sig(ty.encode) {
    Some(x) => x
    None => return None
  }
  if encode_key(ret) != "v" {
    return None
  }
  let kinds : Array[String] = []
  let tys : Array[String] = []
  let vars : Array[String] = []
  let pass : Array[String] = []
  for i, b in bargs {
    let e = inv_encode(b.encode)
    let v = "x\{i}"
    vars.push(v)
    if e == "@" {
      let t = impl_obj_type(b, names, config)
      kinds.push("id")
      tys.push("\{t}?")
      pass.push(
        if t == "Object" {
          v
        } else {
          "\{v}.map(fn(o) { o.as_object() })"
        },
      )
    } else if e == "B" || e == "c" {
      kinds.push("bool")
      tys.push("Bool")
      pass.push(v)
    } else if (e == "q" || e == "Q" || e == "l" || e == "L") &&
      typed_scalar_of(e, b.spelling) is Some(ts) {
      kinds.push("i64")
      tys.push(ts.pub_ty())
      pass.push(ts.to_i64(v))
    } else if e == "q" || e == "l" {
      kinds.push("i64")
      tys.push("Int64")
      pass.push(v)
    } else if e == "Q" || e == "L" {
      kinds.push("i64")
      tys.push("UInt64")
      pass.push("\{v}.reinterpret_as_int64()")
    } else if e == "d" {
      kinds.push("f64")
      tys.push("Double")
      pass.push(v)
    } else if e == "i" {
      kinds.push("i32")
      tys.push("Int")
      pass.push(v)
    } else if e == "I" {
      kinds.push("u32")
      tys.push("UInt")
      pass.push(v)
    } else {
      return None
    }
  }
  let key = kinds.join("_")
  let helper = match key {
    "" => "block_call_void"
    "id" => "block_call_id"
    "id_id" => "block_call_id_id"
    "id_id_id" => "block_call_id_id_id"
    "bool" => "block_call_bool"
    "bool_id" => "block_call_bool_id"
    "i64" => "block_call_i64"
    "i64_id" => "block_call_i64_id"
    "id_bool" => "block_call_id_bool"
    "f64" => "block_call_f64"
    "id_f64" => "block_call_id_f64"
    "i32" => "block_call_i32"
    "u32" => "block_call_u32"
    _ => return None
  }
  let args_s = if pass.is_empty() { "" } else { ", \{pass.join(", ")}" }
  Some(
    (
      "(\{tys.join(", ")}) -> Unit",
      fn(b) {
        "fn(\{vars.join(", ")}) { @Objc2Runtime.\{helper}(\{b}\{args_s}) }"
      },
    ),
  )
}

///|
fn is_inv_nsrange(enc : String, ty : TypeIr) -> Bool {
  enc.has_prefix("{_NSRange=") ||
  enc.has_prefix("{NSRange=") ||
  (
    (enc.has_prefix("{?=QQ}") || enc.has_prefix("{?=qq}")) &&
    ty.spelling.contains("NSRange")
  )
}

///|
fn is_inv_cfrange(enc : String, ty : TypeIr) -> Bool {
  enc.has_prefix("{_CFRange=") ||
  enc.has_prefix("{CFRange=") ||
  (
    (enc.has_prefix("{?=qq}") || enc.has_prefix("{?=QQ}")) &&
    ty.spelling.contains("CFRange")
  )
}

///|
/// Invocation-based hook (`Methods::add_invocation`) for shapes without a
/// fixed trampoline: `BOOL` / small-integer / `float` / `SEL` / struct
/// arguments, struct returns (`CGRect`/`CGPoint`/`CGSize`/`NSRange`/`CFRange`),
/// pointer/CF-opaque arguments & returns, and Blocks (`decisionHandler`,
/// `completionHandler`) as closures.
fn emit_inv_hook(
  owner : String,
  is_protocol : Bool,
  meth : MethodIr,
  hook : String,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> String? {
  let types = StringBuilder()
  let ret_enc = inv_encode(meth.return_ty.encode)
  types.write_string(ret_enc)
  types.write_string("@:")
  let tys : Array[String] = [owner]
  let conv : Array[String] = ["\{owner}::from_object(me)"]
  let pre : Array[String] = []
  let default = "return"
  for i, a in meth.args {
    let e = inv_encode(a.ty.encode)
    if e.contains("\"") || e.contains("\\") || e.is_empty() {
      return None
    }
    types.write_string(e)
    let v = "a\{i}"
    let nullable = a.ty.nullability == Some("nullable")
    if e == "@" {
      let t = impl_obj_type(a.ty, names, config)
      if nullable {
        tys.push("\{t}?")
        pre.push(
          if t == "Object" {
            "      let \{v} = inv.arg_object(\{i})"
          } else {
            "      let \{v} = inv.arg_object(\{i}).map(fn(x) { \{t}::from_object(x) })"
          },
        )
      } else {
        tys.push(t)
        pre.push(
          "      guard inv.arg_object(\{i}) is Some(\{v}) else { \{default} }",
        )
        if t != "Object" {
          pre.push("      let \{v} = \{t}::from_object(\{v})")
        }
      }
      conv.push(v)
    } else if e.has_prefix("@?") {
      match inv_block_closure(a.ty, names, config) {
        Some((cty, wrap)) =>
          if nullable {
            tys.push("(\{cty})?")
            pre.push(
              "      let \{v} = inv.arg_block(\{i}).map(fn(b) { \{wrap("b")} })",
            )
            conv.push(v)
          } else {
            tys.push(cty)
            pre.push(
              "      guard inv.arg_block(\{i}) is Some(\{v}) else { \{default} }",
            )
            conv.push(wrap(v))
          }
        None =>
          if nullable {
            tys.push("@Objc2Runtime.Block?")
            pre.push("      let \{v} = inv.arg_block(\{i})")
            conv.push(v)
          } else {
            tys.push("@Objc2Runtime.Block")
            pre.push(
              "      guard inv.arg_block(\{i}) is Some(\{v}) else { \{default} }",
            )
            conv.push(v)
          }
      }
    } else if e == ":" {
      tys.push("@Objc2Runtime.Sel")
      conv.push("inv.arg_sel(\{i})")
    } else if e.has_prefix("{CGRect=") {
      tys.push("@CoreFoundation.CGRect")
      pre.push("      let \{v} = inv.arg_doubles(\{i}, 4)")
      conv.push(
        "@CoreFoundation.CGRect::new(\{v}[0], \{v}[1], \{v}[2], \{v}[3])",
      )
    } else if e.has_prefix("{CGPoint=") {
      tys.push("@CoreFoundation.CGPoint")
      pre.push("      let \{v} = inv.arg_doubles(\{i}, 2)")
      conv.push("@CoreFoundation.CGPoint::new(\{v}[0], \{v}[1])")
    } else if e.has_prefix("{CGSize=") {
      tys.push("@CoreFoundation.CGSize")
      pre.push("      let \{v} = inv.arg_doubles(\{i}, 2)")
      conv.push("@CoreFoundation.CGSize::new(\{v}[0], \{v}[1])")
    } else if is_inv_nsrange(e, a.ty) {
      tys.push("@Foundation.NSRange")
      pre.push("      let \{v} = inv.arg_u64s(\{i}, 2)")
      conv.push(
        "@Foundation.NSRange::new(\{v}[0].reinterpret_as_uint64(), \{v}[1].reinterpret_as_uint64())",
      )
    } else if is_inv_cfrange(e, a.ty) {
      tys.push("@CoreFoundation.CFRange")
      pre.push("      let \{v} = inv.arg_u64s(\{i}, 2)")
      conv.push("@CoreFoundation.CFRange::new(\{v}[0], \{v}[1])")
    } else if typed_scalar_of(e, a.ty.spelling) is Some(ts) {
      tys.push(ts.pub_ty())
      conv.push(ts.from_i64("inv.arg_int(\{i})"))
    } else if e.has_prefix("^") && named_opaque_mbt(a.ty) is Some(t) {
      if nullable {
        tys.push("\{t}?")
        pre.push("      let \{v}_p = inv.arg_ptr(\{i})")
        conv.push(
          "if @Objc2Runtime.ptr_is_null(\{v}_p) { None } else { Some(\{t}::from_ptr(\{v}_p)) }",
        )
      } else {
        tys.push(t)
        conv.push("\{t}::from_ptr(inv.arg_ptr(\{i}))")
      }
    } else if e.has_prefix("^") {
      tys.push("@Objc2Runtime.Ptr")
      conv.push("inv.arg_ptr(\{i})")
    } else {
      match inv_scalar(e) {
        Some((t, read, _)) => {
          tys.push(t)
          conv.push(read(i.to_string()))
        }
        None => return None
      }
    }
  }
  let call = "f(\{conv.join(", ")})"
  let (ret_ty, body) = if ret_enc == "v" {
    ("Unit", call)
  } else if ret_enc == "@" {
    let t = impl_obj_type(meth.return_ty, names, config)
    ("\{t}?", "inv.set_return_object(\{call}.map(fn(x) { x.as_object() }))")
  } else if ret_enc == "d" {
    ("Double", "inv.set_return_double(\{call})")
  } else if ret_enc == "f" {
    ("Float", "inv.set_return_double(\{call}.to_double())")
  } else if ret_enc.has_prefix("{CGRect=") {
    (
      "@CoreFoundation.CGRect", "inv.set_return_doubles([r.origin.x, r.origin.y, r.size.width, r.size.height])",
    )
  } else if ret_enc.has_prefix("{CGPoint=") {
    ("@CoreFoundation.CGPoint", "inv.set_return_doubles([r.x, r.y])")
  } else if ret_enc.has_prefix("{CGSize=") {
    ("@CoreFoundation.CGSize", "inv.set_return_doubles([r.width, r.height])")
  } else if is_inv_nsrange(ret_enc, meth.return_ty) {
    (
      "@Foundation.NSRange", "inv.set_return_u64s([r.location.reinterpret_as_int64(), r.length.reinterpret_as_int64()])",
    )
  } else if is_inv_cfrange(ret_enc, meth.return_ty) {
    ("@CoreFoundation.CFRange", "inv.set_return_u64s([r.location, r.length])")
  } else if typed_scalar_of(ret_enc, meth.return_ty.spelling) is Some(ts) {
    (ts.pub_ty(), "inv.set_return_int(\{ts.to_i64("r")})")
  } else if ret_enc.has_prefix("^") &&
    named_opaque_mbt(meth.return_ty) is Some(t) {
    if meth.return_ty.nullability == Some("nullable") {
      (
        "\{t}?",
        "inv.set_return_ptr(match r { Some(x) => x.as_ptr(); None => @Objc2Runtime.Ptr::null() })",
      )
    } else {
      (t, "inv.set_return_ptr(r.as_ptr())")
    }
  } else if ret_enc.has_prefix("^") {
    ("@Objc2Runtime.Ptr", "inv.set_return_ptr(r)")
  } else {
    match inv_scalar(ret_enc) {
      Some((t, _, to_i64)) if t != "Double" && t != "Float" =>
        (t, "inv.set_return_int(\{to_i64("r")})")
      _ => return None
    }
  }
  let body = if ret_enc != "v" &&
    ret_enc != "@" &&
    ret_enc != "d" &&
    ret_enc != "f" {
    "let r = \{call}\n      \{body}"
  } else {
    body
  }
  let conform = if is_protocol { ".conform(\"\{owner}\")" } else { "" }
  let what = if is_protocol { "protocol" } else { "override of" }
  let lines = [
    "///|",
    "/// Implement `-\{meth.selector}` (\{what} `\{owner}`) on the class `decl`",
    "/// declares; selector and `@encode` (`\{types.to_string()}`) from the SDK. A `nil`",
    "/// for a non-null argument skips `f`. Invocation-based (`NSInvocation` per call).",
    "pub fn \{owner}::\{hook}(decl : @Objc2Runtime.ClassDecl, f : (\{tys.join(", ")}) -> \{ret_ty}) -> @Objc2Runtime.ClassDecl {",
    "  decl\{conform}.with_methods(fn(m) {",
    "    m.add_invocation(\"\{meth.selector}\", b\"\{types.to_string()}\", fn(me, inv) {",
  ]
  for p in pre {
    lines.push(p)
  }
  lines.push("      \{body}")
  lines.push("    })")
  lines.push("  })")
  lines.push("}")
  Some(lines.join("\n"))
}

///|
/// Leading selector-piece names of a hook, shortest first, after the sender
/// piece `impl_short_name` drops: `URLSession:task:didSendBodyData:x:` →
/// `[task, task_did_send_body_data, task_did_send_body_data_x]`. Empty for
/// one-piece selectors (nothing to shorten).
fn impl_piece_prefixes(meth : MethodIr) -> Array[String] {
  let pieces : Array[String] = []
  for p in meth.selector.split(":") {
    if !p.is_empty() {
      pieces.push(camel_to_snake(p.to_owned()))
    }
  }
  if impl_drops_sender(meth) && pieces.length() > 0 {
    pieces.remove(0) |> ignore
  }
  let out : Array[String] = []
  if pieces.length() < 2 {
    return out
  }
  let cur = StringBuilder()
  for i, p in pieces {
    if i > 0 {
      cur.write_char('_')
    }
    cur.write_string(p)
    let s = cur.to_string()
    if s.is_empty() ||
      (s[0].to_int() >= '0'.to_int() && s[0].to_int() <= '9'.to_int()) {
      continue
    }
    out.push(mbt_safe_ident(s))
  }
  out
}

///|
/// The first selector piece names the first argument's class (a delegate's
/// sender: `tableView:` with a `UITableView *`).
fn impl_drops_sender(meth : MethodIr) -> Bool {
  let first_seg = match meth.selector.split(":").next() {
    Some(s) => s.to_owned()
    None => ""
  }
  if meth.args.length() < 2 || first_seg.length() < 4 {
    return false
  }
  let cls = match meth.args[0].ty.spelling.split(" ").next() {
    Some(c) if inv_encode(meth.args[0].ty.encode) == "@" => c.to_owned()
    _ => ""
  }
  cls != "" && cls.to_lower().has_suffix(first_seg.to_lower())
}

///|
/// Delegate-callback short name: drop the leading sender segment when it
/// names the first argument's class (`tableView:numberOfRowsInSection:` with
/// a `UITableView` → `number_of_rows_in_section`) and a trailing
/// `completion_handler` / `decision_handler` / `reply_handler` for a Block
/// last argument. `long` unchanged when nothing applies.
fn impl_short_name(meth : MethodIr, long : String) -> String {
  let mut name = long
  let first_seg = match meth.selector.split(":").next() {
    Some(s) => s.to_owned()
    None => ""
  }
  if meth.args.length() >= 2 && first_seg.length() >= 4 {
    // `UITableView * _Nonnull` → `UITableView`.
    let cls = match meth.args[0].ty.spelling.split(" ").next() {
      Some(c) if inv_encode(meth.args[0].ty.encode) == "@" => c.to_owned()
      _ => ""
    }
    let sender = camel_to_snake(first_seg)
    if cls != "" &&
      cls.to_lower().has_suffix(first_seg.to_lower()) &&
      name.has_prefix(sender + "_") {
      name = chars_slice(name.to_array(), sender.length() + 1, name.length())
    }
  }
  match meth.args.last() {
    Some(a) if inv_encode(a.ty.encode).has_prefix("@?") =>
      for
        suffix in [
          "_completion_handler", "_decision_handler", "_reply_handler", "_completion",
          "_handler",
        ] {
        if name.has_suffix(suffix) && name.length() > suffix.length() + 2 {
          name = chars_slice(
            name.to_array(),
            0,
            name.length() - suffix.length(),
          )
          break
        }
      }
    _ => ()
  }
  if name.is_empty() ||
    (name[0].to_int() >= '0'.to_int() && name[0].to_int() <= '9'.to_int()) {
    long
  } else {
    name
  }
}
