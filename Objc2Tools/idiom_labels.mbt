///|
/// Emit only one public name per selector (D10 / O11).
const DEPRECATED_LONG_NAMES : Bool = false

///|
/// Selector pieces: `initWithContentRect:styleMask:backing:defer:` →
/// `[initWithContentRect, styleMask, backing, defer]`.
fn selector_pieces(sel : String) -> Array[String] {
  sel
  .split(":")
  .map(fn(s) { s.to_owned() })
  .filter(fn(s) { !s.is_empty() })
  .to_array()
}

///|
fn piece_ident(piece : String) -> String {
  mbt_safe_ident(trim_trailing_underscore(camel_to_snake(piece)))
}

///|
priv struct LabelPlan {
  line : Int32
  h : FnHeader
  short : String
  /// Index in `h.params` of the first labelled parameter.
  first : Int32
  labels : Array[String]
}

///|
fn bare_param_name(p : String) -> String {
  match split_param(p) {
    Some((n, _)) =>
      if n.has_suffix("?") || n.has_suffix("~") {
        n[:n.length() - 1].to_owned()
      } else {
        n
      }
    None => ""
  }
}

///|
/// The plan for one header, or `None` when it does not qualify.
fn label_plan(
  lines : Array[String],
  i : Int32,
  selectors : Map[String, String],
  base_pieces : Int32,
) -> LabelPlan? {
  let line = lines[i]
  let h = match parse_fn_header(line) {
    Some(h) => h
    None => return None
  }
  let (ty, m) = match h.name.split_once("::") {
    Some((a, b)) => (a.to_owned(), b.to_owned())
    None => return None
  }
  if m.has_suffix("_cls") ||
    h.params
    .iter()
    .any(fn(p) { bare_param_name(p).is_empty() || p.contains("~ :") }) {
    return None
  }
  // Selector of this method, or of the one it derives from.
  let mut suffix = ""
  let mut drop_last = false
  let mut new_form = false
  let sel = match selectors.get(h.name) {
    Some(s) => s
    None =>
      if m.has_suffix("_raw") {
        suffix = "_raw"
        match selectors.get("\{ty}::\{m[:m.length() - 4]}") {
          Some(s) => s
          None => return None
        }
      } else if m.has_suffix("_async") {
        suffix = "_async"
        drop_last = true
        match selectors.get("\{ty}::\{m[:m.length() - 6]}") {
          Some(s) => s
          None => return None
        }
      } else if m.has_prefix("new_with_") {
        new_form = true
        let mut found = None
        let stop = if i + 6 < lines.length() { i + 6 } else { lines.length() }
        for k in (i + 1)..<stop {
          let l = lines[k]
          let rest_opt = if l.has_prefix("    Some(objc2_allocated) => \{ty}::") {
            Some(l["    Some(objc2_allocated) => \{ty}::".length():].to_owned())
          } else if l.has_prefix("  \{ty}::") {
            Some(l["  \{ty}::".length():].to_owned())
          } else {
            None
          }
          match rest_opt {
            Some(rest) => {
              match rest.split_once("(") {
                Some((init, _)) => found = selectors.get("\{ty}::\{init}")
                None => ()
              }
              break
            }
            None => ()
          }
        }
        match found {
          Some(s) => s
          None => return None
        }
      } else {
        return None
      }
  }
  let pieces = selector_pieces(sel)
  if pieces.iter().any(fn(p) { p.contains("_") }) {
    return None
  }
  if drop_last {
    ignore(pieces.pop())
  }
  let self_off = if h.params.length() > 0 && h.params[0].has_prefix("self : ") {
    1
  } else {
    0
  }
  let n = h.params.length() - self_off
  if pieces.length() == n + 1 && pieces[pieces.length() - 1] == "error" {
    ignore(pieces.pop())
  }
  if pieces.length() != n || n <= base_pieces {
    return None
  }
  let base0 = pieces[:base_pieces].map(piece_ident).join("_")
  let base = if new_form {
    if !base0.has_prefix("init") {
      return None
    }
    "new\{base0[4:]}"
  } else {
    base0
  }
  let base = "\{base}\{suffix}"
  let short = "\{ty}::\{base}"
  if short == h.name || !is_plain_ident(base) {
    return None
  }
  let labels = pieces[base_pieces:].map(piece_ident)
  // Labels must be distinct and must not shadow another parameter's name.
  let names = h.params.map(bare_param_name)
  for k, l in labels {
    if !is_plain_ident(l) || l == "self" {
      return None
    }
    for k2, l2 in labels {
      if k2 != k && l2 == l {
        return None
      }
    }
    for j, nm in names {
      if nm == l && j != self_off + base_pieces + k {
        return None
      }
    }
  }
  Some({ line: i, h, short, first: self_off + base_pieces, labels, })
}

///|
/// Labelled short forms of multi-argument Objective-C methods (Swift's
/// argument labels): the base name is the first selector piece, the other
/// pieces label their arguments.
/// `NSWindow::init_with_content_rect_style_mask_backing_defer(w, r, s, b, d)`
/// becomes `NSWindow::init_with_content_rect(w, r, style_mask=s, backing=b,
/// defer_=d)` (`new_with_content_rect(…)`, `…_raw` / `…_async` alike). The
/// long name stays one release as a `#deprecated` wrapper; calls inside the
/// package use the short form. Selectors sharing a base: the one extending
/// all others with optional arguments gets it, else the one with the fewest
/// labels; the rest retry with a two- / three-piece base
/// (`progress_with_total_unit_count_parent(n, p, pending_unit_count=…)`).
/// Never takes a generated / hand-written name.
pub fn add_labelled_forms(text : String, handwritten : String) -> String {
  let selectors = active_method_selectors.val
  if selectors.is_empty() {
    return text
  }
  let lines : Array[String] = text
    .split("\n")
    .map(fn(s) { s.to_owned() })
    .to_array()
  let taken : Map[String, Bool] = Map([])
  note_defined_methods(text, taken)
  let defined_before : Map[String, Bool] = Map([])
  note_defined_methods(text, defined_before)
  note_defined_methods(handwritten, taken)
  // `note_defined_methods` reads `pub fn` / `fn` only.
  let hw_lines = handwritten
    .split("\n")
    .map(fn(s) { s.trim().to_owned() })
    .to_array()
  for line in lines.iter().concat(hw_lines.iter()) {
    if line.has_prefix("pub async fn") || line.has_prefix("async fn") {
      let line = if line.has_prefix("async fn") { "pub \{line}" } else { line }
      // Multi-line hand-written headers: only the name matters.
      let line = if line.has_suffix("{") {
        line
      } else {
        "\{line.split("(").next().unwrap_or("")}() {"
      }
      match parse_fn_header(line) {
        Some(h) => taken.set(h.name, true)
        None => ()
      }
    }
  }
  let chosen : Map[Int32, LabelPlan] = Map([])
  // Members a group owner's labels extend: their own names stay, unrelabelled.
  let done : Map[Int32, Bool] = Map([])
  // Round k: the base is the first k selector pieces. A method left out of
  // round k (its base is taken, or its group has no single owner) retries
  // with one more piece.
  for k in 1..<4 {
    let groups : Map[String, Array[LabelPlan]] = Map([])
    for i, line in lines {
      if chosen.contains(i) ||
        done.contains(i) ||
        !(line.has_prefix("pub fn") || line.has_prefix("pub async fn")) ||
        !line.contains("::") {
        continue
      }
      match label_plan(lines, i, selectors, k) {
        Some(p) =>
          match groups.get(p.short) {
            Some(arr) => arr.push(p)
            None => groups.set(p.short, [p])
          }
        None => ()
      }
    }
    for short, members in groups {
      if taken.contains(short) {
        continue
      }
      match group_owner(members) {
        Some((p, extends)) => {
          taken.set(short, true)
          chosen.set(p.line, p)
          if extends {
            for m in members {
              done.set(m.line, true)
            }
          }
        }
        None => ()
      }
    }
  }
  // A `_raw` / `_async` companion follows its main method: relabelled only
  // with it (or when there is none), so the forms keep one stem.
  let chosen_by_name : Map[String, LabelPlan] = Map([])
  for _, p in chosen {
    chosen_by_name.set(p.h.name, p)
  }
  let drop : Array[Int32] = []
  for i, p in chosen {
    for sfx in ["_raw", "_async"] {
      if p.h.name.has_suffix(sfx) && p.short.has_suffix(sfx) {
        let stem = p.h.name[:p.h.name.length() - sfx.length()].to_owned()
        let ok = match chosen_by_name.get(stem) {
          Some(m) => "\{m.short}\{sfx}" == p.short
          None => !defined_before.contains(stem)
        }
        if !ok {
          drop.push(i)
        }
      }
    }
  }
  for i in drop {
    chosen.remove(i)
  }
  if chosen.is_empty() {
    return text
  }
  // Rewrite headers, append the deprecated long forms.
  let calls : Map[String, LabelPlan] = Map([])
  let out : Array[String] = []
  let mut pending_alias : String? = None
  for i, line in lines {
    match chosen.get(i) {
      Some(p) => {
        let h = p.h
        let params : Array[String] = []
        let rebinds : Array[String] = []
        let args : Array[String] = []
        for j, prm in h.params {
          let bare = bare_param_name(prm)
          if j < p.first {
            params.push(prm)
            args.push(
              match split_param(prm) {
                Some((nm, ty)) if nm.has_suffix("?") =>
                  if ty.contains(" = ") {
                    "\{bare}=\{bare}"
                  } else {
                    "\{bare}?=\{bare}"
                  }
                _ => bare
              },
            )
            continue
          }
          let label = p.labels[j - p.first]
          let (nm, ty) = split_param(prm).unwrap()
          if nm.has_suffix("?") {
            params.push("\{label}? : \{ty}")
            // `p? : T = d` binds a `T`; `p? : T` binds a `T?`.
            args.push(
              if ty.contains(" = ") {
                "\{label}=\{bare}"
              } else {
                "\{label}?=\{bare}"
              },
            )
          } else {
            params.push("\{label}~ : \{ty}")
            args.push("\{label}=\{bare}")
          }
          if bare != label {
            rebinds.push("  let \{bare} = \{label}")
          }
        }
        let tp = if h.tparams.is_empty() { "" } else { "[\{h.tparams}]" }
        out.push("\{h.kw}\{tp} \{p.short}(\{params.join(", ")})\{h.tail}")
        for r in rebinds {
          out.push(r)
        }
        pending_alias = if !DEPRECATED_LONG_NAMES {
          None
        } else {
          Some(
            "\n///|\n#deprecated(\"Use `\{p.short}` with labelled arguments.\")\n\{h.kw}\{tp} \{h.name}(\{h.params.join(", ")})\{h.tail}\n  \{p.short}(\{args.join(", ")})\n}",
          )
        }
        calls.set(h.name, p)
      }
      None => {
        out.push(line)
        if line == "}" {
          match pending_alias {
            Some(a) => {
              out.push(a)
              pending_alias = None
            }
            None => ()
          }
        }
      }
    }
  }
  rewrite_labelled_calls(out.join("\n"), calls)
}

///|
/// `Type::long(args)` → `Type::short(args with labels)` for every call in
/// `text` to a function `add_labelled_forms` relabelled.
fn rewrite_labelled_calls(
  text : String,
  calls : Map[String, LabelPlan],
) -> String {
  if calls.is_empty() {
    return text
  }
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
    let start = i
    i = k
    let plan = match calls.get(tok) {
      Some(p) if k < len && chars[k] == '(' => p
      _ => {
        buf.write_string(tok)
        continue
      }
    }
    // Not the deprecated definition itself.
    let mut b = start - 1
    while b >= 0 && chars[b] == ' ' {
      b = b - 1
    }
    if (b >= 1 && chars[b] == 'n' && chars[b - 1] == 'f') ||
      (b >= 0 && chars[b] == ']') {
      buf.write_string(tok)
      continue
    }
    let (args, close) = match split_call_args(chars, k) {
      Some(x) => x
      None => {
        buf.write_string(tok)
        continue
      }
    }
    let names = plan.h.params.map(bare_param_name)
    let new_args : Array[String] = []
    let mut ok = true
    for pos, a in args {
      // `name?=e` / `name=e` (optional args) or positional.
      let (lbl, op, e) = match a.split_once("?=") {
        Some((l, e)) if is_plain_ident(l.to_owned()) =>
          (Some(l.to_owned()), "?=", e.to_owned())
        _ =>
          match a.split_once("=") {
            Some((l, e)) if is_plain_ident(l.to_owned()) && !e.has_prefix("=") =>
              (Some(l.to_owned()), "=", e.to_owned())
            _ => (None, "=", a)
          }
      }
      let idx = match lbl {
        Some(l) =>
          match names.search(l) {
            Some(x) => x
            None => {
              ok = false
              break
            }
          }
        None => pos
      }
      if idx < plan.first {
        new_args.push(a)
      } else if idx - plan.first < plan.labels.length() {
        new_args.push("\{plan.labels[idx - plan.first]}\{op}\{e}")
      } else {
        ok = false
        break
      }
    }
    if !ok {
      buf.write_string(tok)
      continue
    }
    buf.write_string("\{plan.short}(\{new_args.join(", ")})")
    i = close + 1
  }
  buf.to_string()
}

///|
/// The member of a same-base group that gets the base name: the one whose
/// labels extend every other member's with optional arguments only, else
/// the single member with the fewest labels (`false`). `None` on a tie.
fn group_owner(members : Array[LabelPlan]) -> (LabelPlan, Bool)? {
  for cand in members {
    let ok = members
      .iter()
      .all(fn(o) {
        if o.labels.length() > cand.labels.length() {
          return false
        }
        for k, l in o.labels {
          if cand.labels[k] != l {
            return false
          }
        }
        for k in o.labels.length()..<cand.labels.length() {
          match split_param(cand.h.params[cand.first + k]) {
            Some((nm, _)) if nm.has_suffix("?") => ()
            _ => return false
          }
        }
        true
      })
    if ok {
      return Some((cand, true))
    }
  }
  let mut best : LabelPlan? = None
  let mut tie = false
  for m in members {
    match best {
      None => best = Some(m)
      Some(b) =>
        if m.labels.length() < b.labels.length() {
          best = Some(m)
          tie = false
        } else if m.labels.length() == b.labels.length() {
          tie = true
        }
    }
  }
  if tie {
    None
  } else {
    best.map(fn(b) { (b, false) })
  }
}
