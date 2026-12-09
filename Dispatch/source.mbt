///|
/// - **Overlay**: raii-async
///
/// Grand Central Dispatch sources (`dispatch_source_t` / `OS_dispatch_source`):
/// GCD timers and vnode (file / directory) watchers.
///
/// A new source is inactive: set handlers, then `resume_()`. Handlers are
/// MoonBit closures run on the source's queue (a background thread for a
/// global / serial queue, the main thread for `DispatchQueue::main()`, which
/// needs a running or pumped main run loop).
///
/// Lifetime: call `cancel()` when done. It balances any `suspend()`, activates
/// a never-resumed source so the cancel handler runs, and releases the
/// handlers (which breaks the cycle when a handler captures its source).
/// libdispatch aborts the process if an inactive or suspended source is
/// freed, so do not drop one without `cancel()`.

///|
#borrow(queue)
extern "C" fn objc2_dispatch_source_timer_create_ffi(
  queue : @Objc2Runtime.Object,
  interval_ns : Int64,
  leeway_ns : Int64,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_source_timer_create"

///|
#borrow(queue)
extern "C" fn objc2_dispatch_source_vnode_create_ffi(
  fd : Int32,
  mask : UInt64,
  queue : @Objc2Runtime.Object,
) -> @Objc2Runtime.NullableObject = "objc2_dispatch_source_vnode_create"

///|
#borrow(path)
extern "C" fn objc2_dispatch_open_evtonly_ffi(path : Bytes) -> Int32 = "objc2_dispatch_open_evtonly"

///|
extern "C" fn objc2_dispatch_close_fd_ffi(fd : Int32) -> Unit = "objc2_dispatch_close_fd"

///|
#borrow(source, block)
extern "C" fn objc2_dispatch_source_set_event_handler_ffi(
  source : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> Unit = "objc2_dispatch_source_set_event_handler"

///|
#borrow(source, block)
extern "C" fn objc2_dispatch_source_set_cancel_handler_ffi(
  source : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
  fd : Int32,
) -> Unit = "objc2_dispatch_source_set_cancel_handler"

///|
#borrow(source)
extern "C" fn objc2_dispatch_source_resume_ffi(
  source : @Objc2Runtime.Object,
) -> Unit = "objc2_dispatch_source_resume"

///|
#borrow(source)
extern "C" fn objc2_dispatch_source_suspend_ffi(
  source : @Objc2Runtime.Object,
) -> Unit = "objc2_dispatch_source_suspend"

///|
#borrow(source)
extern "C" fn objc2_dispatch_source_cancel_ffi(
  source : @Objc2Runtime.Object,
) -> Unit = "objc2_dispatch_source_cancel"

///|
#borrow(source)
extern "C" fn objc2_dispatch_source_testcancel_ffi(
  source : @Objc2Runtime.Object,
) -> Int32 = "objc2_dispatch_source_testcancel"

///|
#borrow(source)
extern "C" fn objc2_dispatch_source_get_data_ffi(
  source : @Objc2Runtime.Object,
) -> UInt64 = "objc2_dispatch_source_get_data"

///|
/// `DISPATCH_VNODE_DELETE`: the file was unlinked.
pub const DISPATCH_VNODE_DELETE : UInt64 = 0x1UL

///|
/// `DISPATCH_VNODE_WRITE`: the file (or directory listing) was written.
pub const DISPATCH_VNODE_WRITE : UInt64 = 0x2UL

///|
/// `DISPATCH_VNODE_EXTEND`: the file grew.
pub const DISPATCH_VNODE_EXTEND : UInt64 = 0x4UL

///|
/// `DISPATCH_VNODE_ATTRIB`: metadata changed.
pub const DISPATCH_VNODE_ATTRIB : UInt64 = 0x8UL

///|
/// `DISPATCH_VNODE_LINK`: the link count changed.
pub const DISPATCH_VNODE_LINK : UInt64 = 0x10UL

///|
/// `DISPATCH_VNODE_RENAME`: the file was renamed.
pub const DISPATCH_VNODE_RENAME : UInt64 = 0x20UL

///|
/// `DISPATCH_VNODE_REVOKE`: access was revoked (or the volume unmounted).
pub const DISPATCH_VNODE_REVOKE : UInt64 = 0x40UL

///|
/// `DISPATCH_VNODE_FUNLOCK`: the file was unlocked.
pub const DISPATCH_VNODE_FUNLOCK : UInt64 = 0x100UL

///|
/// Grand Central Dispatch source (`dispatch_source_t`). See the file header.
pub struct DispatchSource {
  priv obj : @Objc2Runtime.Object
  priv fd : Int32
  priv activated : Ref[Bool]
  priv suspends : Ref[Int32]
  priv cancelled : Ref[Bool]
  /// Handlers target the main queue: keep them MainOnly. Otherwise they are
  /// built AnyThread (they run on a GCD worker).
  priv on_main : Bool
}

///|
fn DispatchSource::wrap(
  obj : @Objc2Runtime.Object,
  fd : Int32,
  on_main~ : Bool = false,
) -> DispatchSource {
  {
    obj,
    fd,
    activated: Ref(false),
    suspends: Ref(0),
    cancelled: Ref(false),
    on_main,
  }
}

///|
fn[T] DispatchSource::handler_block(
  self : DispatchSource,
  create : () -> T,
) -> T {
  if self.on_main {
    create()
  } else {
    @Objc2Runtime.with_any_thread_block(create)
  }
}

///|
/// `as_object` is the underlying `OS_dispatch_source`. `from_object` (how
/// generated bindings hand back a `dispatch_source_t` another API created,
/// e.g. a timer source) wraps a source its creator already activated: the
/// suspend / cancel bookkeeping starts from "active, not suspended", and no
/// file descriptor is owned.
pub impl @Objc2Runtime.ObjCObject for DispatchSource with fn as_object(self) {
  self.obj
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchSource with fn from_object(obj) {
  { ..DispatchSource::wrap(obj, -1), activated: Ref(true), }
}

///|
pub impl @Objc2Runtime.ObjCObject for DispatchSource with fn static_class() {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"OS_dispatch_source"))
}

///|
pub extend DispatchSource with @Objc2Runtime.ObjCObject::{
  as_object,
  from_object,
  static_class,
  tap,
}

///|
pub impl Eq for DispatchSource with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.obj, other.obj)
}

///|
pub extend DispatchSource with Eq::{equal, not_equal}

///|
pub impl Hash for DispatchSource with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.obj))
}

///|
pub extend DispatchSource with Hash::{hash_combine, hash}

///|
/// Adopt a `dispatch_source_t` some other API returned (see `from_object`);
/// `None` for NULL.
pub fn DispatchSource::adopt(
  p : @Objc2Runtime.NullableObject,
) -> DispatchSource? {
  @Objc2Runtime.adopt_object(p).map(@Objc2Runtime.ObjCObject::from_object)
}

///|
pub impl Show for DispatchSource with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.obj))
}

///|
pub extend DispatchSource with Show::{output, to_string}

///|
/// A repeating GCD timer on `queue` (`DISPATCH_SOURCE_TYPE_TIMER`). The first
/// deadline is `interval_ms` after creation (it fires once resumed), then
/// every `interval_ms`; `leeway_ms` lets the system coalesce wakeups.
/// `handler` is the event handler. The source starts inactive: call `resume_()`.
pub fn DispatchSource::timer(
  queue : DispatchQueue,
  interval_ms : Int64,
  leeway_ms : Int64,
  handler : () -> Unit,
) -> DispatchSource {
  let interval_ns = if interval_ms <= 0L {
    1L
  } else {
    interval_ms * 1_000_000L
  }
  let leeway_ns = if leeway_ms <= 0L { 0L } else { leeway_ms * 1_000_000L }
  let raw = objc2_dispatch_source_timer_create_ffi(
    queue.as_object(),
    interval_ns,
    leeway_ns,
  )
  let src = match @Objc2Runtime.adopt_object(raw) {
    Some(o) => DispatchSource::wrap(o, -1, on_main=queue.is_main_queue())
    None => abort("dispatch_source_create(TIMER) returned NULL")
  }
  src.set_event_handler(handler)
  src
}

///|
/// Watch an open file descriptor (`DISPATCH_SOURCE_TYPE_VNODE`) for the
/// `DISPATCH_VNODE_*` bits in `mask`. The source owns `fd`: it is closed by
/// the cancel handler (or here, when the source cannot be created).
/// `handler` receives the bits that fired (`dispatch_source_get_data`).
/// The source starts inactive: call `resume_()`.
pub fn DispatchSource::vnode(
  fd : Int32,
  mask : UInt64,
  queue : DispatchQueue,
  handler : (UInt64) -> Unit,
) -> DispatchSource? {
  let raw = objc2_dispatch_source_vnode_create_ffi(fd, mask, queue.as_object())
  match @Objc2Runtime.adopt_object(raw) {
    None => {
      objc2_dispatch_close_fd_ffi(fd)
      None
    }
    Some(o) => {
      let src = DispatchSource::wrap(o, fd, on_main=queue.is_main_queue())
      // The closure captures `src`; `cancel()` releases it (and the cycle).
      src.set_event_handler(fn() { handler(src.data()) })
      Some(src)
    }
  }
}

///|
/// Open `path` with `O_EVTONLY` (no read access needed, does not block an
/// unmount) and watch it like `DispatchSource::vnode`. A directory reports
/// `DISPATCH_VNODE_WRITE` when an entry is added, removed or renamed.
/// `None` when `path` cannot be opened.
pub fn DispatchSource::watch_path(
  path : String,
  mask : UInt64,
  queue : DispatchQueue,
  handler : (UInt64) -> Unit,
) -> DispatchSource? {
  let fd = objc2_dispatch_open_evtonly_ffi(dispatch_string_to_utf8(path))
  if fd < 0 {
    return None
  }
  DispatchSource::vnode(fd, mask, queue, handler)
}

///|
/// Replace the event handler (`dispatch_source_set_event_handler`).
pub fn DispatchSource::set_event_handler(
  self : DispatchSource,
  handler : () -> Unit,
) -> Unit {
  match self.handler_block(fn() { @Objc2Runtime.block_void(handler) }) {
    Some(b) => objc2_dispatch_source_set_event_handler_ffi(self.obj, b)
    None => abort("block_void returned None")
  }
}

///|
/// Replace the cancel handler (`dispatch_source_set_cancel_handler`). For a
/// vnode source the file descriptor is still closed after `handler` runs.
pub fn DispatchSource::set_cancel_handler(
  self : DispatchSource,
  handler : () -> Unit,
) -> Unit {
  let block = match
    self.handler_block(fn() { @Objc2Runtime.block_void(handler) }) {
    Some(b) => b
    None => abort("block_void returned None")
  }
  objc2_dispatch_source_set_cancel_handler_ffi(self.obj, block, self.fd)
}

///|
/// Activate a new source, or undo one `suspend()` (`dispatch_resume`).
/// Trailing `_` because `resume` is a reserved word (same as `NSTask::resume_`).
/// Extra calls are ignored (libdispatch would abort on an over-resume).
pub fn DispatchSource::resume_(self : DispatchSource) -> Unit {
  if self.cancelled.val && self.activated.val && self.suspends.val == 0 {
    return
  }
  if !self.activated.val {
    self.activated.val = true
    objc2_dispatch_source_resume_ffi(self.obj)
  } else if self.suspends.val > 0 {
    self.suspends.val = self.suspends.val - 1
    objc2_dispatch_source_resume_ffi(self.obj)
  }
}

///|
/// Pause event delivery (`dispatch_suspend`); balance with `resume_()`.
/// Ignored on an inactive or cancelled source.
pub fn DispatchSource::suspend(self : DispatchSource) -> Unit {
  if self.activated.val && !self.cancelled.val {
    self.suspends.val = self.suspends.val + 1
    objc2_dispatch_source_suspend_ffi(self.obj)
  }
}

///|
/// Cancel the source (`dispatch_source_cancel`): no further events; the
/// cancel handler runs once on the source's queue (closing a vnode `fd`).
/// Balances outstanding `suspend()`s and activates a never-resumed source
/// so that happens. Idempotent.
pub fn DispatchSource::cancel(self : DispatchSource) -> Unit {
  if self.cancelled.val {
    return
  }
  self.cancelled.val = true
  objc2_dispatch_source_cancel_ffi(self.obj)
  while self.suspends.val > 0 {
    self.suspends.val = self.suspends.val - 1
    objc2_dispatch_source_resume_ffi(self.obj)
  }
  if !self.activated.val {
    self.activated.val = true
    objc2_dispatch_source_resume_ffi(self.obj)
  }
}

///|
/// `dispatch_source_testcancel`.
pub fn DispatchSource::is_cancelled(self : DispatchSource) -> Bool {
  objc2_dispatch_source_testcancel_ffi(self.obj) != 0
}

///|
/// `dispatch_source_get_data`: fired `DISPATCH_VNODE_*` bits for a vnode
/// source, the number of fires since the last handler run for a timer.
/// Meaningful inside the event handler.
pub fn DispatchSource::data(self : DispatchSource) -> UInt64 {
  objc2_dispatch_source_get_data_ffi(self.obj)
}
