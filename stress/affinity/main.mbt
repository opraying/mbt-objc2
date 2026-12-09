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
fn main {
  let iters = @Objc2Runtime.stress_env_int64("OBJC2_STRESS_ITERS", 1_000_000L).to_int()
  let threads = @Objc2Runtime.stress_env_int64("OBJC2_STRESS_THREADS", 8L).to_int()
  @Objc2Runtime.set_affinity_abort(true)
  @Objc2Runtime.affinity_violation_reset()
  abort_probe()
  registry_churn(threads, iters)
  main_only_rc(threads, iters)
  println("stress-affinity: ok")
}
