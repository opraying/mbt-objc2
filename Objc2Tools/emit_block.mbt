///|
/// Typed closure forms for Block parameters (`@?`).
///
/// A method or C function whose Block parameters have a signature a runtime
/// builder covers (`@Objc2Runtime.block_*` / `block_main_*`) publishes its
/// main name with MoonBit closures instead of `@Objc2Runtime.Block`:
/// `NSTimer::scheduled_timer_with_time_interval_repeats_block(1.0, true,
/// fn(timer) { … })`. The closure parameters are typed from the Block
/// argument spellings (`NSTimer * _Nonnull` → `NSTimer`, `NSError *` →
/// `@Objc2Runtime.CocoaError?`, `BOOL` → `Bool`, `NSUInteger` →
/// `UInt64`). The wrapper builds the Block and forwards to the raw form,
/// which keeps the old signature under `<name>_raw`.
///
/// Threads: completion-handler parameters (the async-companion name rules,
/// on a method without a `queue` parameter) hop to the main queue: the
/// runtime `block_main_*` builder when one exists for the shape, else a
/// generated `objc2_blk_main_*` (emit_block_gen.mbt) when every argument can
/// be copied off-thread. Every other Block uses an inline builder and runs on
/// whatever thread invokes it, holding the MoonBit lock.

///|
priv struct BlockSlot {
  slot : String
  pub_ty : String
  conv : (String) -> String
}

///|
fn block_obj_slot(
  ty : TypeIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> BlockSlot {
  let nonnull = ty.spelling.contains("_Nonnull")
  if is_nserror_block_arg(ty) {
    let t = "@Objc2Runtime.CocoaError"
    return if nonnull {
      {
        slot: "id",
        pub_ty: t,
        conv: fn(v) { "\{t}::from_object(\{v}).unwrap()" },
      }
    } else {
      {
        slot: "id",
        pub_ty: "\{t}?",
        conv: fn(v) { "\{t}::from_object(\{v})" },
      }
    }
  }
  match named_objc_class(ty, "", names, None) {
    Some(c) => {
      let qc = config.qualify(c)
      if nonnull {
        {
          slot: "id",
          pub_ty: qc,
          conv: fn(v) { "\{qc}::from_object(\{v}.unwrap())" },
        }
      } else {
        {
          slot: "id",
          pub_ty: "\{qc}?",
          conv: fn(v) { "\{v}.map(fn(o) { \{qc}::from_object(o) })" },
        }
      }
    }
    None =>
      if nonnull {
        { slot: "id", pub_ty: "Object", conv: fn(v) { "\{v}.unwrap()" }, }
      } else {
        { slot: "id", pub_ty: "Object?", conv: fn(v) { v }, }
      }
  }
}

///|
fn is_bool_block_arg(ty : TypeIr) -> Bool {
  let k = encode_key(ty.encode)
  k == "B" ||
  (
    is_bool_encode(k) &&
    (
      ty.spelling.contains("BOOL") ||
      ty.spelling.contains("bool") ||
      ty.spelling.contains("Boolean")
    )
  )
}

///|
fn block_slot(
  ty : TypeIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> BlockSlot? {
  let id = fn(v : String) { v }
  let k = encode_key(ty.encode)
  if k == "@" {
    return Some(block_obj_slot(ty, names, config))
  }
  if is_bool_block_arg(ty) {
    return Some({ slot: "bool", pub_ty: "Bool", conv: id, })
  }
  // Enum newtype / option set spelling (emit_typed_scalar.mbt).
  match typed_block_slot(ty) {
    Some(s) => return Some(s)
    None => ()
  }
  // By-value structs and pointers (generated builders, emit_block_gen.mbt).
  match block_struct_slot(ty, config) {
    Some(s) => return Some(s)
    None => ()
  }
  match k {
    "q" | "l" => Some({ slot: "i64", pub_ty: "Int64", conv: id, })
    // `block_u64` / `block_id_idx_stop` hand over `UInt64`; `Int64` lanes
    // of the other builders are reinterpreted.
    "Q" | "L" =>
      Some({
        slot: "u64",
        pub_ty: "UInt64",
        conv: fn(v) { "\{v}.reinterpret_as_uint64()" },
      })
    "i" => Some({ slot: "i32", pub_ty: "Int", conv: id, })
    "I" => Some({ slot: "u32", pub_ty: "UInt", conv: id, })
    "d" => Some({ slot: "f64", pub_ty: "Double", conv: id, })
    "^B" | "^c" => Some({ slot: "stop", pub_ty: "", conv: id, })
    // `NSError **`: the closure raises `CocoaError` (generated builders).
    "^@" if ty.spelling.contains("NSError") =>
      Some({ slot: "err", pub_ty: "", conv: id, })
    // Narrow scalars ride an `Int` (or `Double`) lane in generated builders.
    "f" => Some({ slot: "f32", pub_ty: "Double", conv: id, })
    "C" =>
      Some({ slot: "u8", pub_ty: "Byte", conv: fn(v) { "\{v}.to_byte()" }, })
    "c" => Some({ slot: "i8", pub_ty: "Int", conv: id, })
    "S" =>
      Some({
        slot: "u16",
        pub_ty: "UInt16",
        conv: fn(v) { "\{v}.to_uint16()" },
      })
    "s" => Some({ slot: "i16", pub_ty: "Int", conv: id, })
    // `const char *`: the UTF-8 bytes (copied); other `char *` buffers are
    // raw pointers (`block_ptr_slot`).
    "*" if is_true_cstring_type(ty) =>
      Some({ slot: "cstr", pub_ty: "Bytes", conv: id, })
    _ => block_ptr_slot(ty)
  }
}

///|
/// Block return encode → (builder lane, closure result type).
fn block_ret_slot(enc : String) -> (String, String)? {
  match encode_key(enc) {
    "v" => Some(("v", "Unit"))
    "@" => Some(("id", "Object?"))
    "B" | "c" => Some(("bool", "Bool"))
    "q" | "l" => Some(("i64", "Int64"))
    "d" => Some(("f64", "Double"))
    // Generated builders only (emit_block_gen.mbt).
    "Q" | "L" => Some(("u64", "UInt64"))
    "i" => Some(("i32", "Int"))
    "I" => Some(("u32", "UInt"))
    "f" => Some(("f32", "Double"))
    "^v" => Some(("ptr", "@Objc2Runtime.Ptr"))
    _ => None
  }
}

///|
/// Return lane of a Block encode: the scalar lanes of `block_ret_slot`, plus
/// (generated builders only) by-value structs (`sCGRect`, read back
/// through TLS lanes) and pointers typed like arguments (`cf`,
/// `oCGColor`, `ptr`; handed back at +0).
fn block_ret_lane(
  encode : String,
  ret_enc : String,
  config : TranslationConfig,
) -> (String, String)? {
  match block_ret_slot(ret_enc) {
    Some(x) => return Some(x)
    None => ()
  }
  let ty : TypeIr = {
    encode: ret_enc,
    spelling: block_sig_ret_spelling(encode).unwrap_or(""),
    nullability: None,
  }
  match block_struct_slot(ty, config) {
    Some(s) => return Some((s.slot, s.pub_ty))
    None => ()
  }
  match block_ptr_slot(ty) {
    Some(s) => Some((s.slot, s.pub_ty))
    None => None
  }
}

///|
/// Return type of a Block encode (`TypeIr` with the recorded spelling).
fn block_ret_ty(encode : String) -> TypeIr? {
  match parse_block_sig(encode) {
    None => None
    Some((ret_enc, _)) =>
      Some({
        encode: ret_enc,
        spelling: block_sig_ret_spelling(encode).unwrap_or(""),
        nullability: None,
      })
  }
}

///|
/// Runtime builder (`block_<name>`) for a lane list and return lane.
fn block_builder_name(key : String, ret : String) -> String? {
  match (ret, key) {
    ("v", "") => Some("void")
    ("v", "id") => Some("id")
    ("v", "id_id") => Some("id_id")
    ("v", "id_id_id") => Some("id_id_id")
    ("v", "bool_id") => Some("bool_id")
    ("v", "i64_id") | ("v", "u64_id") => Some("i64_id")
    ("v", "bool") => Some("bool")
    ("v", "i64") => Some("i64")
    ("v", "u64") => Some("u64")
    ("v", "id_u64_stop") => Some("id_idx_stop")
    ("v", "id_id_stop") => Some("id_id_stop")
    ("v", "id_bool") => Some("id_bool")
    ("v", "f64") => Some("f64")
    ("v", "i32") => Some("i32")
    ("v", "u32") => Some("u32")
    ("v", "id_f64") => Some("id_f64")
    ("i64", "id_id") => Some("comparator")
    ("i64", "id") => Some("id_ret_i64")
    ("i64", "") => Some("ret_i64")
    ("bool", "id") => Some("predicate")
    ("bool", "") => Some("ret_bool")
    ("id", "") => Some("ret_id")
    ("id", "id") => Some("id_ret_id")
    ("id", "f64") => Some("f64_ret_id")
    ("id", "i64") => Some("i64_ret_id")
    ("f64", "") => Some("ret_f64")
    ("f64", "id") => Some("id_ret_f64")
    ("f64", "f64") => Some("f64_ret_f64")
    _ => None
  }
}

///|
fn has_main_block_builder(name : String) -> Bool {
  match name {
    "void"
    | "bool"
    | "i64"
    | "id"
    | "id_id"
    | "id_id_id"
    | "bool_id"
    | "id_bool"
    | "i64_id" => true
    _ => false
  }
}

///|
/// Return spelling of a Block: the one `clang_ir.c` records in the encode
/// (typedef'd Blocks too: `NSComparator` → `NSComparisonResult`), else
/// read from an inline spelling (`NSComparisonResult (^)(id, id)`).
fn block_ret_spelling(encode : String, spelling : String) -> String? {
  match block_sig_ret_spelling(encode) {
    Some(s) => return Some(s)
    None => ()
  }
  match spelling.find("(^") {
    None => None
    Some(i) => {
      let s = spelling[:i].trim().to_owned()
      if s.is_empty() {
        None
      } else {
        Some(s)
      }
    }
  }
}

///|
/// Typed closure result: `(closure result type, conversion of the closure's
/// result expression to the builder's lane)` for an enum / option-set or
/// class-typed Block return; `None` keeps the lane type.
fn typed_block_ret(
  ret_enc : String,
  ret_sp : String,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, (String) -> String)? {
  match encode_key(ret_enc) {
    "q" | "l" =>
      match typed_scalar_of(ret_enc, ret_sp) {
        Some(ts) => Some((ts.pub_ty(), fn(e) { ts.to_i64(e) }))
        None => None
      }
    "@" => {
      let ty : TypeIr = { encode: "@", spelling: ret_sp, nullability: None, }
      if is_nserror_block_arg(ty) {
        return None
      }
      match named_objc_class(ty, "", names, None) {
        None => None
        Some(c) => {
          let qc = config.qualify(c)
          if ret_sp.contains("_Nonnull") {
            Some((qc, fn(e) { "Some((\{e}).as_object())" }))
          } else {
            Some(("\{qc}?", fn(e) { "(\{e}).map(fn(r) { r.as_object() })" }))
          }
        }
      }
    }
    _ => None
  }
}

///|
/// Closure type and Block-building expression for one Block parameter
/// `param` whose encode is `encode` (`@?\\tret\\tenc\\tspelling…`).
fn block_closure_plan(
  encode : String,
  spelling : String,
  param : String,
  completion : Bool,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, String)? {
  let (ret_enc, _) = match parse_block_sig(encode) {
    None => return None
    Some(x) => x
  }
  let (ret_lane, ret_ty, slots, stop) = match
    block_lanes(encode, names, config) {
    None => return None
    Some(x) => x
  }
  let key = slots.map(fn(s) { s.slot }).join("_")
  // Runtime builder, else the package's generated one (emit_block_gen.mbt).
  // Completion handlers hop to the main queue: `block_main_*`, else a
  // generated main-queue builder when every lane can be copied off-thread.
  let rt = block_builder_name(key, ret_lane)
  let main_rt = match rt {
    Some(b) => completion && has_main_block_builder(b)
    None => false
  }
  let main_gen = if completion && !main_rt {
    gen_block_shape(encode, config, main=true)
  } else {
    None
  }
  let (base, builder) = match (rt, main_gen) {
    (_, Some(sh)) => ("", gen_block_fn_name(sh.key))
    (Some(b), None) =>
      (
        b,
        if main_rt {
          "@Objc2Runtime.block_main_\{b}"
        } else {
          "@Objc2Runtime.block_\{b}"
        },
      )
    (None, None) =>
      match gen_block_shape(encode, config) {
        None => return None
        Some(sh) => ("", gen_block_fn_name(sh.key))
      }
  }
  let vals = slots.filter(fn(s) { s.slot != "stop" && s.slot != "err" })
  let raises = slots.iter().any(fn(s) { s.slot == "err" })
  // `BOOL (^)(…, BOOL *stop)` (generated builders): the closure returns the
  // result and sets the trailing `Ref[Bool]` to stop.
  let stop_ref = stop && ret_lane != "v"
  let pub_tys = vals.map(fn(s) { s.pub_ty })
  if stop_ref {
    pub_tys.push("Ref[Bool]")
  }
  let typed_ret = if stop {
    None
  } else {
    match block_ret_spelling(encode, spelling) {
      None => None
      Some(sp) => typed_block_ret(ret_enc, sp, names, config)
    }
  }
  let closure_ret = match typed_ret {
    Some((t, _)) => t
    None => if stop { "Bool" } else { ret_ty }
  }
  let closure_ty = "(\{pub_tys.join(", ")}) -> \{closure_ret}\{if raises { " raise @Objc2Runtime.CocoaError" } else { "" }}"
  let vars = vals.mapi(fn(i, _) { "objc2_b\{i}" })
  if stop_ref {
    vars.push("objc2_stop")
  }
  let native_u64 = base == "u64" || base == "id_idx_stop"
  let convs = vals.mapi(fn(i, s) {
    if s.slot == "u64" && native_u64 {
      if s.pub_ty == "UInt64" {
        vars[i]
      } else {
        // Typed slot: its `conv` takes the `Int64` lane.
        (s.conv)("\{vars[i]}.reinterpret_as_int64()")
      }
    } else {
      (s.conv)(vars[i])
    }
  })
  if stop_ref {
    convs.push("objc2_stop")
  }
  let plain = typed_ret is None &&
    convs.iter().zip(vars.iter()).all(fn(p) { p.0 == p.1 })
  let f = if plain {
    param
  } else {
    let call = "\{param}(\{convs.join(", ")})"
    let body = match typed_ret {
      Some((_, conv)) => conv(call)
      None => call
    }
    let eff = if raises { " raise @Objc2Runtime.CocoaError" } else { "" }
    "fn(\{vars.join(", ")})\{eff} { \{body} }"
  }
  Some((closure_ty, "\{builder}(\{f}).unwrap()"))
}

///|
/// Lanes of a Block encode: `(return lane, closure result type, argument
/// slots, trailing BOOL *stop)`; `None` when some slot is unsupported.
fn block_lanes(
  encode : String,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> (String, String, Array[BlockSlot], Bool)? {
  let (ret_enc, args) = match parse_block_sig(encode) {
    None => return None
    Some(x) => x
  }
  let (ret_lane, ret_ty) = match block_ret_lane(encode, ret_enc, config) {
    None => return None
    Some(x) => x
  }
  let slots : Array[BlockSlot] = []
  for a in args {
    match block_slot(a, names, config) {
      None => return None
      Some(s) => slots.push(s)
    }
  }
  // One `BOOL *stop` (any position) of a void or BOOL Block.
  let mut stop = false
  let mut err = false
  for s in slots {
    if s.slot == "stop" {
      if stop || (ret_lane != "v" && ret_lane != "bool") {
        return None
      }
      stop = true
    }
    // One `NSError **`, with a result the invoke can zero on failure.
    if s.slot == "err" {
      if err || gen_ret_zero(ret_lane) is None {
        return None
      }
      err = true
    }
  }
  if stop && err {
    return None
  }
  Some((ret_lane, ret_ty, slots, stop))
}

///|
/// Selectors whose completion handler receives a temporary file URL that Apple
/// deletes as soon as the Block returns (`NSURLSession` download tasks,
/// `NSItemProvider` file representations). Hopping asynchronously to the main
/// queue would return on the delegate queue and delete the file before the
/// MoonBit closure runs; keep these inline (under the MoonBit lock).
fn is_scoped_temp_resource_completion(selector : String) -> Bool {
  selector.has_prefix("downloadTaskWith") ||
  selector.has_prefix("loadFileRepresentationFor")
}

///|
/// Block parameter `i` of `meth` that runs on the main queue: a completion
/// handler on a method without a `queue` parameter (and without a temporary
/// file whose lifetime ends when the Block returns).
fn method_block_completion(meth : MethodIr, i : Int32, a : ArgIr) -> Bool {
  let has_queue = meth.args
    .iter()
    .any(fn(x) { x.name.to_lower().contains("queue") })
  !has_queue &&
  !is_scoped_temp_resource_completion(meth.selector) &&
  is_completion_block_arg(meth.selector, i, a)
}

///|
/// Completion-handler Block parameter (the async-companion name rules).
fn is_completion_block_arg(
  selector : String,
  index : Int32,
  arg : ArgIr,
) -> Bool {
  let pieces = selector.split(":").map(fn(s) { s.to_owned() }).collect()
  let lp = if index < pieces.length() { pieces[index].to_lower() } else { "" }
  let an = arg.name.to_lower()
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
/// Split a parameter list at top-level commas.
fn split_params(s : String) -> Array[String] {
  let out : Array[String] = []
  let cur = StringBuilder()
  let mut depth = 0
  for c in s {
    match c {
      '(' | '[' => depth = depth + 1
      ')' | ']' => depth = depth - 1
      _ => ()
    }
    if c == ',' && depth == 0 {
      out.push(cur.to_string().trim().to_owned())
      cur.reset()
    } else {
      cur.write_char(c)
    }
  }
  let last = cur.to_string().trim().to_owned()
  if !last.is_empty() {
    out.push(last)
  }
  out
}

///|
/// Typed closure form of the first public function in `ms` that takes
/// `@Objc2Runtime.Block` parameters. `blocks` are the IR Block arguments
/// in order with their completion flag. Returns the chunk with that function
/// renamed to `<name>_raw`, the typed wrapper, and the raw name (`Owner::`
/// kept for methods); `None` when no Block parameter has a builder.
fn typed_block_forms(
  ms : String,
  blocks : Array[(TypeIr, Bool)],
  names : Map[String, Bool],
  config : TranslationConfig,
  taken : Map[String, Bool],
) -> (String, String, String)? {
  if blocks.is_empty() {
    return None
  }
  let lines = ms.split("\n").map(fn(l) { l.to_owned() }).collect()
  let mut at = -1
  for i, l in lines {
    if (l.has_prefix("pub fn ") || l.has_prefix("pub extern \"C\" fn ")) &&
      l.contains(" : @Objc2Runtime.Block") {
      at = i
      break
    }
  }
  if at < 0 {
    return None
  }
  let line = lines[at]
  let fn_at = match line.find("fn ") {
    None => return None
    Some(p) => p + 3
  }
  let open = match line[fn_at:].find("(") {
    None => return None
    Some(p) => fn_at + p
  }
  let name = line[fn_at:open].to_owned()
  let chars = line.to_array()
  let mut depth = 0
  let mut close = -1
  for i in open..<chars.length() {
    match chars[i] {
      '(' | '[' => depth = depth + 1
      ')' | ']' => {
        depth = depth - 1
        if depth == 0 {
          close = i
          break
        }
      }
      _ => ()
    }
  }
  if close < 0 {
    return None
  }
  let params = split_params(line[open + 1:close].to_owned())
  let rest = line[close + 1:].to_owned()
  let ret = if rest.has_prefix(" -> ") {
    let r = rest[4:].to_owned()
    match r.find(" = \"") {
      Some(p) => r[:p].to_owned()
      None => if r.has_suffix(" {") { r[:r.length() - 2].to_owned() } else { r }
    }
  } else {
    "Unit"
  }
  let new_params : Array[String] = []
  let call_args : Array[String] = []
  let mut bi = 0
  let mut typed = 0
  for p in params {
    let (pname, pty) = match p.split_once(" : ") {
      None => return None
      Some((n, t)) => (n.trim().to_owned(), t.trim().to_owned())
    }
    if pty == "@Objc2Runtime.Block" {
      if bi >= blocks.length() {
        return None
      }
      let (bty, completion) = blocks[bi]
      bi = bi + 1
      match
        block_closure_plan(
          bty.encode,
          bty.spelling,
          pname,
          completion,
          names,
          config,
        ) {
        Some((cty, expr)) => {
          new_params.push("\{pname} : \{cty}")
          call_args.push(expr)
          typed = typed + 1
        }
        None => {
          new_params.push(p)
          call_args.push(pname)
        }
      }
    } else {
      new_params.push(p)
      if pname.has_suffix("?") {
        let base = pname[:pname.length() - 1].to_owned()
        call_args.push("\{base}?=\{base}")
      } else {
        call_args.push(pname)
      }
    }
  }
  if typed == 0 || bi != blocks.length() {
    return None
  }
  let raw = match name.rev_find("::") {
    Some(p) => "\{name[:p + 2]}\{uniquify_ident("\{name[p + 2:]}_raw", taken)}"
    None => uniquify_ident("\{name}_raw", taken)
  }
  lines[at] = "\{line[:fn_at]}\{raw}\{line[open:]}"
  let wrapper = "pub fn \{name}(\{new_params.join(", ")}) -> \{ret} {\n  \{raw}(\{call_args.join(", ")})\n}\n"
  Some((lines.join("\n"), wrapper, raw))
}

///|
fn raw_block_doc(name : String) -> String {
  "Raw form of `\{name}`: takes a prebuilt `@Objc2Runtime.Block`\n(`block_*` runs on the invoking thread, `block_main_*` hops to the main queue)."
}

///|
fn short_fn_name(name : String) -> String {
  match name.rev_find("::") {
    Some(p) => name[p + 2:].to_owned()
    None => name
  }
}

///|
/// Push `ms` (a method chunk) into `chunks`, preceded by its typed closure
/// form when it has one. Returns the name the async companion forwards to.
fn push_method_block_forms(
  chunks : Array[String],
  ms : String,
  doc : String?,
  meth : MethodIr,
  meth_name : String,
  names : Map[String, Bool],
  config : TranslationConfig,
  used_meth : Map[String, Bool],
) -> String {
  let blocks : Array[(TypeIr, Bool)] = []
  for i, a in meth.args {
    if is_block_encode(a.ty.encode) {
      blocks.push((a.ty, method_block_completion(meth, i, a)))
    }
  }
  match typed_block_forms(ms, blocks, names, config, used_meth) {
    None => {
      chunks.push(with_doc(ms, doc))
      meth_name
    }
    Some((raw_ms, wrapper, raw)) => {
      chunks.push(with_doc(wrapper, doc))
      chunks.push(with_doc(raw_ms, Some(raw_block_doc(meth_name))))
      short_fn_name(raw)
    }
  }
}

///|
/// Free C function chunk(s): its typed closure form first when it has one
/// (documented with `doc`), then the raw form.
fn fn_block_forms(
  ms : String,
  doc : String?,
  f : FnIr,
  names : Map[String, Bool],
  config : TranslationConfig,
  taken : Map[String, Bool],
) -> Array[String] {
  let blocks : Array[(TypeIr, Bool)] = []
  for a in f.args {
    if is_block_encode(a.ty.encode) {
      blocks.push((a.ty, false))
    }
  }
  match typed_block_forms(ms, blocks, names, config, taken) {
    None => [with_doc(ms, doc)]
    Some((raw_ms, wrapper, raw)) => {
      let name = match wrapper.find("(") {
        Some(p) => wrapper[7:p].to_owned()
        None => raw
      }
      [with_doc(wrapper, doc), with_doc(raw_ms, Some(raw_block_doc(name)))]
    }
  }
}

///|
/// `(decl, forwarded expression)` for each parameter of a method's raw form,
/// with Block parameters that have a builder turned into typed closures
/// (inline builders: used for the non-completion Blocks of async companions).
fn typed_block_inputs(
  decls : Array[String],
  meth : MethodIr,
  names : Map[String, Bool],
  config : TranslationConfig,
) -> Array[(String, String)] {
  let blocks = meth.args.filter(fn(a) { is_block_encode(a.ty.encode) })
  let out : Array[(String, String)] = []
  let mut bi = 0
  for d in decls {
    match d.split_once(" : ") {
      Some((n, t)) if t.trim() == "@Objc2Runtime.Block" => {
        let pname = n.trim().to_owned()
        let plan = if bi < blocks.length() {
          block_closure_plan(
            blocks[bi].ty.encode,
            blocks[bi].ty.spelling,
            pname,
            false,
            names,
            config,
          )
        } else {
          None
        }
        bi = bi + 1
        match plan {
          Some((cty, expr)) => out.push(("\{pname} : \{cty}", expr))
          None => out.push((d, pname))
        }
      }
      Some((n, _)) => out.push((d, n.trim().to_owned()))
      None => out.push((d, d.trim().to_owned()))
    }
  }
  out
}
