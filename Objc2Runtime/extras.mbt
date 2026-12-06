///|
/// Zero-allocation typed accessors and bulk memory operations on `Ptr`.
#borrow(p)
extern "C" fn objc2_ptr_read_u8(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_u8"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_i8(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_i8"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_u16(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_u16"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_i16(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_i16"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_u32(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_u32"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_i32(p : Ptr, offset : Int64) -> Int32 = "objc2_ptr_read_i32"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_u64(p : Ptr, offset : Int64) -> Int64 = "objc2_ptr_read_u64"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_i64(p : Ptr, offset : Int64) -> Int64 = "objc2_ptr_read_i64"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_f32(p : Ptr, offset : Int64) -> Double = "objc2_ptr_read_f32"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_f64(p : Ptr, offset : Int64) -> Double = "objc2_ptr_read_f64"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_u8(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_u8"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_i8(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_i8"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_u16(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_u16"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_i16(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_i16"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_u32(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_u32"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_i32(p : Ptr, offset : Int64, v : Int32) -> Unit = "objc2_ptr_write_i32"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_u64(p : Ptr, offset : Int64, v : Int64) -> Unit = "objc2_ptr_write_u64"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_i64(p : Ptr, offset : Int64, v : Int64) -> Unit = "objc2_ptr_write_i64"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_f32(p : Ptr, offset : Int64, v : Double) -> Unit = "objc2_ptr_write_f32"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_f64(p : Ptr, offset : Int64, v : Double) -> Unit = "objc2_ptr_write_f64"

///|
#borrow(dst, src)
extern "C" fn objc2_ptr_copy_from(dst : Ptr, src : Ptr, len : Int32) -> Unit = "objc2_ptr_copy_from"

///|
#borrow(dst)
extern "C" fn objc2_ptr_fill(dst : Ptr, byte_val : Int32, len : Int32) -> Unit = "objc2_ptr_fill"

///|
#borrow(p)
extern "C" fn objc2_ptr_read_f16(p : Ptr, offset : Int64) -> Double = "objc2_ptr_read_f16"

///|
#borrow(p)
extern "C" fn objc2_ptr_write_f16(p : Ptr, offset : Int64, v : Double) -> Unit = "objc2_ptr_write_f16"

///|
#borrow(dst, src)
extern "C" fn objc2_ptr_copy_bytes_from(
  dst : Ptr,
  offset : Int64,
  src : Bytes,
  len : Int32,
) -> Unit = "objc2_ptr_copy_bytes_from"

///|
pub fn Ptr::read_u8(self : Ptr, offset~ : Int64 = 0L) -> Byte {
  objc2_ptr_read_u8(self, offset).to_byte()
}

///|
pub fn Ptr::read_i8(self : Ptr, offset~ : Int64 = 0L) -> Int32 {
  objc2_ptr_read_i8(self, offset)
}

///|
pub fn Ptr::read_u16(self : Ptr, offset~ : Int64 = 0L) -> UInt16 {
  objc2_ptr_read_u16(self, offset).to_uint16()
}

///|
pub fn Ptr::read_i16(self : Ptr, offset~ : Int64 = 0L) -> Int32 {
  objc2_ptr_read_i16(self, offset)
}

///|
pub fn Ptr::read_u32(self : Ptr, offset~ : Int64 = 0L) -> UInt32 {
  objc2_ptr_read_u32(self, offset).reinterpret_as_uint()
}

///|
pub fn Ptr::read_i32(self : Ptr, offset~ : Int64 = 0L) -> Int32 {
  objc2_ptr_read_i32(self, offset)
}

///|
pub fn Ptr::read_u64(self : Ptr, offset~ : Int64 = 0L) -> UInt64 {
  objc2_ptr_read_u64(self, offset).reinterpret_as_uint64()
}

///|
pub fn Ptr::read_i64(self : Ptr, offset~ : Int64 = 0L) -> Int64 {
  objc2_ptr_read_i64(self, offset)
}

///|
pub fn Ptr::read_f32(self : Ptr, offset~ : Int64 = 0L) -> Float {
  Float::from_double(objc2_ptr_read_f32(self, offset))
}

///|
pub fn Ptr::read_f64(self : Ptr, offset~ : Int64 = 0L) -> Double {
  objc2_ptr_read_f64(self, offset)
}

///|
pub fn Ptr::write_u8(self : Ptr, val : Byte, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_u8(self, offset, val.to_int())
}

///|
pub fn Ptr::write_i8(self : Ptr, val : Int32, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_i8(self, offset, val)
}

///|
pub fn Ptr::write_u16(self : Ptr, val : UInt16, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_u16(self, offset, val.to_int())
}

///|
pub fn Ptr::write_i16(self : Ptr, val : Int32, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_i16(self, offset, val)
}

///|
pub fn Ptr::write_u32(self : Ptr, val : UInt32, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_u32(self, offset, val.reinterpret_as_int())
}

///|
pub fn Ptr::write_i32(self : Ptr, val : Int32, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_i32(self, offset, val)
}

///|
pub fn Ptr::write_u64(self : Ptr, val : UInt64, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_u64(self, offset, val.reinterpret_as_int64())
}

///|
pub fn Ptr::write_i64(self : Ptr, val : Int64, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_i64(self, offset, val)
}

///|
pub fn Ptr::write_f32(self : Ptr, val : Float, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_f32(self, offset, val.to_double())
}

///|
pub fn Ptr::write_f64(self : Ptr, val : Double, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_f64(self, offset, val)
}

///|
/// Copy `len` bytes from `src` to `self` (`memmove`, overlap-safe).
/// No-op when `self` or `src` is NULL or `len <= 0`.
pub fn Ptr::copy_from(self : Ptr, src : Ptr, len : Int32) -> Unit {
  objc2_ptr_copy_from(self, src, len)
}

///|
/// Fill `len` bytes starting at `self` with `byte` (`memset`).
/// No-op when `self` is NULL or `len <= 0`.
pub fn Ptr::fill(self : Ptr, byte : Byte, len : Int32) -> Unit {
  objc2_ptr_fill(self, byte.to_int(), len)
}

///|
/// Read an IEEE-754 binary16 float at `self + offset` and promote to `Float`.
/// Returns `0.0` when `self` is NULL.
pub fn Ptr::read_f16(self : Ptr, offset~ : Int64 = 0L) -> Float {
  Float::from_double(objc2_ptr_read_f16(self, offset))
}

///|
/// Convert `val` to IEEE-754 binary16 (round-to-nearest-even) and write at `self + offset`.
/// No-op when `self` is NULL.
pub fn Ptr::write_f16(self : Ptr, val : Float, offset~ : Int64 = 0L) -> Unit {
  objc2_ptr_write_f16(self, offset, val.to_double())
}

///|
/// Zero-copy `memcpy` of `src` (or `len` prefix bytes) into `self + offset`.
/// No-op when `self` is NULL or `len <= 0`.
pub fn Ptr::copy_bytes_from(
  self : Ptr,
  src : Bytes,
  len? : Int32,
  offset~ : Int64 = 0L,
) -> Unit {
  let n = match len {
    Some(l) => l
    None => src.length()
  }
  if n > 0 {
    objc2_ptr_copy_bytes_from(self, offset, src, n)
  }
}

///|
/// GC-tracked weak reference slot (`objc_initWeak` / `objc_destroyWeak`).
/// Never marked `#external` because it is allocated with `moonbit_make_external_object`.
type WeakStorage

///|
#borrow(obj)
extern "C" fn objc2_weak_new(obj : Object) -> WeakStorage = "objc2_weak_new"

///|
#borrow(w)
extern "C" fn objc2_weak_load(w : WeakStorage) -> NullableObject = "objc2_weak_load"

///|
/// Zeroing weak reference to an Objective-C object of type `T`.
#warnings("-unused_type_variable")
pub struct WeakRef[T] {
  priv box : WeakStorage
}

///|
/// Handle to a registered callback or action; `cancel()` detaches it (idempotent).
pub struct Subscription {
  priv cancel_fn : () -> Unit
  priv active : Ref[Bool]
  priv active_fn : (() -> Bool)?
}

///|
/// Create a subscription with the given `cancel` cleanup closure.
pub fn Subscription::new(cancel : () -> Unit) -> Subscription {
  { cancel_fn: cancel, active: Ref(true), active_fn: None, }
}

///|
/// Create a subscription with a `cancel` closure and a dynamic `is_active`
/// predicate (e.g. one-shot timers that deactivate after firing).
pub fn Subscription::with_active(
  cancel : () -> Unit,
  is_active : () -> Bool,
) -> Subscription {
  { cancel_fn: cancel, active: Ref(true), active_fn: Some(is_active), }
}

///|
/// An already-inactive no-op subscription.
pub fn Subscription::empty() -> Subscription {
  { cancel_fn: fn() { () }, active: Ref(false), active_fn: None, }
}

///|
/// Combine multiple subscriptions into one; `cancel()` cancels all of them.
pub fn Subscription::combine(subs : Array[Subscription]) -> Subscription {
  if subs.is_empty() {
    return Subscription::empty()
  }
  Subscription::with_active(
    fn() {
      for s in subs {
        s.cancel()
      }
    },
    fn() {
      for s in subs {
        if s.is_active() {
          return true
        }
      }
      false
    },
  )
}

///|
/// Detach the underlying callback or action. Safe to call multiple times.
pub fn Subscription::cancel(self : Subscription) -> Unit {
  if self.active.val {
    self.active.val = false
    (self.cancel_fn)()
  }
}

///|
/// `true` until `cancel()` has been called (and the dynamic predicate, if any,
/// still reports active).
pub fn Subscription::is_active(self : Subscription) -> Bool {
  if !self.active.val {
    return false
  }
  match self.active_fn {
    Some(f) => f()
    None => true
  }
}

///|
/// Create a zeroing weak reference to `obj`.
pub fn[T : ObjCObject] WeakRef::new(obj : T) -> WeakRef[T] {
  { box: objc2_weak_new(obj.as_object()), }
}

///|
/// Strongly load the referenced object if still alive (`None` once deallocated).
pub fn[T : ObjCObject] WeakRef::get(self : WeakRef[T]) -> T? {
  adopt_object(objc2_weak_load(self.box)).map(fn(o) { T::from_object(o) })
}

///|
/// Objective-C runtime `objc_AssociationPolicy`.
pub(all) enum AssociationPolicy {
  Assign
  RetainNonatomic
  CopyNonatomic
  Retain
  Copy
}

///|
fn AssociationPolicy::raw_tag(self : AssociationPolicy) -> Int32 {
  match self {
    Assign => 0
    RetainNonatomic => 1
    CopyNonatomic => 2
    Retain => 3
    Copy => 4
  }
}

///|
#borrow(obj, key, value)
extern "C" fn objc2_set_associated_object(
  obj : Object,
  key : Ptr,
  value : Object,
  policy : Int32,
) -> Unit = "objc2_set_associated_object"

///|
#borrow(obj, key)
extern "C" fn objc2_get_associated_object(
  obj : Object,
  key : Ptr,
) -> NullableObject = "objc2_get_associated_object"

///|
#borrow(obj)
extern "C" fn objc2_remove_associated_objects(obj : Object) -> Unit = "objc2_remove_associated_objects"

///|
/// Attach or clear (`None`) an associated object on `obj` under raw pointer `key`.
pub fn[T : ObjCObject] set_associated_object(
  obj : T,
  key : Ptr,
  value : Object?,
  policy : AssociationPolicy,
) -> Unit {
  objc2_set_associated_object(
    obj.as_object(),
    key,
    object_or_none(value),
    policy.raw_tag(),
  )
}

///|
/// Read an associated object on `obj` for `key` (`None` if absent).
pub fn[T : ObjCObject] get_associated_object(obj : T, key : Ptr) -> Object? {
  adopt_object(objc2_get_associated_object(obj.as_object(), key))
}

///|
/// Remove every associated object from `obj` (`objc_removeAssociatedObjects`).
pub fn[T : ObjCObject] remove_associated_objects(obj : T) -> Unit {
  objc2_remove_associated_objects(obj.as_object())
}

///|
extern "C" fn objc2_image_id_ffi() -> UInt64 = "objc2_image_id"

///|
extern "C" fn objc2_drain_deferred_releases_ffi() -> Unit = "objc2_drain_deferred_releases"

///|
/// Flush any Objective-C releases deferred from GC finalizers on the current
/// thread (outside the MoonBit GIL) as well as any pending cross-thread
/// MoonBit decrefs on the main thread.
pub fn drain_deferred_releases() -> Unit {
  objc2_drain_deferred_releases_ffi()
}

///|
/// Per-image identifier (`&objc2_gil_enter` address) for isolating Objective-C
/// runtime class names across multiple loaded MoonBit images (e.g. `.node` addons).
pub fn image_id() -> UInt64 {
  objc2_image_id_ffi()
}

///|
priv struct DeallocHandlerBox {
  mut handler : () -> Unit
}

///|
#borrow(obj, box)
extern "C" fn objc2_on_dealloc(
  obj : Object,
  box : DeallocHandlerBox,
  invoke : FuncRef[(DeallocHandlerBox) -> Unit],
) -> NullableObject = "objc2_on_dealloc"

///|
#borrow(obs)
extern "C" fn objc2_dealloc_observer_disarm(obs : Object) -> Unit = "objc2_dealloc_observer_disarm"

///|
/// Register `handler` to run when `obj` is deallocated by Objective-C
/// (`Obc2DeallocObserver` attached with `OBJC_ASSOCIATION_RETAIN_NONATOMIC`).
/// Returns a `Subscription` whose `cancel()` disarms and drops the closure
/// immediately.
pub fn on_dealloc(obj : Object, handler : () -> Unit) -> Subscription {
  let box : DeallocHandlerBox = { handler, }
  let obs_opt = adopt_object(
    objc2_on_dealloc(obj, box, fn(b) { (b.handler)() }),
  )
  match obs_opt {
    None => Subscription::new(fn() { () })
    Some(obs) => {
      let weak_obs = WeakRef::new(obs)
      Subscription::new(fn() {
        match weak_obs.get() {
          Some(o) => objc2_dealloc_observer_disarm(o)
          None => ()
        }
      })
    }
  }
}

///|
#borrow(name)
extern "C" fn objc2_load_framework(name : Bytes) -> Bool = "objc2_load_framework"

///|
#borrow(path)
extern "C" fn objc2_dlopen(path : Bytes) -> Ptr = "objc2_dlopen"

///|
#borrow(handle, name)
extern "C" fn objc2_dlsym(handle : Ptr, name : Bytes) -> Ptr = "objc2_dlsym"

///|
#borrow(handle)
extern "C" fn objc2_dlclose(handle : Ptr) -> Bool = "objc2_dlclose"

///|
/// Load an Apple system framework by name (e.g. `"AppKit"`, `"WebKit"`) or path
/// into the global symbol namespace (`dlopen(..., RTLD_LAZY | RTLD_GLOBAL)`).
pub fn load_framework(name : String) -> Bool {
  objc2_load_framework(cstring(name))
}

///|
/// Dynamically open a shared library / framework dylib (`dlopen(..., RTLD_LAZY | RTLD_LOCAL)`).
pub fn dlopen(path : String) -> Ptr? {
  let p = objc2_dlopen(cstring(path))
  if p.is_null() {
    None
  } else {
    Some(p)
  }
}

///|
/// Look up symbol `name` in `handle` (pass `Ptr::null()` for `RTLD_DEFAULT`).
pub fn dlsym(handle : Ptr, name : String) -> Ptr? {
  let p = objc2_dlsym(handle, cstring(name))
  if p.is_null() {
    None
  } else {
    Some(p)
  }
}

///|
/// Close a dynamic library handle previously returned by `dlopen`.
pub fn dlclose(handle : Ptr) -> Bool {
  objc2_dlclose(handle)
}

///|
#borrow(bytes_arr)
extern "C" fn objc2_c_argv_alloc(
  bytes_arr : FixedArray[Bytes],
  count : Int32,
) -> Ptr = "objc2_c_argv_alloc"

///|
#borrow(argv)
extern "C" fn objc2_c_argv_free(argv : Ptr, count : Int32) -> Unit = "objc2_c_argv_free"

///|
/// Build a NUL-terminated `char *argv[]` table from `args`, pass `(argc, argv)`
/// to `f`, and free the C allocation when `f` returns.
pub fn[R] with_c_argv(
  args : Array[String],
  f : (Int32, Ptr) -> R raise?,
) -> R raise? {
  let n = args.length()
  let cstrs = FixedArray::makei(n, fn(i) { cstring(args[i]) })
  let argv = objc2_c_argv_alloc(cstrs, n)
  defer objc2_c_argv_free(argv, n)
  f(n, argv)
}

///|
extern "C" fn objc2_gil_release_ffi() -> Int32 = "objc2_gil_release"

///|
extern "C" fn objc2_gil_restore_ffi(token : Int32) -> Unit = "objc2_gil_restore"

///|
extern "C" fn objc2_gil_enter_ffi() -> Int32 = "objc2_gil_enter"

///|
extern "C" fn objc2_gil_exit_ffi(acquired : Int32) -> Unit = "objc2_gil_exit"

///|
#borrow(b)
extern "C" fn objc2_keep_alive_bytes(b : Bytes) -> Unit = "objc2_keep_alive"

///|
#borrow(o)
extern "C" fn objc2_keep_alive_object(o : Object) -> Unit = "objc2_keep_alive"

///|
#borrow(s)
extern "C" fn objc2_keep_alive_string(s : String) -> Unit = "objc2_keep_alive"

///|
#borrow(o)
extern "C" fn objc2_is_cfboolean_ffi(o : Object) -> Int32 = "objc2_is_cfboolean"

///|
#borrow(o)
extern "C" fn objc2_object_raw_ptr_ffi(o : Object) -> Ptr = "objc2_unwrap"

///|
/// Return the underlying raw Objective-C `id` pointer for C/Rust FFI
/// interoperability (zero-copy borrow). Always pair with
/// `defer @Objc2Runtime.keep_alive(owner)` when passing the returned `Ptr` to
/// C/Rust so Perceus RC does not release `self` while the pointer is in use.
pub fn Object::raw_ptr(self : Object) -> Ptr {
  objc2_object_raw_ptr_ffi(self)
}

///|
/// Return the underlying raw Objective-C `id` pointer for any `ObjCObject`.
/// Pair with `defer @Objc2Runtime.keep_alive(obj)` when passing to C/Rust FFI.
pub fn[T : ObjCObject] object_raw_ptr(obj : T) -> Ptr {
  objc2_object_raw_ptr_ffi(obj.as_object())
}

///|
/// Ensure GC keeps `b`'s backing buffer alive until after the enclosing scope.
pub fn keep_alive_bytes(b : Bytes) -> Unit {
  objc2_keep_alive_bytes(b)
}

///|
/// Ensure Perceus/GC keeps `obj` alive at least until this call executes.
/// Pair with `defer @Objc2Runtime.keep_alive(owner)` immediately after
/// extracting an interior raw `Ptr` (`NSData::__bytes`, `MTLBuffer::contents`).
pub fn[T : ObjCObject] keep_alive(obj : T) -> Unit {
  objc2_keep_alive_object(obj.as_object())
}

///|
/// Ensure GC keeps `s`'s backing UTF-16 buffer alive until after the enclosing scope.
pub fn keep_alive_string(s : String) -> Unit {
  objc2_keep_alive_string(s)
}

///|
/// Check whether `obj` is a CoreFoundation boolean (`kCFBooleanTrue` / `kCFBooleanFalse`),
/// distinct from integer `NSNumber` (`@(1)` / `@(0)`).
pub fn is_cfboolean(obj : Object) -> Bool? {
  match objc2_is_cfboolean_ffi(obj) {
    1 => Some(true)
    0 => Some(false)
    _ => None
  }
}

///|
/// Acquire the MoonBit GIL across `f()` and always release it via `defer`
/// (including when `f` raises). Safe for reentrant calls (`objc2_gil_enter`/`exit`).
pub fn[R] with_gil_acquired(f : () -> R raise?) -> R raise? {
  let acq = objc2_gil_enter_ffi()
  defer objc2_gil_exit_ffi(acq)
  f()
}

///|
/// **UNSAFE / DEPRECATED**: Release the MoonBit GIL across `f()` and restore it
/// via `defer`. Running arbitrary MoonBit code (RC updates, allocations,
/// `try`/`catch`) while `objc2_gil` is released violates MoonBit's
/// single-threaded Perceus heap invariant if any foreign thread enters
/// `objc2_gil_enter()`. Blocking C/ObjC calls must instead release the GIL
/// inside their C stub (`OBJC2_GIL_RELEASE_SCOPE` / `emit_gil.mbt`).
#deprecated("Unsafe: executes MoonBit code without objc2_gil; release the GIL inside C stubs instead.")
pub fn[R] with_gil_released(f : () -> R raise?) -> R raise? {
  let tok = objc2_gil_release_ffi()
  defer objc2_gil_restore_ffi(tok)
  f()
}

///|
/// Opaque single-restore token for releasing the MoonBit GIL across callbacks
/// (such as debugger pause/resume hooks). Calling `restore()` multiple times is
/// safe and idempotent.
pub struct GilReleaseToken {
  priv mut tok : Int32
}

///|
/// Construct an inactive `GilReleaseToken` (no-op on `restore()`).
pub fn GilReleaseToken::none() -> GilReleaseToken {
  { tok: 0, }
}

///|
/// Release the MoonBit GIL and return a token whose `restore()` re-acquires it.
pub fn GilReleaseToken::release() -> GilReleaseToken {
  { tok: objc2_gil_release_ffi(), }
}

///|
/// `true` when this token holds an un-restored GIL release state.
pub fn GilReleaseToken::is_active(self : GilReleaseToken) -> Bool {
  self.tok > 0
}

///|
/// Restore the MoonBit GIL if active, clearing the token so repeat calls are no-ops.
pub fn GilReleaseToken::restore(self : GilReleaseToken) -> Unit {
  let t = self.tok
  if t > 0 {
    self.tok = 0
    objc2_gil_restore_ffi(t)
  }
}

///|
#borrow(bytes)
extern "C" fn objc2_nsdata_from_bytes_slice_ffi(
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> NullableObject = "objc2_nsdata_from_bytes_slice"

///|
#borrow(target, bytes)
extern "C" fn objc2_nsmutabledata_append_bytes_slice_ffi(
  target : Object,
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> Unit = "objc2_nsmutabledata_append_bytes_slice"

///|
/// Allocate an `NSData` copying `bytes[offset ..< offset + len]` with no
/// intermediate MoonBit `Bytes` allocation.
pub fn nsdata_from_bytes_slice(
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> Object {
  match adopt_object(objc2_nsdata_from_bytes_slice_ffi(bytes, offset, len)) {
    Some(o) => o
    None => abort("NSData dataWithBytes:length: returned nil")
  }
}

///|
/// Append `bytes[offset ..< offset + len]` directly to an `NSMutableData`
/// with no intermediate MoonBit `Bytes` allocation.
pub fn nsmutabledata_append_bytes_slice(
  target : Object,
  bytes : Bytes,
  offset : Int32,
  len : Int32,
) -> Unit {
  objc2_nsmutabledata_append_bytes_slice_ffi(target, bytes, offset, len)
}

///|
extern "C" fn objc2_is_realtime_thread_ffi() -> Int32 = "objc2_is_realtime_thread"

///|
/// Returns `true` when the current thread has Mach
/// `THREAD_TIME_CONSTRAINT_POLICY` (for example a CoreAudio / AudioUnit
/// real-time render thread). Never enter the MoonBit runtime or acquire the
/// GIL on a real-time thread; set `OBJC2_ABORT_ON_RT_GIL=1` to abort loudly if
/// a callback accidentally enters the GIL from a real-time thread.
pub fn is_realtime_thread() -> Bool {
  objc2_is_realtime_thread_ffi() != 0
}

///|
#borrow(ctx)
extern "C" fn objc2_posix_nserror_ffi(
  errnum : Int32,
  ctx : Bytes,
) -> NullableObject = "objc2_posix_nserror"

///|
/// Construct a `CocoaError::Failed` in `NSPOSIXErrorDomain` for POSIX `errno`
/// `code`, optionally prefixed with `context` in `localizedDescription`.
pub fn CocoaError::posix(
  code : Int32,
  context~ : StringView = "",
) -> CocoaError {
  let ctx = if context.length() == 0 {
    b""
  } else {
    cstring(context.to_owned())
  }
  match adopt_nserror(objc2_posix_nserror_ffi(code, ctx)) {
    Some(e) => Failed(e)
    None => abort("NSError(NSPOSIXErrorDomain) returned nil")
  }
}
