// §25.3 #2 / #3 stress target. Exits non-zero (abort) on any failed check;
// ThreadSanitizer reports are checked by scripts/stress-affinity.sh.

///|
fn check(ok : Bool, what : String) -> Unit {
  if !ok {
    println("stress-affinity: FAILED: \{what}")
    abort(what)
  }
}

///|
fn registry_churn(threads : Int32, iters : Int32) -> Unit {
  let baseline = @Objc2Runtime.any_thread_registry_len()
  let hits = Ref(0)
  let tmpl = @Objc2Runtime.block_void(fn() { hits.val += 1 }).unwrap()
  let r = @Objc2Runtime.stress_any_thread_registry(
    tmpl,
    threads~,
    iters~,
    copies=2,
  )
  println(
    "registry: threads=\{threads} iters=\{iters} max_cap=\{r.max_cap} final_len=\{r.final_len} unregistered=\{r.unregistered} probe_hits=\{r.probe_hits} probe_rounds=\{r.probe_rounds}",
  )
  check(r.unregistered == 0L, "every background-copied Block registers")
  check(r.final_len == baseline, "registry len returns to baseline")
  // Live entries are bounded by the hand-off rings (threads x 1024), so the
  // table only rehashes in place; capacity must not track the iteration count.
  check(
    r.max_cap <= (threads * 1024 * 16).to_int64(),
    "registry cap stays bounded",
  )
  check(hits.val == 0, "template closure never invoked")
}

///|
fn main_only_rc(threads : Int32, iters : Int32) -> Unit {
  let count = Ref(0)
  let tmpl = @Objc2Runtime.block_void(fn() { count.val += 1 }).unwrap()
  let rc0 = @Objc2Runtime.stress_block_closure_rc(tmpl)
  let h = @Objc2Runtime.stress_block_rc_start(tmpl, threads, iters / threads)
  // Main thread keeps running MoonBit while the workers churn the Block RC.
  let acc : Array[String] = []
  let mut spins = 0L
  while !@Objc2Runtime.stress_block_rc_done(h) {
    acc.push("x\{acc.length()}")
    if acc.length() > 4096 {
      acc.clear()
    }
    spins += 1L
  }
  @Objc2Runtime.stress_block_rc_wait(h)
  @Objc2Runtime.drain_deferred_releases()
  let rc1 = @Objc2Runtime.stress_block_closure_rc(tmpl)
  println(
    "main_only_rc: threads=\{threads} total_iters=\{iters} rc0=\{rc0} rc1=\{rc1} main_spins=\{spins}",
  )
  check(rc0 > 0 && rc1 == rc0, "closure refcount unchanged")
  check(count.val == 0, "MainOnly closure never invoked")
  check(
    @Objc2Runtime.affinity_violation_count() == 0L,
    "no affinity violations",
  )
}

///|
fn abort_probe() -> Unit {
  let ret = @Objc2Runtime.block_ret_id(fn() { None }).unwrap()
  let r = @Objc2Runtime.affinity_abort_probe(ret)
  let desc = match r {
    Signaled(signal~, stderr~) => "signaled \{signal}: \{stderr.trim()}"
    Exited(code~, stderr~) => "exited \{code}: \{stderr.trim()}"
    ProbeFailed => "probe failed"
    Skipped => "skipped (sanitizer build)"
  }
  println("abort_probe: \{desc}")
  match r {
    Signaled(signal=6, ..) | Skipped => ()
    _ => check(false, "abort probe: SIGABRT expected")
  }
}

///|
fn sel_named(s : String) -> @Objc2Runtime.Sel {
  @Objc2Runtime.sel_register(@Objc2Runtime.cstring(s))
}

///|
/// §22.2 R3: MainOnly ClassDecl void IMPs sent from background threads hop
/// to main; AnyThread ones run inline under the GIL.
fn class_imp_hops(threads : Int32, iters : Int32) -> Unit {
  let on_main = Ref(0)
  let off_main = Ref(0)
  let main_obj = @Objc2Runtime.ClassDecl::new("Obc2StressMainOnly")
    .with_methods(fn(m) {
      m.add_void_id("ping:", fn(_me, _a) {
        if @Objc2Runtime.is_main_thread() {
          on_main.val += 1
        } else {
          off_main.val += 1
        }
      })
    })
    .instance()
    .unwrap()
  let any_hits = Ref(0)
  let any_obj = @Objc2Runtime.ClassDecl::new("Obc2StressAnyThread")
    .with_methods(fn(m) {
      m.add_void_id("ping:", fn(_me, _a) { any_hits.val += 1 })
    })
    .any_thread()
    .instance()
    .unwrap()
  let arg = @Objc2Runtime.nsstring_from_string("stress")
  let sources0 = @Objc2Runtime.gil_source_count()
  @Objc2Runtime.main_hop_reset()
  @Objc2Runtime.stress_send_void_id(
    main_obj,
    sel_named("ping:"),
    arg,
    threads,
    iters,
  )
  let total = threads * iters
  let mut spins = 0
  while on_main.val < total && spins < 600_000 {
    @Objc2Runtime.pump_main_run_loop_ms(1)
    spins += 1
  }
  @Objc2Runtime.stress_send_void_id(
    any_obj,
    sel_named("ping:"),
    arg,
    threads,
    iters,
  )
  println(
    "class_imp: threads=\{threads} iters=\{iters} main_only_on_main=\{on_main.val} off_main=\{off_main.val} hops=\{@Objc2Runtime.main_hop_count()} any_thread_hits=\{any_hits.val} sources=\{sources0}->\{@Objc2Runtime.gil_source_count()}",
  )
  check(on_main.val == total && off_main.val == 0, "MainOnly IMPs ran on main")
  check(
    @Objc2Runtime.main_hop_count() == total.to_int64(),
    "one hop per MainOnly call",
  )
  check(any_hits.val == total, "AnyThread IMPs ran inline")
  check(@Objc2Runtime.gil_source_count() == sources0, "sources unchanged")
  @Objc2Runtime.main_hop_reset()
}

///|
/// §22.2 R3: last releases of MainOnly ClassDecl instances on background
/// threads queue the host decrefs for the main thread.
fn class_bg_dealloc(threads : Int32, count : Int32) -> Unit {
  let tracker = Ref(0)
  let rc0 = @Objc2Runtime.stress_ref_rc(tracker)
  // Settle releases from earlier phases (an AnyThread instance gives back its
  // source when its last wrapper release drains).
  @Objc2Runtime.drain_deferred_releases()
  let sources0 = @Objc2Runtime.gil_source_count()
  let batch = 10_000
  let mut released = 0L
  let mut made = 0
  while made < count {
    let n = if count - made < batch { count - made } else { batch }
    let pool = @Objc2Runtime.stress_bg_pool_new()
    for _ in 0..<n {
      let obj = @Objc2Runtime.ClassDecl::anonymous()
        .with_methods(fn(m) {
          m.add_void_id("bump:", fn(_me, _a) { tracker.val += 1 })
        })
        .instance()
        .unwrap()
      @Objc2Runtime.stress_bg_pool_add(pool, obj)
    }
    // Flush wrapper releases so the pool holds the last references.
    @Objc2Runtime.drain_deferred_releases()
    released += @Objc2Runtime.stress_bg_pool_release(pool, threads)
    @Objc2Runtime.drain_deferred_releases()
    made += n
  }
  let rc1 = @Objc2Runtime.stress_ref_rc(tracker)
  println(
    "class_dealloc: threads=\{threads} instances=\{released} rc0=\{rc0} rc1=\{rc1} pending=\{@Objc2Runtime.deferred_release_pending()} sources=\{sources0}->\{@Objc2Runtime.gil_source_count()}",
  )
  check(released == count.to_int64(), "every instance released")
  check(rc1 == rc0, "every host decref drained on main")
  check(@Objc2Runtime.gil_source_count() == sources0, "sources unchanged")
}

///|
fn main {
  let iters = @Objc2Runtime.stress_env_int64("OBJC2_STRESS_ITERS", 1_000_000L).to_int()
  let threads = @Objc2Runtime.stress_env_int64("OBJC2_STRESS_THREADS", 8L).to_int()
  @Objc2Runtime.set_affinity_abort(true)
  @Objc2Runtime.affinity_violation_reset()
  abort_probe()
  registry_churn(threads, iters)
  main_only_rc(threads, iters)
  let imp_iters = @Objc2Runtime.stress_env_int64(
    "OBJC2_STRESS_IMP_ITERS",
    (iters / 100).to_int64(),
  ).to_int()
  class_imp_hops(threads, imp_iters)
  class_bg_dealloc(
    threads,
    @Objc2Runtime.stress_env_int64(
      "OBJC2_STRESS_DEALLOCS",
      (iters / 10).to_int64(),
    ).to_int(),
  )
  check(
    @Objc2Runtime.affinity_violation_count() == 0L,
    "no affinity violations overall",
  )
  println("stress-affinity: ok")
}
