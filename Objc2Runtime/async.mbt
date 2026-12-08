///|
extern "C" fn objc2_is_main_thread_ffi() -> Int32 = "objc2_is_main_thread"

///|
extern "C" fn objc2_cfrunloop_driver_init_ffi() -> Int32 = "objc2_cfrunloop_driver_init"

///|
extern "C" fn objc2_cfrunloop_driver_destroy_ffi() -> Unit = "objc2_cfrunloop_driver_destroy"

///|
extern "C" fn objc2_cfrunloop_driver_wakeup_ffi() -> Unit = "objc2_cfrunloop_driver_wakeup"

///|
extern "C" fn objc2_cfrunloop_driver_poll_ffi(timeout_ms : Int32) -> Unit = "objc2_cfrunloop_driver_poll"

///|
/// Returns `true` when executing on the process main thread (`pthread_main_np() != 0`).
pub fn is_main_thread() -> Bool {
  objc2_is_main_thread_ffi() != (0 : Int32)
}

///|
/// Pump `CFRunLoopGetMain()` in `kCFRunLoopDefaultMode` for at most `timeout_ms` milliseconds
/// and drain any deferred background MoonBit decrefs.
pub fn pump_main_run_loop_ms(timeout_ms : Int32) -> Unit {
  objc2_cfrunloop_driver_poll_ffi(timeout_ms)
}

///|
/// `@external_loop_integration.ExternalEventLoop` adapter driving Apple's main `CFRunLoop`
/// (`NSRunLoop.mainRunLoop`) on the main thread while `@async` polls kqueue on a waiter thread.
pub struct CFRunLoopDriver {
  priv _unit : Unit
}

///|
/// Driver for `@async` programs whose main thread must keep running the
/// main `CFRunLoop` (AppKit / UIKit, main-queue Blocks).
pub fn CFRunLoopDriver::new() -> CFRunLoopDriver {
  { _unit: (), }
}

///|
pub impl @external_loop_integration.ExternalEventLoop for CFRunLoopDriver with fn poll(
  _self,
  timeout?,
) {
  let ms : Int32 = match timeout {
    Some(t) => t
    None => -1
  }
  objc2_cfrunloop_driver_poll_ffi(ms)
}

///|
pub impl @external_loop_integration.ExternalEventLoop for CFRunLoopDriver with fn get_wakeup_callback_for_foreign_thread(
  _self,
) {
  fn() { objc2_cfrunloop_driver_wakeup_ffi() }
}

///|
pub impl @external_loop_integration.ExternalEventLoop for CFRunLoopDriver with fn terminate(
  _self,
) {
  objc2_cfrunloop_driver_destroy_ffi()
}

///|
pub extend CFRunLoopDriver with @external_loop_integration.ExternalEventLoop::{
  poll,
  get_wakeup_callback_for_foreign_thread,
  terminate,
}

///|
/// Install `CFRunLoopDriver` as `@async`'s external event loop before starting the async runtime.
pub fn install_cfrunloop_driver() -> Unit {
  if objc2_cfrunloop_driver_init_ffi() == (0 : Int32) {
    @async.set_external_event_loop(CFRunLoopDriver::new())
  }
}

///|
/// Run a MoonBit `async` entry point on `@async`'s native event loop, automatically integrating
/// Apple's main `CFRunLoop` / `dispatch_get_main_queue()` when invoked on the main thread.
/// Downstream packages can call this without importing experimental `@async` packages directly.
pub fn run_async(main : async () -> Unit) -> Unit {
  if is_main_thread() {
    install_cfrunloop_driver()
  }
  @async.run_async_main(main)
}

///|
/// Run a MoonBit `async` entry point integrated with Apple's main `CFRunLoop` / `dispatch_get_main_queue()`.
pub fn run_async_with_runloop(main : async () -> Unit) -> Unit {
  install_cfrunloop_driver()
  @async.run_async_main(main)
}

///|
/// Suspend the current coroutine for `ms` milliseconds.
pub async fn sleep_ms(ms : Int32) -> Unit noraise {
  @async.sleep(ms)
}

///|
/// Yield execution of the current coroutine to other ready tasks.
pub async fn yield_now() -> Unit noraise {
  @async.pause()
}

///|
/// Run `f` with a timeout of `ms` milliseconds, returning `None` if cancelled by timeout.
/// Prefer `with_timeout` around generated `*_async` companions.
pub async fn[X] with_timeout_ms(ms : Int32, f : async () -> X) -> X? {
  @async.with_timeout_opt(ms, f)
}

///|
extern "C" fn objc2_timeout_nserror(ms : Int32) -> NullableObject = "objc2_timeout_nserror"

///|
/// Bound a wait whose completion may never fire (a `*_async` companion,
/// `AsyncBox::wait_*`, `AsyncStream::next_*`): after `ms` milliseconds the
/// awaiting coroutine is cancelled, which also `-cancel`s the operation a
/// companion started (`AsyncBox::cancel_with`: `NSURLSessionTask`,
/// `NSProgress`, `NSOperation`), and `CocoaError::Failed` is raised with
/// `NSPOSIXErrorDomain` / `ETIMEDOUT` (`CocoaError::is_timeout`). Errors
/// `f` raises pass through unchanged, so a companion composes directly:
///
/// ```moonbit nocheck
/// let (data, response) = @Objc2Runtime.with_timeout(5000, () => {
///   session.data_task_with_url_async(url)
/// })
/// ```
pub async fn[X] with_timeout(
  ms : Int32,
  f : async () -> X raise CocoaError,
) -> X raise CocoaError {
  let r = @async.with_timeout_opt(ms, () => f()) catch {
    e =>
      match CocoaError::from_error(e) {
        Some(c) => raise c
        None => abort("with_timeout: unexpected error \{e}")
      }
  }
  match r {
    Some(x) => x
    None => raise Failed(adopt_nserror(objc2_timeout_nserror(ms)).unwrap())
  }
}

///|
/// `true` for the error `with_timeout` raises (`NSPOSIXErrorDomain` /
/// `ETIMEDOUT`).
pub fn CocoaError::is_timeout(self : CocoaError) -> Bool {
  self is Failed(_) &&
  self.code() == 60L &&
  self.domain() == "NSPOSIXErrorDomain"
}

///|
/// Run all async tasks concurrently (optionally bounded by `max_concurrent`) and collect results in order.
pub async fn[X] all_async(
  tasks : ArrayView[async () -> X],
  max_concurrent? : Int32,
) -> Array[X] {
  match max_concurrent {
    None => @async.all(tasks)
    Some(limit) => {
      let eff = if limit < 1 { 1 } else { limit }
      let sem = @async.Semaphore(eff)
      let results : Array[X?] = Array::make(tasks.length(), None)
      @async.with_task_group(fn(tg) {
        for i in 0..<tasks.length() {
          let task = tasks[i]
          tg.spawn_bg(async fn() {
            sem.acquire()
            defer sem.release()
            results[i] = Some(task())
          })
        }
      })
      results.map(fn(r) {
        match r {
          Some(v) => v
          None => abort("all_async: incomplete task result")
        }
      })
    }
  }
}

///|
/// Run async tasks concurrently and return the first successful result, cancelling remaining tasks.
pub async fn[X] any_async(
  tasks : ArrayView[async () -> X],
  max_concurrent? : Int32,
  allow_failure~ : Bool = false,
) -> X {
  match max_concurrent {
    None => @async.any(tasks, allow_failure~)
    Some(limit) => {
      let eff = if limit < 1 { 1 } else { limit }
      let sem = @async.Semaphore(eff)
      let wrapped : Array[async () -> X] = Array::makei(tasks.length(), fn(i) {
        let t = tasks[i]
        async fn() {
          sem.acquire()
          defer sem.release()
          t()
        }
      })
      @async.any(wrapped[:], allow_failure~)
    }
  }
}

///|
#borrow(blk)
extern "C" fn objc2_dispatch_main_block_ffi(blk : Block) -> Unit = "objc2_dispatch_main_block"

///|
/// Schedule `f` asynchronously on `dispatch_get_main_queue()`. Safe from any thread; non-blocking.
pub fn dispatch_main(f : () -> Unit) -> Unit {
  match block_void(f) {
    Some(blk) => objc2_dispatch_main_block_ffi(blk)
    None => ()
  }
}

///|
/// Bounded or unbounded cooperative MPMC async queue backed by `moonbitlang/core/async`.
pub struct AsyncQueue[X] {
  priv inner : @async.Queue[X]
}

///|
pub fn[X] AsyncQueue::unbounded() -> AsyncQueue[X] {
  { inner: @async.Queue(kind=Unbounded), }
}

///|
pub fn[X] AsyncQueue::bounded(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=Blocking(capacity)), }
}

///|
pub fn[X] AsyncQueue::discard_oldest(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=DiscardOldest(capacity)), }
}

///|
pub fn[X] AsyncQueue::discard_latest(capacity : Int32) -> AsyncQueue[X] {
  { inner: @async.Queue(kind=DiscardLatest(capacity)), }
}

///|
pub async fn[X] AsyncQueue::put(self : AsyncQueue[X], item : X) -> Unit {
  self.inner.put(item)
}

///|
pub fn[X] AsyncQueue::try_put(self : AsyncQueue[X], item : X) -> Bool raise {
  self.inner.try_put(item)
}

///|
pub async fn[X] AsyncQueue::get(self : AsyncQueue[X]) -> X {
  self.inner.get()
}

///|
pub fn[X] AsyncQueue::try_get(self : AsyncQueue[X]) -> X? raise {
  self.inner.try_get()
}

///|
pub fn[X] AsyncQueue::close(
  self : AsyncQueue[X],
  clear~ : Bool = false,
) -> Unit {
  self.inner.close(clear~)
}

///|
/// Handle to a task spawned in an `AsyncScope`.
pub struct AsyncTask[X] {
  priv inner : @async.Task[X]
}

///|
pub async fn[X] AsyncTask::wait(self : AsyncTask[X]) -> X {
  self.inner.wait()
}

///|
pub fn[X] AsyncTask::try_wait(self : AsyncTask[X]) -> X? raise {
  self.inner.try_wait()
}

///|
pub fn[X] AsyncTask::cancel(self : AsyncTask[X]) -> Unit {
  self.inner.cancel()
}

///|
/// Structured-concurrency task scope wrapping `@async.TaskGroup`.
pub struct AsyncScope {
  priv inner : @async.TaskGroup
}

///|
#callsite(autofill(loc))
pub fn[X] AsyncScope::spawn(
  self : AsyncScope,
  f : async () -> X,
  no_wait~ : Bool = false,
  allow_failure~ : Bool = false,
  loc~ : SourceLoc,
) -> AsyncTask[X] {
  { inner: self.inner.spawn(f, no_wait~, allow_failure~, loc~), }
}

///|
#callsite(autofill(loc))
pub fn AsyncScope::spawn_bg(
  self : AsyncScope,
  f : async () -> Unit,
  no_wait~ : Bool = true,
  allow_failure~ : Bool = false,
  loc~ : SourceLoc,
) -> Unit {
  self.inner.spawn_bg(f, no_wait~, allow_failure~, loc~)
}

///|
pub fn AsyncScope::add_defer(
  self : AsyncScope,
  f : async () -> Unit nocancel,
) -> Unit {
  self.inner.add_defer(f)
}

///|
pub async fn AsyncScope::return_immediately(self : AsyncScope) -> Unit noraise {
  self.inner.return_immediately()
}

///|
/// Execute `f` inside a structured `AsyncScope`, waiting for child tasks before returning.
pub async fn with_async_scope(f : async (AsyncScope) -> Unit) -> Unit {
  @async.with_task_group(async fn(tg) { f({ inner: tg, }) })
}

///|
/// Main-queue hopping `void (^)(void)`. If invoked on a background pthread, C hops onto
/// `dispatch_get_main_queue()` before touching MoonBit closures or RC.
#borrow(closure)
extern "C" fn objc2_block_main_void(
  invoke : FuncRef[(() -> Unit) -> Unit],
  closure : () -> Unit,
) -> NullableObject = "objc2_block_main_void"

///|
#borrow(closure)
extern "C" fn objc2_block_main_bool(
  invoke : FuncRef[((Bool) -> Unit, Int32) -> Unit],
  closure : (Bool) -> Unit,
) -> NullableObject = "objc2_block_main_bool"

///|
#borrow(closure)
extern "C" fn objc2_block_main_i64(
  invoke : FuncRef[((Int64) -> Unit, Int64) -> Unit],
  closure : (Int64) -> Unit,
) -> NullableObject = "objc2_block_main_i64"

///|
#borrow(closure)
extern "C" fn objc2_block_main_id(
  invoke : FuncRef[((Object?) -> Unit, NullableObject) -> Unit],
  closure : (Object?) -> Unit,
) -> NullableObject = "objc2_block_main_id"

///|
#borrow(closure)
extern "C" fn objc2_block_main_id_id(
  invoke : FuncRef[
    ((Object?, Object?) -> Unit, NullableObject, NullableObject) -> Unit,
  ],
  closure : (Object?, Object?) -> Unit,
) -> NullableObject = "objc2_block_main_id_id"

///|
#borrow(closure)
extern "C" fn objc2_block_main_id_id_id(
  invoke : FuncRef[
    (
      (Object?, Object?, Object?) -> Unit,
      NullableObject,
      NullableObject,
      NullableObject,
    ) -> Unit,
  ],
  closure : (Object?, Object?, Object?) -> Unit,
) -> NullableObject = "objc2_block_main_id_id_id"

///|
#borrow(closure)
extern "C" fn objc2_block_main_bool_id(
  invoke : FuncRef[((Bool, Object?) -> Unit, Int32, NullableObject) -> Unit],
  closure : (Bool, Object?) -> Unit,
) -> NullableObject = "objc2_block_main_bool_id"

///|
#borrow(closure)
extern "C" fn objc2_block_main_id_bool(
  invoke : FuncRef[((Object?, Bool) -> Unit, NullableObject, Int32) -> Unit],
  closure : (Object?, Bool) -> Unit,
) -> NullableObject = "objc2_block_main_id_bool"

///|
#borrow(closure)
extern "C" fn objc2_block_main_i64_id(
  invoke : FuncRef[((Int64, Object?) -> Unit, Int64, NullableObject) -> Unit],
  closure : (Int64, Object?) -> Unit,
) -> NullableObject = "objc2_block_main_i64_id"

///|
/// Main-queue hopping `void (^)(NSInteger, id)`.
pub fn block_main_i64_id(f : (Int64, Object?) -> Unit) -> Block? {
  adopt_block(objc2_block_main_i64_id(fn(g, v, x) { g(v, adopt_object(x)) }, f))
}

///|
/// Heap ObjC Block `void (^)(void)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_void(f : () -> Unit) -> Block? {
  adopt_block(objc2_block_main_void(fn(g) { g() }, f))
}

///|
/// Heap ObjC Block `void (^)(BOOL)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_bool(f : (Bool) -> Unit) -> Block? {
  adopt_block(objc2_block_main_bool(fn(g, v) { g(v != (0 : Int32)) }, f))
}

///|
/// Heap ObjC Block `void (^)(NSInteger)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_i64(f : (Int64) -> Unit) -> Block? {
  adopt_block(objc2_block_main_i64(fn(g, v) { g(v) }, f))
}

///|
/// Heap ObjC Block `void (^)(id)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_id(f : (Object?) -> Unit) -> Block? {
  adopt_block(objc2_block_main_id(fn(g, x) { g(adopt_object(x)) }, f))
}

///|
/// Heap ObjC Block `void (^)(id, id)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_id_id(f : (Object?, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_main_id_id(
      fn(g, a, b) { g(adopt_object(a), adopt_object(b)) },
      f,
    ),
  )
}

///|
/// Heap ObjC Block `void (^)(id, id, id)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_id_id_id(f : (Object?, Object?, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_main_id_id_id(
      fn(g, a, b, c) { g(adopt_object(a), adopt_object(b), adopt_object(c)) },
      f,
    ),
  )
}

///|
/// Heap ObjC Block `void (^)(BOOL, id)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_bool_id(f : (Bool, Object?) -> Unit) -> Block? {
  adopt_block(
    objc2_block_main_bool_id(
      fn(g, ok, err) { g(ok != (0 : Int32), adopt_object(err)) },
      f,
    ),
  )
}

///|
/// Heap ObjC Block `void (^)(id, BOOL)` that re-dispatches to the main queue
/// before calling `f` (for completion handlers that touch UI). `None` only if
/// the Block cannot be allocated.
pub fn block_main_id_bool(f : (Object?, Bool) -> Unit) -> Block? {
  adopt_block(
    objc2_block_main_id_bool(
      fn(g, x, flag) { g(adopt_object(x), flag != (0 : Int32)) },
      f,
    ),
  )
}

///|
/// Thread-safe one-shot completion slot (`objc2_async_box_raw`) whose ObjC completion Blocks
/// execute in pure C on any worker thread (retaining raw `id` / `CFTypeRef` results and writing
/// 1 wakeup byte to a `@pipe.Pipe`), performing MoonBit object wrapping strictly on the awaiting
/// main-thread coroutine.
pub type AsyncBox

///|
extern "C" fn objc2_async_box_new_ffi() -> AsyncBox = "objc2_async_box_new"

///|
#borrow(box)
extern "C" fn objc2_async_box_is_ready_ffi(box : AsyncBox) -> Int32 = "objc2_async_box_is_ready"

///|
extern "C" fn objc2_async_open_pipe_ffi() -> Int64 = "objc2_async_open_pipe"

///|
extern "C" fn objc2_async_fd_from_int(fd : Int32) -> @types.Fd = "objc2_async_fd_from_int"

///|
extern "C" fn objc2_async_close_fd_ffi(fd : Int32) -> Unit = "objc2_async_close_fd"

///|
#borrow(box)
extern "C" fn objc2_async_box_arm_fd_ffi(box : AsyncBox, fd : Int32) -> Int32 = "objc2_async_box_arm_fd"

///|
#borrow(box)
extern "C" fn objc2_async_box_disarm_fd_ffi(box : AsyncBox) -> Unit = "objc2_async_box_disarm_fd"

///|
#borrow(box)
extern "C" fn objc2_async_box_get_i0_ffi(box : AsyncBox) -> Int64 = "objc2_async_box_get_i0"

///|
#borrow(box)
extern "C" fn objc2_async_box_get_i1_ffi(box : AsyncBox) -> Int64 = "objc2_async_box_get_i1"

///|
#borrow(box)
extern "C" fn objc2_async_box_take_id0_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_take_id0"

///|
#borrow(box)
extern "C" fn objc2_async_box_take_id1_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_take_id1"

///|
#borrow(box)
extern "C" fn objc2_async_box_take_error_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_take_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_take_cf0_ffi(box : AsyncBox) -> CFType = "objc2_async_box_take_cf0"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_void_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_void"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_bool_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_bool"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_i32_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_i32"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_i64_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_i64"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_id_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_id"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_id_bool_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_id_bool"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_id_id_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_id_id"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_error_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_block_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_bool_error_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_bool_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_i64_error_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_i64_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_id_error_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_id_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_id_id_error_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_id_id_error"

///|
#borrow(box)
extern "C" fn objc2_async_box_block_av_cgimage_ffi(
  box : AsyncBox,
) -> NullableObject = "objc2_async_box_block_av_cgimage"

///|
#borrow(target, sel, arg, box)
extern "C" fn objc2_dispatch_bg_bool_id_error_ffi(
  target : Object,
  sel : Sel,
  arg : Object,
  box : AsyncBox,
) -> Unit = "objc2_dispatch_bg_bool_id_error"

///|
/// Fresh one-shot completion slot (also clears the TLS exception slot; see
/// `raise_if_thrown`). Completion Blocks come from the `block_*` methods.
pub fn AsyncBox::new() -> AsyncBox {
  objc2_async_box_new_ffi()
}

///|
/// Generated `*_async` wrappers call this right after the send that takes
/// the completion Block. If that send raised (caught by the trampoline /
/// `OBJC2_TRY`, so the Block was never scheduled), raise `CocoaError::Thrown`
/// instead of waiting forever. `AsyncBox::new` clears the exception slot.
pub fn AsyncBox::raise_if_thrown(_self : AsyncBox) -> Unit raise CocoaError {
  match take_exception() {
    Some(exc) => raise Thrown(exc)
    None => ()
  }
}

///|
/// `true` once a completion Block from this box has been called.
pub fn AsyncBox::is_ready(self : AsyncBox) -> Bool {
  objc2_async_box_is_ready_ffi(self) != (0 : Int32)
}

///|
/// One-shot completion Block (`void` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_void(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_void_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`bool` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_bool(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_bool_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`i32` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_i32(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_i32_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`i64` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_i64(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_i64_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`id` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_id(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_id_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`id_bool` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_id_bool(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_id_bool_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`id_id` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_id_id(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_id_id_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`error` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_error(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_error_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`bool_error` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_bool_error(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_bool_error_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`i64_error` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_i64_error(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_i64_error_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`id_error` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_id_error(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_id_error_ffi(self)).unwrap()
}

///|
/// One-shot completion Block (`id_id_error` shape) that fills this box when the
/// API calls it. Pass it as the completion handler, then `wait_*` on the box.
pub fn AsyncBox::block_id_id_error(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_id_id_error_ffi(self)).unwrap()
}

///|
/// `AVAssetImageGeneratorCompletionHandler` (`void (^)(CMTime, CGImageRef, CMTime, AVAssetImageGeneratorResult, NSError *)`).
pub fn AsyncBox::block_av_cgimage(self : AsyncBox) -> Block {
  adopt_block(objc2_async_box_block_av_cgimage_ffi(self)).unwrap()
}

///|
/// Suspend until the completion Block fired. `noraise`: in
/// `moonbitlang/core/async` cancellation is a separate signal, not an
/// `Error` (`catch` cannot see it; `defer` still runs), so it propagates
/// through here untouched. The wake-up pipe is private transport: if it
/// cannot be created or read (fd exhaustion, I/O error), fall back to
/// polling `is_ready` with the (cancellable) scheduler sleep instead of
/// surfacing a non-Cocoa error from a Cocoa call.
async fn AsyncBox::wait_ready(self : AsyncBox) -> Unit noraise {
  if self.is_ready() {
    return
  }
  self.cancellable(() => self.wait_ready_pipe())
}

///|
/// Run the wait `f`; when the awaiting coroutine is cancelled first (timeout,
/// `any_async`, task-group failure), `-cancel` the `cancel_with` target.
async fn AsyncBox::cancellable(
  self : AsyncBox,
  f : async () -> Unit noraise,
) -> Unit noraise {
  let finished = @async.handle_cancellation(() => f()) catch { _ => Some(()) }
  if finished is None {
    match adopt_object(objc2_async_box_take_cancel_ffi(self)) {
      Some(target) => msg_send_void(target, sel_register(b"cancel"))
      None => ()
    }
    // Still cancelled: this suspension point unwinds the coroutine, so the
    // caller never sees an incomplete box as a result.
    yield_now()
  }
}

///|
#borrow(box, target)
extern "C" fn objc2_async_box_set_cancel_ffi(
  box : AsyncBox,
  target : Object,
) -> Unit = "objc2_async_box_set_cancel"

///|
#borrow(box)
extern "C" fn objc2_async_box_take_cancel_ffi(box : AsyncBox) -> NullableObject = "objc2_async_box_take_cancel"

///|
/// Send `-cancel` to `target` (an `NSURLSessionTask`, `NSProgress`,
/// `NSOperation`) if the coroutine waiting on this box is cancelled before
/// the completion fires. Generated `*_async` companions of methods that
/// return such an object call this.
pub fn AsyncBox::cancel_with(self : AsyncBox, target : Object) -> Unit {
  objc2_async_box_set_cancel_ffi(self, target)
}

///|
async fn wait_wakeup_pipe(
  arm : (Int32) -> Int32,
  disarm : () -> Unit,
) -> Bool noraise {
  let packed = objc2_async_open_pipe_ffi()
  if packed < 0L {
    return false
  }
  let read_fd = (packed & 0xFFFF_FFFFL).to_int()
  let write_fd = ((packed >> 32) & 0xFFFF_FFFFL).to_int()
  let mut stream : @raw_fd.RawFdStream? = None
  defer {
    disarm()
    objc2_async_close_fd_ffi(write_fd)
    match stream {
      Some(s) => s.close()
      None => objc2_async_close_fd_ffi(read_fd)
    }
  }
  try {
    let r = @raw_fd.RawFdStream(objc2_async_fd_from_int(read_fd))
    stream = Some(r)
    if arm(write_fd) == (0 : Int32) {
      ignore(r.read_exactly(1))
    }
    true
  } catch {
    _ => false
  }
}

///|
async fn AsyncBox::wait_ready_pipe(self : AsyncBox) -> Unit noraise {
  let armed = wait_wakeup_pipe(
    fn(fd) { objc2_async_box_arm_fd_ffi(self, fd) },
    fn() { objc2_async_box_disarm_fd_ffi(self) },
  )
  if !armed {
    poll_until_ready(() => self.is_ready())
  }
}

///|
/// Fallback wait: re-check `ready` every millisecond. Cancellable (the
/// scheduler sleep is a suspension point).
async fn poll_until_ready(ready : () -> Bool) -> Unit noraise {
  while !ready() {
    @async.sleep(1)
  }
}

///|
async fn AsyncBox::wait_runloop_ready(self : AsyncBox) -> Unit noraise {
  self.cancellable(() => {
    while !self.is_ready() {
      pump_main_run_loop_ms(2)
      if !self.is_ready() {
        @async.sleep(1)
      }
    }
  })
}

///|
/// Suspend until the completion Block fired, then return its result (`Unit`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_void(self : AsyncBox) -> Unit noraise {
  self.wait_ready()
}

///|
/// `wait_void` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_void(self : AsyncBox) -> Unit noraise {
  self.wait_runloop_ready()
}

///|
/// Suspend until the completion Block fired, then return its result (`Bool`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_bool(self : AsyncBox) -> Bool noraise {
  self.wait_ready()
  objc2_async_box_get_i0_ffi(self) != 0L
}

///|
/// `wait_bool` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_bool(self : AsyncBox) -> Bool noraise {
  self.wait_runloop_ready()
  objc2_async_box_get_i0_ffi(self) != 0L
}

///|
/// Suspend until the completion Block fired, then return its result (`Int32`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_i32(self : AsyncBox) -> Int32 noraise {
  self.wait_ready()
  objc2_async_box_get_i0_ffi(self).to_int()
}

///|
/// `wait_i32` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_i32(self : AsyncBox) -> Int32 noraise {
  self.wait_runloop_ready()
  objc2_async_box_get_i0_ffi(self).to_int()
}

///|
/// Suspend until the completion Block fired, then return its result (`Int64`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_i64(self : AsyncBox) -> Int64 noraise {
  self.wait_ready()
  objc2_async_box_get_i0_ffi(self)
}

///|
/// `wait_i64` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_i64(self : AsyncBox) -> Int64 noraise {
  self.wait_runloop_ready()
  objc2_async_box_get_i0_ffi(self)
}

///|
/// Suspend until the completion Block fired, then return its result (`Object?`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_id(self : AsyncBox) -> Object? noraise {
  self.wait_ready()
  adopt_object(objc2_async_box_take_id0_ffi(self))
}

///|
/// `wait_id` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_id(self : AsyncBox) -> Object? noraise {
  self.wait_runloop_ready()
  adopt_object(objc2_async_box_take_id0_ffi(self))
}

///|
/// Suspend until the completion Block fired, then return its result (`(Object?, Bool)`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_id_bool(self : AsyncBox) -> (Object?, Bool) noraise {
  self.wait_ready()
  (
    adopt_object(objc2_async_box_take_id0_ffi(self)),
    objc2_async_box_get_i0_ffi(self) != 0L,
  )
}

///|
/// `wait_id_bool` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_id_bool(
  self : AsyncBox,
) -> (Object?, Bool) noraise {
  self.wait_runloop_ready()
  (
    adopt_object(objc2_async_box_take_id0_ffi(self)),
    objc2_async_box_get_i0_ffi(self) != 0L,
  )
}

///|
/// Suspend until the completion Block fired, then return its result (`(Object?, Object?)`).
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_id_id(
  self : AsyncBox,
) -> (Object?, Object?) noraise {
  self.wait_ready()
  (
    adopt_object(objc2_async_box_take_id0_ffi(self)),
    adopt_object(objc2_async_box_take_id1_ffi(self)),
  )
}

///|
/// `wait_id_id` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks.
pub async fn AsyncBox::wait_runloop_id_id(
  self : AsyncBox,
) -> (Object?, Object?) noraise {
  self.wait_runloop_ready()
  (
    adopt_object(objc2_async_box_take_id0_ffi(self)),
    adopt_object(objc2_async_box_take_id1_ffi(self)),
  )
}

///|
/// Suspend until the completion Block fired, then return its result (`Unit`). A non-nil `NSError` raises
/// `CocoaError::Failed`.
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_error(self : AsyncBox) -> Unit raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => ()
  }
}

///|
/// `wait_error` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks. A non-nil `NSError` raises
/// `CocoaError::Failed`.
pub async fn AsyncBox::wait_runloop_error(
  self : AsyncBox,
) -> Unit raise CocoaError {
  self.wait_runloop_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => ()
  }
}

///|
/// Wait for a `(BOOL, NSError *)` completion: a non-nil error raises
/// `CocoaError::Failed`, otherwise the BOOL is returned (`granted`,
/// `success`; `false` with no error is a normal answer, not a failure).
pub async fn AsyncBox::wait_bool_error(
  self : AsyncBox,
) -> Bool raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => objc2_async_box_get_i0_ffi(self) != 0L
  }
}

///|
/// Wait for a `(BOOL, NSError *)` completion: a non-nil error raises
/// `CocoaError::Failed`, otherwise the BOOL is returned (`granted`,
/// `success`; `false` with no error is a normal answer, not a failure).
pub async fn AsyncBox::wait_runloop_bool_error(
  self : AsyncBox,
) -> Bool raise CocoaError {
  self.wait_runloop_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => objc2_async_box_get_i0_ffi(self) != 0L
  }
}

///|
/// Suspend until the completion Block fired, then return its result (`Int64`). A non-nil `NSError` raises
/// `CocoaError::Failed`.
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_i64_error(
  self : AsyncBox,
) -> Int64 raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => objc2_async_box_get_i0_ffi(self)
  }
}

///|
/// `wait_i64_error` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks. A non-nil `NSError` raises
/// `CocoaError::Failed`.
pub async fn AsyncBox::wait_runloop_i64_error(
  self : AsyncBox,
) -> Int64 raise CocoaError {
  self.wait_runloop_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => objc2_async_box_get_i0_ffi(self)
  }
}

///|
/// Suspend until the completion Block fired, then return its result (`Object?`). A non-nil `NSError` raises
/// `CocoaError::Failed`.
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_id_error(
  self : AsyncBox,
) -> Object? raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => adopt_object(objc2_async_box_take_id0_ffi(self))
  }
}

///|
/// Wait for `(id, NSError *)` completion while pumping `CFRunLoopGetMain()` (for MainActor /
/// `WKWebView` callbacks when running inside standard `run_async` without `CFRunLoopDriver`).
pub async fn AsyncBox::wait_runloop_id_error(
  self : AsyncBox,
) -> Object? raise CocoaError {
  self.wait_runloop_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => adopt_object(objc2_async_box_take_id0_ffi(self))
  }
}

///|
/// Suspend until the completion Block fired, then return its result (`(Object?, Object?)`). A non-nil `NSError` raises
/// `CocoaError::Failed`.
/// Waits on a private wake-up pipe; cancellation propagates untouched.
pub async fn AsyncBox::wait_id_id_error(
  self : AsyncBox,
) -> (Object?, Object?) raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None =>
      (
        adopt_object(objc2_async_box_take_id0_ffi(self)),
        adopt_object(objc2_async_box_take_id1_ffi(self)),
      )
  }
}

///|
/// `wait_id_id_error` for main-thread code whose completion arrives through the
/// main run loop: pumps `CFRunLoopGetMain()` in 2 ms slices between checks. A non-nil `NSError` raises
/// `CocoaError::Failed`.
pub async fn AsyncBox::wait_runloop_id_id_error(
  self : AsyncBox,
) -> (Object?, Object?) raise CocoaError {
  self.wait_runloop_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None =>
      (
        adopt_object(objc2_async_box_take_id0_ffi(self)),
        adopt_object(objc2_async_box_take_id1_ffi(self)),
      )
  }
}

///|
/// Wait for a `(CF object, Int64, Int32, NSError *)` completion
/// (`AVAssetImageGeneratorCompletionHandler`: image, actual time value /
/// timescale). The CF object is non-null and +1: the caller adopts it at
/// its real type (`CFRetained::adopt(@CoreGraphics.CGImage::from_cftype(cf))`).
pub async fn AsyncBox::wait_cf_i64_i32_error(
  self : AsyncBox,
) -> (CFType, Int64, Int32) raise CocoaError {
  self.wait_ready()
  match adopt_nserror(objc2_async_box_take_error_ffi(self)) {
    Some(err) => raise Failed(err)
    None => {
      let raw_cf = objc2_async_box_take_cf0_ffi(self)
      let val = objc2_async_box_get_i0_ffi(self)
      let scale = objc2_async_box_get_i1_ffi(self).to_int()
      if cftype_is_null(raw_cf) {
        abort("AsyncBox::wait_cf_i64_i32_error: no CF object and no NSError")
      }
      (raw_cf, val, scale)
    }
  }
}

///|
/// Offload a synchronous `BOOL -[target sel:arg error:&err]` call onto a GCD global worker queue
/// and suspend the current coroutine until completion.
pub async fn dispatch_bg_bool_id_error_async(
  target : Object,
  sel : Sel,
  arg : Object,
) -> Unit raise CocoaError {
  let box = AsyncBox::new()
  objc2_dispatch_bg_bool_id_error_ffi(target, sel, arg, box)
  ignore(box.wait_bool_error())
}

///|
/// Zero-cost proof token witnessing that execution is currently on the process main thread
/// (`@MainActor` / `NSWindow` / `NSView` / `UIView` / `WKWebView` safety token, analogous to
/// `objc2::MainThreadMarker`).
pub struct MainThreadMarker {
  priv _unit : Unit
}

///|
/// Obtain `Some(MainThreadMarker)` if and only if called on the main thread (`pthread_main_np() != 0`).
pub fn MainThreadMarker::obtain() -> MainThreadMarker? {
  if is_main_thread() {
    Some({ _unit: (), })
  } else {
    None
  }
}

///|
/// Obtain `MainThreadMarker` on the main thread or `abort` if called on a background thread.
pub fn MainThreadMarker::assert_main() -> MainThreadMarker {
  match MainThreadMarker::obtain() {
    Some(m) => m
    None => abort("MainThreadMarker::assert_main called off the main thread")
  }
}

///|
/// Execute synchronous `f` on the main thread with a verified `MainThreadMarker`.
pub fn[X] MainThreadMarker::run_on_main(
  f : (MainThreadMarker) -> X raise?,
) -> X raise? {
  f(MainThreadMarker::assert_main())
}

///|
/// Execute async `f` with a verified `MainThreadMarker` (pumping the main RunLoop once beforehand).
pub async fn[X] MainThreadMarker::run_on_main_async(
  f : async (MainThreadMarker) -> X,
) -> X {
  pump_main_run_loop_ms(0)
  f(MainThreadMarker::assert_main())
}

///|
/// Marker trait for Objective-C classes whose instances must only be allocated,
/// initialized, and mutated on the main thread (AppKit views/windows/responders,
/// UIKit views/view controllers, WebKit `WKWebView`, or classes marked
/// `main-thread-only = true` in `translation-config.toml`).
pub(open) trait MainThreadOnly: ObjCObject {
  /// Returns the `MainThreadMarker` witnessing that `self` lives on the main thread.
  fn mtm(Self) -> MainThreadMarker
}

///|
/// Allocate an uninitialized instance of a `MainThreadOnly` class `T` (`+alloc`),
/// statically witnessing that the call happens on the main thread via `self`.
#warnings("-type_param_method")
pub fn[T : MainThreadOnly] MainThreadMarker::alloc(
  _self : MainThreadMarker,
) -> T? {
  match T::static_class() {
    None => None
    Some(cls) =>
      match msg_send_id(cls, sel_register(b"alloc"), Alloc) {
        None => None
        Some(o) => Some(ObjCObject::from_object(o))
      }
  }
}

///|
/// Allocate and initialize an instance of a `MainThreadOnly` class `T` (`+new`),
/// statically witnessing that the call happens on the main thread via `self`.
#warnings("-type_param_method")
pub fn[T : MainThreadOnly] MainThreadMarker::new_instance(
  _self : MainThreadMarker,
) -> T? {
  match T::static_class() {
    None => None
    Some(cls) =>
      match msg_send_id(cls, sel_register(b"new"), New) {
        None => None
        Some(o) => Some(ObjCObject::from_object(o))
      }
  }
}

///|
/// Thread-safe multi-event MPSC stream (`objc2_async_stream_raw`) for bridging continuous Apple
/// callbacks (`NSNotificationCenter`, `Network.framework` connections/receives, progress/location
/// updates) into MoonBit `async` coroutines with zero worker-thread MoonBit RC.
///
/// - Producers are the `block_*` Blocks (any thread, multi-shot); one
///   coroutine consumes with `next_*`. Use the `next_*` matching the Block
///   shape (`block_id` → `next_id`).
/// - Events pushed after `close()` are dropped; buffered ones still drain
///   in FIFO order, then `next_*` returns `None`.
/// - Unbounded by default: a producer that outruns the consumer grows the
///   buffer. `AsyncStream::new(capacity=n)` keeps at most `n` events,
///   evicting the oldest (or, with `drop_newest=true`, refusing the new
///   one); `dropped()` counts the losses.
/// - Each idle `next_*` waits on a wake-up pipe; cancelling it
///   (`with_timeout`, `with_timeout_ms`, `any_async`) leaves buffered
///   events in place for the next call.
/// - A producer Block keeps the buffer alive after the stream value is
///   dropped; `close()` when done so late events are discarded instead of
///   retained.
pub type AsyncStream

///|
extern "C" fn objc2_async_stream_new_bounded_ffi(
  capacity : Int32,
  drop_newest : Int32,
) -> AsyncStream = "objc2_async_stream_new_bounded"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_pending_ffi(stream : AsyncStream) -> Int32 = "objc2_async_stream_pending"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_dropped_ffi(stream : AsyncStream) -> Int64 = "objc2_async_stream_dropped"

///|
extern "C" fn objc2_async_stream_new_ffi() -> AsyncStream = "objc2_async_stream_new"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_close_ffi(stream : AsyncStream) -> Unit = "objc2_async_stream_close"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_is_closed_ffi(stream : AsyncStream) -> Int32 = "objc2_async_stream_is_closed"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_arm_fd_ffi(
  stream : AsyncStream,
  fd : Int32,
) -> Int32 = "objc2_async_stream_arm_fd"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_disarm_fd_ffi(stream : AsyncStream) -> Unit = "objc2_async_stream_disarm_fd"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_try_pop_ffi(stream : AsyncStream) -> Int32 = "objc2_async_stream_try_pop"

///|
extern "C" fn objc2_async_stream_popped_i0_ffi() -> Int64 = "objc2_async_stream_popped_i0"

///|
extern "C" fn objc2_async_stream_popped_i1_ffi() -> Int64 = "objc2_async_stream_popped_i1"

///|
extern "C" fn objc2_async_stream_take_popped_id0_ffi() -> NullableObject = "objc2_async_stream_take_popped_id0"

///|
extern "C" fn objc2_async_stream_take_popped_id1_ffi() -> NullableObject = "objc2_async_stream_take_popped_id1"

///|
extern "C" fn objc2_async_stream_take_popped_error_ffi() -> NullableObject = "objc2_async_stream_take_popped_error"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_block_void_ffi(
  stream : AsyncStream,
) -> NullableObject = "objc2_async_stream_block_void"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_block_i64_ffi(
  stream : AsyncStream,
) -> NullableObject = "objc2_async_stream_block_i64"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_block_id_ffi(
  stream : AsyncStream,
) -> NullableObject = "objc2_async_stream_block_id"

///|
#borrow(stream)
extern "C" fn objc2_async_stream_block_id_id_ffi(
  stream : AsyncStream,
) -> NullableObject = "objc2_async_stream_block_id_id"

///|
/// Fresh, open multi-event stream. Handler Blocks come from the `block_*`
/// methods; `close()` ends it. `capacity > 0` bounds the buffer (see the
/// type docs); `0` is unbounded.
pub fn AsyncStream::new(
  capacity~ : Int32 = 0,
  drop_newest~ : Bool = false,
) -> AsyncStream {
  if capacity <= 0 && !drop_newest {
    objc2_async_stream_new_ffi()
  } else {
    objc2_async_stream_new_bounded_ffi(
      capacity,
      if drop_newest {
        1
      } else {
        0
      },
    )
  }
}

///|
/// Events buffered and not yet returned by `next_*`.
pub fn AsyncStream::pending(self : AsyncStream) -> Int32 {
  objc2_async_stream_pending_ffi(self)
}

///|
/// Events lost to the `capacity` bound so far.
pub fn AsyncStream::dropped(self : AsyncStream) -> Int64 {
  objc2_async_stream_dropped_ffi(self)
}

///|
/// Mark the stream closed and wake any coroutine awaiting `next_*`.
/// Buffered items already pushed before `close()` are still yielded in FIFO order before `None`.
pub fn AsyncStream::close(self : AsyncStream) -> Unit {
  objc2_async_stream_close_ffi(self)
}

///|
/// `true` after `close()`.
pub fn AsyncStream::is_closed(self : AsyncStream) -> Bool {
  objc2_async_stream_is_closed_ffi(self) != (0 : Int32)
}

///|
/// Handler Block (`void` shape) that pushes each invocation as one event
/// into this stream (multi-shot; safe from any thread).
pub fn AsyncStream::block_void(self : AsyncStream) -> Block {
  adopt_block(objc2_async_stream_block_void_ffi(self)).unwrap()
}

///|
/// Handler Block (`i64` shape) that pushes each invocation as one event
/// into this stream (multi-shot; safe from any thread).
pub fn AsyncStream::block_i64(self : AsyncStream) -> Block {
  adopt_block(objc2_async_stream_block_i64_ffi(self)).unwrap()
}

///|
/// Handler Block (`id` shape) that pushes each invocation as one event
/// into this stream (multi-shot; safe from any thread).
pub fn AsyncStream::block_id(self : AsyncStream) -> Block {
  adopt_block(objc2_async_stream_block_id_ffi(self)).unwrap()
}

///|
/// Handler Block (`id_id` shape) that pushes each invocation as one event
/// into this stream (multi-shot; safe from any thread).
pub fn AsyncStream::block_id_id(self : AsyncStream) -> Block {
  adopt_block(objc2_async_stream_block_id_id_ffi(self)).unwrap()
}

///|
/// `noraise` like `AsyncBox::wait_ready`: cancellation propagates as the
/// scheduler signal; a failed wake-up pipe degrades to polling.
async fn AsyncStream::wait_pop(self : AsyncStream) -> Bool noraise {
  while true {
    let st = objc2_async_stream_try_pop_ffi(self)
    if st > (0 : Int32) {
      return true
    }
    if st < (0 : Int32) {
      return false
    }
    let armed = wait_wakeup_pipe(
      fn(fd) { objc2_async_stream_arm_fd_ffi(self, fd) },
      fn() { objc2_async_stream_disarm_fd_ffi(self) },
    )
    if !armed {
      @async.sleep(1)
    }
  }
  false
}

///|
/// Next event in FIFO order (as `Unit?`), or `None` once the stream is closed
/// and drained. Suspends on a wake-up pipe; cancellable.
pub async fn AsyncStream::next_void(self : AsyncStream) -> Unit? noraise {
  if self.wait_pop() {
    Some(())
  } else {
    None
  }
}

///|
/// Next event in FIFO order (as `Int64?`), or `None` once the stream is closed
/// and drained. Suspends on a wake-up pipe; cancellable.
pub async fn AsyncStream::next_i64(self : AsyncStream) -> Int64? noraise {
  if self.wait_pop() {
    Some(objc2_async_stream_popped_i0_ffi())
  } else {
    None
  }
}

///|
/// Next event in FIFO order (as `Object??`), or `None` once the stream is closed
/// and drained. Suspends on a wake-up pipe; cancellable.
pub async fn AsyncStream::next_id(self : AsyncStream) -> Object?? noraise {
  if self.wait_pop() {
    Some(adopt_object(objc2_async_stream_take_popped_id0_ffi()))
  } else {
    None
  }
}

///|
/// Next event in FIFO order (as `(Object?, Object?)?`), or `None` once the stream is closed
/// and drained. Suspends on a wake-up pipe; cancellable.
pub async fn AsyncStream::next_id_id(
  self : AsyncStream,
) -> (Object?, Object?)? noraise {
  if self.wait_pop() {
    Some(
      (
        adopt_object(objc2_async_stream_take_popped_id0_ffi()),
        adopt_object(objc2_async_stream_take_popped_id1_ffi()),
      ),
    )
  } else {
    None
  }
}

///|
/// Low-level multi-field pop `(i0, i1, obj0, obj1, err)` for framework C stubs (`Network`, etc.).
pub async fn AsyncStream::next_item(
  self : AsyncStream,
) -> (Int64, Int64, Object?, Object?, NSError?)? noraise {
  if self.wait_pop() {
    Some(
      (
        objc2_async_stream_popped_i0_ffi(),
        objc2_async_stream_popped_i1_ffi(),
        adopt_object(objc2_async_stream_take_popped_id0_ffi()),
        adopt_object(objc2_async_stream_take_popped_id1_ffi()),
        adopt_nserror(objc2_async_stream_take_popped_error_ffi()),
      ),
    )
  } else {
    None
  }
}

///|
priv type TimerHandle

///|
#borrow(closure)
extern "C" fn objc2_on_timeout(
  ms : Int32,
  once : Int32,
  closure : () -> Unit,
  invoke : FuncRef[(() -> Unit) -> Unit],
) -> TimerHandle = "objc2_on_timeout"

///|
#borrow(h)
extern "C" fn objc2_timer_cancel(h : TimerHandle) -> Unit = "objc2_timer_cancel"

///|
#borrow(h)
extern "C" fn objc2_timer_is_active(h : TimerHandle) -> Int32 = "objc2_timer_is_active"

///|
/// Schedule `f` on the main `CFRunLoop` (`kCFRunLoopCommonModes`) after `ms`
/// milliseconds. When `once` is `true` (default), fires once and deactivates;
/// when `once` is `false`, repeats until `Subscription::cancel()` is called.
pub fn on_timeout(
  ms : Int32,
  f : () -> Unit,
  once~ : Bool = true,
) -> Subscription {
  let h = objc2_on_timeout(ms, if once { 1 } else { 0 }, f, fn(g) { g() })
  if objc2_timer_is_active(h) == (0 : Int32) {
    return Subscription::empty()
  }
  Subscription::with_active(fn() { objc2_timer_cancel(h) }, fn() {
    objc2_timer_is_active(h) != (0 : Int32)
  })
}

///|
/// Lock-free, heap-free cross-thread main-runloop waker backed by a
/// `CFRunLoopSource` on `CFRunLoopGetMain()` in `kCFRunLoopCommonModes`.
pub type MainLoopWaker

///|
#borrow(closure)
extern "C" fn objc2_main_loop_waker_new(
  closure : () -> Unit,
  invoke : FuncRef[(() -> Unit) -> Unit],
) -> MainLoopWaker = "objc2_main_loop_waker_new"

///|
#borrow(w)
extern "C" fn objc2_main_loop_waker_raw_handle(w : MainLoopWaker) -> Ptr = "objc2_main_loop_waker_raw_handle"

///|
extern "C" fn objc2_main_loop_waker_wake_raw_addr() -> UInt64 = "objc2_main_loop_waker_wake_raw_addr"

///|
#borrow(w)
extern "C" fn objc2_main_loop_waker_retain_u64(w : MainLoopWaker) -> UInt64 = "objc2_main_loop_waker_retain_u64"

///|
extern "C" fn objc2_main_loop_waker_release_u64(raw : UInt64) -> Unit = "objc2_main_loop_waker_release_u64"

///|
#borrow(w)
extern "C" fn objc2_main_loop_waker_wake(w : MainLoopWaker) -> Unit = "objc2_main_loop_waker_wake"

///|
#borrow(w)
extern "C" fn objc2_main_loop_waker_is_active(w : MainLoopWaker) -> Int32 = "objc2_main_loop_waker_is_active"

///|
#borrow(w)
extern "C" fn objc2_main_loop_waker_close(w : MainLoopWaker) -> Unit = "objc2_main_loop_waker_close"

///|
/// Create a `MainLoopWaker` invoking `on_wake()` on the main run loop.
pub fn MainLoopWaker::new(on_wake : () -> Unit) -> MainLoopWaker {
  objc2_main_loop_waker_new(on_wake, fn(g) { g() })
}

///|
/// Borrow the raw C handle (`objc2_waker_state_t *`) for external worker
/// threads calling `objc2_main_loop_waker_wake_raw` without touching MoonBit
/// GC or the GIL. Workers that may outlive this `MainLoopWaker` must retain
/// the handle with `objc2_main_loop_waker_retain` and release it with
/// `objc2_main_loop_waker_release`.
pub fn MainLoopWaker::raw_handle(self : MainLoopWaker) -> Ptr {
  objc2_main_loop_waker_raw_handle(self)
}

///|
/// Return the C function pointer address of `objc2_main_loop_waker_wake_raw`
/// (`void (*)(void *)`), suitable for zero-GIL C wakeup hooks such as
/// `HermesRuntime.Runtime::set_wakeup_raw`.
pub fn MainLoopWaker::wake_raw_fn_addr() -> UInt64 {
  objc2_main_loop_waker_wake_raw_addr()
}

///|
/// Retain the underlying C waker state for an external C caller (returning a
/// non-zero opaque `UInt64` token, or `0UL` if closed). Must be paired with
/// `MainLoopWaker::release_raw` AFTER the external caller has stopped invoking
/// `wake_raw_fn_addr()` (e.g. after `Runtime::close()` returns).
pub fn MainLoopWaker::retain_raw(self : MainLoopWaker) -> UInt64 {
  objc2_main_loop_waker_retain_u64(self)
}

///|
/// Release a raw waker token previously returned by `MainLoopWaker::retain_raw`.
pub fn MainLoopWaker::release_raw(raw : UInt64) -> Unit {
  objc2_main_loop_waker_release_u64(raw)
}

///|
/// Signal the main run loop to invoke `on_wake()`. Safe to call while `self`
/// is kept alive; coalesces multiple wakes while pending. For detached C/Rust
/// worker threads, pass `raw_handle()` retained with
/// `objc2_main_loop_waker_retain` to `objc2_main_loop_waker_wake_raw`.
pub fn MainLoopWaker::wake(self : MainLoopWaker) -> Unit {
  objc2_main_loop_waker_wake(self)
}

///|
/// `true` until `close()` has been called.
pub fn MainLoopWaker::is_active(self : MainLoopWaker) -> Bool {
  objc2_main_loop_waker_is_active(self) != (0 : Int32)
}

///|
/// Invalidate the underlying `CFRunLoopSource` and release the callback.
pub fn MainLoopWaker::close(self : MainLoopWaker) -> Unit {
  objc2_main_loop_waker_close(self)
}

///|
/// Wrap `self` as a `Subscription` whose `cancel()` calls `close()`.
pub fn MainLoopWaker::to_subscription(self : MainLoopWaker) -> Subscription {
  Subscription::with_active(fn() { self.close() }, fn() { self.is_active() })
}
