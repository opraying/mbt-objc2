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
