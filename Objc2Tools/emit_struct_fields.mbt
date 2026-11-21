///|
/// Enum newtypes and option sets inside by-value struct fields
/// (`TRANSLATOR.md` § Typed struct fields).
///
/// `clang_ir.c` appends `\t<field spelling>|<field name>` to a struct
/// `@encode` whose fields include a C enum type (`{?=I^{__CFDictionary}}\tCGToneMapping|method\tCFDictionaryRef|options`),
/// the same tail SIMD records carry. `struct_split` reads only the head;
/// `typed_struct_split` then types each one-leaf integer field whose spelling
/// names a known enum group (`typed_scalar_of`, as for arguments) through the
/// field's public type. Lanes and FFI parameters keep their integer types:
/// `field_from_ffi` / `field_to_ffi` convert.

///|
/// `{?=qI}\tNSInteger|a\tFoo|b` → `{?=qI}`.
fn record_encode_head(encode : String) -> String {
  match encode.find("\t") {
    Some(i) => encode[:i].to_owned()
    None => encode
  }
}

///|
/// Struct encode for layout parsing: the head only, with pointer fields
/// reduced to `^v` (`^{__CFDictionary}` has no `=`; `^?` is a C function
/// pointer). Every pointer field is one address lane (`collect_scalar_leaves`).
fn struct_layout_encode(encode : String) -> String {
  let head = record_encode_head(encode)
  if !head.contains("^{") && !head.contains("^?") && !head.contains("^(") {
    return head
  }
  let chars = head.to_array()
  let buf = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c == '^' && i + 1 < chars.length() &&
      (chars[i + 1] == '{' || chars[i + 1] == '(' || chars[i + 1] == '?') {
      buf.write_string("^v")
      if chars[i + 1] == '?' {
        i = i + 2
        continue
      }
      // Skip the balanced `{…}` / `(…)` pointee.
      let mut depth = 0
      let mut j = i + 1
      while j < chars.length() {
        let d = chars[j]
        if d == '{' || d == '(' {
          depth = depth + 1
        } else if d == '}' || d == ')' {
          depth = depth - 1
          if depth == 0 {
            break
          }
        }
        j = j + 1
      }
      i = j + 1
      continue
    }
    buf.write_char(c)
    i = i + 1
  }
  buf.to_string()
}

///|
/// `(spelling, name)` per field of an enriched struct encode.
fn record_tail_fields(encode : String) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  let parts = encode.split("\t").map(fn(v) { v.to_owned() }).collect()
  for i in 1..<parts.length() {
    let p = parts[i]
    match p.rev_find("|") {
      Some(b) => out.push((p[:b].trim(chars=" ").to_owned(), p[b + 1:].to_owned()))
      None => return []
    }
  }
  out
}

///|
/// A non-SIMD struct whose encode carries field spellings: split the head,
/// keep the anonymous-typedef naming of `type_split`, type enum fields.
fn typed_struct_split(ty : TypeIr, config : TranslationConfig) -> SplitStruct? {
  let k = encode_key(ty.encode)
  match struct_split(record_encode_head(k), config) {
    None => None
    Some(sp) => {
      let sp = if sp.type_name.has_prefix("anon") &&
        anon_struct_typedef(last_c_ident(ty.spelling)) {
        { ..sp, type_name: last_c_ident(ty.spelling) }
      } else {
        sp
      }
      Some(type_struct_fields(sp, k))
    }
  }
}

///|
/// Retype one-leaf integer fields named by a known enum / options group.
fn type_struct_fields(sp : SplitStruct, encode : String) -> SplitStruct {
  let tail = record_tail_fields(encode)
  if tail.length() == 0 {
    return sp
  }
  let fields = match @Objc2Encode.Encoding::parse(struct_layout_encode(encode)) {
    Ok(Struct(_, fs)) => fs
    _ => return sp
  }
  if fields.length() != tail.length() {
    return sp
  }
  let out = sp.fields.copy()
  let mut idx = 0
  for k, f in fields {
    let leaves = match collect_scalar_leaves(f) {
      Some(xs) => xs
      None => return sp
    }
    if leaves.length() == 1 && idx < out.length() &&
      out[idx].pub_ty == "" &&
      (out[idx].mbt_ty == "Int32" || out[idx].mbt_ty == "Int64") {
      match typed_scalar_of(leaves[0].tag, tail[k].0) {
        Some(ts) => out[idx] = { ..out[idx], pub_ty: ts.pub_ty() }
        None => ()
      }
    }
    idx = idx + leaves.length()
  }
  if idx != out.length() {
    return sp
  }
  { ..sp, fields: out }
}

///|
/// A pointer field (`collect_scalar_leaves` address lane). Struct *pointer*
/// arguments with one (`FSEventStreamContext *`) stay opaque: their
/// in / out direction heuristics were never meant for callback tables.
fn split_has_ptr_field(sp : SplitStruct) -> Bool {
  sp.fields.iter().any(fn(f) { f.pub_ty == "@Objc2Runtime.Ptr" })
}

///|
/// The enum / options type of a retyped field (`type_struct_fields`).
fn typed_field_scalar(f : SplitField) -> TypedScalar? {
  let t = f.pub_ty
  let bf = "@Objc2Runtime.Bitflags["
  if t.has_prefix(bf) && t.has_suffix("]") {
    return Some(Options(t[bf.length():t.length() - 1].to_owned()))
  }
  match t {
    "" | "UInt64" | "UInt" | "UInt16" | "Byte" | "Int64" | "Int32" | "Int" | "Double"
    | "Bool" | "@Objc2Runtime.Ptr" => None
    _ => Some(Enum(t))
  }
}

///|
/// Lane value `e` of field `f` → `Int64` (unsigned lanes zero-extend).
fn field_lane_as_i64(f : SplitField, e : String) -> String {
  if f.mbt_ty != "Int32" {
    e
  } else if f.c_ty == "uint32_t" || f.to_c == "(uint16_t)" || f.to_c == "(uint8_t)" {
    "(\{e}).reinterpret_as_uint().to_uint64().reinterpret_as_int64()"
  } else {
    "(\{e}).to_int64()"
  }
}

///|
fn typed_field_from_ffi(f : SplitField, e : String) -> String {
  match typed_field_scalar(f) {
    None => e
    Some(ts) => ts.from_i64(field_lane_as_i64(f, e))
  }
}

///|
fn typed_field_to_ffi(f : SplitField, e : String) -> String {
  match typed_field_scalar(f) {
    None => e
    Some(ts) => {
      let raw = ts.to_i64(e)
      if f.mbt_ty == "Int32" {
        "(\{raw}).to_int()"
      } else {
        raw
      }
    }
  }
}
