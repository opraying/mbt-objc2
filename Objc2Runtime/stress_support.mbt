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
