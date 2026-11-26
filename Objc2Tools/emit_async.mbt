///|
/// Automatic `pub async fn` emission for Objective-C completion-handler
/// (`completionHandler:`, `completion:`, `reply:`, …) methods.
///
/// Built directly on `@Objc2Runtime.AsyncBox` so background GCD / XPC worker
/// callbacks retain raw `id` pointers in C and wake MoonBit's `@async`
/// coroutine via pipe without touching MoonBit RC off the main thread.

///|
struct EmittedSyncMeth {
  meth : MethodIr
  meth_name : String
  /// Name the async companion forwards to (`<meth_name>_raw` when the
  /// method also has a typed closure form).
  call_name : String
  cls_suffix : Bool
  meth_params : Array[String]
}

///|
fn parse_block_sig(encode : String) -> (String, Array[TypeIr])? {
  let k = encode_key(encode)
  if !k.has_prefix("@?\t") {
    return None
  }
  let parts : Array[String] = []
  for seg in k.split("\t") {
    parts.push(seg.to_owned())
  }
  if parts.length() < 2 || parts[0] != "@?" {
    return None
  }
  // A non-void Block may end with its return spelling (odd trailing
  // segment, `block_sig_ret_spelling`); argument pairs stop before it.
  let ret_enc = parts[1]
  let args : Array[TypeIr] = []
  let mut i = 2
  while i + 1 < parts.length() {
    args.push({
      encode: parts[i],
      spelling: parts[i + 1],
      nullability: Some("nullable"),
    })
    i = i + 2
  }
  Some((ret_enc, args))
}

///|
/// Return type spelling recorded by `clang_ir.c` (`@?\tq\t@\tid\t@\tid\tNSComparisonResult`
/// for `NSComparator`): the odd trailing segment of a non-void Block encode.
fn block_sig_ret_spelling(encode : String) -> String? {
  let k = encode_key(encode)
  if !k.has_prefix("@?\t") {
    return None
  }
  let parts = k.split("\t").map(fn(s) { s.to_owned() }).collect()
  if parts.length() < 3 || parts.length() % 2 == 0 {
    return None
  }
  let s = parts[parts.length() - 1].trim().to_owned()
  if s.is_empty() {
    None
  } else {
    Some(s)
  }
}

///|
fn is_setter_one_arg(selector : String, nargs : Int32) -> Bool {
  if nargs != 1 || !selector.has_prefix("set") || selector.length() <= 4 {
    return false
  }
  let c = selector.to_array()[3]
  c >= 'A' && c <= 'Z'
}

///|
fn last_selector_piece(selector : String) -> String {
  let mut last = ""
  for seg in selector.split(":") {
    let s = seg.to_owned()
    if !s.is_empty() {
      last = s
    }
  }
  last
}

///|
/// A method whose last argument is its completion Block (by selector piece
/// or argument name); the return type is checked by the caller.
fn is_completion_shape(meth : MethodIr) -> Bool {
  if !(error_out_index(meth) is None) || count_id_out_args(meth) != 0 {
    return false
  }
  if retain_family(meth.selector) is Init {
    return false
  }
  if meth.args.length() == 0 ||
    is_setter_one_arg(meth.selector, meth.args.length()) {
    return false
  }
  let last_arg = meth.args[meth.args.length() - 1]
  if !is_block_encode(last_arg.ty.encode) {
    return false
  }
  let lp = last_selector_piece(meth.selector).to_lower()
  let an = last_arg.name.to_lower()
  lp.has_suffix("completionhandler") ||
  lp.has_suffix("completionblock") ||
  lp.has_suffix("completion") ||
  lp.has_suffix("replyhandler") ||
  lp == "reply" ||
  lp.has_suffix("withreply") ||
  an == "completionhandler" ||
  an == "completion" ||
  an == "completionblock" ||
  an == "reply" ||
  an == "replyhandler"
}

///|
fn is_builtin_main_thread_root(name : String) -> Bool {
  match name {
    "NSResponder"
    | "NSView"
    | "NSWindow"
    | "NSViewController"
    | "NSWindowController"
    | "NSApplication"
    | "NSDocument"
    | "NSMenu"
    | "NSMenuItem"
    | "NSCell"
    | "NSActionCell"
    | "NSControl"
    | "NSText"
    | "NSTextView"
    | "NSTableView"
    | "NSOutlineView"
    | "NSClipView"
    | "NSScrollView"
    | "NSSplitView"
    | "NSAlert"
    | "NSPanel"
    | "NSPopover"
    | "NSToolbar"
    | "NSToolbarItem"
    | "NSStatusBar"
    | "NSStatusItem"
    | "NSViewAnimation"
    | "UIResponder"
    | "UIView"
    | "UIViewController"
    | "UIWindow"
    | "UIApplication"
    | "UIDocument"
    | "UIScene"
    | "UIControl"
    | "UIScrollView"
    | "UITableView"
    | "UICollectionView"
    | "UINavigationController"
    | "UITabBarController"
    | "UISplitViewController"
    | "UIPageViewController"
    | "UIAlertController"
    | "UIPresentationController"
    | "WKWebView"
    | "WKWebsiteDataStore"
    | "WKContentRuleListStore" => true
    _ => false
  }
}

///|
fn is_main_thread_class(
  cls : ClassIr,
  ir : HeaderIr,
  config : TranslationConfig,
) -> Bool {
  if config.main_thread_only.get(cls.name) == Some(false) {
    return false
  }
  if config.main_thread_only.get(cls.name) == Some(true) ||
    is_builtin_main_thread_root(cls.name) {
    return true
  }
  let mut cur = cls.super_name
  let mut hops = 0
  while hops < 32 {
    hops = hops + 1
    match cur {
      None => break
      Some(sup_name) => {
        if config.main_thread_only.get(sup_name) == Some(false) {
          return false
        }
        if config.main_thread_only.get(sup_name) == Some(true) ||
          is_builtin_main_thread_root(sup_name) {
          return true
        }
        match ir.class(sup_name) {
          None => break
          Some(sup_cls) => cur = sup_cls.super_name
        }
      }
    }
  }
  false
}

///|
fn strip_completion_suffix(base : String) -> String {
  let suffixes = [
    "_with_completion_handler", "_completion_handler", "_with_completion_block",
    "_completion_block", "_with_completion", "_completion", "_with_reply_handler",
    "_reply_handler", "_with_reply", "_reply",
  ]
  for suf in suffixes {
    if base.has_suffix(suf) && base.length() > suf.length() {
      return base[:base.length() - suf.length()].to_owned()
    }
  }
  base
}

///|
fn choose_async_method_name(
  class_name : String,
  meth_name : String,
  cls_suffix : Bool,
  used_meth : Map[String, Bool],
  config : TranslationConfig,
) -> String? {
  let core = if cls_suffix &&
    meth_name.has_suffix("_cls") &&
    meth_name.length() > 4 {
    meth_name[:meth_name.length() - 4].to_owned()
  } else {
    meth_name
  }
  let stripped = strip_completion_suffix(core)
  let primary = if cls_suffix {
    "\{stripped}_async_cls"
  } else {
    "\{stripped}_async"
  }
  let fallback = if cls_suffix { "\{core}_async_cls" } else { "\{core}_async" }
  if !used_meth.contains(primary) &&
    config.handwritten_methods.get("\{class_name}\t\{primary}") != Some(true) {
    used_meth.set(primary, true)
    return Some(primary)
  }
  if fallback != primary &&
    !used_meth.contains(fallback) &&
    config.handwritten_methods.get("\{class_name}\t\{fallback}") != Some(true) {
    used_meth.set(fallback, true)
    return Some(fallback)
  }
  let mut n = 2
  while n < 32 {
    let cand = "\{primary}_\{n}"
    if !used_meth.contains(cand) &&
      config.handwritten_methods.get("\{class_name}\t\{cand}") != Some(true) {
      used_meth.set(cand, true)
      return Some(cand)
    }
    n = n + 1
  }
  None
}

///|
fn is_nserror_block_arg(ty : TypeIr) -> Bool {
  encode_key(ty.encode) == "@" &&
  spelling_class_prefix(clean_objc_spelling(ty.spelling), "NSError")
}

///|
fn resolve_block_obj_type(
  ty : TypeIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, String?) {
  match named_objc_class(ty, "", names, config.root_class_name()) {
    Some(c) => {
      let qc = config.qualify(c)
      ("\{qc}?", Some(qc))
    }
    None => ("Object?", None)
  }
}

///|
fn wrap_opt_obj_expr(raw_var : String, qc : String?) -> String {
  match qc {
    None => raw_var
    Some(c) =>
      "match \{raw_var} {\n      None => None\n      Some(o) => Some(\{c}::from_object(o))\n    }"
  }
}

///|
fn wait_method_name(kind : String, runloop : Bool) -> String {
  if runloop {
    "wait_runloop_\{kind}"
  } else {
    "wait_\{kind}"
  }
}

///|
fn build_async_wait_and_ret(
  block_args : Array[TypeIr],
  box_var : String,
  runloop : Bool,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, String, String)? {
  let n = block_args.length()
  if n == 0 {
    let w = wait_method_name("void", runloop)
    return Some(("block_void", "Unit", "  \{box_var}.\{w}()\n"))
  }
  if n == 1 {
    let a0 = block_args[0]
    let k0 = encode_key(a0.encode)
    if is_nserror_block_arg(a0) {
      let w = wait_method_name("error", runloop)
      return Some(("block_error", "Unit", "  \{box_var}.\{w}()\n"))
    }
    if k0 == "@" {
      let (t0, qc0) = resolve_block_obj_type(a0, names, config)
      let w = wait_method_name("id", runloop)
      let body = match qc0 {
        None => "  \{box_var}.\{w}()\n"
        Some(c0) =>
          "  match \{box_var}.\{w}() {\n    None => None\n    Some(o) => Some(\{c0}::from_object(o))\n  }\n"
      }
      return Some(("block_id", t0, body))
    }
    if is_bool_encode(k0) {
      let w = wait_method_name("bool", runloop)
      return Some(("block_bool", "Bool", "  \{box_var}.\{w}()\n"))
    }
    // `NSUInteger` / `uint32_t` completions publish unsigned (same ABI).
    if is_wide_int_encode(k0) {
      let w = wait_method_name("i64", runloop)
      return Some(
        match unsigned_pub_ty(a0, "Int64") {
          Some(u) =>
            ("block_i64", u, "  \{unsigned_from_ffi("\{box_var}.\{w}()", u)}\n")
          None => ("block_i64", "Int64", "  \{box_var}.\{w}()\n")
        },
      )
    }
    if is_status_encode(k0) {
      let w = wait_method_name("i32", runloop)
      return Some(
        match unsigned_pub_ty(a0, "Int32") {
          Some(u) =>
            ("block_i32", u, "  \{unsigned_from_ffi("\{box_var}.\{w}()", u)}\n")
          None => ("block_i32", "Int32", "  \{box_var}.\{w}()\n")
        },
      )
    }
    return None
  }
  if n == 2 {
    let a0 = block_args[0]
    let a1 = block_args[1]
    let k0 = encode_key(a0.encode)
    let k1 = encode_key(a1.encode)
    if is_bool_encode(k0) && is_nserror_block_arg(a1) {
      let w = wait_method_name("bool_error", runloop)
      return Some(("block_bool_error", "Bool", "  \{box_var}.\{w}()\n"))
    }
    if is_wide_int_encode(k0) && is_nserror_block_arg(a1) {
      let w = wait_method_name("i64_error", runloop)
      return Some(
        match unsigned_pub_ty(a0, "Int64") {
          Some(u) =>
            (
              "block_i64_error",
              u,
              "  \{unsigned_from_ffi("\{box_var}.\{w}()", u)}\n",
            )
          None => ("block_i64_error", "Int64", "  \{box_var}.\{w}()\n")
        },
      )
    }
    if k0 == "@" && !is_nserror_block_arg(a0) && is_nserror_block_arg(a1) {
      let (t0, qc0) = resolve_block_obj_type(a0, names, config)
      let w = wait_method_name("id_error", runloop)
      let body = match qc0 {
        None => "  \{box_var}.\{w}()\n"
        Some(c0) =>
          "  match \{box_var}.\{w}() {\n    None => None\n    Some(o) => Some(\{c0}::from_object(o))\n  }\n"
      }
      return Some(("block_id_error", "\{t0}", body))
    }
    if k0 == "@" && !is_nserror_block_arg(a0) && is_bool_encode(k1) {
      let (t0, qc0) = resolve_block_obj_type(a0, names, config)
      let w = wait_method_name("id_bool", runloop)
      let body = match qc0 {
        None => "  \{box_var}.\{w}()\n"
        Some(c0) =>
          "  let (raw0, flag) = \{box_var}.\{w}()\n  let v0 = match raw0 {\n    None => None\n    Some(o) => Some(\{c0}::from_object(o))\n  }\n  (v0, flag)\n"
      }
      return Some(("block_id_bool", "(\{t0}, Bool)", body))
    }
    if k0 == "@" &&
      k1 == "@" &&
      !is_nserror_block_arg(a0) &&
      !is_nserror_block_arg(a1) {
      let (t0, qc0) = resolve_block_obj_type(a0, names, config)
      let (t1, qc1) = resolve_block_obj_type(a1, names, config)
      let w = wait_method_name("id_id", runloop)
      let body = if qc0 is None && qc1 is None {
        "  \{box_var}.\{w}()\n"
      } else {
        "  let (raw0, raw1) = \{box_var}.\{w}()\n  let v0 = \{wrap_opt_obj_expr("raw0", qc0)}\n  let v1 = \{wrap_opt_obj_expr("raw1", qc1)}\n  (v0, v1)\n"
      }
      return Some(("block_id_id", "(\{t0}, \{t1})", body))
    }
    return None
  }
  if n == 3 {
    let a0 = block_args[0]
    let a1 = block_args[1]
    let a2 = block_args[2]
    if encode_key(a0.encode) == "@" &&
      encode_key(a1.encode) == "@" &&
      !is_nserror_block_arg(a0) &&
      !is_nserror_block_arg(a1) &&
      is_nserror_block_arg(a2) {
      let (t0, qc0) = resolve_block_obj_type(a0, names, config)
      let (t1, qc1) = resolve_block_obj_type(a1, names, config)
      let w = wait_method_name("id_id_error", runloop)
      let body = if qc0 is None && qc1 is None {
        "  \{box_var}.\{w}()\n"
      } else {
        "  let (raw0, raw1) = \{box_var}.\{w}()\n  let v0 = \{wrap_opt_obj_expr("raw0", qc0)}\n  let v1 = \{wrap_opt_obj_expr("raw1", qc1)}\n  (v0, v1)\n"
      }
      return Some(("block_id_id_error", "(\{t0}, \{t1})", body))
    }
  }
  None
}

///|
fn param_ident_of_decl(decl : String) -> String {
  match decl.split_once(" : ") {
    Some((name, _)) => name.trim().to_owned()
    None => decl.trim().to_owned()
  }
}

///|
fn emit_mbt_async_companion(
  cls : ClassIr,
  rec : EmittedSyncMeth,
  ir : HeaderIr,
  names : Map[String, Bool],
  config : TranslationConfig,
  used_meth : Map[String, Bool],
) -> String? {
  let meth = rec.meth
  // `void` completion methods, and ones returning the cancellable operation
  // (`dataTaskWithURL:completionHandler:` → `NSURLSessionDataTask`).
  let cancel_op = if encode_key(meth.return_ty.encode) == "v" {
    None
  } else {
    match cancellable_return(meth, ir, names, config) {
      Some(x) => Some(x)
      None => return None
    }
  }
  if !is_completion_shape(meth) || rec.meth_params.length() == 0 {
    return None
  }
  // The sync form returns struct out-params; the companion would drop them.
  if args_have_struct_out(meth.args, config) {
    return None
  }
  let last_arg = meth.args[meth.args.length() - 1]
  let (ret_enc, block_args) = match parse_block_sig(last_arg.ty.encode) {
    None => return None
    Some(x) => x
  }
  if encode_key(ret_enc) != "v" {
    return None
  }
  let async_params : Array[String] = []
  let forward_args : Array[String] = []
  let param_names : Map[String, Bool] = Map([])
  // Other Block parameters (`animations:`) take typed closures here too.
  let typed_in = typed_block_inputs(rec.meth_params, meth, names, config)
  let mut i = 0
  while i + 1 < rec.meth_params.length() {
    let decl = rec.meth_params[i]
    let pname = param_ident_of_decl(decl)
    async_params.push(typed_in[i].0)
    forward_args.push(typed_in[i].1)
    param_names.set(pname, true)
    i = i + 1
  }
  let box_var = if param_names.contains("objc2_box") {
    "objc2_async_box"
  } else {
    "objc2_box"
  }
  let runloop = is_main_thread_class(cls, ir, config)
  let (block_fn, async_ret_ty, wait_stmt) = match
    build_async_wait_and_ret(block_args, box_var, runloop, names, config) {
    None => return None
    Some(x) => x
  }
  let async_name = match
    choose_async_method_name(
      cls.name,
      rec.meth_name,
      rec.cls_suffix,
      used_meth,
      config,
    ) {
    None => return None
    Some(n) => n
  }
  forward_args.push("\{box_var}.\{block_fn}()")
  let buf = StringBuilder()
  buf.write_string(
    "pub async fn \{cls.name}::\{async_name}(\{join_comma(async_params)}) -> \{async_ret_ty} raise @Objc2Runtime.CocoaError {\n",
  )
  buf.write_string("  let \{box_var} = @Objc2Runtime.AsyncBox::new()\n")
  match cancel_op {
    None =>
      buf.write_string(
        "  \{cls.name}::\{rec.call_name}(\{join_comma(forward_args)})\n",
      )
    Some(_) =>
      buf.write_string(
        "  let objc2_op = \{cls.name}::\{rec.call_name}(\{join_comma(forward_args)})\n",
      )
  }
  // A send that raised never schedules the Block: raise instead of waiting.
  buf.write_string("  \{box_var}.raise_if_thrown()\n")
  match cancel_op {
    None => ()
    Some(starts_suspended) => {
      // A `nonnull` operation result is `T`, a nullable one `T?`.
      let nonnull_op = meth.return_ty.nullability == Some("nonnull")
      let ind = if nonnull_op { "  " } else { "      " }
      if nonnull_op {
        buf.write_string("  let op = objc2_op\n")
      } else {
        buf.write_string("  match objc2_op {\n    Some(op) => {\n")
      }
      buf.write_string("\{ind}\{box_var}.cancel_with(op.as_object())\n")
      if starts_suspended {
        // Session tasks start suspended.
        buf.write_string(
          "\{ind}@Objc2Runtime.msg_send_void(op.as_object(), @Objc2Runtime.sel_register(b\"resume\"))\n",
        )
      }
      if !nonnull_op {
        buf.write_string("    }\n    None => ()\n  }\n")
      }
    }
  }
  buf.write_string(wait_stmt)
  buf.write_string("}\n")
  Some(buf.to_string())
}

///|
/// For a completion method returning an operation object with `-cancel`
/// (`NSURLSessionTask`, `NSProgress`, `NSOperation`, or any class of this
/// unit declaring `cancel`): `Some(resume)`, `resume` when it is a session
/// task (created suspended). `None` otherwise.
fn cancellable_return(
  meth : MethodIr,
  ir : HeaderIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> Bool? {
  if encode_key(meth.return_ty.encode) != "@" {
    return None
  }
  let start = match
    named_objc_class(meth.return_ty, "", names, config.root_class_name()) {
    Some(c) => c
    None => return None
  }
  let mut cur : String? = Some(start)
  let mut cancel = false
  let mut starts_suspended = false
  let mut hops = 0
  while hops < 32 {
    hops = hops + 1
    match cur {
      None => break
      Some(name) => {
        match name {
          "NSURLSessionTask" => {
            cancel = true
            starts_suspended = true
            break
          }
          "NSProgress" | "NSOperation" => {
            cancel = true
            break
          }
          _ => ()
        }
        match ir.class(name) {
          None => break
          Some(c) => {
            for m in c.methods {
              if !m.class_method && m.selector == "cancel" && m.args.is_empty() {
                cancel = true
              }
            }
            cur = c.super_name
          }
        }
      }
    }
  }
  if cancel {
    Some(starts_suspended)
  } else {
    None
  }
}
