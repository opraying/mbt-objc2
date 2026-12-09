///|
/// - **Overlay**: raii-async
///
/// Apple Grand Central Dispatch (`libdispatch`) bindings for `objc2`.
///
/// On Apple platforms (`OS_OBJECT_USE_OBJC=1`), `dispatch_queue_t` and
/// `dispatch_group_t` are Objective-C `NSObject` instances (`OS_dispatch_queue`,
/// `OS_dispatch_group`) managed by MoonBit GC via `@Objc2Runtime.Object`.

///|
extern "C" fn objc2_dispatch_main_queue_ffi() -> @Objc2Runtime.NullableObject = "objc2_dispatch_main_queue"

///|
extern "C" fn objc2_dispatch_global_queue_ffi(
  qos : Int64,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_global_queue"

///|
#borrow(label)
extern "C" fn objc2_dispatch_queue_create_ffi(
  label : Bytes,
  concurrent : Int32,
  qos : Int64,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_queue_create"

///|
#borrow(queue)
extern "C" fn objc2_dispatch_queue_label_ffi(
  queue : @Objc2Runtime.Object,
) -> Bytes = "objc2_dispatch_queue_label"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_async_block_ffi(
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_async_block"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_sync_block_ffi(
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_sync_block"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_barrier_async_block_ffi(
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_barrier_async_block"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_barrier_sync_block_ffi(
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_barrier_sync_block"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_apply_ffi(
  iterations : Int64,
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_apply"

///|
#borrow(block)
extern "C" fn objc2_dispatch_apply_auto_ffi(
  iterations : Int64,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_apply_auto"

///|
#borrow(queue, block)
extern "C" fn objc2_dispatch_after_ns_block_ffi(
  queue : @Objc2Runtime.Object,
  delay_ns : Int64,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_after_ns_block"

///|
extern "C" fn objc2_dispatch_group_create_ffi() -> @Objc2Runtime.NullableObject = "objc2_dispatch_group_create"

///|
#borrow(group)
extern "C" fn objc2_dispatch_group_enter_ffi(
  group : @Objc2Runtime.Object,
) -> Unit = "objc2_dispatch_group_enter"

///|
#borrow(group)
extern "C" fn objc2_dispatch_group_leave_ffi(
  group : @Objc2Runtime.Object,
) -> Unit = "objc2_dispatch_group_leave"

///|
#borrow(group, queue, block)
extern "C" fn objc2_dispatch_group_async_block_ffi(
  group : @Objc2Runtime.Object,
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_group_async_block"

///|
#borrow(group, queue, block)
extern "C" fn objc2_dispatch_group_notify_block_ffi(
  group : @Objc2Runtime.Object,
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_group_notify_block"

///|
fn dispatch_string_to_utf8(s : String) -> Bytes {
  let buf : Array[Byte] = []
  for ch in s {
    let cp = ch.to_int()
    if cp <= 0x7F {
      buf.push(cp.to_byte())
    } else if cp <= 0x7FF {
      buf.push((0xC0 | (cp >> 6)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else if cp <= 0xFFFF {
      buf.push((0xE0 | (cp >> 12)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else {
      buf.push((0xF0 | (cp >> 18)).to_byte())
      buf.push((0x80 | ((cp >> 12) & 0x3F)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    }
  }
  Bytes::from_array(buf[:])
}

///|
fn dispatch_utf8_to_string(bytes : Bytes) -> String {
  if bytes.length() == 0 {
    ""
  } else {
    @Objc2Runtime.nsstring_to_string(@Objc2Runtime.nsstring_from_utf8(bytes))
  }
}

///|
/// Quality-of-service (`qos_class_t`) tiers for Grand Central Dispatch queues.
pub(all) enum DispatchQoS {
  UserInteractive
  UserInitiated
  Default
  Utility
  Background
}

///|
fn DispatchQoS::to_code(self : DispatchQoS) -> Int64 {
  match self {
    UserInteractive => 0L
    UserInitiated => 1L
    Default => 2L
    Utility => 3L
    Background => 4L
  }
}

///|
pub impl Eq for DispatchQoS with fn equal(self, other) {
  self.to_code() == other.to_code()
}

///|
pub extend DispatchQoS with Eq::{equal, not_equal}

///|
pub impl Show for DispatchQoS with fn output(self, logger) {
  let name = match self {
    UserInteractive => "UserInteractive"
    UserInitiated => "UserInitiated"
    Default => "Default"
    Utility => "Utility"
    Background => "Background"
  }
  logger.write_string(name)
}

///|
pub extend DispatchQoS with Show::{output, to_string}

///|
/// Grand Central Dispatch queue (`dispatch_queue_t` / `OS_dispatch_queue`).
pub struct DispatchQueue(@Objc2Runtime.Object)

///|
pub impl @Objc2Runtime.ObjCObject for DispatchQueue with fn as_object(self) {
  self.0
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchQueue with fn from_object(obj) {
  DispatchQueue(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchQueue with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_queue"))
}

///|
pub extend DispatchQueue with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchQueue with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.0, other.0)
}

///|
pub extend DispatchQueue with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchQueue with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.0))
}

///|
pub extend DispatchQueue with Hash::{hash_combine, hash}

///|
pub impl Show for DispatchQueue with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.0))
}

///|
pub extend DispatchQueue with Show::{output, to_string}

///|
/// Adopt a `+1` (or autoreleased) `dispatch_queue_t` wrapper; `None` for NULL.
/// Generated bindings return `dispatch_queue_t` through this.
pub fn DispatchQueue::adopt(p : @Objc2Runtime.NullableObject) -> DispatchQueue? {
  @Objc2Runtime.adopt_object(p).map(fn(obj) { DispatchQueue(obj) })
}

///|
/// Return the serial main dispatch queue (`dispatch_get_main_queue()`).
pub fn DispatchQueue::main() -> DispatchQueue {
  match @Objc2Runtime.adopt_object(objc2_dispatch_main_queue_ffi()) {
    Some(o) => DispatchQueue(o)
    None => abort("dispatch_get_main_queue returned nil")
  }
}

///|
/// Return a system global concurrent queue for `qos` (`dispatch_get_global_queue`).
pub fn DispatchQueue::global(qos~ : DispatchQoS = Default) -> DispatchQueue {
  match
    @Objc2Runtime.adopt_object(objc2_dispatch_global_queue_ffi(qos.to_code())) {
    Some(o) => DispatchQueue(o)
    None => abort("dispatch_get_global_queue returned nil")
  }
}

///|
/// Create a new serial dispatch queue with `label` and `qos`.
pub fn DispatchQueue::serial(
  label : String,
  qos~ : DispatchQoS = Default,
) -> DispatchQueue {
  let raw = objc2_dispatch_queue_create_ffi(
    dispatch_string_to_utf8(label),
    0,
    qos.to_code(),
  )
  match @Objc2Runtime.adopt_object(raw) {
    Some(o) => DispatchQueue(o)
    None => abort("dispatch_queue_create(serial) returned nil")
  }
}

///|
/// Create a new concurrent dispatch queue with `label` and `qos`.
pub fn DispatchQueue::concurrent(
  label : String,
  qos~ : DispatchQoS = Default,
) -> DispatchQueue {
  let raw = objc2_dispatch_queue_create_ffi(
    dispatch_string_to_utf8(label),
    1,
    qos.to_code(),
  )
  match @Objc2Runtime.adopt_object(raw) {
    Some(o) => DispatchQueue(o)
    None => abort("dispatch_queue_create(concurrent) returned nil")
  }
}

///|
/// Return the queue's UTF-8 label (`dispatch_queue_get_label`).
pub fn DispatchQueue::label(self : DispatchQueue) -> String {
  dispatch_utf8_to_string(objc2_dispatch_queue_label_ffi(self.0))
}

///|
/// Enqueue `block` asynchronously on `self` (`dispatch_async`).
pub fn DispatchQueue::async_block(
  self : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_async_block_ffi(self.0, block)
}

///|
/// Execute `block` synchronously on `self` (`dispatch_sync`).
pub fn DispatchQueue::sync_block(
  self : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_sync_block_ffi(self.0, block)
}

///|
/// Execute `f()` synchronously on `self` and return its result, propagating
/// any error raised inside `f()`.
pub fn[R] DispatchQueue::sync(
  self : DispatchQueue,
  f : () -> R raise?,
) -> R raise? {
  let out = Ref(None)
  match
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        out.val = Some(
          try f() catch {
            e => Err(e)
          } noraise {
            v => Ok(v)
          },
        )
      })
    }) {
    Some(b) => self.sync_block(b)
    None => abort("DispatchQueue::sync: failed to allocate block")
  }
  match out.val {
    Some(Ok(v)) => v
    Some(Err(err)) => raise err
    None => abort("DispatchQueue::sync: block did not execute")
  }
}

///|
/// Enqueue a barrier `block` asynchronously on `self` (`dispatch_barrier_async`).
pub fn DispatchQueue::barrier_async_block(
  self : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_barrier_async_block_ffi(self.0, block)
}

///|
/// Schedule `block` on `self` after `delay_ns` nanoseconds (`dispatch_after`).
pub fn DispatchQueue::after_ns_block(
  self : DispatchQueue,
  delay_ns : Int64,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_after_ns_block_ffi(self.0, delay_ns, block)
}

///|
/// Enqueue MoonBit closure `f` onto `DispatchQueue::main()` via `block_main_void`.
pub fn DispatchQueue::async_main(f : () -> Unit) -> Unit {
  match @Objc2Runtime.block_main_void(f) {
    Some(b) => DispatchQueue::main().async_block(b)
    None => ()
  }
}

///|
/// Schedule MoonBit closure `f` onto `DispatchQueue::main()` after `ms` milliseconds.
pub fn DispatchQueue::after_ms_main(ms : Int64, f : () -> Unit) -> Unit {
  let ns = if ms <= 0L { 0L } else { ms * 1_000_000L }
  match @Objc2Runtime.block_main_void(f) {
    Some(b) => DispatchQueue::main().after_ns_block(ns, b)
    None => ()
  }
}

///|
/// Suspend the current coroutine until `ms` milliseconds have elapsed on `self`.
pub async fn DispatchQueue::after_ms_async(
  self : DispatchQueue,
  ms : Int64,
) -> Unit {
  let ns = if ms <= 0L { 0L } else { ms * 1_000_000L }
  let box = @Objc2Runtime.AsyncBox::new()
  self.after_ns_block(ns, box.block_void())
  box.wait_void()
}

///|
/// Submit an asynchronous barrier on `self` and suspend until all prior work finishes.
pub async fn DispatchQueue::barrier_async(self : DispatchQueue) -> Unit {
  let box = @Objc2Runtime.AsyncBox::new()
  self.barrier_async_block(box.block_void())
  box.wait_void()
}

///|
/// Execute a barrier `block` synchronously on `self` (`dispatch_barrier_sync`).
pub fn DispatchQueue::barrier_sync_block(
  self : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_barrier_sync_block_ffi(self.0, block)
}

///|
fn DispatchQueue::is_main_queue(self : DispatchQueue) -> Bool {
  self.0.raw_ptr() == DispatchQueue::main().0.raw_ptr()
}

///|
/// Run `create` (which builds the Block(s) `self` will call) with the
/// matching thread affinity: `MainOnly` for `DispatchQueue::main()`,
/// explicitly `AnyThread` (`@Objc2Runtime.with_any_thread_block`) for every
/// other queue. A MainOnly void Block invoked on a GCD worker hops back to the
/// main queue, which deadlocks any caller that blocks the main thread waiting
/// for it (semaphore, group wait, dispatch_apply) and silently defers the side
/// effects otherwise. Use it for any API that takes a queue plus a callback.
pub fn[T] DispatchQueue::with_block_affinity(
  self : DispatchQueue,
  create : () -> T,
) -> T {
  if self.is_main_queue() {
    create()
  } else {
    @Objc2Runtime.with_any_thread_block(create)
  }
}

///|
/// Enqueue MoonBit closure `f` asynchronously on `self` (`dispatch_async`).
/// Blocks targeting `DispatchQueue::main()` stay `MainOnly` (0 GIL sources);
/// blocks targeting background queues are marked `AnyThread`.
pub fn DispatchQueue::exec_async(self : DispatchQueue, f : () -> Unit) -> Unit {
  let blk = if self.is_main_queue() {
    @Objc2Runtime.block_main_void(f)
  } else {
    @Objc2Runtime.with_any_thread_block(fn() { @Objc2Runtime.block_void(f) })
  }
  match blk {
    Some(b) => self.async_block(b)
    None => ()
  }
}

///|
/// Schedule MoonBit closure `f` on `self` after `ms` milliseconds (`dispatch_after`).
pub fn DispatchQueue::exec_after_ms(
  self : DispatchQueue,
  ms : Int64,
  f : () -> Unit,
) -> Unit {
  let ns = if ms <= 0L { 0L } else { ms * 1_000_000L }
  let blk = if self.is_main_queue() {
    @Objc2Runtime.block_main_void(f)
  } else {
    @Objc2Runtime.with_any_thread_block(fn() { @Objc2Runtime.block_void(f) })
  }
  match blk {
    Some(b) => self.after_ns_block(ns, b)
    None => ()
  }
}

///|
/// Enqueue a barrier closure `f` asynchronously on `self` (`dispatch_barrier_async`).
pub fn DispatchQueue::exec_barrier_async(
  self : DispatchQueue,
  f : () -> Unit,
) -> Unit {
  let blk = if self.is_main_queue() {
    @Objc2Runtime.block_main_void(f)
  } else {
    @Objc2Runtime.with_any_thread_block(fn() { @Objc2Runtime.block_void(f) })
  }
  match blk {
    Some(b) => self.barrier_async_block(b)
    None => ()
  }
}

///|
/// Enqueue MoonBit closure `f` asynchronously on `DispatchQueue::global(qos~)`
/// with explicit `AnyThread` affinity (runs MoonBit on a background GCD thread
/// and acquires `objc2_gil`). Prefer pure-C workers + `MainLoopWaker` for
/// latency-sensitive paths.
pub fn DispatchQueue::async_global_any_thread(
  qos~ : DispatchQoS = Default,
  f : () -> Unit,
) -> Unit {
  DispatchQueue::global(qos~).exec_async(f)
}

///|
/// Enqueue MoonBit closure `f` asynchronously on `DispatchQueue::global(qos~)`.
#deprecated("Use DispatchQueue::async_global_any_thread or pure-C workers")
pub fn DispatchQueue::async_global(
  qos~ : DispatchQoS = Default,
  f : () -> Unit,
) -> Unit {
  DispatchQueue::async_global_any_thread(qos~, f)
}

///|
/// Enqueue MoonBit closure `f` asynchronously on the `Background` global queue.
pub fn DispatchQueue::async_background(f : () -> Unit) -> Unit {
  DispatchQueue::global(qos=Background).exec_async(f)
}

///|
fn[T] DispatchQueue::exec_sync_with_runner(
  name : String,
  run : (@Objc2Runtime.Block) -> Unit,
  f : () -> T raise?,
) -> T raise? {
  let out = Ref(None)
  match
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        out.val = Some(
          try f() catch {
            e => Err(e)
          } noraise {
            v => Ok(v)
          },
        )
      })
    }) {
    Some(b) => run(b)
    None => abort("\{name}: failed to allocate Block")
  }
  match out.val {
    Some(Ok(v)) => v
    Some(Err(e)) => raise e
    None => abort("\{name}: block did not execute")
  }
}

///|
/// Execute `f` synchronously on `self` (`dispatch_sync`) and return its result,
/// propagating any error raised inside `f()`.
pub fn[T] DispatchQueue::exec_sync(
  self : DispatchQueue,
  f : () -> T raise?,
) -> T raise? {
  DispatchQueue::exec_sync_with_runner(
    "DispatchQueue::exec_sync",
    fn(b) { self.sync_block(b) },
    f,
  )
}

///|
/// Execute raising closure `f` synchronously on `self` (`dispatch_sync`) and
/// propagate any raised error to the caller.
pub fn[T, E : Error] DispatchQueue::exec_sync_try(
  self : DispatchQueue,
  f : () -> T raise E,
) -> T raise E {
  self.exec_sync(f)
}

///|
/// Execute `f` synchronously as a barrier on `self` (`dispatch_barrier_sync`)
/// and return its result, propagating any error raised inside `f()`.
pub fn[T] DispatchQueue::exec_barrier_sync(
  self : DispatchQueue,
  f : () -> T raise?,
) -> T raise? {
  DispatchQueue::exec_sync_with_runner(
    "DispatchQueue::exec_barrier_sync",
    fn(b) { self.barrier_sync_block(b) },
    f,
  )
}

///|
/// Submit `f` onto `self` asynchronously and suspend the current coroutine until
/// `f()` completes, returning its typed value.
pub async fn[T] DispatchQueue::submit_async(
  self : DispatchQueue,
  f : () -> T,
) -> T {
  let box = @Objc2Runtime.AsyncBox::new()
  let done = box.block_void()
  let out : Ref[T?] = { val: None, }
  match
    self.with_block_affinity(fn() {
      @Objc2Runtime.block_void(fn() {
        out.val = Some(f())
        @Objc2Runtime.block_call_void(done)
      })
    }) {
    Some(b) => self.async_block(b)
    None => abort("DispatchQueue::submit_async: failed to allocate Block")
  }
  box.wait_void()
  match out.val {
    Some(v) => v
    None => abort("DispatchQueue::submit_async: block did not execute")
  }
}

///|
fn apply_with_runner(
  iterations : Int32,
  run : (@Objc2Runtime.Block) -> Unit,
  f : (Int32) -> Unit raise?,
) -> Unit raise? {
  if iterations <= 0 {
    return
  }
  let err = Ref(None)
  // dispatch_apply runs iterations concurrently on GCD workers and returns
  // only after all of them: the Block must be AnyThread (a MainOnly void
  // Block would hop each worker iteration to the main queue and return early).
  match
    @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_i64(fn(idx) {
        f(idx.to_int()) catch {
          e => if err.val is None { err.val = Some(e) }
        }
      })
    }) {
    Some(b) => run(b)
    None => ()
  }
  if err.val is Some(e) {
    raise e
  }
}

///|
/// Execute `f(index)` across `0..<iterations` on `self` (`dispatch_apply`),
/// waiting until all iterations complete and propagating any raised error.
pub fn DispatchQueue::apply(
  self : DispatchQueue,
  iterations : Int32,
  f : (Int32) -> Unit raise?,
) -> Unit raise? {
  apply_with_runner(
    iterations,
    fn(b) { objc2_dispatch_apply_ffi(iterations.to_int64(), self.0, b) },
    f,
  )
}

///|
/// Execute `f(index)` across `0..<iterations` on `DISPATCH_APPLY_AUTO`,
/// letting GCD choose optimal thread concurrency for the current system and
/// propagating any raised error.
pub fn DispatchQueue::apply_auto(
  iterations : Int32,
  f : (Int32) -> Unit raise?,
) -> Unit raise? {
  apply_with_runner(
    iterations,
    fn(b) { objc2_dispatch_apply_auto_ffi(iterations.to_int64(), b) },
    f,
  )
}

///|
/// Apply `f` over `items` via `dispatch_apply` on `self`, returning results in
/// exact input order and propagating any raised error.
pub fn[T, U] DispatchQueue::map_batch(
  self : DispatchQueue,
  items : Array[T],
  f : (T) -> U raise?,
) -> Array[U] raise? {
  let n = items.length()
  if n == 0 {
    return []
  }
  let slots : FixedArray[U?] = FixedArray::make(n, None)
  self.apply(n, i => slots[i] = Some(f(items[i])))
  let out : Array[U] = Array(capacity=n)
  for i in 0..<n {
    match slots[i] {
      Some(v) => out.push(v)
      None => abort("DispatchQueue::map_batch: missing slot")
    }
  }
  out
}

///|
/// Execute `f` on the main thread and return its typed result, propagating any
/// raised error.
///
/// Calls `f()` inline when already on the main thread (avoiding a
/// `dispatch_sync(dispatch_get_main_queue())` deadlock), and dispatches via
/// `DispatchQueue::main().exec_sync` when called from a worker thread.
pub fn[T] DispatchQueue::sync_main(f : () -> T raise?) -> T raise? {
  if @Objc2Runtime.is_main_thread() {
    f()
  } else {
    DispatchQueue::main().exec_sync(f)
  }
}

///|
/// Execute raising closure `f` on the main thread and propagate any raised
/// error to the caller, safely avoiding deadlock when already on main.
pub fn[T, E : Error] DispatchQueue::sync_main_try(
  f : () -> T raise E,
) -> T raise E {
  DispatchQueue::sync_main(f)
}

///|
/// Execute `f` synchronously on `DispatchQueue::global(qos~)` and return its
/// typed result, propagating any raised error.
pub fn[T] DispatchQueue::exec_sync_global(
  qos~ : DispatchQoS = Default,
  f : () -> T raise?,
) -> T raise? {
  DispatchQueue::global(qos~).exec_sync(f)
}

///|
/// Execute raising closure `f` synchronously as a barrier on `self`
/// (`dispatch_barrier_sync`) and propagate any raised error.
pub fn[T, E : Error] DispatchQueue::exec_barrier_sync_try(
  self : DispatchQueue,
  f : () -> T raise E,
) -> T raise E {
  self.exec_barrier_sync(f)
}

///|
/// Grand Central Dispatch group (`dispatch_group_t` / `OS_dispatch_group`).
pub struct DispatchGroup(@Objc2Runtime.Object)

///|
pub impl @Objc2Runtime.ObjCObject for DispatchGroup with fn as_object(self) {
  self.0
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchGroup with fn from_object(obj) {
  DispatchGroup(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchGroup with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_group"))
}

///|
pub extend DispatchGroup with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchGroup with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.0, other.0)
}

///|
pub extend DispatchGroup with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchGroup with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.0))
}

///|
pub extend DispatchGroup with Hash::{hash_combine, hash}

///|
pub impl Show for DispatchGroup with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.0))
}

///|
pub extend DispatchGroup with Show::{output, to_string}

///|
/// Adopt a `dispatch_group_t` wrapper; `None` for NULL.
pub fn DispatchGroup::adopt(p : @Objc2Runtime.NullableObject) -> DispatchGroup? {
  @Objc2Runtime.adopt_object(p).map(fn(obj) { DispatchGroup(obj) })
}

///|
/// Create a new dispatch group (`dispatch_group_create`).
pub fn DispatchGroup::new() -> DispatchGroup {
  match @Objc2Runtime.adopt_object(objc2_dispatch_group_create_ffi()) {
    Some(o) => DispatchGroup(o)
    None => abort("dispatch_group_create returned nil")
  }
}

///|
/// Manually indicate a block has entered the group (`dispatch_group_enter`).
pub fn DispatchGroup::enter(self : DispatchGroup) -> Unit {
  objc2_dispatch_group_enter_ffi(self.0)
}

///|
/// Manually indicate a block in the group has completed (`dispatch_group_leave`).
pub fn DispatchGroup::leave(self : DispatchGroup) -> Unit {
  objc2_dispatch_group_leave_ffi(self.0)
}

///|
/// Submit `block` to `queue` and associate it with `self` (`dispatch_group_async`).
pub fn DispatchGroup::async_block(
  self : DispatchGroup,
  queue : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_group_async_block_ffi(self.0, queue.0, block)
}

///|
/// Schedule `block` on `queue` when all work in `self` has completed (`dispatch_group_notify`).
pub fn DispatchGroup::notify_block(
  self : DispatchGroup,
  queue : DispatchQueue,
  block : @Objc2Runtime.Block,
) -> Unit {
  objc2_dispatch_group_notify_block_ffi(self.0, queue.0, block)
}

///|
/// Suspend the current coroutine until all work associated with `self` completes.
pub async fn DispatchGroup::wait_async(
  self : DispatchGroup,
  queue~ : DispatchQueue = DispatchQueue::global(),
) -> Unit {
  let box = @Objc2Runtime.AsyncBox::new()
  self.notify_block(queue, box.block_void())
  box.wait_void()
}

///|
/// Submit MoonBit closure `f` to `queue` associated with `self` (`dispatch_group_async`).
pub fn DispatchGroup::exec_async(
  self : DispatchGroup,
  queue : DispatchQueue,
  f : () -> Unit,
) -> Unit {
  match queue.with_block_affinity(fn() { @Objc2Runtime.block_void(f) }) {
    Some(b) => self.async_block(queue, b)
    None => ()
  }
}

///|
/// Schedule MoonBit closure `f` on `queue` when all work in `self` finishes
/// (`dispatch_group_notify`).
pub fn DispatchGroup::notify(
  self : DispatchGroup,
  queue : DispatchQueue,
  f : () -> Unit,
) -> Unit {
  match queue.with_block_affinity(fn() { @Objc2Runtime.block_void(f) }) {
    Some(b) => self.notify_block(queue, b)
    None => ()
  }
}
