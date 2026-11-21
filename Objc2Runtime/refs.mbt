// In/out scalar pointer arguments (`UInt32 *ioDataSize`, `Float64 *ioValue`).
//
// Generated wrappers take `Ref[T]`: `ref_<k>_buf` puts the value into a
// little-endian buffer of the C width (Apple targets are little-endian),
// the FFI call gets that `Bytes`, and a `defer ref_<k>_back(buf, r)` copies
// whatever the callee wrote back into the `Ref`. The `ref_opt_*` forms take
// `Ref[T]?`: `None` is an empty `Bytes`, which C-function stubs pass as
// `NULL`.

///|
fn ref_le_bytes(v : UInt64, n : Int) -> Bytes {
  // One allocation, no intermediate Array (was Array::push + from_array).
  Bytes::makei(n, i => ((v >> (8 * i)) & 0xFFUL).to_byte())
}

///|
fn ref_le_read(b : Bytes, n : Int) -> UInt64 {
  let mut x = 0UL
  for i in 0..<n {
    x = x | (b[i].to_uint64() << (8 * i))
  }
  x
}

///|
/// `Int` → 4-byte C slot for an in/out pointer argument.
pub fn ref_i32_buf(r : Ref[Int]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.to_int64().reinterpret_as_uint64(), 4)
}

///|
/// The 4-byte C slot `b` → `r` (after the call).
pub fn ref_i32_back(b : Bytes, r : Ref[Int]) -> Unit {
  if b.length() < 4 {
    return
  }
  let x = ref_le_read(b, 4)
  r.val = x.to_uint().reinterpret_as_int()
}

///|
/// `ref_i32_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_i32_buf(r : Ref[Int]?) -> Bytes {
  match r {
    Some(r) => ref_i32_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_i32_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_i32_back(b : Bytes, r : Ref[Int]?) -> Unit {
  match r {
    Some(r) => ref_i32_back(b, r)
    None => ()
  }
}

///|
/// `Int` → 2-byte C slot for an in/out pointer argument.
pub fn ref_i16_buf(r : Ref[Int]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.to_int64().reinterpret_as_uint64(), 2)
}

///|
/// The 2-byte C slot `b` → `r` (after the call).
pub fn ref_i16_back(b : Bytes, r : Ref[Int]) -> Unit {
  if b.length() < 2 {
    return
  }
  let x = ref_le_read(b, 2)
  r.val = { let w = x.to_int(); if w >= 0x8000 { w - 0x10000 } else { w } }
}

///|
/// `ref_i16_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_i16_buf(r : Ref[Int]?) -> Bytes {
  match r {
    Some(r) => ref_i16_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_i16_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_i16_back(b : Bytes, r : Ref[Int]?) -> Unit {
  match r {
    Some(r) => ref_i16_back(b, r)
    None => ()
  }
}

///|
/// `UInt` → 4-byte C slot for an in/out pointer argument.
pub fn ref_u32_buf(r : Ref[UInt]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.to_uint64(), 4)
}

///|
/// The 4-byte C slot `b` → `r` (after the call).
pub fn ref_u32_back(b : Bytes, r : Ref[UInt]) -> Unit {
  if b.length() < 4 {
    return
  }
  let x = ref_le_read(b, 4)
  r.val = x.to_uint()
}

///|
/// `ref_u32_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_u32_buf(r : Ref[UInt]?) -> Bytes {
  match r {
    Some(r) => ref_u32_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_u32_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_u32_back(b : Bytes, r : Ref[UInt]?) -> Unit {
  match r {
    Some(r) => ref_u32_back(b, r)
    None => ()
  }
}

///|
/// `UInt16` → 2-byte C slot for an in/out pointer argument.
pub fn ref_u16_buf(r : Ref[UInt16]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.to_uint64(), 2)
}

///|
/// The 2-byte C slot `b` → `r` (after the call).
pub fn ref_u16_back(b : Bytes, r : Ref[UInt16]) -> Unit {
  if b.length() < 2 {
    return
  }
  let x = ref_le_read(b, 2)
  r.val = x.to_int().to_uint16()
}

///|
/// `ref_u16_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_u16_buf(r : Ref[UInt16]?) -> Bytes {
  match r {
    Some(r) => ref_u16_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_u16_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_u16_back(b : Bytes, r : Ref[UInt16]?) -> Unit {
  match r {
    Some(r) => ref_u16_back(b, r)
    None => ()
  }
}

///|
/// `Int64` → 8-byte C slot for an in/out pointer argument.
pub fn ref_i64_buf(r : Ref[Int64]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.reinterpret_as_uint64(), 8)
}

///|
/// The 8-byte C slot `b` → `r` (after the call).
pub fn ref_i64_back(b : Bytes, r : Ref[Int64]) -> Unit {
  if b.length() < 8 {
    return
  }
  let x = ref_le_read(b, 8)
  r.val = x.reinterpret_as_int64()
}

///|
/// `ref_i64_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_i64_buf(r : Ref[Int64]?) -> Bytes {
  match r {
    Some(r) => ref_i64_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_i64_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_i64_back(b : Bytes, r : Ref[Int64]?) -> Unit {
  match r {
    Some(r) => ref_i64_back(b, r)
    None => ()
  }
}

///|
/// `UInt64` → 8-byte C slot for an in/out pointer argument.
pub fn ref_u64_buf(r : Ref[UInt64]) -> Bytes {
  let v = r.val
  ref_le_bytes(v, 8)
}

///|
/// The 8-byte C slot `b` → `r` (after the call).
pub fn ref_u64_back(b : Bytes, r : Ref[UInt64]) -> Unit {
  if b.length() < 8 {
    return
  }
  let x = ref_le_read(b, 8)
  r.val = x
}

///|
/// `ref_u64_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_u64_buf(r : Ref[UInt64]?) -> Bytes {
  match r {
    Some(r) => ref_u64_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_u64_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_u64_back(b : Bytes, r : Ref[UInt64]?) -> Unit {
  match r {
    Some(r) => ref_u64_back(b, r)
    None => ()
  }
}

///|
/// `Ptr` → 8-byte C slot for an in/out pointer-to-pointer argument
/// (`uint8_t **buffer`, `const NSRect **rects`).
pub fn ref_ptr_buf(r : Ref[Ptr]) -> Bytes {
  ref_le_bytes(r.val.addr().reinterpret_as_uint64(), 8)
}

///|
/// The 8-byte C slot `b` → `r` (after the call).
pub fn ref_ptr_back(b : Bytes, r : Ref[Ptr]) -> Unit {
  if b.length() < 8 {
    return
  }
  r.val = Ptr::from_addr(ref_le_read(b, 8).reinterpret_as_int64())
}

///|
/// `Double` → 8-byte C slot for an in/out pointer argument.
pub fn ref_f64_buf(r : Ref[Double]) -> Bytes {
  let v = r.val
  ref_le_bytes(v.reinterpret_as_uint64(), 8)
}

///|
/// The 8-byte C slot `b` → `r` (after the call).
pub fn ref_f64_back(b : Bytes, r : Ref[Double]) -> Unit {
  if b.length() < 8 {
    return
  }
  let x = ref_le_read(b, 8)
  r.val = x.reinterpret_as_double()
}

///|
/// `ref_f64_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_f64_buf(r : Ref[Double]?) -> Bytes {
  match r {
    Some(r) => ref_f64_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_f64_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_f64_back(b : Bytes, r : Ref[Double]?) -> Unit {
  match r {
    Some(r) => ref_f64_back(b, r)
    None => ()
  }
}

///|
/// `Double` → 4-byte C slot for an in/out pointer argument.
pub fn ref_f32_buf(r : Ref[Double]) -> Bytes {
  let v = r.val
  ref_le_bytes(Float::from_double(v).reinterpret_as_uint().to_uint64(), 4)
}

///|
/// The 4-byte C slot `b` → `r` (after the call).
pub fn ref_f32_back(b : Bytes, r : Ref[Double]) -> Unit {
  if b.length() < 4 {
    return
  }
  let x = ref_le_read(b, 4)
  r.val = Float::reinterpret_from_uint(x.to_uint()).to_double()
}

///|
/// `ref_f32_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_f32_buf(r : Ref[Double]?) -> Bytes {
  match r {
    Some(r) => ref_f32_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_f32_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_f32_back(b : Bytes, r : Ref[Double]?) -> Unit {
  match r {
    Some(r) => ref_f32_back(b, r)
    None => ()
  }
}

///|
/// `Bool` → 1-byte C slot for an in/out pointer argument.
pub fn ref_bool_buf(r : Ref[Bool]) -> Bytes {
  let v = r.val
  ref_le_bytes((if v { 1UL } else { 0UL }), 1)
}

///|
/// The 1-byte C slot `b` → `r` (after the call).
pub fn ref_bool_back(b : Bytes, r : Ref[Bool]) -> Unit {
  if b.length() < 1 {
    return
  }
  let x = ref_le_read(b, 1)
  r.val = x != 0UL
}

///|
/// `ref_bool_buf` for an optional in/out pointer: `None` is an empty `Bytes`,
/// which C-function stubs pass as `NULL`.
pub fn ref_opt_bool_buf(r : Ref[Bool]?) -> Bytes {
  match r {
    Some(r) => ref_bool_buf(r)
    None => Bytes::new(0)
  }
}

///|
/// `ref_bool_back` for an optional in/out pointer (no-op for `None`).
pub fn ref_opt_bool_back(b : Bytes, r : Ref[Bool]?) -> Unit {
  match r {
    Some(r) => ref_bool_back(b, r)
    None => ()
  }
}
