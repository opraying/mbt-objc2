///|
/// - **Overlay**: raii-async
///
/// Thread-safe MPSC event queue (`MainThreadEventQueue`) that lets background
/// C, Rust, or GCD threads push `(kind, arg1, arg2, text)` events without
/// touching the MoonBit runtime or GIL, coalescing wakeups onto
/// `dispatch_get_main_queue()`.

///|
priv type RawMtqHandle

///|
priv struct MtqBox {
  on_event : (Int32, Int32, Int32, String) -> Unit
}

///|
#borrow(box)
extern "C" fn objc2_mtq_create(
  box : MtqBox,
  invoke : FuncRef[(MtqBox, Int32, Int32, Int32, Bytes) -> Unit],
) -> NullableObject = "objc2_mtq_create"

///|
#borrow(h)
extern "C" fn objc2_assume_mtq(h : NullableObject) -> RawMtqHandle = "objc2_assume_object"

///|
#borrow(handle)
extern "C" fn objc2_mtq_raw_handle(handle : RawMtqHandle) -> Ptr = "objc2_mtq_raw_handle"

///|
#borrow(handle, utf8_nul)
extern "C" fn objc2_mtq_push_mbt(
  handle : RawMtqHandle,
  kind : Int32,
  arg1 : Int32,
  arg2 : Int32,
  utf8_nul : Bytes,
) -> Int32 = "objc2_mtq_push_mbt"

///|
#borrow(handle)
extern "C" fn objc2_mtq_drain(handle : RawMtqHandle) -> Int32 = "objc2_mtq_drain"

///|
#borrow(handle)
extern "C" fn objc2_mtq_is_active(handle : RawMtqHandle) -> Int32 = "objc2_mtq_is_active"

///|
#borrow(handle)
extern "C" fn objc2_mtq_close(handle : RawMtqHandle) -> Unit = "objc2_mtq_close"

///|
/// Thread-safe MPSC event queue delivering `(kind, arg1, arg2, text)` events
/// on the macOS main dispatch queue.
///
/// External C/Rust worker threads may hold `raw_handle()` (while this queue
/// remains alive) and call `objc2_mtq_push(raw_handle, kind, arg1, arg2, utf8)`
/// without acquiring the MoonBit GIL.
pub struct MainThreadEventQueue {
  priv handle : RawMtqHandle
}

///|
/// Create a new `MainThreadEventQueue` invoking `on_event` on the main queue
/// whenever events are pushed.
pub fn MainThreadEventQueue::new(
  on_event : (Int32, Int32, Int32, String) -> Unit,
) -> MainThreadEventQueue {
  let box : MtqBox = { on_event, }
  let raw = objc2_mtq_create(box, fn(b, kind, arg1, arg2, text_bytes) {
    let text = if text_bytes.length() == 0 {
      ""
    } else {
      @utf8.decode_lossy(text_bytes)
    }
    (b.on_event)(kind, arg1, arg2, text)
  })
  if objc2_is_null(raw) {
    abort("MainThreadEventQueue::new: allocation failed")
  }
  { handle: objc2_assume_mtq(raw), }
}

///|
/// Opaque C pointer passed to `objc2_mtq_push(void *q, ...)` from external
/// C/Rust worker threads.
///
/// Worker threads that may outlive this `MainThreadEventQueue` must retain the
/// pointer via `objc2_mtq_retain(q)` while the queue is alive and balance it
/// with `objc2_mtq_release(q)` on shutdown (declared in `Objc2Runtime/runtime.h`).
/// Text payloads are C NUL-terminated UTF-8 strings (embedded NULs truncate)
/// and the queue grows dynamically without a fixed upper bound.
pub fn MainThreadEventQueue::raw_handle(self : MainThreadEventQueue) -> Ptr {
  objc2_mtq_raw_handle(self.handle)
}

///|
/// Push an event into the queue and schedule a coalesced main-queue wakeup.
/// Returns `false` if the queue is closed.
pub fn MainThreadEventQueue::push(
  self : MainThreadEventQueue,
  kind : Int32,
  arg1~ : Int32 = 0,
  arg2~ : Int32 = 0,
  text~ : String = "",
) -> Bool {
  let bytes = if text.length() == 0 { b"" } else { cstring(text) }
  objc2_mtq_push_mbt(self.handle, kind, arg1, arg2, bytes) != 0
}

///|
/// Synchronously drain all currently queued events on the calling thread,
/// returning the number of events processed.
pub fn MainThreadEventQueue::drain(self : MainThreadEventQueue) -> Int32 {
  objc2_mtq_drain(self.handle)
}

///|
/// Whether the queue is still open (`close()` has not been called).
pub fn MainThreadEventQueue::is_active(self : MainThreadEventQueue) -> Bool {
  objc2_mtq_is_active(self.handle) != 0
}

///|
/// Close the queue, rejecting further pushes and releasing the callback
/// closure. Idempotent; safe even if a main-queue wakeup is already in flight.
pub fn MainThreadEventQueue::close(self : MainThreadEventQueue) -> Unit {
  objc2_mtq_close(self.handle)
}
