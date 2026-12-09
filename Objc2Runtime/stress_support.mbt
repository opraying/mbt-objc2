///|
/// Stress / soak probes for tests (`Foundation/stress_e2e_test.mbt`). The C
/// side lives in `stress.m`, apart from the runtime core in `runtime.m`.

///|
/// Process resident set size (RSS) in bytes via `mach_task_basic_info`.
pub extern "C" fn rss_bytes() -> UInt64 = "objc2_rss_bytes"

///|
/// Current Scoped GIL active source count (blocks, IMPs, CFRunLoopDriver).
/// Zero means the Scoped GIL fast path is active.
pub extern "C" fn gil_source_count() -> Int64 = "objc2_gil_source_count"

///|
/// Number of times a non-main thread has entered MoonBit through `objc2_gil_enter`.
/// Used as a dynamic audit gate (P3 zero-GIL target: 0 in production flows).
pub extern "C" fn foreign_entry_count() -> Int64 = "objc2_foreign_entry_count"

///|
/// Reset `foreign_entry_count()` to 0.
pub extern "C" fn foreign_entry_reset() -> Unit = "objc2_foreign_entry_reset"

///|
/// Number of times a non-hoppable MainOnly Block/IMP was invoked from a non-main
/// thread (aborts in debug builds; returns default value in release builds).
pub extern "C" fn affinity_violation_count() -> Int64 = "objc2_affinity_violation_count"

///|
/// Reset `affinity_violation_count()` to 0.
pub extern "C" fn affinity_violation_reset() -> Unit = "objc2_affinity_violation_reset"

///|
/// Number of times a MainOnly void Block was automatically hopped to the main queue.
pub extern "C" fn main_hop_count() -> Int64 = "objc2_main_hop_count"

///|
/// Reset `main_hop_count()` to 0.
pub extern "C" fn main_hop_reset() -> Unit = "objc2_main_hop_reset"

///|
extern "C" fn objc2_main_hop_report_utf8_ffi() -> Bytes = "objc2_main_hop_report_utf8"

///|
/// Return a comma-separated `tag=count` histogram of background-to-main hops
/// recorded since the last `main_hop_reset()`.
pub fn main_hop_report() -> String {
  @utf8.decode_lossy(objc2_main_hop_report_utf8_ffi()[:])
}

///|
extern "C" fn objc2_set_affinity_abort_ffi(enabled : Int32) -> Int32 = "objc2_set_affinity_abort"

///|
extern "C" fn objc2_restore_affinity_abort_ffi(prev_raw : Int32) -> Unit = "objc2_restore_affinity_abort"

///|
/// Enable or disable immediate `abort()` on MainOnly non-hoppable affinity
/// violations (overrides `OBJC2_AFFINITY_ABORT` env var). Works even when C
/// stubs are compiled with `-DNDEBUG`.
pub fn set_affinity_abort(enabled : Bool) -> Unit {
  ignore(objc2_set_affinity_abort_ffi(if enabled { 1 } else { 0 }))
}

///|
/// Run `f()` with `affinity_abort` temporarily set to `enabled`, restoring the
/// exact previous state (including unset/`-1` env fallback) on exit.
pub fn[T] with_affinity_abort(enabled : Bool, f : () -> T raise?) -> T raise? {
  let prev = objc2_set_affinity_abort_ffi(if enabled { 1 } else { 0 })
  defer objc2_restore_affinity_abort_ffi(prev)
  f()
}

///|
/// Current number of live entries in the `any_thread` Block registry.
pub extern "C" fn any_thread_registry_len() -> Int64 = "objc2_any_thread_registry_len"

///|
/// Current capacity of the `any_thread` Block registry hash table.
pub extern "C" fn any_thread_registry_cap() -> Int64 = "objc2_any_thread_registry_cap"

///|
extern "C" fn objc2_block_set_next_any_thread(enabled : Int32) -> Int32 = "objc2_block_set_next_any_thread"

///|
/// Run `create()` with thread-local `any_thread` Block registration enabled so
/// any Objective-C Block constructed inside `create` is explicitly marked
/// `AnyThread` (permitted to execute MoonBit on background threads).
/// Nesting-safe: saves and restores the previous TLS flag on exit.
pub fn[T] with_any_thread_block(create : () -> T) -> T {
  let prev = objc2_block_set_next_any_thread(1)
  defer ignore(objc2_block_set_next_any_thread(prev))
  create()
}

///|
/// Phase 1 (prepare) of two-phase off-main-thread CF release: retains `count`
/// raw `CFTypeRef` pointers into a C batch WITHOUT dispatching yet. Callers
/// MUST clear their main-thread MoonBit references BEFORE calling
/// `release_batch_submit(handle)` so the final dealloc deterministically runs
/// on the background `QOS_CLASS_UTILITY` queue (zero MoonBit heap / GIL).
#borrow(ptrs)
pub extern "C" fn release_cf_batch_prepare(
  ptrs : FixedArray[UInt64],
  count : Int32,
) -> UInt64 = "objc2_release_cf_batch_prepare"

///|
/// Phase 1 (prepare) of two-phase off-main-thread ObjC release.
///
/// SAFETY: ONLY use for thread-safe ObjC value/bitmap objects (`NSImage`,
/// `UIImage`, `NSData`). NEVER pass `NSView`, `UIView`, or layer-tree-attached
/// `CALayer` instances.
#borrow(ptrs)
pub extern "C" fn release_objc_batch_prepare(
  ptrs : FixedArray[UInt64],
  count : Int32,
) -> UInt64 = "objc2_release_objc_batch_prepare"

///|
/// Phase 2 (submit) of two-phase off-main-thread release: dispatches a handle
/// returned by `release_cf_batch_prepare` or `release_objc_batch_prepare` to
/// `QOS_CLASS_UTILITY`. No-op if `handle == 0UL`.
pub extern "C" fn release_batch_submit(handle : UInt64) -> Unit = "objc2_release_batch_submit"

///|
/// Start `threads` concurrent GCD worker tasks, each invoking `block`
/// `iters_per_thread` times. Returns an opaque handle to pass to
/// `stress_dispatch_wait`.
#borrow(block)
pub extern "C" fn stress_dispatch_start(
  block : Block,
  threads : Int32,
  iters_per_thread : Int32,
) -> Ptr = "objc2_stress_dispatch_start"

///|
/// Release the Scoped GIL and wait for a `stress_dispatch_start` group to finish.
pub extern "C" fn stress_dispatch_wait(group : Ptr) -> Unit = "objc2_stress_dispatch_wait"

///|
#borrow(block, buf)
extern "C" fn objc2_stress_affinity_abort_probe_ffi(
  block : Block,
  buf : FixedArray[Byte],
  cap : Int32,
) -> Int64 = "objc2_stress_affinity_abort_probe"

///|
/// Outcome of `affinity_abort_probe`.
#derive(Debug, Eq)
pub(all) enum AffinityAbortProbe {
  /// The child died from `signal` (6 = SIGABRT) after writing `stderr`.
  Signaled(signal~ : Int32, stderr~ : String)
  /// The child exited normally with `code` (3: the violation did not abort).
  Exited(code~ : Int32, stderr~ : String)
  /// fork / pipe / waitpid failed.
  ProbeFailed
  /// Not run: ThreadSanitizer build (no threads after a multi-threaded fork).
  Skipped
}

///|
/// §25.3 #1 subprocess probe for the abort branch: fork a child that sets
/// `OBJC2_AFFINITY_ABORT=1` (re-read from the environment) and calls the
/// MainOnly `block` (a value-returning Block, e.g. `block_ret_id`) from a
/// non-main thread. The parent's own abort state is untouched.
pub fn affinity_abort_probe(block : Block) -> AffinityAbortProbe {
  let buf : FixedArray[Byte] = FixedArray::make(4096, b'\x00')
  affinity_probe_result(
    objc2_stress_affinity_abort_probe_ffi(block, buf, buf.length()),
    buf,
  )
}

///|
#borrow(block, out)
extern "C" fn objc2_stress_any_thread_registry_ffi(
  block : Block,
  threads : Int32,
  iters : Int32,
  copies : Int32,
  out : FixedArray[Int64],
) -> Unit = "objc2_stress_any_thread_registry"

///|
/// Result of `stress_any_thread_registry`.
#derive(Debug)
pub(all) struct AnyThreadRegistryStress {
  /// Largest registry capacity observed (bounded: tombstones rehash in place).
  max_cap : Int64
  /// Registry entries left after every Block was released (expected 0).
  final_len : Int64
  /// Background-copied Blocks that were not registered (expected 0).
  unregistered : Int64
  /// Main-thread `is_any_thread` probes that found a live entry.
  probe_hits : Int64
  /// Main-thread probe rounds (deferred decrefs drain between rounds).
  probe_rounds : Int64
}

///|
/// §25.3 #2 registry churn: `threads` workers each build `iters` heap Blocks
/// from `block`'s stack image on a background thread (auto-registered as
/// AnyThread), add `copies` references, and hand them to the next worker,
/// which releases them; the main thread probes the registry meanwhile.
/// Synchronous; drains deferred releases before returning.
pub fn stress_any_thread_registry(
  block : Block,
  threads~ : Int32 = 8,
  iters~ : Int32,
  copies~ : Int32 = 2,
) -> AnyThreadRegistryStress {
  let out : FixedArray[Int64] = FixedArray::make(5, 0L)
  objc2_stress_any_thread_registry_ffi(block, threads, iters, copies, out)
  {
    max_cap: out[0],
    final_len: out[1],
    unregistered: out[2],
    probe_hits: out[3],
    probe_rounds: out[4],
  }
}

///|
/// §25.3 #3: start `threads` background threads that only `_Block_copy` /
/// `_Block_release` `block` (a MainOnly Block) `iters_per_thread` times.
/// Poll `stress_block_rc_done`, then `stress_block_rc_wait`.
#borrow(block)
pub extern "C" fn stress_block_rc_start(
  block : Block,
  threads : Int32,
  iters_per_thread : Int32,
) -> Ptr = "objc2_stress_block_rc_start"

///|
extern "C" fn objc2_stress_block_rc_done_ffi(handle : Ptr) -> Int32 = "objc2_stress_block_rc_done"

///|
/// Whether every `stress_block_rc_start` worker finished.
pub fn stress_block_rc_done(handle : Ptr) -> Bool {
  objc2_stress_block_rc_done_ffi(handle) != 0
}

///|
/// Join the `stress_block_rc_start` workers (MoonBit lock released) and drop
/// their Block reference.
pub extern "C" fn stress_block_rc_wait(handle : Ptr) -> Unit = "objc2_stress_block_rc_wait"

///|
/// MoonBit refcount of the closure `block` holds (`-1`: none).
#borrow(block)
pub extern "C" fn stress_block_closure_rc(block : Block) -> Int32 = "objc2_stress_block_closure_rc"

///|
#borrow(name)
extern "C" fn objc2_stress_env_i64_ffi(name : Bytes, dflt : Int64) -> Int64 = "objc2_stress_env_i64"

///|
/// Integer environment knob for stress executables (`dflt` when unset or
/// not a decimal integer).
pub fn stress_env_int64(name : String, dflt : Int64) -> Int64 {
  let b = @utf8.encode(name)
  objc2_stress_env_i64_ffi(b + b"\x00", dflt)
}

///|
#borrow(obj, buf)
extern "C" fn objc2_stress_affinity_abort_probe_send_ffi(
  obj : Object,
  sel : Sel,
  buf : FixedArray[Byte],
  cap : Int32,
) -> Int64 = "objc2_stress_affinity_abort_probe_send"

///|
fn affinity_probe_result(
  r : Int64,
  buf : FixedArray[Byte],
) -> AffinityAbortProbe {
  if r == -2L {
    return Skipped
  } else if r < 0L {
    return ProbeFailed
  }
  let status = (r >> 32).to_int()
  let len = (r & 0xFFFF_FFFFL).to_int()
  let stderr = @utf8.decode_lossy(Bytes::makei(len, i => buf[i])[:])
  if status >= 1000 {
    Exited(code=status - 1000, stderr~)
  } else {
    Signaled(signal=status, stderr~)
  }
}

///|
/// §22.2 R3 subprocess probe for ClassDecl IMPs: like `affinity_abort_probe`,
/// but the child sends the id-returning, argument-less selector `sel` to
/// `obj` (an instance of a MainOnly ClassDecl class) from a non-main thread.
pub fn affinity_abort_probe_send(obj : Object, sel : Sel) -> AffinityAbortProbe {
  let buf : FixedArray[Byte] = FixedArray::make(4096, b'\x00')
  affinity_probe_result(
    objc2_stress_affinity_abort_probe_send_ffi(obj, sel, buf, buf.length()),
    buf,
  )
}

///|
#borrow(obj)
extern "C" fn objc2_stress_mbt_rc_ffi(obj : Ref[Int32]) -> Int32 = "objc2_stress_mbt_rc"

///|
/// MoonBit refcount of `r` (test support: observe when captured state is
/// released).
pub fn stress_ref_rc(r : Ref[Int32]) -> Int32 {
  objc2_stress_mbt_rc_ffi(r)
}

///|
/// Host / closure decrefs queued by background releases, not yet drained by
/// the main thread (`drain_deferred_releases`).
pub extern "C" fn deferred_release_pending() -> Int64 = "objc2_deferred_release_pending"

///|
/// Retain `obj` and park a background thread that will release it; pass the
/// handle to `stress_bg_release_finish` once every other reference is gone.
#borrow(obj)
pub extern "C" fn stress_bg_release_start(obj : Object) -> Ptr = "objc2_stress_bg_release_start"

///|
extern "C" fn objc2_stress_bg_release_finish_ffi(handle : Ptr) -> Int32 = "objc2_stress_bg_release_finish"

///|
/// Let the `stress_bg_release_start` thread drop its reference (the MoonBit
/// lock is released meanwhile) and join it; `true` when that release ran off
/// the main thread.
pub fn stress_bg_release_finish(handle : Ptr) -> Bool {
  objc2_stress_bg_release_finish_ffi(handle) != 0
}

///|
/// Send the void selector `sel` (one object argument) to `obj` from
/// `threads` background threads, `iters` times each, with the MoonBit lock
/// released. Calls on a MainOnly class hop to the main queue: pump it after.
#borrow(obj, arg)
pub extern "C" fn stress_send_void_id(
  obj : Object,
  sel : Sel,
  arg : Object,
  threads : Int32,
  iters : Int32,
) -> Unit = "objc2_stress_send_void_id"

///|
/// Start a batch of objects to release from background threads
/// (`stress_bg_pool_add`, then `stress_bg_pool_release`).
pub extern "C" fn stress_bg_pool_new() -> Ptr = "objc2_stress_bg_pool_new"

///|
/// Retain `obj` into the pool.
#borrow(obj)
pub extern "C" fn stress_bg_pool_add(pool : Ptr, obj : Object) -> Unit = "objc2_stress_bg_pool_add"

///|
/// Release every pooled object from `threads` background threads at once
/// (MoonBit lock released), free the pool, and return the object count.
pub extern "C" fn stress_bg_pool_release(pool : Ptr, threads : Int32) -> Int64 = "objc2_stress_bg_pool_release"

///|
/// From a background thread, send void `sel` (`-x:replyHandler:` shape:
/// object, then a Block) to `obj` with a stack Block that increments
/// `stress_reply_calls()` when called; the thread's frame is scrubbed right
/// after the send returns.
#borrow(obj, arg)
pub extern "C" fn stress_send_with_stack_reply(
  obj : Object,
  sel : Sel,
  arg : Object,
) -> Unit = "objc2_stress_send_with_stack_reply"

///|
/// Calls made so far to the `stress_send_with_stack_reply` reply Blocks.
pub extern "C" fn stress_reply_calls() -> Int64 = "objc2_stress_reply_calls"

///|
/// Send BOOL-returning `sel` (one object argument) to `obj` from a
/// background thread; the result (0 / 1).
#borrow(obj, arg)
pub extern "C" fn stress_send_bool_id_bg(
  obj : Object,
  sel : Sel,
  arg : Object,
) -> Int32 = "objc2_stress_send_bool_id_bg"
