///|
/// Raw C pointers on ObjC methods (`TRANSLATOR.md` § Raw pointers):
///
/// - `^?` C function pointers (`IMP`, `sortUsingFunction:context:`,
///   `NSPointerFunctions.hashFunction`) are `@Objc2Runtime.Ptr` both as
///   arguments and returns, the same as C-function `^?` arguments: no
///   MoonBit value is a valid C function, so callers pass `Ptr::null()` or
///   a C trampoline from a hand-written cover, and a returned `IMP` is only
///   callable from C.
/// - Pointer-to-pointer arguments (`uint8_t **buffer`, `const NSRect **`,
///   `AuthorizationRights **`, `unsigned char **planes`) cross as `Bytes`
///   (empty → `NULL` via `objc2_bytes_or_null`). A single slot is
///   `Ref[@Objc2Runtime.Ptr]` publicly (`ref_ptr_buf` / `ref_ptr_back`);
///   a `char **` named as an array (`planes`, `data`) stays `Bytes`
///   holding the caller's pointer table.

///|
fn is_fn_ptr_encode(encode : String) -> Bool {
  encode_key(encode) == "^?"
}

///|
/// `T **` / `const T **` / `char **` method argument (not `id *`, not a
/// Carbon Handle typedef, whose spelling has no `*`).
fn is_ptr_slot_arg(ty : TypeIr) -> Bool {
  let k = encode_key(ty.encode)
  ty.spelling.contains("*") &&
  (k == "^*" || (k.has_prefix("^^") && !k.has_prefix("^^@")))
}

///|
/// A `char **` whose name reads as a table of pointers (`planes`, `data`),
/// not one slot (`buffer`).
fn ptr_slot_is_table(a : ArgIr) -> Bool {
  if encode_key(a.ty.encode) != "^*" {
    return false
  }
  let lower = a.name.to_lower()
  lower == "data" ||
  lower == "argv" ||
  (lower.length() > 2 && lower.has_suffix("s") && !lower.has_suffix("ss"))
}

///|
/// FFI type of an ObjC method argument: `mbt_arg_type` plus pointer slots.
fn meth_arg_mbt_type(ty : TypeIr) -> Result[String, String] {
  if is_ptr_slot_arg(ty) {
    Ok("Bytes")
  } else {
    mbt_arg_type(ty)
  }
}

///|
/// `(public param, call arg, pre statements)` of a single pointer slot.
fn ptr_slot_ref_param(a : ArgIr, name : String) -> (String, String, String)? {
  if !is_ptr_slot_arg(a.ty) || ptr_slot_is_table(a) {
    return None
  }
  let buf = "objc2_\{name}_buf"
  let pre = "  let \{buf} = @Objc2Runtime.ref_ptr_buf(\{name})\n  defer @Objc2Runtime.ref_ptr_back(\{buf}, \{name})\n"
  Some(("\{name} : Ref[@Objc2Runtime.Ptr]", buf, pre))
}

///|
/// C send type of a raw-pointer argument / return, `None` for others.
fn raw_ptr_c_send_ty(encode : String) -> String? {
  if is_fn_ptr_encode(encode) {
    Some("void *")
  } else {
    let k = encode_key(encode)
    if k == "^*" || (k.has_prefix("^^") && !k.has_prefix("^^@")) {
      Some("void *")
    } else {
      None
    }
  }
}

///|
/// C call expression of a raw-pointer argument, `None` for others.
fn raw_ptr_c_send_expr(a : ArgIr, name : String) -> String? {
  if is_fn_ptr_encode(a.ty.encode) {
    Some(name)
  } else if is_ptr_slot_arg(a.ty) ||
    (is_true_cstring_type(a.ty) && a.ty.nullability == Some("nullable")) {
    Some("objc2_bytes_or_null(\{name})")
  } else if is_handle_typedef(a.ty) {
    Some(name)
  } else {
    None
  }
}
