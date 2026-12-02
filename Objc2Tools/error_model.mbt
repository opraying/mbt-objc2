///|
/// Error model for C functions (applied by `emit_with_config` to the
/// finished MoonBit chunks of one function, after Block / generic forms).
///
/// Rules, by the declared C return type and out-parameters:
///
/// - Status return (`OSStatus` / `OSErr`, `CVReturn`, `IOReturn`,
///   `kern_return_t`, `CGError`, `CGLError`) and no `T **` data out:
///   `name(…) -> Unit raise @Objc2Runtime.StatusError`; the raw code stays
///   reachable as `name_status(…) -> Int32` (or the typed enum).
/// - Status first in a tuple of scalar outs (`(Int32, A, B)`):
///   `name(…) -> (A, B) raise StatusError`; raw `name_status(…)` keeps the
///   whole tuple.
/// - Status return folded into `T **` data out(s) (the stub returns the
///   slot and parks the status in TLS): `name(…) -> T? raise StatusError`
///   (`None`: success with a NULL result, as for `NSError **` methods);
///   raw form `name_status(…) -> (Int, T?)`.
/// - `CFErrorRef *` out-parameter (no status return): the stub passes a TLS
///   slot instead of NULL and `name(…) -> T raise @Objc2Runtime.CocoaError`
///   raises `Failed(NSError)` (`CFError` is toll-free bridged). No raw form:
///   `try name(…) catch { _ => … }` is the old behaviour.
/// - Anything else (BOOL / pointer / wide-int returns, `vImage_Error`,
///   `DNSServiceErrorType`) is unchanged.

///|
/// `StatusKind` constructor for a C status return type spelling.
fn status_kind_of(f : FnIr) -> String? {
  match f.return_ty.spelling.trim() {
    "OSStatus" | "OSErr" => Some("OSStatus")
    "CVReturn" => Some("CVReturn")
    "IOReturn" => Some("IOReturn")
    "kern_return_t" => Some("KernReturn")
    "CGError" => Some("CGError")
    "CGLError" => Some("CGLError")
    _ => None
  }
}

///|
/// A stripped `CFErrorRef *` out-parameter (captured through
/// `objc2_cferror_slot`).
fn is_cferror_out(a : ArgIr) -> Bool {
  is_error_like_out(a) && a.ty.spelling.contains("CFError")
}

///|
/// The function's `CFErrorRef *` is surfaced as a raised `CocoaError`.
fn captures_cferror(f : FnIr) -> Bool {
  status_kind_of(f) is None && f.args.iter().any(is_cferror_out)
}

///|
/// The C stub parks the status in TLS (`objc2_set_last_status`) and
/// returns the data out (see `emit_c_free_fn_inner` / `emit_c_multi_out`).
fn status_in_tls(f : FnIr, outs : Array[ArgIr]) -> Bool {
  outs.length() >= 1 &&
  is_status_encode(f.return_ty.encode) &&
  (outs.length() == 1 || multi_out_primary_ty(f) is None)
}

///|
/// One top-level function of a chunk.
priv struct ChunkFn {
  /// Index of the header line.
  start : Int32
  /// Index of the last line (the header for an `extern`).
  end : Int32
  is_extern : Bool
  header : FnHeader
  ret : String
}

///|
fn chunk_fns(lines : Array[String]) -> Array[ChunkFn] {
  let out : Array[ChunkFn] = []
  let mut i = 0
  while i < lines.length() {
    let line = lines[i]
    if line.has_prefix("pub extern \"C\" fn ") {
      // `pub extern "C" fn name(params) -> R = "sym"`
      match line.rev_find(" = \"") {
        None => ()
        Some(eq) => {
          let fake = "pub fn" + line[17:eq].to_owned() + " {"
          match parse_fn_header(fake) {
            Some(h) =>
              out.push({
                start: i,
                end: i,
                is_extern: true,
                header: h,
                ret: ret_of_tail(h.tail),
              })
            None => ()
          }
        }
      }
    } else if line.has_prefix("pub fn") {
      match parse_fn_header(line) {
        Some(h) if h.kw == "pub fn" => {
          let mut j = i + 1
          while j < lines.length() && lines[j] != "}" {
            j = j + 1
          }
          out.push({
            start: i,
            end: j,
            is_extern: false,
            header: h,
            ret: ret_of_tail(h.tail),
          })
          i = j
        }
        _ => ()
      }
    }
    i = i + 1
  }
  out
}

///|
/// `R` of a header tail ` -> R {`; empty when it already raises.
fn ret_of_tail(tail : String) -> String {
  let t = tail.trim().to_owned()
  if !t.has_prefix("->") || t.contains(" raise") {
    return ""
  }
  let t = t[2:].trim().to_owned()
  if t.has_suffix("{") {
    t[:t.length() - 1].trim().to_owned()
  } else {
    t
  }
}

///|
/// Forwarded arguments for `h`'s parameters (`x~` for labelled ones);
/// `None` when a parameter is not a plain `name : T`.
fn forward_args(h : FnHeader) -> Array[String]? {
  let args : Array[String] = []
  for p in h.params {
    match split_param(p) {
      Some((n, _)) if is_plain_ident(n) => args.push(n)
      Some((n, _)) if n.has_suffix("~") &&
        is_plain_ident(n[:n.length() - 1].to_owned()) => args.push(n)
      Some((n, _)) if n.has_suffix("?") &&
        is_plain_ident(n[:n.length() - 1].to_owned()) => {
        let base = n[:n.length() - 1].to_owned()
        args.push("\{base}?=\{base}")
      }
      _ => return None
    }
  }
  Some(args)
}

///|
fn calls_ffi(lines : Array[String], cf : ChunkFn) -> Bool {
  if cf.is_extern {
    return true
  }
  for k in (cf.start + 1)..<cf.end {
    if lines[k].contains("objc2_ffi_") {
      return true
    }
  }
  false
}

///|
fn doc_lines_before(lines : Array[String], start : Int32) -> Array[String] {
  let out : Array[String] = []
  let mut k = start - 1
  while k >= 0 && lines[k].has_prefix("///") && lines[k] != "///|" {
    out.push(lines[k])
    k = k - 1
  }
  out.rev()
}

///|
fn tparams_of(h : FnHeader) -> String {
  if h.tparams.is_empty() {
    ""
  } else {
    "[\{h.tparams}]"
  }
}

///|
fn ret_ty_expr(ret : String, call : String) -> String? {
  if ret == "Int32" || ret == "Int" {
    Some(call)
  } else if is_typed_status_enum(ret) {
    Some("\{call}.0")
  } else {
    None
  }
}

///|
fn is_typed_status_enum(ret : String) -> Bool {
  ret == "CGError" ||
  ret == "CGLError" ||
  ret.has_suffix(".CGError") ||
  ret.has_suffix(".CGLError")
}

///|
/// Apply the error model to the chunks of C function `f` (see the file
/// comment). Chunks of functions the rules do not cover come back as is.
fn apply_error_model(
  chunks : Array[String],
  f : FnIr,
  taken : Map[String, Bool],
) -> Array[String] {
  let kind = status_kind_of(f)
  let cferr = captures_cferror(f)
  if kind is None && !cferr {
    return chunks
  }
  let outs = match split_out_args(f) {
    Ok((_, o)) => o
    Err(_) => return chunks
  }
  let tls = kind is Some(_) && status_in_tls(f, outs)
  let kind_expr = match kind {
    Some(k) => "@Objc2Runtime.StatusKind::\{k}"
    None => ""
  }
  let kind_doc = match f.return_ty.spelling.trim() {
    "" => "status"
    s => s.to_owned()
  }
  // Names whose callers (forwarding forms) must now raise, with the new
  // return type for a Unit-returning status form.
  let renamed : Map[String, String] = Map([])
  let out : Array[String] = []
  for ch in chunks {
    let lines = ch.split("\n").map(fn(s) { s.to_owned() }).collect()
    let fns = chunk_fns(lines)
    let insert_after : Map[Int32, String] = Map([])
    for cf in fns {
      if !calls_ffi(lines, cf) || cf.ret.is_empty() {
        continue
      }
      let h = cf.header
      let args = match forward_args(h) {
        Some(a) => a
        None => continue
      }
      let name = h.name
      if name.contains("::") {
        continue
      }
      let docs = doc_lines_before(lines, cf.start)
      let tp = tparams_of(h)
      let params = h.params.join(", ")
      let argl = args.join(", ")
      let w = StringBuilder()
      if kind is Some(_) && !tls && status_tuple_rest(cf.ret) is Some(rest) {
        // Shape A': status first in a tuple with trailing scalar outs
        // (`PMGetPageRange` → `(Int32, UInt, UInt)`): raise, return the rest.
        let raw = uniquify_ident("\{name}_status", taken)
        lines[cf.start] = rename_header(lines[cf.start], name, raw, true)
        let binds = ["objc2_s"]
        let vals : Array[String] = []
        for k, _ in rest {
          binds.push("objc2_r\{k}")
          vals.push("objc2_r\{k}")
        }
        let (rty, rval) = if rest.length() == 1 {
          (rest[0], vals[0])
        } else {
          ("(\{rest.join(", ")})", "(\{vals.join(", ")})")
        }
        w.write_string("\n///|\n")
        for d in docs {
          w.write_string("\{d}\n")
        }
        if docs.length() > 0 {
          w.write_string("///\n")
        }
        w.write_string(
          "/// Raises `@Objc2Runtime.StatusError` for a non-zero `\{kind_doc}`; `\{raw}` returns the raw code first.\n",
        )
        w.write_string(
          "pub fn\{tp} \{name}(\{params}) -> \{rty} raise @Objc2Runtime.StatusError {\n  let (\{binds.join(", ")}) = \{raw}(\{argl})\n  @Objc2Runtime.check_status(\{kind_expr}, objc2_s)\n  \{rval}\n}\n",
        )
        renamed.set(name, "=\{rty}")
      } else if kind is Some(_) && !tls {
        // Shape A: status return, no data out.
        let raw = uniquify_ident("\{name}_status", taken)
        let check = match ret_ty_expr(cf.ret, "\{raw}(\{argl})") {
          Some(e) => e
          None => continue
        }
        lines[cf.start] = rename_header(lines[cf.start], name, raw, true)
        w.write_string("\n///|\n")
        for d in docs {
          w.write_string("\{d}\n")
        }
        if docs.length() > 0 {
          w.write_string("///\n")
        }
        w.write_string(
          "/// Raises `@Objc2Runtime.StatusError` for a non-zero `\{kind_doc}`; `\{raw}` returns the raw code.\n",
        )
        w.write_string(
          "pub fn\{tp} \{name}(\{params}) -> Unit raise @Objc2Runtime.StatusError {\n  @Objc2Runtime.check_status(\{kind_expr}, \{check})\n}\n",
        )
        renamed.set(name, "Unit")
      } else if kind is Some(_) {
        // Shape B: status parked in TLS, data out returned.
        let inner = uniquify_ident("objc2_st_\{name}", taken)
        let raw = uniquify_ident("\{name}_status", taken)
        lines[cf.start] = rename_header(lines[cf.start], name, inner, false)
        w.write_string("\n///|\n")
        w.write_string(
          "/// Raw form of `\{name}`: the `\{kind_doc}` (0 = success) and the result.\n",
        )
        w.write_string(
          "pub fn\{tp} \{raw}(\{params}) -> (Int, \{cf.ret}) {\n  let objc2_v = \{inner}(\{argl})\n  (@Objc2Runtime.last_status(), objc2_v)\n}\n",
        )
        w.write_string("\n///|\n")
        for d in docs {
          w.write_string("\{d}\n")
        }
        if docs.length() > 0 {
          w.write_string("///\n")
        }
        w.write_string(
          "/// Raises `@Objc2Runtime.StatusError` for a non-zero `\{kind_doc}`; `\{raw}` returns the raw code.\n",
        )
        w.write_string(
          "pub fn\{tp} \{name}(\{params}) -> \{cf.ret} raise @Objc2Runtime.StatusError {\n  let (objc2_s, objc2_v) = \{raw}(\{argl})\n  @Objc2Runtime.check_status(\{kind_expr}, objc2_s)\n  objc2_v\n}\n",
        )
        renamed.set(name, "")
      } else {
        // CFErrorRef * out.
        let inner = uniquify_ident("objc2_ce_\{name}", taken)
        lines[cf.start] = rename_header(lines[cf.start], name, inner, false)
        w.write_string("\n///|\n")
        for d in docs {
          w.write_string("\{d}\n")
        }
        if docs.length() > 0 {
          w.write_string("///\n")
        }
        w.write_string(
          "/// Raises `@Objc2Runtime.CocoaError::Failed` with the `CFErrorRef` the call reports.\n",
        )
        w.write_string(
          "pub fn\{tp} \{name}(\{params}) -> \{cf.ret} raise @Objc2Runtime.CocoaError {\n  let objc2_v = \{inner}(\{argl})\n  @Objc2Runtime.check_cferror()\n  objc2_v\n}\n",
        )
        renamed.set(name, "")
      }
      insert_after.set(cf.end, w.to_string())
    }
    if insert_after.is_empty() {
      out.push(ch)
      continue
    }
    let buf = StringBuilder()
    for k, l in lines {
      if k > 0 {
        buf.write_char('\n')
      }
      buf.write_string(l)
      match insert_after.get(k) {
        Some(s) => {
          buf.write_char('\n')
          buf.write_string(s.trim_end(chars="\n").to_owned())
        }
        None => ()
      }
    }
    out.push(buf.to_string())
  }
  if renamed.is_empty() {
    return out
  }
  // Forwarding forms (Block closure wrappers) now call a raising function.
  let err_ty = if kind is Some(_) {
    "@Objc2Runtime.StatusError"
  } else {
    "@Objc2Runtime.CocoaError"
  }
  out.map(fn(ch) { raise_forwarders(ch, renamed, err_ty) })
}

///|
/// The header line with function `from` renamed `to` (kept `pub` when
/// `keep_pub`).
fn rename_header(
  line : String,
  from : String,
  to : String,
  keep_pub : Bool,
) -> String {
  let pre_ext = "pub extern \"C\" fn \{from}("
  if line.has_prefix(pre_ext) {
    let rest = line[pre_ext.length():].to_owned()
    return if keep_pub {
      "pub extern \"C\" fn \{to}(\{rest}"
    } else {
      "extern \"C\" fn \{to}(\{rest}"
    }
  }
  match line.find(" \{from}(") {
    Some(k) => {
      let head = line[:k].to_owned()
      let rest = line[k + from.length() + 2:].to_owned()
      let head = if keep_pub || !head.has_prefix("pub ") {
        head
      } else {
        head[4:].to_owned()
      }
      "\{head} \{to}(\{rest}"
    }
    None => line
  }
}

///|
/// `pub fn`s of `ch` whose body calls a function in `renamed` get `raise
/// err_ty` (and return `Unit` when the callee's status became `Unit`).
fn raise_forwarders(
  ch : String,
  renamed : Map[String, String],
  err_ty : String,
) -> String {
  let lines = ch.split("\n").map(fn(s) { s.to_owned() }).collect()
  let mut changed = false
  for cf in chunk_fns(lines) {
    if cf.is_extern || cf.ret.is_empty() || renamed.contains(cf.header.name) {
      continue
    }
    let mut unit = false
    let mut tuple = ""
    let mut hit = false
    for k in (cf.start + 1)..<cf.end {
      for callee, nr in renamed {
        if calls_name(lines[k], callee) {
          hit = true
          if nr == "Unit" {
            unit = true
          } else if nr.has_prefix("=") {
            tuple = nr[1:].to_owned()
          }
        }
      }
    }
    if !hit {
      continue
    }
    let line = lines[cf.start]
    let arrow = " -> \{cf.ret} {"
    if !line.has_suffix(arrow) {
      continue
    }
    let ret = if unit { "Unit" } else if tuple != "" { tuple } else { cf.ret }
    lines[cf.start] = line[:line.length() - arrow.length()].to_owned() +
      " -> \{ret} raise \{err_ty} {"
    changed = true
  }
  if changed {
    lines.join("\n")
  } else {
    ch
  }
}

///|
/// `line` calls `callee(` as a whole identifier (not `objc2_ffi_callee(`).
fn calls_name(line : String, callee : String) -> Bool {
  let pat = "\{callee}("
  let mut from = 0
  while from < line.length() {
    match line[from:].find(pat) {
      None => return false
      Some(k) => {
        let at = from + k
        if at == 0 {
          return true
        }
        let c = line[at - 1]
        let ident = (c >= 'a' && c <= 'z') ||
          (c >= 'A' && c <= 'Z') ||
          (c >= '0' && c <= '9') ||
          c == '_' ||
          c == '.'
        if !ident {
          return true
        }
        from = at + pat.length()
      }
    }
  }
  false
}

///|
/// The element types after a leading `Int32` status of a tuple return type
/// (`(Int32, UInt, UInt)` → `["UInt", "UInt"]`).
fn status_tuple_rest(ret : String) -> Array[String]? {
  if !ret.has_prefix("(Int32, ") || !ret.has_suffix(")") {
    return None
  }
  let inner = ret[1:ret.length() - 1].to_owned()
  let parts : Array[String] = []
  let cur = StringBuilder()
  let mut depth = 0
  for c in inner {
    if c == '(' || c == '[' {
      depth = depth + 1
    } else if c == ')' || c == ']' {
      depth = depth - 1
    }
    if c == ',' && depth == 0 {
      parts.push(cur.to_string().trim().to_owned())
      cur.reset()
    } else {
      cur.write_char(c)
    }
  }
  parts.push(cur.to_string().trim().to_owned())
  if parts.length() < 2 || parts[0] != "Int32" {
    None
  } else {
    Some(parts[1:].to_owned())
  }
}
