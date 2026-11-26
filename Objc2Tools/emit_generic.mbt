///|
/// Lightweight generics (FINDINGS #15). `NSArray<T *> *`, `NSDictionary<K *,
/// V *> *` and `NSSet<T *> *` returns and arguments take the typed Foundation
/// wrappers (`NSArrayOf[T]`, `NSDictionaryOf[K, V]`, `NSSetOf[T]`) when every
/// element names an emitted class or protocol; the untyped object is what is
/// sent. Typedef'd arguments (`NSArray<NSURLResourceKey> *`) arrive canonical
/// from `clang_ir.c` (`NSArray<NSString *> *`).

///|
/// Element class / protocol names of a lightweight-generic collection
/// spelling: `NSArray<NSString *> *` → ("NSArray", ["NSString"]);
/// `NSDictionary<NSString *, NSNumber *> *` → ("NSDictionary", ["NSString",
/// "NSNumber"]); `NSSet<__kindof NSView *> *` → ("NSSet", ["NSView"]);
/// `NSArray<id<MTLDevice>> *` → ("NSArray", ["MTLDevice"]). `None` for
/// anything else (`id`, `id<NSCopying>`, several protocols, nested generics,
/// mutable collections).
fn generic_collection_args(spelling : String) -> (String, Array[String])? {
  let s = clean_objc_spelling(spelling)
  let base = match
    [
      "NSArray", "NSDictionary", "NSSet", "NSMutableArray", "NSMutableDictionary",
      "NSMutableSet", "NSOrderedSet",
    ].search_by(fn(b) { s.has_prefix(b + "<") }) {
    Some(i) =>
      [
        "NSArray", "NSDictionary", "NSSet", "NSMutableArray", "NSMutableDictionary",
        "NSMutableSet", "NSOrderedSet",
      ][i]
    None => return None
  }
  let open = base.length() + 1
  let close = match s.rev_find(">") {
    Some(i) => i
    None => return None
  }
  if close <= open {
    return None
  }
  let rest = s[close + 1:].trim(chars=" ").to_owned()
  if !rest.has_prefix("*") {
    return None
  }
  let inner = s[open:close].to_owned()
  let parts : Array[String] = []
  let buf = StringBuilder()
  let mut depth = 0
  for c in inner {
    if c == '<' {
      depth = depth + 1
    } else if c == '>' {
      depth = depth - 1
    }
    if c == ',' && depth == 0 {
      parts.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(c)
    }
  }
  parts.push(buf.to_string())
  let args : Array[String] = []
  for part in parts {
    match generic_element_name(part) {
      Some(n) => args.push(n)
      None => return None
    }
  }
  let want = if base.has_suffix("Dictionary") { 2 } else { 1 }
  if args.length() != want {
    return None
  }
  Some((base, args))
}

///|
/// One type argument: `NSString *` / `__kindof NSView *` → class name,
/// `id<MTLDevice>` → protocol name (not the value-like Foundation ones every
/// class adopts).
fn generic_element_name(part : String) -> String? {
  let mut p = part.trim(chars=" ").to_owned()
  // Inner nullability / kindof sugar.
  for q in ["__kindof ", "const "] {
    if p.has_prefix(q) {
      p = p[q.length():].trim(chars=" ").to_owned()
    }
  }
  for q in [" _Nonnull", " _Nullable", " _Null_unspecified", " __strong"] {
    if p.has_suffix(q) {
      p = p[:p.length() - q.length()].trim(chars=" ").to_owned()
    }
  }
  if p.has_prefix("id<") && p.has_suffix(">") {
    let proto = p[3:p.length() - 1].trim(chars=" ").to_owned()
    if proto.is_empty() || !generic_ident(proto) {
      return None
    }
    match proto {
      "NSObject"
      | "NSCopying"
      | "NSMutableCopying"
      | "NSCoding"
      | "NSSecureCoding" => return Some("id")
      _ => return Some(proto)
    }
  }
  // Untyped element (`NSDictionary<NSString *, id>`): typed only on
  // returns, as the root class (`generic_coll`).
  if p == "id" {
    return Some("id")
  }
  if !p.has_suffix("*") {
    return None
  }
  let n = p[:p.length() - 1].trim(chars=" ").to_owned()
  if n.is_empty() || !generic_ident(n) {
    return None
  }
  Some(n)
}

///|
fn generic_ident(s : String) -> Bool {
  let cs = s.to_array()
  if cs.length() == 0 || !is_ident_start(cs[0]) {
    return false
  }
  cs.iter().all(fn(c) { is_ident_cont(c) })
}

///|
/// A collection spelling resolved for this package.
priv struct GenericColl {
  /// `NSArray` / `@Foundation.NSArray`: the untyped published type.
  untyped : String
  /// `NSArrayOf[NSString]` / `@Foundation.NSArrayOf[@Foundation.NSString]`.
  typed : String
  /// `NSArrayOf::from_nsarray` (qualified).
  wrap : String
  /// `as_nsarray`: typed → untyped method.
  unwrap : String
}

///|
/// `ty` as a typed collection when every element names an emitted class or
/// protocol. `root_fallback`: an unknown element class (`Foo *`) becomes the
/// configured root class (returns only; arguments stay untyped).
fn generic_coll(
  ty : TypeIr,
  config : TranslationConfig,
  names : Map[String, Bool],
  root_fallback : Bool,
) -> GenericColl? {
  if encode_key(ty.encode) != "@" {
    return None
  }
  let (base, elems) = match generic_collection_args(ty.spelling) {
    Some(x) => x
    None => return None
  }
  let qs : Array[String] = []
  for e in elems {
    if e == "id" {
      // `id` / `id<NSCopying>` elements: the root class on returns
      // (`get_as` recovers the real type); arguments stay untyped.
      match config.root_class_name() {
        Some(r) if root_fallback && names.contains(r) =>
          qs.push(config.qualify(r))
        _ => return None
      }
    } else if names.contains(e) {
      qs.push(config.qualify(e))
    } else if root_fallback && !ty.spelling.contains("id<") {
      match config.root_class_name() {
        Some(r) =>
          if names.contains(r) {
            qs.push(config.qualify(r))
          } else {
            return None
          }
        None => return None
      }
    } else {
      return None
    }
  }
  let untyped = config.qualify(base)
  let lower = base.to_lower()
  Some({
    untyped,
    typed: "\{untyped}Of[\{qs.join(", ")}]",
    wrap: "\{untyped}Of::from_\{lower}",
    unwrap: "as_\{lower}",
  })
}

///|
/// Index of the parameter list of the first `pub fn` / `pub async fn` in
/// `ms`: (open paren, matching close paren).
fn generic_sig_parens(ms : String) -> (Int32, Int32)? {
  let at = match ms.find("pub ") {
    Some(k) => k
    None => return None
  }
  // `pub extern "C" fn` binds the C symbol directly: its types are the ABI.
  if ms[at:].has_prefix("pub extern") {
    return None
  }
  let open = match ms[at:].find("(") {
    Some(k) => at + k
    None => return None
  }
  let mut depth = 0
  let mut i = open
  for c in ms[open:] {
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
      if depth == 0 {
        return Some((open, i))
      }
    } else if c == '\n' {
      return None
    }
    i = i + c.utf16_len()
  }
  None
}

///|
/// Typed collection arguments of one emitted function `ms`: a parameter
/// `keys : NSArray?` whose header type is `NSArray<NSString *> *` becomes
/// `keys : NSArrayOf[NSString]?`, and the body starts by shadowing it with
/// the untyped object. `params` (the decls an async companion forwards)
/// is updated the same way. Unchanged when nothing applies.
fn rewrite_generic_args(
  ms : String,
  args : Array[ArgIr],
  params : Array[String],
  config : TranslationConfig,
  names : Map[String, Bool],
) -> String {
  let (open, close) = match generic_sig_parens(ms) {
    Some(x) => x
    None => return ms
  }
  let decls = split_top_commas(ms[open + 1:close].to_owned())
  let shadows = StringBuilder()
  let mut changed = false
  for i, a in args {
    let coll = match generic_coll(a.ty, config, names, false) {
      Some(c) => c
      None => continue
    }
    let b = arg_ident(a, i)
    for cand in [b, "\{b}_\{i}", "a\{i}"] {
      let plain = "\{cand} : \{coll.untyped}"
      let opt = plain + "?"
      match decls.search_by(fn(d) { d == plain || d == opt }) {
        None => continue
        Some(j) => {
          let nullable = decls[j] == opt
          let q = if nullable { "?" } else { "" }
          let next = "\{cand} : \{coll.typed}\{q}"
          for k in 0..<params.length() {
            if params[k] == decls[j] {
              params[k] = next
            }
          }
          decls[j] = next
          changed = true
          if nullable {
            shadows.write_string(
              "  let \{cand} : \{coll.untyped}? = \{cand}.map(fn(a) { a.\{coll.unwrap}() })\n",
            )
          } else {
            shadows.write_string(
              "  let \{cand} : \{coll.untyped} = \{cand}.\{coll.unwrap}()\n",
            )
          }
          break
        }
      }
    }
  }
  if !changed {
    return ms
  }
  let head = ms[:open + 1].to_owned() + decls.join(", ") + ms[close:].to_owned()
  // Called on the sending form, before typed Block / async wrappers are
  // derived from it (those forward the typed value).
  let body_at = match head[open:].find(" {\n") {
    Some(k) => open + k + 3
    None => return ms
  }
  head[:body_at].to_owned() + shadows.to_string() + head[body_at:].to_owned()
}

///|
/// Wrap the body of the first function in `ms` whose return type is
/// `-> \{coll.untyped}?`: it returns `\{coll.typed}?`.
fn wrap_generic_return(ms : String, coll : GenericColl) -> String? {
  let at = match ms.find("pub ") {
    Some(k) => k
    None => return None
  }
  if ms[at:].has_prefix("pub extern") {
    return None
  }
  let sig_end = match ms[at:].find(" {\n") {
    Some(k) => at + k
    None => return None
  }
  let sig = ms[at:sig_end].to_owned()
  if sig.contains("\n") {
    return None
  }
  let ret_old = "-> \{coll.untyped}?"
  // A `nonnull` result is published without `?` (`-> NSArray`).
  let ret_nonnull = "-> \{coll.untyped}"
  let nonnull = !sig.contains(ret_old) &&
    (sig.has_suffix(ret_nonnull) || sig.contains(ret_nonnull + " raise "))
  if !sig.contains(ret_old) && !nonnull {
    return None
  }
  let body_start = sig_end + 3
  let body_end = match ms.rev_find("\n}") {
    Some(k) => k + 1
    None => return None
  }
  if body_end <= body_start {
    return None
  }
  let body = ms[body_start:body_end].to_owned()
  if body.contains("return ") {
    return None
  }
  let indented = body
    .split("\n")
    .map(fn(l) { if l.is_empty() { "" } else { "  " + l.to_owned() } })
    .collect()
    .join("\n")
  let (new_sig, new_body) = if nonnull {
    let s = if sig.has_suffix(ret_nonnull) {
      sig[:sig.length() - ret_nonnull.length()].to_owned() + "-> \{coll.typed}"
    } else {
      sig.replace(old=ret_nonnull + " raise ", new="-> \{coll.typed} raise ")
    }
    (
      s,
      "  let objc2_untyped : \{coll.untyped} = {\n\{indented}  }\n  \{coll.wrap}(objc2_untyped)\n",
    )
  } else {
    (
      sig.replace(old=ret_old, new="-> \{coll.typed}?"),
      "  let objc2_untyped : \{coll.untyped}? = {\n\{indented}  }\n  objc2_untyped.map(fn(a) { \{coll.wrap}(a) })\n",
    )
  }
  Some(
    ms[:at].to_owned() + new_sig + " {\n" + new_body + ms[body_end:].to_owned(),
  )
}

///|
/// Typed collection returns: a method published as `-> NSArray?` whose
/// header says `NSArray<NSString *> *` returns `NSArrayOf[NSString]?`
/// (`NSDictionaryOf[K, V]?`, `NSSetOf[T]?` likewise). The untyped body is
/// kept and its result wrapped.
fn rewrite_generic_returns(
  cls : ClassIr,
  chunks : Array[String],
  config : TranslationConfig,
  names : Map[String, Bool],
) -> Unit {
  let by_name : Map[String, GenericColl] = Map([])
  for meth in cls.methods {
    match generic_coll(meth.return_ty, config, names, true) {
      None => ()
      Some(coll) => {
        let cls_suffix = meth.class_method &&
          has_instance_selector(cls.methods, meth.selector)
        let name = public_method_name(
          config,
          cls.name,
          meth.selector,
          cls_suffix,
        )
        by_name.set(name, coll)
      }
    }
  }
  if by_name.is_empty() {
    return
  }
  for i in 0..<chunks.length() {
    let ch = chunks[i]
    let head = "pub fn \{cls.name}::"
    let at = match ch.find(head) {
      Some(k) => k
      None => continue
    }
    let after = ch[at + head.length():].to_owned()
    let name = match after.find("(") {
      Some(k) => after[:k].to_owned()
      None => continue
    }
    match by_name.get(name) {
      None => ()
      Some(coll) =>
        match wrap_generic_return(ch, coll) {
          Some(next) => chunks[i] = next
          None => ()
        }
    }
  }
}

///|
/// C function: typed collection arguments and return
/// (`NSSearchPathForDirectoriesInDomains` → `NSArrayOf[NSString]?`).
fn rewrite_generic_fn(
  ms : String,
  f : FnIr,
  config : TranslationConfig,
  names : Map[String, Bool],
) -> String {
  let ms = rewrite_generic_args(ms, f.args, [], config, names)
  match generic_coll(f.return_ty, config, names, false) {
    None => ms
    Some(coll) =>
      match wrap_generic_return(ms, coll) {
        Some(next) => next
        None => ms
      }
  }
}
