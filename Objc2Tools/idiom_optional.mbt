///|
/// How a trailing parameter becomes optional: `name? : T` for `name : T?`
/// (`None` when omitted), `name? : Bitflags[X] = Bitflags::empty()` for an
/// option set. `None` keeps it positional.
fn optional_param(p : String) -> (String, String, Bool)? {
  let (name, ty) = match split_param(p) {
    Some(x) => x
    None => return None
  }
  if name == "self" || !is_plain_ident(name) {
    return None
  }
  if ty.has_prefix("(") {
    // `((A) -> B)?` is a nullable closure; `(A) -> B?` is not nullable.
    let chars = ty.to_array()
    let mut depth = 0
    let mut close = -1
    for k, c in chars {
      if c == '(' {
        depth = depth + 1
      } else if c == ')' {
        depth = depth - 1
        if depth == 0 {
          close = k
          break
        }
      }
    }
    if close == chars.length() - 2 && chars[chars.length() - 1] == '?' {
      let inner = chars_slice(chars, 1, close)
      return Some((name, "\{name}? : \{inner}", true))
    }
    return None
  }
  if ty.has_suffix("?") {
    let inner = ty[:ty.length() - 1].to_owned()
    return Some((name, "\{name}? : \{inner}", true))
  }
  if ty.has_prefix("@Objc2Runtime.Bitflags[") && ty.has_suffix("]") {
    return Some(
      (name, "\{name}? : \{ty} = @Objc2Runtime.Bitflags::empty()", false),
    )
  }
  None
}

///|
/// Splits the argument list of a call whose `(` is at `chars[open]`:
/// `(args, index of the closing paren)`, or `None` if unbalanced on the line.
fn split_call_args(
  chars : Array[Char],
  open : Int32,
) -> (Array[String], Int32)? {
  let n = chars.length()
  let args : Array[String] = []
  let cur = StringBuilder()
  let mut depth = 1
  let mut in_str = false
  let mut i = open + 1
  while i < n {
    let c = chars[i]
    if c == '\n' {
      return None
    }
    if in_str {
      cur.write_char(c)
      if c == '\\' && i + 1 < n {
        cur.write_char(chars[i + 1])
        i = i + 2
        continue
      }
      if c == '"' {
        in_str = false
      }
      i = i + 1
      continue
    }
    if c == '"' {
      in_str = true
    } else if c == '(' || c == '[' || c == '{' {
      depth = depth + 1
    } else if c == ')' || c == ']' || c == '}' {
      depth = depth - 1
      if depth == 0 {
        let last = cur.to_string().trim().to_owned()
        if !last.is_empty() || !args.is_empty() {
          args.push(last)
        }
        return Some((args, i))
      }
    }
    if c == ',' && depth == 1 {
      args.push(cur.to_string().trim().to_owned())
      cur.reset()
    } else {
      cur.write_char(c)
    }
    i = i + 1
  }
  None
}

///|
/// Trailing nullable and option-set parameters of Objective-C methods
/// (`pub [async ]fn Type::m(…)`) become optional labelled arguments:
/// `win.make_key_and_order_front()` instead of `(None)`,
/// `dev.new_buffer_with_length_options(64)` instead of
/// `(64, Bitflags::empty())`; pass them as `sender=x` / `sender?=opt`.
/// Free (C) functions stay positional, as does the single argument of a
/// setter (`set_*`) or of a method whose name ends with it
/// (`init_with_url(url)`). Calls inside the package are rewritten to pass
/// `name?=arg` / `name=arg`.
pub fn rewrite_trailing_optionals(text : String) -> String {
  // name → (arity, first optional index, [(label, nullable)])
  let sigs : Map[String, (Int32, Int32, Array[(String, Bool)])] = Map([])
  let out_lines : Array[String] = []
  for raw in text.split("\n") {
    let line = raw.to_owned()
    if !(line.has_prefix("pub fn") || line.has_prefix("pub async fn")) ||
      !line.contains("::") ||
      (!line.contains("?") && !line.contains("Bitflags[")) {
      out_lines.push(line)
      continue
    }
    let h = match parse_fn_header(line) {
      Some(h) => h
      None => {
        out_lines.push(line)
        continue
      }
    }
    let m = match h.name.split_once("::") {
      Some((_, m)) => m.to_owned()
      None => {
        out_lines.push(line)
        continue
      }
    }
    let n = h.params.length()
    let opts : Array[(String, String, Bool)] = []
    let mut s = n
    while s > 0 {
      match optional_param(h.params[s - 1]) {
        Some(o) => {
          opts.insert(0, o)
          s = s - 1
        }
        None => break
      }
    }
    if opts.is_empty() {
      out_lines.push(line)
      continue
    }
    let non_self = n -
      (if n > 0 && h.params[0].has_prefix("self : ") { 1 } else { 0 })
    if non_self == 1 && opts.length() == 1 {
      let (pname, _, nullable) = opts[0]
      // A lone option set is the point of the call (`attrs.is_valid(attr)`).
      if !nullable {
        out_lines.push(line)
        continue
      }
      // `request_authorization_with_options_async(opts)` names its argument.
      let base = if m.has_suffix("_async") {
        m[:m.length() - 6].to_owned()
      } else if m.has_suffix("_raw") {
        m[:m.length() - 4].to_owned()
      } else {
        m
      }
      if base.has_prefix("set_") ||
        base == pname ||
        base.has_suffix("_\{pname}") {
        out_lines.push(line)
        continue
      }
    }
    let params = h.params[:s].to_owned()
    for o in opts {
      params.push(o.1)
    }
    let tp = if h.tparams.is_empty() { "" } else { "[\{h.tparams}]" }
    out_lines.push("\{h.kw}\{tp} \{h.name}(\{params.join(", ")})\{h.tail}")
    sigs.set(h.name, (n, s, opts.map(fn(o) { (o.0, o.2) })))
  }
  let text = out_lines.join("\n")
  if sigs.is_empty() {
    return text
  }
  // Rewrite `Type::m(args)` calls to the changed functions.
  let chars = text.to_array()
  let len = chars.length()
  let buf = StringBuilder()
  let mut i = 0
  while i < len {
    let c = chars[i]
    if !is_ident_char(c) || (i > 0 && is_ident_char(chars[i - 1])) {
      buf.write_char(c)
      i = i + 1
      continue
    }
    let mut j = i
    while j < len && is_ident_char(chars[j]) {
      j = j + 1
    }
    if !(j + 2 < len && chars[j] == ':' && chars[j + 1] == ':') {
      buf.write_string(chars_slice(chars, i, j))
      i = j
      continue
    }
    let mut k = j + 2
    while k < len && is_ident_char(chars[k]) {
      k = k + 1
    }
    let tok = chars_slice(chars, i, k)
    buf.write_string(tok)
    i = k
    // Skip the definition itself (`fn Type::m(`).
    let is_def = i - tok.length() >= 1 &&
      ({
        let start = i - tok.length()
        let mut b = start - 1
        while b >= 0 && chars[b] == ' ' {
          b = b - 1
        }
        (b >= 1 && chars[b] == 'n' && chars[b - 1] == 'f') ||
        (b >= 0 && chars[b] == ']')
      })
    if is_def || k >= len || chars[k] != '(' {
      continue
    }
    let (arity, first, labels) = match sigs.get(tok) {
      Some(x) => x
      None => continue
    }
    let (args, close) = match split_call_args(chars, k) {
      Some(x) => x
      None => continue
    }
    if args.length() != arity {
      continue
    }
    let new_args : Array[String] = []
    for a in 0..<arity {
      if a < first {
        new_args.push(args[a])
      } else {
        let (label, nullable) = labels[a - first]
        new_args.push(
          if nullable {
            "\{label}?=\{args[a]}"
          } else {
            "\{label}=\{args[a]}"
          },
        )
      }
    }
    buf.write_string("(\{new_args.join(", ")})")
    i = close + 1
  }
  buf.to_string()
}
