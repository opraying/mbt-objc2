///|
/// - **Overlay**: c-procedural
///
/// `dispatch_data_t` (`OS_dispatch_data`): an immutable, possibly
/// discontiguous byte buffer (Network `send` / `receive` content,
/// `dispatch_io`). GC-retained like any `Object`.

///|
#borrow(bytes)
extern "C" fn objc2_dispatch_data_create_ffi(
  bytes : Bytes,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_data_create"

///|
#borrow(bytes)
extern "C" fn objc2_dispatch_data_create_slice_ffi(
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_data_create_slice"

///|
extern "C" fn objc2_dispatch_data_empty_ffi() -> @Objc2Runtime.NullableObject = "objc2_dispatch_data_empty"

///|
#borrow(data)
extern "C" fn objc2_dispatch_data_size_ffi(
  data : @Objc2Runtime.Object,
) -> Int64 = "objc2_dispatch_data_size"

///|
#borrow(data, out)
extern "C" fn objc2_dispatch_data_copy_ffi(
  data : @Objc2Runtime.Object,
  out : FixedArray[Byte],
) -> Unit = "objc2_dispatch_data_copy"

///|
#borrow(a, b)
extern "C" fn objc2_dispatch_data_concat_ffi(
  a : @Objc2Runtime.Object,
  b : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_data_concat"

///|
#borrow(data)
extern "C" fn objc2_dispatch_data_subrange_ffi(
  data : @Objc2Runtime.Object,
  offset : Int64,
  length : Int64,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_data_subrange"

///|
/// Grand Central Dispatch data (`dispatch_data_t` / `OS_dispatch_data`).
pub struct DispatchData(@Objc2Runtime.Object)

///|
pub impl @Objc2Runtime.ObjCObject for DispatchData with fn as_object(self) {
  self.0
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchData with fn from_object(obj) {
  DispatchData(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchData with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_data"))
}

///|
pub extend DispatchData with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchData with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.0, other.0)
}

///|
pub extend DispatchData with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchData with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.0))
}

///|
pub extend DispatchData with Hash::{hash_combine, hash}

///|
pub impl Show for DispatchData with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.0))
}

///|
pub extend DispatchData with Show::{output, to_string}

///|
/// Adopt a `dispatch_data_t` wrapper; `None` for NULL. Generated
/// bindings return `dispatch_data_t` through this.
pub fn DispatchData::adopt(p : @Objc2Runtime.NullableObject) -> DispatchData? {
  @Objc2Runtime.adopt_object(p).map(fn(obj) { DispatchData(obj) })
}

///|
/// A `dispatch_data_t` holding a copy of `bytes` (`dispatch_data_create`).
pub fn DispatchData::of_bytes(bytes : Bytes) -> DispatchData {
  match @Objc2Runtime.adopt_object(objc2_dispatch_data_create_ffi(bytes)) {
    Some(obj) => DispatchData(obj)
    None => abort("dispatch_data_create returned nil")
  }
}

///|
/// A `dispatch_data_t` holding a copy of `view` with no intermediate
/// MoonBit `Bytes` allocation.
pub fn DispatchData::from_bytes_view(view : BytesView) -> DispatchData {
  let raw = view.data()
  defer @Objc2Runtime.keep_alive_bytes(raw)
  match
    @Objc2Runtime.adopt_object(
      objc2_dispatch_data_create_slice_ffi(
        raw,
        view.start_offset(),
        view.length(),
      ),
    ) {
    Some(obj) => DispatchData(obj)
    None => abort("dispatch_data_create_slice returned nil")
  }
}

///|
/// `dispatch_data_empty`.
pub fn DispatchData::empty() -> DispatchData {
  match @Objc2Runtime.adopt_object(objc2_dispatch_data_empty_ffi()) {
    Some(obj) => DispatchData(obj)
    None => abort("dispatch_data_empty is nil")
  }
}

///|
/// Total size in bytes (`dispatch_data_get_size`).
pub fn DispatchData::size(self : DispatchData) -> Int64 {
  objc2_dispatch_data_size_ffi(self.0)
}

///|
/// A copy of all regions as one `Bytes` (`dispatch_data_apply`).
pub fn DispatchData::to_bytes(self : DispatchData) -> Bytes {
  let n = objc2_dispatch_data_size_ffi(self.0).to_int()
  if n <= 0 {
    return b""
  }
  let buf = FixedArray::make(n, b'\x00')
  objc2_dispatch_data_copy_ffi(self.0, buf)
  Bytes::from_array(buf[:])
}

///|
/// `self` followed by `other` without copying (`dispatch_data_create_concat`).
pub fn DispatchData::concat(
  self : DispatchData,
  other : DispatchData,
) -> DispatchData {
  match
    @Objc2Runtime.adopt_object(objc2_dispatch_data_concat_ffi(self.0, other.0)) {
    Some(obj) => DispatchData(obj)
    None => abort("dispatch_data_create_concat returned nil")
  }
}

///|
/// Bytes `[offset, offset + length)` clamped to the data
/// (`dispatch_data_create_subrange`).
pub fn DispatchData::subrange(
  self : DispatchData,
  offset : Int64,
  length : Int64,
) -> DispatchData {
  match
    @Objc2Runtime.adopt_object(
      objc2_dispatch_data_subrange_ffi(self.0, offset, length),
    ) {
    Some(obj) => DispatchData(obj)
    None => abort("dispatch_data_create_subrange returned nil")
  }
}
