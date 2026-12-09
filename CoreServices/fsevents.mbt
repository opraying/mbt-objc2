///|
/// Hand-written FSEvents cover. The generated `fs_event_stream_create` needs a
/// C function-pointer callback and an `FSEventStreamContext *`, which MoonBit
/// cannot build. `FSEventWatcher` owns an `FSEventStreamRef` whose C callback
/// (`fsevents_stub.m`) forwards each batch to a MoonBit closure (wrapped in a
/// Block, which takes the MoonBit lock on the callback thread).
///
/// The stream is scheduled on a dispatch queue (`FSEventStreamSetDispatchQueue`):
/// the handler runs there (a background thread for a serial / global queue,
/// the main thread for `DispatchQueue::main()`, which needs a running or pumped
/// main run loop).
///
/// Create flags are the generated `kFSEventStreamCreateFlag*` values (combine with
/// `|`; `kFSEventStreamCreateFlagUseCFTypes` is always added). Event flags are
/// the `kFSEventStreamEventFlag*` values. Use `kFSEventStreamCreateFlagFileEvents`
/// for per-file events (otherwise paths are directories).
///
/// Lifetime: the stream is torn down when the watcher is garbage collected,
/// but the handler closure is kept alive by the stream, so a handler that
/// captures its own watcher forms a cycle: call `invalidate()` when done.

///|
#borrow(paths, queue, block)
extern "C" fn objc2_fsevents_watcher_create_ffi(
  paths : @Objc2Runtime.Object,
  since : UInt64,
  latency : Double,
  flags : UInt32,
  queue : @Objc2Runtime.Object,
  block : @Objc2Runtime.Block,
) -> @Objc2Runtime.NullableObject = "objc2_fsevents_watcher_create"

///|
extern "C" fn objc2_fsevents_paths_new_ffi() -> @Objc2Runtime.NullableObject = "objc2_fsevents_paths_new"

///|
#borrow(paths, path)
extern "C" fn objc2_fsevents_paths_add_ffi(
  paths : @Objc2Runtime.Object,
  path : String,
) -> Unit = "objc2_fsevents_paths_add"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_start_ffi(
  w : @Objc2Runtime.Object,
) -> Int32 = "objc2_fsevents_watcher_start"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_stop_ffi(w : @Objc2Runtime.Object) -> Unit = "objc2_fsevents_watcher_stop"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_invalidate_ffi(
  w : @Objc2Runtime.Object,
) -> Unit = "objc2_fsevents_watcher_invalidate"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_flush_sync_ffi(
  w : @Objc2Runtime.Object,
) -> Unit = "objc2_fsevents_watcher_flush_sync"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_flush_async_ffi(
  w : @Objc2Runtime.Object,
) -> UInt64 = "objc2_fsevents_watcher_flush_async"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_latest_event_id_ffi(
  w : @Objc2Runtime.Object,
) -> UInt64 = "objc2_fsevents_watcher_latest_event_id"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_is_valid_ffi(
  w : @Objc2Runtime.Object,
) -> Int32 = "objc2_fsevents_watcher_is_valid"

///|
#borrow(w)
extern "C" fn objc2_fsevents_watcher_is_started_ffi(
  w : @Objc2Runtime.Object,
) -> Int32 = "objc2_fsevents_watcher_is_started"

///|
#borrow(batch)
extern "C" fn objc2_fsevents_batch_count_ffi(
  batch : @Objc2Runtime.Object,
) -> Int32 = "objc2_fsevents_batch_count"

///|
#borrow(batch)
extern "C" fn objc2_fsevents_batch_path_ffi(
  batch : @Objc2Runtime.Object,
  i : Int32,
) -> String = "objc2_fsevents_batch_path"

///|
#borrow(batch)
extern "C" fn objc2_fsevents_batch_flags_ffi(
  batch : @Objc2Runtime.Object,
  i : Int32,
) -> UInt32 = "objc2_fsevents_batch_flags"

///|
#borrow(batch)
extern "C" fn objc2_fsevents_batch_id_ffi(
  batch : @Objc2Runtime.Object,
  i : Int32,
) -> UInt64 = "objc2_fsevents_batch_id"

///|
/// `kFSEventStreamEventIdSinceNow`: only events after the stream is created.
pub const FS_EVENT_STREAM_EVENT_ID_SINCE_NOW : UInt64 = 0xFFFFFFFFFFFFFFFFUL

///|
/// One FSEvents event: the (real, symlink-resolved) path, its
/// `kFSEventStreamEventFlag*` bits and its event id.
#derive(Eq)
pub struct FSEvent {
  path : String
  flags : UInt32
  id : UInt64
}

///|
pub extend FSEvent with Eq::{equal, not_equal}

///|
pub impl Show for FSEvent with fn output(self, logger) {
  logger.write_string(
    "FSEvent { path: \{self.path.escape()}, flags: \{self.flags}, id: \{self.id} }",
  )
}

///|
pub extend FSEvent with Show::{output, to_string}

///|
/// `true` when every bit of `flag` is set in `self.flags`.
pub fn FSEvent::has(self : FSEvent, flag : UInt32) -> Bool {
  (self.flags & flag) == flag
}

///|
/// A started-or-stopped `FSEventStreamRef` on a dispatch queue. See the file header.
pub struct FSEventWatcher {
  priv box : @Objc2Runtime.Object
}

///|
fn fsevents_decode_batch(batch : @Objc2Runtime.Object) -> Array[FSEvent] {
  let n = objc2_fsevents_batch_count_ffi(batch)
  let out : Array[FSEvent] = Array(capacity=n)
  for i in 0..<n {
    out.push({
      path: objc2_fsevents_batch_path_ffi(batch, i),
      flags: objc2_fsevents_batch_flags_ffi(batch, i),
      id: objc2_fsevents_batch_id_ffi(batch, i),
    })
  }
  out
}

///|
/// `FSEventStreamCreate` + `FSEventStreamSetDispatchQueue`. Watches `paths`
/// (directories, or files with `kFSEventStreamCreateFlagFileEvents`); events
/// are coalesced for `latency` seconds and delivered to `handler` on `queue`.
/// `since` is an event id to replay history from (default: now).
/// The watcher starts stopped: call `start()`. `None` when `paths` is empty or
/// the stream cannot be created.
pub fn FSEventWatcher::new(
  paths : Array[String],
  latency : Double,
  flags : UInt32,
  queue : @Dispatch.DispatchQueue,
  handler : (Array[FSEvent]) -> Unit,
  since~ : UInt64 = FS_EVENT_STREAM_EVENT_ID_SINCE_NOW,
) -> FSEventWatcher? {
  if paths.is_empty() {
    return None
  }
  let arr = match @Objc2Runtime.adopt_object(objc2_fsevents_paths_new_ffi()) {
    Some(a) => a
    None => return None
  }
  for p in paths {
    objc2_fsevents_paths_add_ffi(arr, p)
  }
  // Delivered on `queue`: AnyThread unless it is the main queue.
  let block = match
    queue.with_block_affinity(fn() {
      @Objc2Runtime.block_id(fn(batch) {
        match batch {
          Some(b) => handler(fsevents_decode_batch(b))
          None => ()
        }
      })
    }) {
    Some(b) => b
    None => return None
  }
  let latency = if latency < 0.0 { 0.0 } else { latency }
  let raw = objc2_fsevents_watcher_create_ffi(
    arr,
    since,
    latency,
    flags,
    queue.as_object(),
    block,
  )
  match @Objc2Runtime.adopt_object(raw) {
    Some(box) => Some({ box, })
    None => None
  }
}

///|
/// `FSEventStreamStart`. `true` when the stream is running (already-running
/// counts); `false` when it failed to start or was invalidated.
pub fn FSEventWatcher::start(self : FSEventWatcher) -> Bool {
  objc2_fsevents_watcher_start_ffi(self.box) != 0
}

///|
/// `FSEventStreamStop`: stop delivering events; `start()` resumes from now.
/// Ignored when not running.
pub fn FSEventWatcher::stop(self : FSEventWatcher) -> Unit {
  objc2_fsevents_watcher_stop_ffi(self.box)
}

///|
/// Stop, `FSEventStreamInvalidate` and release the stream, which also releases
/// the handler (breaking a handler -> watcher cycle). Idempotent; the
/// watcher cannot be started again.
pub fn FSEventWatcher::invalidate(self : FSEventWatcher) -> Unit {
  objc2_fsevents_watcher_invalidate_ffi(self.box)
}

///|
/// `FSEventStreamFlushSync`: deliver pending events now and return once the
/// handler has run for them. Do not call it from the handler itself, or with
/// `DispatchQueue::main()` from the main thread (the queue would wait on itself).
pub fn FSEventWatcher::flush_sync(self : FSEventWatcher) -> Unit {
  objc2_fsevents_watcher_flush_sync_ffi(self.box)
}

///|
/// `FSEventStreamFlushAsync`: ask for pending events to be delivered soon;
/// returns the id of the last event flushed (0 when not running).
pub fn FSEventWatcher::flush_async(self : FSEventWatcher) -> UInt64 {
  objc2_fsevents_watcher_flush_async_ffi(self.box)
}

///|
/// `FSEventStreamGetLatestEventId`: the id of the last event delivered (0 when
/// invalidated). Persist it and pass it as `since` to resume later.
pub fn FSEventWatcher::latest_event_id(self : FSEventWatcher) -> UInt64 {
  objc2_fsevents_watcher_latest_event_id_ffi(self.box)
}

///|
/// `true` until `invalidate()`.
pub fn FSEventWatcher::is_valid(self : FSEventWatcher) -> Bool {
  objc2_fsevents_watcher_is_valid_ffi(self.box) != 0
}

///|
/// `true` between a successful `start()` and `stop()` / `invalidate()`.
pub fn FSEventWatcher::is_started(self : FSEventWatcher) -> Bool {
  objc2_fsevents_watcher_is_started_ffi(self.box) != 0
}
