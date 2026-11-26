///|
/// - **Overlay**: raii-async
///
/// Counting semaphore (`dispatch_semaphore_t` / `OS_dispatch_semaphore`).
/// `wait` / `wait_ms` block the calling thread with the MoonBit lock
/// released, so a handler on another queue can `signal` meanwhile.
pub struct DispatchSemaphore(@Objc2Runtime.Object)

///|
extern "C" fn objc2_dispatch_semaphore_create_ffi(
  value : Int64,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_semaphore_create"

///|
#borrow(sem)
extern "C" fn objc2_dispatch_semaphore_signal_ffi(
  sem : @Objc2Runtime.Object,
) -> Int64 = "objc2_dispatch_semaphore_signal"

///|
#borrow(sem)
extern "C" fn objc2_dispatch_semaphore_wait_ffi(
  sem : @Objc2Runtime.Object,
  timeout_ns : Int64,
) -> Int64 = "objc2_dispatch_semaphore_wait"

///|
pub impl @Objc2Runtime.ObjCObject for DispatchSemaphore with fn as_object(self) {
  self.0
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchSemaphore with fn from_object(obj) {
  DispatchSemaphore(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchSemaphore with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_semaphore"))
}

///|
pub extend DispatchSemaphore with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchSemaphore with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.0, other.0)
}

///|
pub extend DispatchSemaphore with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchSemaphore with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.0))
}

///|
pub extend DispatchSemaphore with Hash::{hash_combine, hash}

///|
pub impl Show for DispatchSemaphore with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.0))
}

///|
pub extend DispatchSemaphore with Show::{output, to_string}

///|
/// Adopt a `dispatch_semaphore_t`; `None` for NULL.
pub fn DispatchSemaphore::adopt(
  p : @Objc2Runtime.NullableObject,
) -> DispatchSemaphore? {
  @Objc2Runtime.adopt_object(p).map(fn(obj) { DispatchSemaphore(obj) })
}

///|
/// `dispatch_semaphore_create(value)`. `value` must be `>= 0` (libdispatch
/// returns NULL otherwise, which aborts here). Do not drop a semaphore while
/// its count is below the initial `value`: libdispatch traps on that.
pub fn DispatchSemaphore::new(value~ : Int64 = 0L) -> DispatchSemaphore {
  match @Objc2Runtime.adopt_object(objc2_dispatch_semaphore_create_ffi(value)) {
    Some(obj) => DispatchSemaphore(obj)
    None => abort("dispatch_semaphore_create(\{value}) returned NULL")
  }
}

///|
/// Increment the count (`dispatch_semaphore_signal`); `true` when a
/// waiting thread was woken.
pub fn DispatchSemaphore::signal(self : DispatchSemaphore) -> Bool {
  objc2_dispatch_semaphore_signal_ffi(self.0) != 0L
}

///|
/// Decrement the count, blocking until it is positive
/// (`DISPATCH_TIME_FOREVER`).
pub fn DispatchSemaphore::wait(self : DispatchSemaphore) -> Unit {
  ignore(objc2_dispatch_semaphore_wait_ffi(self.0, -1L))
}

///|
/// `wait` for at most `ms` milliseconds: `true` when the semaphore was
/// acquired, `false` on timeout (the count is then unchanged).
pub fn DispatchSemaphore::wait_ms(self : DispatchSemaphore, ms : Int64) -> Bool {
  let ns = if ms <= 0L { 0L } else { ms * 1_000_000L }
  objc2_dispatch_semaphore_wait_ffi(self.0, ns) == 0L
}
