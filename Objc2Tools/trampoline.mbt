///|
/// Shared-send lookup. This is the **extension point** for the port loop.
///
/// `Some` → emit `.mbt` that calls `@Objc2Runtime.msg_send_*` (no per-method C).
/// `None` → `emit.mbt` tries a long-tail C stub; if that also fails, skip.
///
/// A crate that still has bulky C for a *common* scalar ABI is missing a
/// key in `send_name`, not a package-local stub. Add:
///   1. `objc2_msg_send_*` in `Objc2Runtime/send.m` + wrapper in `send.mbt`
///   2. a `send_name` arm here
///   3. `trampoline_wbtest.mbt`
/// See `TRANSLATOR.md` (Can / Cannot / Not yet).
///
/// Limits encoded here, on purpose:
/// - more than 6 args → None
/// - out-param (`^^`) → None
/// - last-arg `NSError **` (`^@`) is stripped and keyed `…_error`
/// - Block args (`@?`) share the `id` slot (same unwrap ABI)
/// - Block **returns** (`@?`) are a `block` slot (`msg_send_block`); C
///   wraps with `_Block_copy`, not objc retain
/// - encode with no `encode_slot` / `struct_kind_slot` (`^?`, …) → None
/// - float `f` is an `f32` slot (MoonBit `Double`, C converts)
struct SendTrampoline {
  name : String
  family : Bool
}

///|
fn encode_slot(encode : String) -> String? {
  if is_block_encode(encode) {
    return Some("block")
  }
  if is_scalar_ptr_encode(encode) {
    return Some("ptr")
  }
  match encode_key(encode) {
    "@" => Some("id")
    "#" => Some("cls")
    ":" => Some("sel")
    "i" | "I" | "s" | "S" => Some("i32")
    "q" | "Q" | "l" | "L" => Some("i64")
    "d" => Some("f64")
    "f" => Some("f32")
    "B" | "c" | "C" => Some("bool")
    "*" => Some("bytes")
    "v" => Some("void")
    _ => None
  }
}

///|
fn is_named_ptr_opaque(ty : TypeIr) -> Bool {
  encode_slot(ty.encode) == Some("ptr") && named_opaque_bare(ty) is Some(_)
}

///|
fn arg_slot(ty : TypeIr) -> String? {
  match encode_slot(ty.encode) {
    Some(s) => Some(s)
    None => struct_kind_slot(ty.encode)
  }
}

///|
fn ret_slot(ty : TypeIr) -> String? {
  if is_raw_byte_ptr_type(ty) {
    Some("ptr")
  } else {
    encode_slot(ty.encode)
  }
}

///|
fn family_mbt(sel : String) -> String {
  match retain_family(sel) {
    Alloc => "@Objc2Runtime.Alloc"
    New => "@Objc2Runtime.New"
    Copy => "@Objc2Runtime.Copy"
    MutableCopy => "@Objc2Runtime.MutableCopy"
    Init => "@Objc2Runtime.Init"
    Other => "@Objc2Runtime.Other"
  }
}

///|
fn send_of(meth : MethodIr) -> SendTrampoline? {
  if meth.args.length() > 6 {
    return None
  }
  if meth.args.iter().any(fn(a) { is_kvo_context_arg(meth.selector, a) }) {
    return None
  }
  // A spelling-named opaque behind a plain pointer encode (`ABRecordRef` is
  // `^v`) is typed `@Objc2Runtime.ABRecord`, not `Ptr`: use the long-tail
  // stub, whose extern carries the named type.
  if is_named_ptr_opaque(meth.return_ty) ||
    meth.args.iter().any(fn(a) { is_named_ptr_opaque(a.ty) }) {
    return None
  }
  // Typed scalar outs (`BOOL *isDirectory`) need the long-tail stub.
  if args_have_scalar_out(meth.args) {
    return None
  }
  let ret = match ret_slot(meth.return_ty) {
    None => return None
    Some(s) => s
  }
  let err_i = error_out_index(meth)
  match err_i {
    Some(n) => if n != meth.args.length() - 1 { return None }
    None => ()
  }
  let args : Array[String] = []
  let mut i = 0
  for a in meth.args {
    match err_i {
      Some(n) =>
        if i == n {
          i = i + 1
          continue
        }
      None => ()
    }
    if is_out_param(a.ty) {
      return None
    }
    match arg_slot(a.ty) {
      None => return None
      Some("block") => args.push("id")
      Some(s) => args.push(s)
    }
    i = i + 1
  }
  let a = match err_i {
    None => join_underscore(args)
    Some(_) =>
      if args.length() == 0 {
        "error"
      } else {
        "\{join_underscore(args)}_error"
      }
  }
  let k = if meth.class_method { "c|\{ret}|\{a}" } else { "i|\{ret}|\{a}" }
  match send_name(k) {
    None => None
    Some(name) => Some({ name, family: ret == "id", })
  }
}

///|
fn join_underscore(parts : Array[String]) -> String {
  let buf = StringBuilder()
  let mut i = 0
  for p in parts {
    if i > 0 {
      buf.write_char('_')
    }
    buf.write_string(p)
    i = i + 1
  }
  buf.to_string()
}

///|
/// ABI key → runtime trampoline. `c|` is a class receiver (`Class`),
/// `i|` is an instance (`Object`). Not in this table → long-tail C.
/// Known holes the loop will hit: 7+ args, leftover mixed shapes,
/// leftover `NSError **` keys, struct layouts other than d2/d3/d4/d6/q2/q3.
/// Homogeneous d2/d4/q2 args share a slot (one IR argument, flattened
/// scalars on the trampoline). Last-arg `NSError **` is stripped and
/// keyed `…_error`. Nullable `id` args share the `id` slot; emit maps
/// `Object?` through `object_or_none`. Block args (`@?`) also share
/// `id` (emit maps `Block` through `block_as_object`). Block returns
/// are `block` (`msg_send_block`); leftover mixed Block-return keys
/// still emit long-tail C via `objc2_wrap_block_returned`.
fn send_name(key : String) -> String? {
  match key {
    "i|void|" => Some("msg_send_void")
    "i|block|" => Some("msg_send_block")
    "c|block|" => Some("msg_send_block_class")
    "i|bool|" => Some("msg_send_bool")
    "i|i32|" => Some("msg_send_i32")
    "i|i64|" => Some("msg_send_i64")
    "i|f64|" => Some("msg_send_f64")
    "i|f32|" => Some("msg_send_f32")
    "i|id|" => Some("msg_send_id_object")
    "i|bytes|" => Some("msg_send_cstr")
    "i|ptr|" => Some("msg_send_ptr")
    "i|cls|" => Some("msg_send_class")
    "i|bool|id" => Some("msg_send_bool_id")
    "i|bool|cls" => Some("msg_send_bool_cls")
    "i|bool|sel" => Some("msg_send_bool_sel")
    "i|bool|i64" => Some("msg_send_bool_i64")
    "i|bool|id_id" => Some("msg_send_bool_id_id")
    "i|id|id" => Some("msg_send_id_id")
    "i|id|i64" => Some("msg_send_id_u64")
    "i|id|id_id" => Some("msg_send_id_id_id")
    "i|id|id_i64_id" => Some("msg_send_id_id_i64_id")
    "i|void|id" => Some("msg_send_void_id")
    "i|void|id_id" => Some("msg_send_void_id_id")
    "i|void|id_id_id" => Some("msg_send_void_id_id_id")
    "i|void|id_i64" => Some("msg_send_void_id_i64")
    "i|void|id_i64_i64" => Some("msg_send_void_id_i64_i64")
    "i|void|id_bool" => Some("msg_send_void_id_bool")
    "i|void|i64" => Some("msg_send_void_i64")
    "i|void|i32" => Some("msg_send_void_i32")
    "i|void|bool" => Some("msg_send_void_bool")
    "i|void|f64" => Some("msg_send_void_f64")
    "i|void|f32" => Some("msg_send_void_f32")
    "i|void|ptr" => Some("msg_send_void_ptr")
    "i|void|i64_i64" => Some("msg_send_void_i64_i64")
    "i|void|i64_i64_i64" => Some("msg_send_void_i64_i64_i64")
    "i|i32|i32" => Some("msg_send_i32_i32")
    "i|i32|id" => Some("msg_send_i32_id")
    "i|i64|id" => Some("msg_send_i64_id")
    "i|i64|i64" => Some("msg_send_i64_i64")
    "i|f64|id" => Some("msg_send_f64_id")
    "c|id|" => Some("msg_send_id")
    "c|void|" => Some("msg_send_void_class")
    "c|bool|" => Some("msg_send_bool_class")
    "c|i32|" => Some("msg_send_i32_class")
    "c|i64|" => Some("msg_send_i64_class")
    "c|cls|" => Some("msg_send_cls_class")
    "c|f64|" => Some("msg_send_f64_class")
    "c|f32|" => Some("msg_send_f32_class")
    "c|id|id" => Some("msg_send_id_id_class")
    "c|id|bytes" => Some("msg_send_id_cstr")
    "c|id|ptr_i64" => Some("msg_send_id_ptr_u64")
    "c|id|i64" => Some("msg_send_id_i64_class")
    "c|id|id_id" => Some("msg_send_id_id_id_class")
    "c|id|sel" => Some("msg_send_id_sel_class")
    "c|id|id_i64_id" => Some("msg_send_id_id_i64_id_class")
    "c|id|f64" => Some("msg_send_id_f64_class")
    "c|id|f32" => Some("msg_send_id_f32_class")
    "c|id|bool" => Some("msg_send_id_bool_class")
    "c|bool|sel" => Some("msg_send_bool_sel_class")
    "c|bool|id" => Some("msg_send_bool_id_class")
    "c|bool|cls" => Some("msg_send_bool_cls_class")
    "c|bool|bytes" => Some("msg_send_bool_bytes_class")
    "c|void|id" => Some("msg_send_void_id_class")
    "c|void|i64" => Some("msg_send_void_i64_class")
    "c|void|cls" => Some("msg_send_void_cls_class")
    "c|void|bool" => Some("msg_send_void_bool_class")
    "c|void|id_id" => Some("msg_send_void_id_id_class")
    "c|void|id_id_id" => Some("msg_send_void_id_id_id_class")
    "c|void|id_sel_id" => Some("msg_send_void_id_sel_id_class")
    "i|id|id_id_id" => Some("msg_send_id_id_id_id")
    "c|id|id_id_id" => Some("msg_send_id_id_id_id_class")
    "c|id|i64_id_id" => Some("msg_send_id_i64_id_id_class")
    "c|id|id_i64" => Some("msg_send_id_id_i64_class")
    "i|id|id_i64" => Some("msg_send_id_id_i64")
    "c|id|i64_id" => Some("msg_send_id_i64_id_class")
    "i|id|i64_id" => Some("msg_send_id_i64_id")
    "i|id|i32" => Some("msg_send_id_i32")
    "c|id|i32" => Some("msg_send_id_i32_class")
    "c|id|i64_i64" => Some("msg_send_id_i64_i64_class")
    "i|id|i64_i64" => Some("msg_send_id_i64_i64")
    "c|id|id_id_i64" => Some("msg_send_id_id_id_i64_class")
    "c|id|f64_f64" => Some("msg_send_id_f64_f64_class")
    "i|id|id_bool" => Some("msg_send_id_id_bool")
    "i|id|f64_f64" => Some("msg_send_id_f64_f64")
    "i|id|f64" => Some("msg_send_id_f64")
    "i|id|f32" => Some("msg_send_id_f32")
    "i|id|sel" => Some("msg_send_id_sel")
    "i|id|sel_id" => Some("msg_send_id_sel_id")
    "i|id|sel_id_id" => Some("msg_send_id_sel_id_id")
    "i|void|sel" => Some("msg_send_void_sel")
    "i|bool|id_id_id" => Some("msg_send_bool_id_id_id")
    "i|id|id_i64_i64" => Some("msg_send_id_id_i64_i64")
    "i|id|id_id_id_id" => Some("msg_send_id_id_id_id_id")
    "i|void|id_id_id_id" => Some("msg_send_void_id_id_id_id")
    "i|id|id_id_id_id_id" => Some("msg_send_id_id_id_id_id_id")
    "i|void|id_id_id_id_id" => Some("msg_send_void_id_id_id_id_id")
    "c|id|i64_f64" => Some("msg_send_id_i64_f64_class")
    "c|cls|id" => Some("msg_send_cls_id_class")
    "i|id|id_id_i64" => Some("msg_send_id_id_id_i64")
    "i|void|id_id_i64" => Some("msg_send_void_id_id_i64")
    "c|bool|i32_id" => Some("msg_send_bool_i32_id_class")
    "c|id|id_i32" => Some("msg_send_id_id_i32_class")
    "c|i64|id" => Some("msg_send_i64_id_class")
    "i|void|i64_id" => Some("msg_send_void_i64_id")
    "i|i64|id_id" => Some("msg_send_i64_id_id")
    "i|sel|" => Some("msg_send_sel")
    "c|id|id_f64" => Some("msg_send_id_id_f64_class")
    "c|id|id_id_id_id" => Some("msg_send_id_id_id_id_id_class")
    "c|id|id_id_sel" => Some("msg_send_id_id_id_sel_class")
    "i|void|id_i32" => Some("msg_send_void_id_i32")
    "c|f64|id" => Some("msg_send_f64_id_class")
    "i|id|id_f64" => Some("msg_send_id_id_f64")
    "i|void|id_id_bool" => Some("msg_send_void_id_id_bool")
    "i|bool|id_i64" => Some("msg_send_bool_id_i64")
    "c|id|id_bool" => Some("msg_send_id_id_bool_class")
    "c|id|i32_id" => Some("msg_send_id_i32_id_class")
    "i|void|id_f64" => Some("msg_send_void_id_f64")
    "c|id|f64_i64" => Some("msg_send_id_f64_i64_class")
    "i|id|id_id_id_id_id_id" => Some("msg_send_id_id_id_id_id_id_id")
    "i|void|f64_id" => Some("msg_send_void_f64_id")
    "i|f64|i64" => Some("msg_send_f64_i64")
    "c|f64|id_i64" => Some("msg_send_f64_id_i64_class")
    "i|id|id_id_i64_id" => Some("msg_send_id_id_id_i64_id")
    "i|id|bool" => Some("msg_send_id_bool")
    "i|bool|id_bool" => Some("msg_send_bool_id_bool")
    "i|id|id_id_id_i64" => Some("msg_send_id_id_id_id_i64")
    "i|void|id_i64_id" => Some("msg_send_void_id_i64_id")
    "c|id|f64_f64_f64_f64" => Some("msg_send_id_f64_f64_f64_f64_class")
    "i|void|id_id_id_id_id_id" => Some("msg_send_void_id_id_id_id_id_id")
    "i|id|id_id_bool" => Some("msg_send_id_id_id_bool")
    "i|id|id_i32_id" => Some("msg_send_id_id_i32_id")
    "i|id|id_i64_i64_i64_i64" => Some("msg_send_id_id_i64_i64_i64_i64")
    "i|bool|id_id_i64" => Some("msg_send_bool_id_id_i64")
    "i|void|bool_id" => Some("msg_send_void_bool_id")
    "c|id|bytes_i64" => Some("msg_send_id_cstr_i64_class")
    "i|void|i32_id" => Some("msg_send_void_i32_id")
    "c|id|f64_f64_f64" => Some("msg_send_id_f64_f64_f64_class")
    "i|f64|f64" => Some("msg_send_f64_f64")
    "c|id|id_i64_i64" => Some("msg_send_id_id_i64_i64_class")
    "c|id|id_id_id_id_id" => Some("msg_send_id_id_id_id_id_id_class")
    "i|void|f64_i64" => Some("msg_send_void_f64_i64")
    "i|void|cls" => Some("msg_send_void_cls")
    "i|id|id_id_id_id_i64_id" => Some("msg_send_id_id_id_id_id_i64_id")
    "i|void|id_id_id_sel_ptr" => Some("msg_send_void_id_id_id_sel_ptr")
    "i|id|i64_i64_i64" => Some("msg_send_id_i64_i64_i64")
    "i|id|i64_id_id" => Some("msg_send_id_i64_id_id")
    "c|id|i64_i64_i64_i64" => Some("msg_send_id_i64_i64_i64_i64_class")
    "i|void|bool_i64" => Some("msg_send_void_bool_i64")
    "i|void|id_id_sel_ptr" => Some("msg_send_void_id_id_sel_ptr")
    "i|i32|i64" => Some("msg_send_i32_i64")
    "i|void|f64_f64" => Some("msg_send_void_f64_f64")
    "c|id|id_id_id_sel" => Some("msg_send_id_id_id_id_sel_class")
    "i|id|id_id_id_i64_i64_id" => Some("msg_send_id_id_id_id_i64_i64_id")
    "i|void|ptr_i64_i64" => Some("msg_send_void_ptr_i64_i64")
    "i|void|ptr_i64" => Some("msg_send_void_ptr_i64")
    "i|void|i64_bool" => Some("msg_send_void_i64_bool")
    "i|void|id_sel_ptr" => Some("msg_send_void_id_sel_ptr")
    "i|void|i64_id_id" => Some("msg_send_void_i64_id_id")
    "i|id|i32_i32" => Some("msg_send_id_i32_i32")
    "i|id|cls" => Some("msg_send_id_cls")
    "i|id|id_i64_i64_i64" => Some("msg_send_id_id_i64_i64_i64")
    "i|id|id_id_i64_i64_id" => Some("msg_send_id_id_id_i64_i64_id")
    "c|id|i64_i64_id" => Some("msg_send_id_i64_i64_id_class")
    "i|bool|id_id_id_id" => Some("msg_send_bool_id_id_id_id")
    "i|id|d2" => Some("msg_send_id_d2")
    "i|id|q2" => Some("msg_send_id_q2")
    "i|id|d4" => Some("msg_send_id_d4")
    "i|id|d4_id" => Some("msg_send_id_d4_id")
    "i|id|d4_f64" => Some("msg_send_id_d4_f64")
    "i|void|id_q2" => Some("msg_send_void_id_q2")
    "i|void|id_d4" => Some("msg_send_void_id_d4")
    "i|void|id_d2" => Some("msg_send_void_id_d2")
    "i|void|f64_d2" => Some("msg_send_void_f64_d2")
    "i|void|d2_id" => Some("msg_send_void_d2_id")
    "i|void|q2_id" => Some("msg_send_void_q2_id")
    "c|id|d2" => Some("msg_send_id_d2_class")
    "c|id|d4" => Some("msg_send_id_d4_class")
    "c|id|q2" => Some("msg_send_id_q2_class")
    "c|id|d2_id" => Some("msg_send_id_d2_id_class")
    "c|id|d4_id" => Some("msg_send_id_d4_id_class")
    "c|id|q2_id" => Some("msg_send_id_q2_id_class")
    "i|i64|d2" => Some("msg_send_i64_d2")
    "i|i32|d2" => Some("msg_send_i32_d2")
    "i|bool|d2" => Some("msg_send_bool_d2")
    "i|bool|d4" => Some("msg_send_bool_d4")
    "c|void|d4" => Some("msg_send_void_d4_class")
    "i|bool|error" => Some("msg_send_bool_error")
    "i|bool|id_error" => Some("msg_send_bool_id_error")
    "i|bool|id_id_error" => Some("msg_send_bool_id_id_error")
    "i|bool|id_id_id_error" => Some("msg_send_bool_id_id_id_error")
    "i|bool|id_i64_error" => Some("msg_send_bool_id_i64_error")
    "i|bool|id_bool_error" => Some("msg_send_bool_id_bool_error")
    "i|bool|i64_error" => Some("msg_send_bool_i64_error")
    "i|bool|bool_error" => Some("msg_send_bool_bool_error")
    "i|bool|id_bool_id_error" => Some("msg_send_bool_id_bool_id_error")
    "i|bool|id_id_i64_error" => Some("msg_send_bool_id_id_i64_error")
    "i|bool|id_bool_i64_error" => Some("msg_send_bool_id_bool_i64_error")
    "c|bool|error" => Some("msg_send_bool_error_class")
    "c|bool|id_error" => Some("msg_send_bool_id_error_class")
    "c|bool|id_id_error" => Some("msg_send_bool_id_id_error_class")
    "i|id|error" => Some("msg_send_id_object_error")
    "i|id|id_error" => Some("msg_send_id_id_error")
    "i|id|id_id_error" => Some("msg_send_id_id_id_error")
    "i|id|id_id_id_error" => Some("msg_send_id_id_id_id_error")
    "i|id|id_i64_error" => Some("msg_send_id_id_i64_error")
    "i|id|i64_error" => Some("msg_send_id_i64_error")
    "i|id|cls_id_error" => Some("msg_send_id_cls_id_error")
    "i|id|id_id_i64_error" => Some("msg_send_id_id_id_i64_error")
    "c|id|error" => Some("msg_send_id_object_error_class")
    "c|id|id_error" => Some("msg_send_id_id_error_class")
    "c|id|id_id_error" => Some("msg_send_id_id_id_error_class")
    "c|id|id_i64_error" => Some("msg_send_id_id_i64_error_class")
    "i|id|i64_id_id_error" => Some("msg_send_id_i64_id_id_error")
    "i|id|i64_i64_id_bool_error" => Some("msg_send_id_i64_i64_id_bool_error")
    "i|id|i64_f64_error" => Some("msg_send_id_i64_f64_error")
    "i|bool|bool_id_id_error" => Some("msg_send_bool_bool_id_id_error")
    "i|bool|id_i64_id_error" => Some("msg_send_bool_id_i64_id_error")
    "c|bool|id_id_i64_error" => Some("msg_send_bool_id_id_i64_error_class")
    "c|id|id_i64_i64_error" => Some("msg_send_id_id_i64_i64_error_class")
    "c|id|id_bool_error" => Some("msg_send_id_id_bool_error_class")
    "c|id|cls_id_error" => Some("msg_send_id_cls_id_error_class")
    "c|id|cls_cls_id_error" => Some("msg_send_id_cls_cls_id_error_class")
    "c|id|id_id_id_error" => Some("msg_send_id_id_id_id_error_class")
    "c|id|i64_error" => Some("msg_send_id_i64_error_class")
    "c|id|id_id_i64_error" => Some("msg_send_id_id_id_i64_error_class")
    _ => None
  }
}

///|
/// Trampoline `id` arguments are GC `Object`. Nullable public params are
/// `Object?` / `T?`; `None` becomes the nil sentinel.
fn trampoline_id_arg(
  name : String,
  ffi_ty : String,
  as_object : Bool,
) -> String {
  if ffi_ty == "NullableObject" {
    if as_object {
      "@Objc2Runtime.object_or_none(match \{name} {\n    None => None\n    Some(v) => Some(v.as_object())\n  })"
    } else {
      "@Objc2Runtime.object_or_none(\{name})"
    }
  } else if ffi_ty == "Object" {
    if as_object {
      "\{name}.as_object()"
    } else {
      name
    }
  } else if ffi_ty == "@Objc2Runtime.Block" || ffi_ty == "Block" {
    "@Objc2Runtime.block_as_object(\{name})"
  } else {
    name
  }
}

///|
fn emit_mbt_send(
  class_name : String,
  meth : MethodIr,
  meth_name : String,
  tramp : SendTrampoline,
  names : Map[String, Bool],
  config : TranslationConfig,
  out_meth_params : Array[String],
) -> Result[String, String] {
  let ffi_ret = match mbt_return_type(meth.return_ty) {
    Err(e) => return Err(e)
    Ok(t) => t
  }
  let class_ret = match
    named_objc_class(
      meth.return_ty,
      class_name,
      names,
      config.root_class_name(),
    ) {
    None => None
    Some(c) => Some(config.qualify(c))
  }
  let uret = scalar_pub_ret(meth.return_ty, ffi_ret, args=meth.args)
  let oret = options_type_name(meth.return_ty)
  let inner_ret = if is_block_encode(meth.return_ty.encode) {
    "@Objc2Runtime.Block?"
  } else {
    match oret {
      Some(group) => "@Objc2Runtime.Bitflags[\{group}]"
      None =>
        match uret {
          Some(u) => u
          None => public_return_type(ffi_ret, class_ret)
        }
    }
  }
  let err_i = error_out_index(meth)
  let has_error = match err_i {
    None => false
    Some(_) => true
  }
  let pub_ret = if has_error {
    let ok_ty = if is_bool_encode(encode_key(meth.return_ty.encode)) {
      "Unit"
    } else {
      inner_ret
    }
    "\{ok_ty} raise @Objc2Runtime.CocoaError"
  } else {
    inner_ret
  }
  let meth_params : Array[String] = []
  let send_args : Array[String] = []
  let taken : Map[String, Bool] = Map([])
  if meth.class_method {
    send_args.push("@Objc2Runtime.class_get(b\"\{class_name}\")")
  } else {
    meth_params.push("self : \{class_name}")
    send_args.push("self.as_object()")
    taken.set("self", true)
  }
  send_args.push("@Objc2Runtime.sel_register(b\"\{meth.selector}\")")
  let send_pre = StringBuilder()
  let mut i = 0
  for a in meth.args {
    match err_i {
      Some(n) =>
        if i == n {
          i = i + 1
          continue
        }
      None => ()
    }
    match type_split(a.ty, config) {
      Some(sp) => {
        let base = arg_ident_taken(a, i, taken)
        split_arg_mbt(sp, base, taken, None, meth_params, send_args)
      }
      None => {
        let name = arg_ident_taken(a, i, taken)
        let ffi_ty = match mbt_arg_type(a.ty) {
          Err(e) => return Err(e)
          Ok(t) => t
        }
        let class_arg = match
          named_objc_class(a.ty, class_name, names, config.root_class_name()) {
          None => None
          Some(c) => Some(config.qualify(c))
        }
        match class_arg {
          Some(c) =>
            if ffi_ty == "Object" {
              meth_params.push("\{name} : \{c}")
              send_args.push(trampoline_id_arg(name, ffi_ty, true))
            } else if ffi_ty == "NullableObject" {
              meth_params.push("\{name} : \{c}?")
              send_args.push(trampoline_id_arg(name, ffi_ty, true))
            } else {
              let (p, c) = scalar_pub_arg(a.ty, name, ffi_ty)
              meth_params.push(p)
              send_args.push(
                match typed_scalar_name(a.ty, ffi_ty) {
                  Some(_) => c
                  None =>
                    match unsigned_pub_ty(a.ty, ffi_ty) {
                      Some(u) => unsigned_to_ffi(name, u)
                      None =>
                        if c != name {
                          c
                        } else {
                          trampoline_id_arg(name, ffi_ty, false)
                        }
                    }
                },
              )
            }
          None =>
            if ffi_ty == "NullableObject" {
              meth_params.push("\{name} : Object?")
              send_args.push(trampoline_id_arg(name, ffi_ty, false))
            } else if ffi_ty == "Bytes" && is_string_cstring_arg(a, meth.args) {
              meth_params.push("\{name} : String")
              send_args.push("@Objc2Runtime.cstring(\{name})")
            } else if ffi_ty == "Bytes" &&
              inout_ref_param(meth.args, i, name, false) is Some(_) {
              let (p, c, s) = inout_ref_param(meth.args, i, name, false).unwrap()
              meth_params.push(p)
              send_args.push(c)
              send_pre.write_string(s)
            } else {
              let (p, c) = scalar_pub_arg(a.ty, name, ffi_ty)
              meth_params.push(p)
              send_args.push(
                match typed_scalar_name(a.ty, ffi_ty) {
                  Some(_) => c
                  None =>
                    match unsigned_pub_ty(a.ty, ffi_ty) {
                      Some(u) => unsigned_to_ffi(name, u)
                      None =>
                        if c != name {
                          c
                        } else {
                          trampoline_id_arg(name, ffi_ty, false)
                        }
                    }
                },
              )
            }
        }
      }
    }
    i = i + 1
  }
  if tramp.family {
    send_args.push(family_mbt(meth.selector))
  }
  let call = "@Objc2Runtime.\{tramp.name}(\{join_comma(send_args)})"
  let inner = match oret {
    Some(_) => ffi_to_bits(call, ffi_ret)
    None =>
      match uret {
        Some(u) => scalar_from_ffi(call, meth.return_ty, ffi_ret, u)
        None =>
          wrap_send(
            call,
            ffi_ret,
            class_ret,
            tramp.family,
            what="\{class_name}::\{meth.selector}",
          )
      }
  }
  let body = if has_error {
    if is_bool_encode(encode_key(meth.return_ty.encode)) {
      "ignore(\{call})\n  @Objc2Runtime.check_nserror()"
    } else {
      "let value = \{inner}\n  @Objc2Runtime.check_nserror()\n  value"
    }
  } else {
    inner
  }
  let buf = StringBuilder()
  for mp in meth_params {
    out_meth_params.push(mp)
  }
  buf.write_string(
    "pub fn \{class_name}::\{meth_name}(\{join_comma(meth_params)}) -> \{pub_ret} {\n",
  )
  buf.write_string(send_pre.to_string())
  buf.write_string("  \{body}\n")
  buf.write_string("}\n")
  Ok(buf.to_string())
}

///|
fn wrap_send(
  call : String,
  ffi_ret : String,
  class_ret : String?,
  id_ret : Bool,
  what~ : String = "object",
) -> String {
  if !id_ret {
    return call
  }
  match class_ret {
    Some(c) =>
      if ffi_ret == "NullableObject" {
        "match \{call} {\n    None => None\n    Some(o) => Some(\{c}::from_object(o))\n  }"
      } else {
        "\{c}::from_object(@Objc2Runtime.nonnull_result(\{call}, \"\{what}\"))"
      }
    None =>
      if ffi_ret == "NullableObject" {
        call
      } else {
        "@Objc2Runtime.nonnull_result(\{call}, \"\{what}\")"
      }
  }
}
