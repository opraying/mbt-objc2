///|
/// `nw_connection_t _Nullable` / `NSObject<OS_nw_connection> *` (the ObjC
/// expansion) → `nw_connection_t`.
fn bare_c_spelling(s : String) -> String {
  let pre = "NSObject<OS_"
  if s.has_prefix(pre) {
    match s[pre.length():].split_once(">") {
      Some((inner, _)) => return "\{inner}_t"
      None => ()
    }
  }
  let out : Array[String] = []
  for w in s.split(" ") {
    let w = w.to_owned()
    if w.is_empty() ||
      w == "_Nullable" ||
      w == "_Nonnull" ||
      w == "_Null_unspecified" ||
      w == "const" ||
      w == "__strong" {
      continue
    }
    out.push(w)
  }
  out.join(" ")
}

///|
/// Configured typedef renames that name an Objective-C object type of this
/// unit (`nw_endpoint_t` → `NWEndpoint`): some argument, return or Block
/// argument of a C function is spelled with it and encoded `@`.
fn object_handle_types(
  renames : Map[String, String],
  fns : Map[String, FnIr],
) -> Map[String, String] {
  let out : Map[String, String] = Map([])
  if renames.is_empty() {
    return out
  }
  fn note(t : TypeIr) {
    if encode_key(t.encode) == "@" {
      let b = bare_c_spelling(t.spelling)
      match renames.get(b) {
        Some(n) => out.set(b, n)
        None => ()
      }
    }
  }
  for _, f in fns {
    note(f.return_ty)
    for a in f.args {
      note(a.ty)
      match parse_block_sig(a.ty.encode) {
        Some((_, bargs)) =>
          for b in bargs {
            note(b)
          }
        None => ()
      }
    }
  }
  out
}

///|
/// `(A, B) -> R` → `([A, B], R)`; `None` for other types.
fn split_closure_type(ty : String) -> (Array[String], String)? {
  if !ty.has_prefix("(") {
    return None
  }
  let chars = ty.to_array()
  let mut depth = 0
  let mut close = -1
  for i, c in chars {
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
      if depth == 0 {
        close = i
        break
      }
    }
  }
  if close < 0 {
    return None
  }
  let rest = chars_slice(chars, close + 1, chars.length())
  if !rest.has_prefix(" -> ") {
    return None
  }
  let inner = chars_slice(chars, 1, close)
  let args : Array[String] = []
  let mut d = 0
  let cur = StringBuilder()
  for c in inner {
    if c == '(' || c == '[' {
      d = d + 1
    } else if c == ')' || c == ']' {
      d = d - 1
    }
    if c == ',' && d == 0 {
      args.push(cur.to_string().trim().to_owned())
      cur.reset()
    } else {
      cur.write_char(c)
    }
  }
  let last = cur.to_string().trim().to_owned()
  if !last.is_empty() {
    args.push(last)
  }
  Some((args, rest[4:].to_owned()))
}

///|
fn defines_type(text : String, name : String) -> Bool {
  for sfx in [" ", "(", "{", "["] {
    if text.contains("struct \{name}\{sfx}") ||
      text.contains("type \{name}\{sfx}") ||
      text.contains("enum \{name}\{sfx}") {
      return true
    }
  }
  false
}

///|
/// Distinct handle types for Objective-C object typedefs the package config
/// renames (`typedef.nw_connection_t.renamed = "NWConnection"`), plus
/// receiver methods over the C functions that take them.
/// `pub struct NWConnection(Object)`; `nw_connection_send(c, …)` is also
/// `c.send(…)`, `nw_endpoint_get_port(e)` `e.port()`,
/// `nw_connection_create(e, p)` `NWConnection::new(e, p)`,
/// `nw_endpoint_create_host(h, p)` `NWEndpoint::host(h, p)`. Handle-typed
/// arguments, returns and closure arguments are typed (`completion :
/// (NWError?) -> Unit`); the methods forward to the `Object` free
/// functions, which stay. Types or methods the handwritten code defines are
/// never shadowed.
pub fn add_object_handles(
  text : String,
  handwritten : String,
  renames : Map[String, String],
) -> String {
  let handles = object_handle_types(renames, active_fn_irs.val)
  if handles.is_empty() {
    return text
  }
  let fns = active_fn_irs.val
  // typedef → (type, C prefix `nw_connection_`)
  let types : Map[String, (String, String)] = Map([])
  for td, name in handles {
    if defines_type(handwritten, name) ||
      defines_type(text, name) ||
      !td.has_suffix("_t") {
      continue
    }
    types.set(td, (name, "\{td[:td.length() - 1]}"))
  }
  if types.is_empty() {
    return text
  }
  let taken : Map[String, Bool] = Map([])
  // Free functions surfaced as a handle method / constructor: they stay as
  // the methods' package-private implementation, so the public API only
  // speaks in handles (`c.send(…)`, not `nw_connection_send(c.0, …)`).
  let hidden : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  note_defined_methods(handwritten, taken)
  let out = StringBuilder()
  let names = types.values().map(fn(x) { x.0 }).collect()
  names.sort()
  for name in names {
    let td = types.iter().find_first(fn(kv) { kv.1.0 == name }).unwrap().0
    out.write_string(
      "\n///|\n/// `\{td}`: a distinct handle over the C API object\n/// (GC-retained like any `Object`).\npub struct \{name}(Object)\n\n///|\npub fn \{name}::as_object(self : \{name}) -> Object {\n  self.0\n}\n\n///|\n/// Unchecked: `obj` must be a `\{td}`.\npub fn \{name}::from_object(obj : Object) -> \{name} {\n  \{name}(obj)\n}\n",
    )
    taken.set("\{name}::as_object", true)
    taken.set("\{name}::from_object", true)
  }
  let handle_of = fn(t : TypeIr) -> String? {
    if encode_key(t.encode) != "@" {
      return None
    }
    types.get(bare_c_spelling(t.spelling)).map(fn(x) { x.0 })
  }
  for raw in text.split("\n") {
    let line = raw.to_owned()
    let line = match parse_pub_extern(line) {
      Some((name, params, tail)) =>
        match tail.split_once(" = ") {
          Some((ret, _)) => "pub fn \{name}(\{params})\{ret.to_owned()} {"
          None => line
        }
      None => line
    }
    if !line.has_prefix("pub fn ") {
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) if h.kw == "pub fn" &&
        !h.name.contains("::") &&
        h.tparams.is_empty() => h
      _ => continue
    }
    if h.name.has_suffix("_raw") {
      continue
    }
    // `ar_…_f`: the C function-pointer twin of a block API; the closure
    // method covers it.
    if h.name.has_suffix("_f") &&
      fns.contains(h.name[:h.name.length() - 2].to_owned()) {
      continue
    }
    let ir = match fns.get(h.name) {
      Some(f) if f.args.length() == h.params.length() => f
      _ => continue
    }
    // Receiver: a non-null first argument of the handle the name starts with.
    let mut recv : (String, String)? = None
    if ir.args.length() > 0 && ir.args[0].ty.nullability != Some("nullable") {
      match types.get(bare_c_spelling(ir.args[0].ty.spelling)) {
        Some((ty, pre)) if encode_key(ir.args[0].ty.encode) == "@" &&
          h.name.has_prefix(pre) &&
          h.name.length() > pre.length() => {
          let rest = h.name[pre.length():].to_owned()
          let short = if rest.has_prefix("get_") && rest.length() > 4 {
            rest[4:].to_owned()
          } else if rest.has_prefix("copy_") && rest.length() > 5 {
            rest[5:].to_owned()
          } else {
            rest
          }
          let pick = [mbt_safe_ident(short), mbt_safe_ident(rest)]
            .iter()
            .find_first(fn(m) { !taken.contains("\{ty}::\{m}") })
          match pick {
            Some(m) => recv = Some((ty, m))
            None => continue
          }
        }
        // `nw_tcp_options_set_no_delay(nw_protocol_options_t, …)`: no handle
        // prefix names it, so it is a method of its receiver's type with
        // the library prefix dropped (`opts.tcp_options_set_no_delay(…)`).
        Some((ty, _)) if encode_key(ir.args[0].ty.encode) == "@" &&
          !types
          .values()
          .any(fn(v) {
            h.name.has_prefix(v.1) && h.name.length() > v.1.length()
          }) =>
          match h.name.split_once("_") {
            Some((_, rest)) if !rest.is_empty() => {
              let m = mbt_safe_ident(rest.to_owned())
              if taken.contains("\{ty}::\{m}") {
                continue
              }
              recv = Some((ty, m))
            }
            _ => continue
          }
        _ => ()
      }
    }
    let is_static = recv is None
    if is_static {
      // `nw_<x>_create[_y]` returning the handle: `NWX::new` / `NWX::y`.
      let created = match handle_of(ir.return_ty) {
        Some(ty) => {
          let (_, pre) = types.values().find_first(fn(x) { x.0 == ty }).unwrap()
          let c = "\{pre}create"
          let rest = if h.name.has_prefix(c) {
            h.name[c.length():].to_owned()
          } else {
            "-"
          }
          let m = if rest.is_empty() {
            Some("new")
          } else if rest.has_prefix("_") {
            Some(mbt_safe_ident(rest[1:].to_owned()))
          } else {
            None
          }
          match m {
            Some(m) if !taken.contains("\{ty}::\{m}") => Some((ty, m))
            _ => None
          }
        }
        None => None
      }
      // Otherwise a type-level function of the handle its name starts with
      // (longest prefix): `ar_world_tracking_provider_is_supported()` →
      // `WorldTrackingProvider::is_supported()`.
      recv = match created {
        Some(x) => Some(x)
        None => {
          let mut best : (String, String)? = None
          for _, v in types {
            let (ty, pre) = v
            if h.name.has_prefix(pre) &&
              h.name.length() > pre.length() &&
              (best is None || pre.length() > best.unwrap().1.length()) {
              best = Some((ty, pre))
            }
          }
          match best {
            Some((ty, pre)) => {
              let rest = h.name[pre.length():].to_owned()
              if rest.has_prefix("create") {
                continue
              }
              let short = if rest.has_prefix("get_") && rest.length() > 4 {
                rest[4:].to_owned()
              } else {
                rest
              }
              let m = mbt_safe_ident(short)
              if taken.contains("\{ty}::\{m}") {
                continue
              }
              Some((ty, m))
            }
            None => continue
          }
        }
      }
    }
    let (ty, m) = recv.unwrap()
    let params : Array[String] = []
    let args : Array[String] = []
    let mut ok = true
    for j, p in h.params {
      let (nm, pty) = match split_param(p) {
        Some(x) => x
        None => {
          ok = false
          break
        }
      }
      let a = ir.args[j]
      if j == 0 && !is_static {
        params.push("self : \{ty}")
        args.push("self.0")
        continue
      }
      match handle_of(a.ty) {
        Some(hty) if pty == "Object" => {
          params.push("\{nm} : \{hty}")
          args.push("\{nm}.0")
          continue
        }
        Some(hty) if pty == "Object?" => {
          params.push("\{nm} : \{hty}?")
          args.push("\{nm}.map(fn(x) { x.0 })")
          continue
        }
        _ => ()
      }
      match (split_closure_type(pty), parse_block_sig(a.ty.encode)) {
        (Some((cargs, cret)), Some((_, bargs))) if cargs.length() ==
          bargs.length() => {
          let nargs : Array[String] = []
          let conv : Array[String] = []
          let vars : Array[String] = []
          let mut changed = false
          for k, ct in cargs {
            let v = "a\{k}"
            vars.push(v)
            match handle_of(bargs[k]) {
              Some(hty) if ct == "Object" => {
                nargs.push(hty)
                conv.push("\{hty}(\{v})")
                changed = true
              }
              Some(hty) if ct == "Object?" => {
                nargs.push("\{hty}?")
                conv.push("\{v}.map(fn(x) { \{hty}(x) })")
                changed = true
              }
              _ => {
                nargs.push(ct)
                conv.push(v)
              }
            }
          }
          if changed {
            params.push("\{nm} : (\{nargs.join(", ")}) -> \{cret}")
            args.push("fn(\{vars.join(", ")}) { \{nm}(\{conv.join(", ")}) }")
          } else {
            params.push(p)
            args.push(nm)
          }
        }
        _ => {
          params.push(p)
          if nm.has_suffix("?") {
            let base = nm[:nm.length() - 1].to_owned()
            args.push("\{base}?=\{base}")
          } else {
            args.push(nm)
          }
        }
      }
    }
    if !ok {
      continue
    }
    // h.tail: ` -> R {` (or ` {`).
    let tail = h.tail
    let ret_full = if tail.has_prefix(" -> ") && tail.has_suffix(" {") {
      tail[4:tail.length() - 2].to_owned()
    } else {
      ""
    }
    // `R raise E`: map R, keep the raise clause.
    let (ret, raises) = match ret_full.split_once(" raise") {
      Some((r, e)) => (r.to_owned(), " raise\{e}")
      None => (ret_full, "")
    }
    let call = "\{h.name}(\{args.join(", ")})"
    let (ret2, body) = match handle_of(ir.return_ty) {
      Some(hty) if ret == "@Foundation.NSObject?" || ret == "NSObject?" =>
        ("\{hty}?", "\{call}.map(fn(o) { \{hty}(o.as_object()) })")
      Some(hty) if ret == "Object?" =>
        ("\{hty}?", "\{call}.map(fn(o) { \{hty}(o) })")
      Some(hty) if ret == "Object" => (hty, "\{hty}(\{call})")
      // A `nonnull` handle result is the bare class.
      Some(hty) if ret == "@Foundation.NSObject" || ret == "NSObject" =>
        (hty, "\{hty}(\{call}.as_object())")
      _ => (ret, call)
    }
    let ret_s = if ret2.is_empty() { "" } else { " -> \{ret2}\{raises}" }
    taken.set("\{ty}::\{m}", true)
    hidden.set(h.name, true)
    out.write_string(
      "\n///|\n/// `\{h.name}` as a method.\npub fn \{ty}::\{m}(\{params.join(", ")})\{ret_s} {\n  \{body}\n}\n",
    )
  }
  "\{hide_free_fns(text, hidden)}\{out.to_string()}"
}

///|
/// Drop `pub` from the definitions of `names` (`pub fn f(` /
/// `pub extern "C" fn f(`).
fn hide_free_fns(text : String, names : Map[String, Bool]) -> String {
  if names.is_empty() {
    return text
  }
  let out : Array[String] = []
  for raw in text.split("\n") {
    let line = raw.to_owned()
    let hide = ["pub fn ", "pub extern \"C\" fn "]
      .iter()
      .find_first(fn(p) {
        if !line.has_prefix(p) {
          return false
        }
        let rest = line[p.length():].to_owned()
        match rest.split_once("(") {
          Some((n, _)) => {
            let n = n.to_owned()
            // The Block-taking `f_raw` twin goes with `f`.
            names.contains(n) ||
            (
              n.has_suffix("_raw") &&
              names.contains(n[:n.length() - 4].to_owned())
            )
          }
          None => false
        }
      })
    match hide {
      Some(_) => out.push(line[4:].to_owned())
      None => out.push(line)
    }
  }
  out.join("\n")
}
