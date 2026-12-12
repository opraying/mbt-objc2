///|
/// Multi-SDK ("union") generation: parse one translation unit against
/// several Apple SDK slices (macOS, iOS Simulator, ...) and merge the IR so
/// a single platform-neutral `.generated.{m,mbt}` + `moon.pkg` serves every
/// platform. Generated `.m` stubs include no SDK headers, Objective-C
/// classes and selectors are looked up at run time, and platform-only C
/// symbols are dropped by MoonBit DCE (`.mbt` externs) and `-dead_strip`
/// (`.m` stubs, see `scripts/prebuild.mbtx`). Calling an API that the target
/// platform lacks is a link error naming that symbol (C functions) or an
/// Objective-C exception / `None` at run time (methods, classes).
pub struct SliceIr {
  target : PlatformTarget
  ir : HeaderIr
}

///|
/// Leading identifier of an Objective-C object spelling
/// (`const NSView * _Nullable` → `NSView`).
fn objc_spelling_ident(spelling : String) -> String {
  let clean = clean_objc_spelling(spelling)
  let buf = StringBuilder()
  for c in clean {
    if is_ident_cont(c) {
      buf.write_char(c)
    } else {
      break
    }
  }
  buf.to_string()
}

///|
fn super_map(ir : HeaderIr) -> Map[String, String] {
  let m : Map[String, String] = Map([])
  for c in ir.classes {
    match c.super_name {
      Some(s) => if !m.contains(c.name) { m.set(c.name, s) }
      None => ()
    }
  }
  m
}

///|
fn class_chain(name : String, supers : Map[String, String]) -> Array[String] {
  let out : Array[String] = []
  let seen : Map[String, Bool] = Map([])
  let mut cur = name
  while !cur.is_empty() && !seen.contains(cur) {
    seen.set(cur, true)
    out.push(cur)
    cur = match supers.get(cur) {
      Some(s) => s
      None => ""
    }
  }
  out
}

///|
/// Nearest class that is an ancestor-or-self of `a` (in slice A) and of
/// `b` (in slice B). `NSView` / `UIView` → `NSObject`.
pub fn common_ancestor(
  a : String,
  supers_a : Map[String, String],
  b : String,
  supers_b : Map[String, String],
) -> String? {
  let chain_b : Map[String, Bool] = Map([])
  for c in class_chain(b, supers_b) {
    chain_b.set(c, true)
  }
  for c in class_chain(a, supers_a) {
    if chain_b.contains(c) {
      return Some(c)
    }
  }
  None
}

///|
fn merge_nullability(a : String?, b : String?) -> String? {
  if a == b {
    a
  } else if a == Some("nullable") || b == Some("nullable") {
    Some("nullable")
  } else {
    match a {
      Some(_) => a
      None => b
    }
  }
}

///|
/// One type that is ABI-compatible with both slices, or `None` when the
/// encodings differ. Object pointers to different classes widen to their
/// common ancestor (else `id`); non-object spellings keep slice A's name.
pub fn widen_type(
  a : TypeIr,
  supers_a : Map[String, String],
  b : TypeIr,
  supers_b : Map[String, String],
) -> TypeIr? {
  if a == b {
    return Some(a)
  }
  let nullability = merge_nullability(a.nullability, b.nullability)
  if encode_key(a.encode) != encode_key(b.encode) {
    // Same C type name, different struct tag behind a pointer
    // (`AudioComponentInstance` is `^{ComponentInstanceRecord=[1q]}` on
    // macOS, `^{OpaqueAudioComponentInstance=}` on iOS), or the same Block
    // typedef whose signature mentions such a pointer: one machine word
    // either way.
    let ka = encode_key(a.encode)
    let kb = encode_key(b.encode)
    let both_ptr = ka.has_prefix("^") &&
      kb.has_prefix("^") &&
      ka != "^?" &&
      kb != "^?"
    let both_block = is_block_encode(a.encode) && is_block_encode(b.encode)
    // `SCNVector3 *` is `^{SCNVector3=ddd}` on macOS, `^{SCNVector3=fff}`
    // elsewhere: typed struct-pointer args marshal the pointee, so this is a
    // platform variant (per-platform C), not one machine word.
    if both_ptr &&
      strip_struct_tags(ka) != strip_struct_tags(kb) &&
      float_width_type(a, b) {
      return None
    }
    // Same for a Block whose signature passes such a struct by value
    // (`SCNVector3 (^)(id, SCNVector3)`): the generated Block builder's
    // invoke and signature literal follow the struct layout, so each
    // platform needs its own C.
    if both_block &&
      strip_struct_tags(ka) != strip_struct_tags(kb) &&
      float_width_type(a, b) {
      return None
    }
    if (both_ptr || both_block) &&
      clean_objc_spelling(a.spelling) == clean_objc_spelling(b.spelling) {
      return Some({ spelling: a.spelling, encode: a.encode, nullability, })
    }
    // Same Block shape whose object parameters differ only by class
    // (`NSImage *` / `UIImage *`): MoonBit sees one `Block` either way.
    if both_block {
      match widen_block_encode(a.encode, b.encode) {
        Some(e) =>
          return Some({ spelling: a.spelling, encode: e, nullability, })
        None => ()
      }
    }
    // `NSUInteger` vs `NSInteger` enums (`NSLineBreakMode`,
    // `UIKeyModifierFlags`): same width, same MoonBit `Int64`.
    if same_width_int(ka, kb) {
      return Some({ spelling: a.spelling, encode: a.encode, nullability, })
    }
    // `{MTLResourceID=Q}` vs `{MTLResourceID=(?=QQ)}`: a union of one
    // scalar type is that scalar.
    let na = collapse_scalar_unions(ka)
    if na == collapse_scalar_unions(kb) {
      return Some({ spelling: a.spelling, encode: na, nullability, })
    }
    return None
  }
  if encode_key(a.encode) != "@" || a.spelling == b.spelling {
    return Some({ spelling: a.spelling, encode: a.encode, nullability, })
  }
  let ca = objc_spelling_ident(a.spelling)
  let cb = objc_spelling_ident(b.spelling)
  if ca == cb {
    return Some({ spelling: a.spelling, encode: a.encode, nullability, })
  }
  let spelling = if ca == "id" ||
    cb == "id" ||
    ca == "instancetype" ||
    cb == "instancetype" {
    "id"
  } else {
    match common_ancestor(ca, supers_a, cb, supers_b) {
      Some(c) => "\{c} *"
      None => "id"
    }
  }
  Some({ spelling, encode: a.encode, nullability, })
}

///|
fn widen_args(
  a : Array[ArgIr],
  supers_a : Map[String, String],
  b : Array[ArgIr],
  supers_b : Map[String, String],
) -> Array[ArgIr]? {
  if a.length() != b.length() {
    return None
  }
  let out : Array[ArgIr] = []
  for i, arg in a {
    match widen_type(arg.ty, supers_a, b[i].ty, supers_b) {
      None => return None
      Some(ty) => out.push({ name: arg.name, ty, })
    }
  }
  Some(out)
}

///|
/// First return / argument whose encodings differ, for triage notes:
/// `ret {SCNVector3=ddd} vs {SCNVector3=fff}`.
fn abi_diff(
  ret_a : TypeIr,
  args_a : Array[ArgIr],
  ret_b : TypeIr,
  args_b : Array[ArgIr],
) -> String {
  if encode_key(ret_a.encode) != encode_key(ret_b.encode) {
    return "ret \{ret_a.encode} vs \{ret_b.encode}"
  }
  if args_a.length() != args_b.length() {
    return "arity \{args_a.length()} vs \{args_b.length()}"
  }
  for i, a in args_a {
    let b = args_b[i]
    if encode_key(a.ty.encode) != encode_key(b.ty.encode) {
      return "arg \{a.name} \{a.ty.encode} vs \{b.ty.encode}"
    }
  }
  "types differ"
}

///|
fn method_key(m : MethodIr) -> String {
  if m.class_method {
    "+\{m.selector}"
  } else {
    "-\{m.selector}"
  }
}

///|
fn merge_two(
  a : HeaderIr,
  b : HeaderIr,
  label : String,
  own_framework : String,
  notes : Array[String],
  variants : Array[(String, MethodIr)]?,
  fn_variants~ : Array[FnIr]? = None,
) -> HeaderIr {
  let supers_a = super_map(a)
  let supers_b = super_map(b)
  let b_classes : Map[String, ClassIr] = Map([])
  for c in b.classes {
    if !b_classes.contains(c.name) {
      b_classes.set(c.name, c)
    }
  }
  let classes : Array[ClassIr] = []
  let done : Map[String, Bool] = Map([])
  for ca in a.classes {
    if done.contains(ca.name) {
      continue
    }
    done.set(ca.name, true)
    match b_classes.get(ca.name) {
      None => classes.push(ca)
      Some(cb) => {
        let super_name = if ca.super_name == cb.super_name {
          ca.super_name
        } else {
          match (ca.super_name, cb.super_name) {
            (Some(sa), Some(sb)) => {
              // Keep the first slice's superclass so its inherited API
              // (`NSButton` → `NSView` methods) stays reachable. On other
              // platforms those sends raise an Objective-C exception, like
              // any other API the platform lacks.
              if own_framework == ca.framework || own_framework == cb.framework {
                notes.push(
                  "union \{label}: \{ca.name} superclass \{sa} / \{sb}, keeping \{sa}",
                )
              }
              Some(sa)
            }
            (Some(sa), None) => Some(sa)
            (None, sb) => sb
          }
        }
        let framework = if cb.framework == own_framework {
          cb.framework
        } else {
          ca.framework
        }
        let b_methods : Map[String, MethodIr] = Map([])
        for m in cb.methods {
          b_methods.set(method_key(m), m)
        }
        let methods : Array[MethodIr] = []
        let seen : Map[String, Bool] = Map([])
        for ma in ca.methods {
          let k = method_key(ma)
          if seen.contains(k) {
            continue
          }
          seen.set(k, true)
          match b_methods.get(k) {
            None => methods.push(ma)
            Some(mb) =>
              if ma == mb {
                methods.push(ma)
              } else {
                let ret = widen_type(
                  ma.return_ty,
                  supers_a,
                  mb.return_ty,
                  supers_b,
                )
                let args = widen_args(ma.args, supers_a, mb.args, supers_b)
                match (ret, args) {
                  (Some(return_ty), Some(args)) =>
                    methods.push({
                      class_method: ma.class_method,
                      selector: ma.selector,
                      return_ty,
                      args,
                    })
                  _ =>
                    match variants {
                      Some(vs) if float_width_variant(ma, mb) => {
                        // Same MoonBit shape, per-platform C ABI: keep A here,
                        // remember B for the other platform's `.m` branch.
                        methods.push(ma)
                        vs.push((ca.name, mb))
                      }
                      _ =>
                        if framework == own_framework {
                          notes.push(
                            "union \{label}: drop \{ca.name} \{k} (\{abi_diff(ma.return_ty, ma.args, mb.return_ty, mb.args)})",
                          )
                        }
                    }
                }
              }
          }
        }
        for mb in cb.methods {
          let k = method_key(mb)
          if !seen.contains(k) {
            seen.set(k, true)
            methods.push(mb)
          }
        }
        // Platform-dependent superclass (`BCChatButton`: NSControl on macOS,
        // UIControl on iOS): remember the other one so emit adds its upcasts.
        match (ca.super_name, cb.super_name) {
          (Some(sa), Some(sb)) if sa != sb => {
            let marker = "!super:\{sb}"
            if !seen.contains("-\{marker}") {
              seen.set("-\{marker}", true)
              methods.push({
                class_method: false,
                selector: marker,
                return_ty: { spelling: "void", encode: "v", nullability: None, },
                args: [],
              })
            }
          }
          _ => ()
        }
        classes.push({ name: ca.name, super_name, framework, methods, })
      }
    }
  }
  for cb in b.classes {
    if !done.contains(cb.name) {
      done.set(cb.name, true)
      classes.push(cb)
    }
  }
  let b_fns : Map[String, FnIr] = Map([])
  for f in b.functions {
    b_fns.set(f.name, f)
  }
  let functions : Array[FnIr] = []
  let fn_done : Map[String, Bool] = Map([])
  for fa in a.functions {
    if fn_done.contains(fa.name) {
      continue
    }
    fn_done.set(fa.name, true)
    match b_fns.get(fa.name) {
      None => functions.push(fa)
      Some(fb) =>
        if fa == fb {
          functions.push(fa)
        } else {
          let ret = widen_type(fa.return_ty, supers_a, fb.return_ty, supers_b)
          let args = widen_args(fa.args, supers_a, fb.args, supers_b)
          let framework = if fb.framework == own_framework {
            fb.framework
          } else {
            fa.framework
          }
          match (ret, args) {
            (Some(return_ty), Some(args)) =>
              functions.push({
                name: fa.name,
                framework,
                return_ty,
                args,
                returns_retained: fa.returns_retained || fb.returns_retained,
                returns_not_retained: fa.returns_not_retained ||
                fb.returns_not_retained,
              })
            _ if fn_variants is Some(fv) &&
              float_width_variant(
                {
                  class_method: false,
                  selector: "",
                  return_ty: fa.return_ty,
                  args: fa.args,
                },
                {
                  class_method: false,
                  selector: "",
                  return_ty: fb.return_ty,
                  args: fb.args,
                },
              ) => {
              functions.push(fa)
              fv.push(fb)
            }
            _ =>
              if framework == own_framework {
                notes.push(
                  "union \{label}: drop fn \{fa.name} (\{abi_diff(fa.return_ty, fa.args, fb.return_ty, fb.args)})",
                )
              }
          }
        }
    }
  }
  for fb in b.functions {
    if !fn_done.contains(fb.name) {
      fn_done.set(fb.name, true)
      functions.push(fb)
    }
  }
  let b_consts : Map[String, ConstIr] = Map([])
  for c in b.constants {
    b_consts.set(c.name, c)
  }
  let constants : Array[ConstIr] = []
  let c_done : Map[String, Bool] = Map([])
  for c in a.constants {
    if c_done.contains(c.name) {
      continue
    }
    c_done.set(c.name, true)
    match b_consts.get(c.name) {
      Some(cb) =>
        if cb.value != c.value {
          // A single `pub const` cannot be right on both platforms.
          if c.framework == own_framework {
            notes.push(
              "union \{label}: drop const \{c.name} (\{c.value} vs \{cb.value})",
            )
          }
          continue
        }
      None => ()
    }
    constants.push(c)
  }
  for c in b.constants {
    if !c_done.contains(c.name) {
      c_done.set(c.name, true)
      constants.push(c)
    }
  }
  { classes, functions, constants, docs: merge_docs(a.docs, b.docs), }
}

///|
/// Merge per-slice IR for one unit (first slice wins naming ties and
/// non-object spellings). Items whose ABI differs (`SCNVector3` is
/// `CGFloat` on macOS, `float` on iOS) and integer constants whose values
/// differ are dropped: a single binding cannot be correct on both. Returns
/// the merged IR plus a note for every widened superclass and dropped item
/// that belongs to `own_framework`.
pub fn merge_slices(
  slices : Array[SliceIr],
  own_framework : String,
) -> (HeaderIr, Array[String]) {
  let notes : Array[String] = []
  if slices.length() == 0 {
    return (
      { classes: [], functions: [], constants: [], docs: Map([]), },
      notes,
    )
  }
  let mut acc = slices[0].ir
  let mut label = slices[0].target.name()
  for i in 1..<slices.length() {
    label = "\{label}+\{slices[i].target.name()}"
    acc = merge_two(acc, slices[i].ir, label, own_framework, notes, None)
  }
  (acc, notes)
}

///|
/// C functions (not `@sym:` constants) missing from at least one slice that
/// matters, in first-seen order: every slice the unit parsed on, plus the
/// `primary` platforms (macOS, iOS Simulator) even when the unit did not
/// parse there (CarPlay has no macOS framework, so its functions are absent
/// on macOS). A framework absent from a secondary SDK (Metal on watchOS)
/// does not make its functions partial: that package is simply unsupported
/// there. These become `TranslationConfig.weak_fns`: resolved at run time
/// instead of linked, so the platform-neutral tree links on every platform.
pub fn partial_functions(
  slices : Array[SliceIr],
  primary : Array[PlatformTarget],
) -> Array[String] {
  let mut total = slices.length()
  for p in primary {
    if !slices.iter().any(fn(s) { s.target == p }) {
      total = total + 1
    }
  }
  let count : Map[String, Int32] = Map([])
  let order : Array[String] = []
  for s in slices {
    let seen : Map[String, Bool] = Map([])
    for f in s.ir.functions {
      // `@sym:` constants are dlsym-backed already; `@typedef:` /
      // `@conforms:` are IR metadata, not symbols.
      if f.name.has_prefix("@") || seen.contains(f.name) {
        continue
      }
      seen.set(f.name, true)
      match count.get(f.name) {
        Some(n) => count.set(f.name, n + 1)
        None => {
          count.set(f.name, 1)
          order.push(f.name)
        }
      }
    }
  }
  order.filter(fn(n) { count.get(n).unwrap_or(0) < total })
}

///|
/// `{SCNVector3=ddd}` vs `{SCNVector3=fff}`: same layout except `double`
/// ↔ `float` (`CGFloat` vs `float` typedefs). MoonBit sees `Double` either
/// way, so one signature can front two C stubs.
fn float_width_type(a : TypeIr, b : TypeIr) -> Bool {
  let ea = strip_struct_tags(encode_key(a.encode)).to_array()
  let eb = strip_struct_tags(encode_key(b.encode)).to_array()
  if ea.length() != eb.length() {
    return false
  }
  let mut diff = false
  for i, c in ea {
    let d = eb[i]
    if c != d {
      if (c == 'd' && d == 'f') || (c == 'f' && d == 'd') {
        diff = true
      } else {
        return false
      }
    }
  }
  diff || a == b || ea == eb
}

///|
/// `{CATransform3D=dd}` → `{=dd}`: `SCNMatrix4` is `CATransform3D` on macOS.
fn strip_struct_tags(encode : String) -> String {
  let buf = StringBuilder()
  let mut in_tag = false
  for c in encode {
    if in_tag {
      if c == '=' {
        in_tag = false
        buf.write_char(c)
      } else if c == '}' {
        in_tag = false
        buf.write_char(c)
      }
    } else {
      buf.write_char(c)
      if c == '{' {
        in_tag = true
      }
    }
  }
  buf.to_string()
}

///|
fn float_width_variant(a : MethodIr, b : MethodIr) -> Bool {
  if a.args.length() != b.args.length() ||
    !float_width_type(a.return_ty, b.return_ty) {
    return false
  }
  for i, x in a.args {
    if !float_width_type(x.ty, b.args[i].ty) {
      return false
    }
  }
  true
}

///|
/// Union of exactly two slices with per-platform method variants.
/// `ir` carries slice A's variant methods, `alt` slice B's (same classes and
/// order otherwise); `long_tail` are their `Class.selector` keys.
pub struct UnionResult {
  ir : HeaderIr
  alt : HeaderIr
  long_tail : Array[String]
  notes : Array[String]
}

///|
pub fn merge_union(
  slices : Array[SliceIr],
  own_framework : String,
) -> UnionResult {
  if slices.length() > 2 {
    // Platform variants are a macOS-vs-rest split (`CGFloat` is `double` in
    // AppKit's SceneKit, `float` on iOS / tvOS / visionOS): fold the other
    // slices into one first, then do the two-way variant union.
    let rest_slices : Array[SliceIr] = []
    for i in 1..<slices.length() {
      rest_slices.push(slices[i])
    }
    let (rest, rest_notes) = merge_slices(rest_slices, own_framework)
    let un = merge_union(
      [slices[0], { target: slices[1].target, ir: rest, }],
      own_framework,
    )
    let notes = rest_notes
    for n in un.notes {
      notes.push(n)
    }
    return { ir: un.ir, alt: un.alt, long_tail: un.long_tail, notes, }
  }
  if slices.length() != 2 {
    let (ir, notes) = merge_slices(slices, own_framework)
    return { ir, alt: ir, long_tail: [], notes, }
  }
  let notes : Array[String] = []
  let vs : Array[(String, MethodIr)] = []
  let fvs : Array[FnIr] = []
  let label = "\{slices[0].target.name()}+\{slices[1].target.name()}"
  let ir = merge_two(
    slices[0].ir,
    slices[1].ir,
    label,
    own_framework,
    notes,
    Some(vs),
    fn_variants=Some(fvs),
  )
  if vs.length() == 0 && fvs.length() == 0 {
    return { ir, alt: ir, long_tail: [], notes, }
  }
  let by_class : Map[String, Map[String, MethodIr]] = Map([])
  let keys : Array[String] = []
  for v in vs {
    let (cls, m) = v
    match by_class.get(cls) {
      Some(mm) => mm.set(method_key(m), m)
      None => {
        let mm : Map[String, MethodIr] = Map([])
        mm.set(method_key(m), m)
        by_class.set(cls, mm)
      }
    }
    keys.push("\{cls}.\{m.selector}")
  }
  let alt_classes = ir.classes.map(fn(c) {
    match by_class.get(c.name) {
      None => c
      Some(mm) =>
        {
          name: c.name,
          super_name: c.super_name,
          framework: c.framework,
          methods: c.methods.map(fn(m) {
            match mm.get(method_key(m)) {
              Some(alt) => alt
              None => m
            }
          }),
        }
    }
  })
  let alt_fns : Map[String, FnIr] = Map([])
  for f in fvs {
    alt_fns.set(f.name, f)
    keys.push("@fn.\{f.name}")
  }
  let alt_functions = ir.functions.map(fn(f) {
    match alt_fns.get(f.name) {
      Some(b) => b
      None => f
    }
  })
  {
    ir,
    alt: {
      classes: alt_classes,
      functions: alt_functions,
      constants: ir.constants,
      docs: ir.docs,
    },
    long_tail: keys,
    notes,
  }
}

///|
/// Wrap two platform builds of one `.generated.m` so each SDK compiles its
/// own. Slice A is the first slice (`macos` by default).
pub fn platform_branch_c(
  c_a : String,
  c_b : String,
  first : PlatformTarget,
) -> String {
  let cond = if first == MacOS { "TARGET_OS_OSX" } else { "!TARGET_OS_OSX" }
  "/* Generated by objc2 translator. Do not edit. */\n/* Platform-variant ABI (union.mbt): one MoonBit signature, per-platform C. */\n#include <TargetConditionals.h>\n#if \{cond}\n\{c_a}\n#else\n\{c_b}\n#endif\n"
}

///|
/// Emit a `UnionResult`. With variants, slice A's and slice B's emissions
/// must agree on `.mbt` (they differ only in C float widths); the `.m` then
/// branches per platform. If they disagree the variants are dropped and
/// noted. Returns the IR actually emitted, the output, and notes.
/// True when long-tail methods share MoonBit-visible `@encode` on both
/// slices (so facade text from slice A is valid for the union).
fn union_long_tail_same_mbt_types(un : UnionResult) -> Bool {
  for k in un.long_tail {
    if k.has_prefix("@fn.") {
      let name = k[4:].to_owned()
      let fa = find_fn(un.ir, name)
      let fb = find_fn(un.alt, name)
      match (fa, fb) {
        (Some(a), Some(b)) => if !fn_mbt_type_eq(a, b) { return false }
        _ => return false
      }
    } else {
      match k.split_once(".") {
        None => return false
        Some((c, s)) => {
          let ma = find_method(un.ir, c.to_owned(), s.to_owned())
          let mb = find_method(un.alt, c.to_owned(), s.to_owned())
          match (ma, mb) {
            (Some(a), Some(b)) => if !method_mbt_type_eq(a, b) { return false }
            _ => return false
          }
        }
      }
    }
  }
  true
}

///|
fn find_fn(ir : HeaderIr, name : String) -> FnIr? {
  for f in ir.functions {
    if f.name == name {
      return Some(f)
    }
  }
  None
}

///|
fn find_method(ir : HeaderIr, cls : String, sel : String) -> MethodIr? {
  for c in ir.classes {
    if c.name == cls {
      for m in c.methods {
        if m.selector == sel {
          return Some(m)
        }
      }
    }
  }
  None
}

///|
fn type_mbt_eq(a : TypeIr, b : TypeIr) -> Bool {
  // Same as union float-width rule: `CGFloat` d↔f is one MoonBit `Double`.
  float_width_type(a, b)
}

///|
fn method_mbt_type_eq(a : MethodIr, b : MethodIr) -> Bool {
  if a.class_method != b.class_method {
    return false
  }
  if !type_mbt_eq(a.return_ty, b.return_ty) {
    return false
  }
  if a.args.length() != b.args.length() {
    return false
  }
  let mut i = 0
  while i < a.args.length() {
    if !type_mbt_eq(a.args[i].ty, b.args[i].ty) {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn fn_mbt_type_eq(a : FnIr, b : FnIr) -> Bool {
  if !type_mbt_eq(a.return_ty, b.return_ty) {
    return false
  }
  if a.args.length() != b.args.length() {
    return false
  }
  let mut i = 0
  while i < a.args.length() {
    if !type_mbt_eq(a.args[i].ty, b.args[i].ty) {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// Emit the union of platform SDK declarations and return updated IR and artifacts.
pub fn emit_union(
  un : UnionResult,
  stub : String,
  cfg : TranslationConfig,
  first : PlatformTarget,
) -> Result[(HeaderIr, Emitted, Array[String]), String] {
  let notes : Array[String] = []
  if un.long_tail.length() == 0 {
    return match emit_with_config(un.ir, stub, cfg) {
      Err(e) => Err(e)
      Ok(out) => Ok((un.ir, out, notes))
    }
  }
  let keys : Map[String, Bool] = Map([])
  for k in un.long_tail {
    keys.set(k, true)
    match k.split_once(".") {
      Some((c, s)) if c != "@fn" =>
        cfg.long_tail.set(item_key(c.to_owned(), s.to_owned()), true)
      _ => ()
    }
  }
  let out_a = match emit_with_config(un.ir, stub, cfg) {
    Err(e) => return Err(e)
    Ok(x) => x
  }
  // Fast path: MoonBit facades match by encode → only need alt C.
  let mbt_ok = union_long_tail_same_mbt_types(un)
  if mbt_ok {
    cfg.emit_mbt = false
    let out_b = match emit_with_config(un.alt, stub, cfg) {
      Err(e) => {
        cfg.emit_mbt = true
        return Err(e)
      }
      Ok(x) => x
    }
    cfg.emit_mbt = true
    let direct : Array[String] = []
    for k in un.long_tail {
      if k.has_prefix("@fn.") {
        let name = k[4:].to_owned()
        if out_a.mbt.contains("= \"\{name}\"") {
          direct.push(k)
        }
      }
    }
    if direct.length() == 0 {
      notes.push(
        "union: \{un.long_tail.length()} platform-variant method(s) (per-platform C stubs)",
      )
      return Ok(
        (
          un.ir,
          {
            c: platform_branch_c(out_a.c, out_b.c, first),
            mbt: out_a.mbt,
            native_stub: out_a.native_stub,
            skips: out_a.skips,
          },
          notes,
        ),
      )
    }
  }
  let out_b = match emit_with_config(un.alt, stub, cfg) {
    Err(e) => return Err(e)
    Ok(x) => x
  }
  // A C function bound straight to the Apple symbol has no per-platform
  // C stub to branch on; only wrapper-bound variants are safe.
  let direct : Array[String] = []
  for k in un.long_tail {
    if k.has_prefix("@fn.") {
      let name = k[4:].to_owned()
      if out_a.mbt.contains("= \"\{name}\"") {
        direct.push(k)
      }
    }
  }
  if direct.length() == 0 && out_a.mbt == out_b.mbt {
    notes.push(
      "union: \{un.long_tail.length()} platform-variant method(s) (per-platform C stubs)",
    )
    return Ok(
      (
        un.ir,
        {
          c: platform_branch_c(out_a.c, out_b.c, first),
          mbt: out_a.mbt,
          native_stub: out_a.native_stub,
          skips: out_a.skips,
        },
        notes,
      ),
    )
  }
  cfg.long_tail.clear()
  let classes = un.ir.classes.map(fn(c) {
    {
      name: c.name,
      super_name: c.super_name,
      framework: c.framework,
      methods: c.methods.filter(fn(m) {
        !keys.contains("\{c.name}.\{m.selector}")
      }),
    }
  })
  let functions = un.ir.functions.filter(fn(f) {
    !keys.contains("@fn.\{f.name}")
  })
  let ir : HeaderIr = {
    classes,
    functions,
    constants: un.ir.constants,
    docs: un.ir.docs,
  }
  for k in un.long_tail {
    notes.push("union: drop \{k} (platform variants differ in MoonBit)")
  }
  match emit_with_config(ir, stub, cfg) {
    Err(e) => Err(e)
    Ok(out) => Ok((ir, out, notes))
  }
}
