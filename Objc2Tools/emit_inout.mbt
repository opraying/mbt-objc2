///|
/// In/out scalar pointer arguments: a non-`const` `T *` to one scalar that
/// the call both reads and writes (`UInt32 *ioDataSize`, `UInt32 *copies`)
/// is `Ref[T]` publicly. The FFI keeps its `Bytes` slot:
/// `@Objc2Runtime.ref_<k>_buf` fills it before the call and a
/// `defer @Objc2Runtime.ref_<k>_back(…)` copies the result back.
///
/// Pointers that look like arrays stay `Bytes`: buffer-ish names
/// (`buffer`, `data`, `bytes`, plurals such as `glyphs` unless the name
/// is a count), a by-value count next to them, `char` / `UInt8` pointees.
fn inout_ref_kind(ty : TypeIr) -> (String, String)? {
  let e = ty.encode
  if e.length() != 2 ||
    !e.has_prefix("^") ||
    ty.spelling.contains("const") ||
    ty.spelling.contains("[") {
    return None
  }
  match e[1:].to_owned() {
    "i" | "l" => Some(("i32", "Int"))
    "I" | "L" => Some(("u32", "UInt"))
    "s" => Some(("i16", "Int"))
    "S" => Some(("u16", "UInt16"))
    "q" => Some(("i64", "Int64"))
    "Q" => Some(("u64", "UInt64"))
    "d" => Some(("f64", "Double"))
    "f" => Some(("f32", "Double"))
    "B" => Some(("bool", "Bool"))
    // `Boolean *` (re-encoded `^C`); other `^C` are byte buffers.
    "C" =>
      if ty.spelling.contains("Boolean") {
        Some(("bool", "Bool"))
      } else {
        None
      }
    _ => None
  }
}

///|
fn is_count_word(lower : String) -> Bool {
  lower.contains("count") ||
  lower.contains("num") ||
  lower.contains("size") ||
  lower.contains("len") ||
  lower.contains("capacity") ||
  lower == "n"
}

///|
/// A pointer argument named as one count (`ioDataSize`, `ioNumPackets`,
/// `actualNameLen`), not an array of them (`numErrsArray`, `lengths`).
fn is_count_name(lower : String) -> Bool {
  for s in ["size", "count", "len", "length", "capacity", "num"] {
    if lower.has_suffix(s) {
      return true
    }
  }
  lower.contains("num") &&
  !lower.contains("array") &&
  !lower.contains("ptr") &&
  !lower.contains("enum")
}

///|
fn is_by_value_int(a : ArgIr) -> Bool {
  match encode_key(a.ty.encode) {
    "i" | "I" | "l" | "L" | "q" | "Q" | "s" | "S" => true
    _ => false
  }
}

///|
fn looks_like_array_ptr(args : Array[ArgIr], i : Int32) -> Bool {
  let lower = args[i].name.to_lower()
  // `ioDataSize`, `ioNumPackets`, `outByteCount`: one count.
  // `UniChar *`: a UTF-16 buffer.
  let sp = args[i].ty.spelling.to_lower()
  if sp.has_prefix("unichar *") || sp.has_prefix("unichar*") {
    return true
  }
  if is_count_name(lower) {
    return false
  }
  for
    w in [
      "buf", "data", "bytes", "array", "list", "values", "samples", "points", "table",
      "elements", "items", "vector", "matrix", "component", "pixel", "glyph", "rect",
      "color", "string", "chars", "characters", "advances", "positions", "offsets",
      "indices", "ranges", "lengths", "ptr", "str",
    ] {
    if lower.contains(w) {
      return true
    }
  }
  if lower.length() > 2 &&
    lower.has_suffix("s") &&
    !lower.has_suffix("ss") &&
    !lower.has_suffix("us") &&
    !lower.has_suffix("is") &&
    !lower.has_suffix("status") {
    return true
  }
  // A by-value `maxKeySize` / `maxNameLen` sizes some output buffer.
  for a in args {
    if is_by_value_int(a) && a.name.to_lower().has_prefix("max") {
      return true
    }
  }
  for j in [i - 1, i + 1] {
    if j >= 0 &&
      j < args.length() &&
      is_by_value_int(args[j]) &&
      is_count_word(args[j].name.to_lower()) {
      return true
    }
  }
  false
}

///|
/// `(public param, call arg, pre statements)` for `args[i]` (FFI name
/// `name`) when it is an in/out scalar pointer. `c_fn`: a C function, whose
/// stub maps an empty `Bytes` to `NULL`, so a `_Nullable` one is
/// `Ref[T]?`; ObjC methods have no `NULL` form and always get storage.
fn inout_ref_param(
  args : Array[ArgIr],
  i : Int32,
  name : String,
  c_fn : Bool,
) -> (String, String, String)? {
  match inout_ref_kind(args[i].ty) {
    None => None
    Some((k, t)) => {
      // `Boolean *` / `bool *` is a flag, never a buffer.
      if k != "bool" && looks_like_array_ptr(args, i) {
        return None
      }
      let opt = c_fn && args[i].ty.nullability == Some("nullable")
      // `CVAttachmentMode *`: `Ref[CVAttachmentMode]` (emit_typed_scalar.mbt).
      match typed_inout_ref(args[i].ty, name, k, t, opt) {
        Some(r) => return Some(r)
        None => ()
      }
      let (pt, kk) = if opt {
        ("Ref[\{t}]?", "opt_\{k}")
      } else {
        ("Ref[\{t}]", k)
      }
      let buf = "objc2_\{name}_buf"
      let pre = "  let \{buf} = @Objc2Runtime.ref_\{kk}_buf(\{name})\n  defer @Objc2Runtime.ref_\{kk}_back(\{buf}, \{name})\n"
      Some(("\{name} : \{pt}", buf, pre))
    }
  }
}
