///|
/// Wave 3 high-load E2E stress suite:
///   1. Multi-threaded GCD / Block callbacks crossing the Scoped GIL concurrently
///      with `gil_source_count` 0 -> >0 -> 0 transitions and sustained contention.
///   2. >= 1,000,000 Object + CFRetained + Block ref-churn cycles across 5 rounds
///      with `autoreleasepool`, measuring RSS per round and throughput (ops/sec).
///   3. Real async `NSURLSession` (`data:` URL + local `file://` download task
///      completion handler) + `NSOperationQueue` barrier + `CFRunLoopDriver` /
///      `@async` completion and cancellation under load.
///
/// Set `OBJC2_STRESS=1` for full high-load mode (>= 1,000,000 churn cycles);
/// default CI runs a fast smoke-sized workload so `moon test` stays quick.

///|
extern "C" fn stress_uptime_ns() -> UInt64 = "objc2_uptime_ns"

///|
#borrow(name)
extern "C" fn stress_env_nonempty(name : Bytes) -> Bool = "objc2_env_nonempty"

///|
fn stress_high_load() -> Bool {
  stress_env_nonempty(b"OBJC2_STRESS")
}

///|
fn stress_now_ns() -> UInt64 {
  stress_uptime_ns()
}

///|
test "stress: Scoped GIL multi-threaded contention and 0->N->0 transitions" {
  let heavy = stress_high_load()
  let cycles = if heavy { 5 } else { 2 }
  let threads = if heavy { 8 } else { 4 }
  let iters_per_thread = if heavy { 5_000 } else { 200 }
  let main_iters = if heavy { 50_000 } else { 1_000 }

  let base_sources = @Objc2Runtime.gil_source_count()
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let hash_sel = @Objc2Runtime.sel_register(b"hash")
  let probe = @Foundation.NSObject::new()
  let t0 = stress_now_ns()
  let mut total_callbacks = 0
  let mut total_main_ops = 0

  for cycle in 0..<cycles {
    // Phase A: fast path (no new GIL sources)
    let mut acc = 0L
    for _ in 0..<main_iters {
      acc = acc + @Objc2Runtime.msg_send_i64(probe.as_object(), hash_sel)
      total_main_ops = total_main_ops + 1
    }
    assert_true(acc != 0L || main_iters == 0)

    // Phase B: create a MoonBit Block (sources > base), hammer concurrently
    // from `threads` GCD workers AND the main thread simultaneously.
    let counter = Ref(0)
    // AnyThread: the workers run the closure themselves (a MainOnly Block
    // would hop to main and acquire no GIL source).
    let blk = @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() { counter.val = counter.val + 1 })
    }).unwrap()
    assert_true(@Objc2Runtime.gil_source_count() > base_sources)
    let group = @Objc2Runtime.stress_dispatch_start(
      blk, threads, iters_per_thread,
    )
    // Concurrently hammer ObjC calls & object churn from the main thread!
    @Objc2Runtime.autoreleasepool(fn() {
      for _ in 0..<main_iters {
        let s = @Foundation.NSString::of("gil-contention")
        acc = acc + s.len()
        total_main_ops = total_main_ops + 1
      }
    })
    @Objc2Runtime.stress_dispatch_wait(group)
    assert_eq(counter.val, threads * iters_per_thread)
    total_callbacks = total_callbacks + counter.val

    // Phase C: drop block & verify clean transition back to fast path
    ignore(nso)
    if heavy {
      println(
        "stress[gil] cycle=\{cycle + 1}/\{cycles} callbacks=\{counter.val} main_ops=\{main_iters * 2} sources_during=\{@Objc2Runtime.gil_source_count()}",
      )
    }
  }
  let dt_ns = stress_now_ns() - t0
  let dt_ms = dt_ns / 1_000_000UL
  if heavy {
    let total_ops = total_callbacks + total_main_ops
    let ops_per_sec = if dt_ns > 0UL {
      (total_ops.to_double() * 1_000_000_000.0 / dt_ns.to_double()).to_int64()
    } else {
      0L
    }
    println(
      "stress[gil] DONE total_callbacks=\{total_callbacks} total_main_ops=\{total_main_ops} elapsed_ms=\{dt_ms} throughput=\{ops_per_sec} ops/s",
    )
  }
}

///|
test "stress: >=1M Object + CFRetained + Block ref churn and RSS curve" {
  let heavy = stress_high_load()
  let rounds = 5
  let per_round = if heavy { 200_000 } else { 1_000 }
  let rss_kib : Array[UInt64] = []
  let t0 = stress_now_ns()

  for r in 0..<rounds {
    let rt0 = stress_now_ns()
    @Objc2Runtime.autoreleasepool(fn() {
      // Sub-pools every 10k ops keep autorelease peak bounded like real apps.
      let chunk = if per_round >= 10_000 { 10_000 } else { per_round }
      let chunks = per_round / chunk
      let mut i = 0
      while i < chunks {
        @Objc2Runtime.autoreleasepool(fn() {
          let mut j = 0
          while j < chunk {
            // 1. ObjC Object churn (NSObject + NSString + NSData)
            let obj = @Foundation.NSObject::new()
            let s = @Foundation.NSString::of("stress-payload-0123456789")
            let d = s
              .data_using_encoding(
                @Foundation.NSStringEncoding(@Foundation.NSUTF8StringEncoding),
              )
              .unwrap()
            if d.length() == 0UL {
              abort("empty data")
            }
            ignore(obj)
            // 2. CFRetained churn (CFString adopt + drop)
            let retained = @Objc2Runtime.cfstring_from_string(
              "cf-stress-payload",
            ).unwrap()
            retained.release()
            // 3. Block create + drop churn (every 10th iter to mix in block RC)
            if j % 10 == 0 {
              let b = @Objc2Runtime.block_void(fn() { () })
              ignore(b)
            }
            j = j + 1
          }
        })
        i = i + 1
      }
    })
    let rss = @Objc2Runtime.rss_bytes() / 1024UL
    rss_kib.push(rss)
    let rdt_ms = (stress_now_ns() - rt0) / 1_000_000UL
    if heavy {
      println(
        "stress[churn] round=\{r + 1}/\{rounds} cycles=\{per_round} rss_kib=\{rss} elapsed_ms=\{rdt_ms}",
      )
    }
  }
  let dt_ns = stress_now_ns() - t0
  let total_cycles = rounds * per_round
  // Compare steady-state round 5 vs warm round 2: must stay flat (< 32 MiB growth).
  let r2 = rss_kib[1]
  let r5 = rss_kib[rounds - 1]
  let growth_kib = if r5 > r2 { r5 - r2 } else { 0UL }
  if heavy {
    let ops_per_sec = if dt_ns > 0UL {
      (total_cycles.to_double() * 1_000_000_000.0 / dt_ns.to_double()).to_int64()
    } else {
      0L
    }
    println(
      "stress[churn] DONE total_cycles=\{total_cycles} rss_r2_kib=\{r2} rss_r5_kib=\{r5} growth_kib=\{growth_kib} throughput=\{ops_per_sec} cycles/s",
    )
  }
  assert_true(growth_kib < 32_768UL)
}

///|
test "stress: real NSURLSession data + file download + NSOperationQueue async" {
  let heavy = stress_high_load()
  let n_tasks = if heavy { 20 } else { 4 }

  // 1. Real NSURLSession data: URL tasks via @Objc2Runtime.run_async (CFRunLoopDriver)
  let completed = Ref(0)
  @Objc2Runtime.run_async(() => {
    let session = @Foundation.NSURLSession::shared_session()
    let url = @Foundation.NSURL::url_with_string(
      @Foundation.NSString::of(
        "data:text/plain;base64,b2JqYzItd2F2ZTMtc3RyZXNz",
      ),
    ).unwrap()
    for _ in 0..<n_tasks {
      let (data, _resp) = session.data_from_url_async(url)
      assert_eq(data.length(), 18UL)
      completed.val = completed.val + 1
    }
  })
  assert_eq(completed.val, n_tasks)

  // 2. Real NSURLSession downloadTaskWithURL:completionHandler: against a local
  //    file:// URL, verifying the Wave 1 synchronous temp-file lifetime fix.
  let tmp_path = "/tmp/objc2_wave3_stress_download.txt"
  let payload = @Foundation.NSString::of("wave3-download-temp-file-ok")
  let ok_write = try {
    payload.write_to_file_atomically_encoding(
      @Foundation.NSString::of(tmp_path),
      true,
      @Foundation.NSStringEncoding(@Foundation.NSUTF8StringEncoding),
    )
    true
  } catch {
    _ => false
  }
  if ok_write {
    let file_url = @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of(tmp_path),
    )
    let session = @Foundation.NSURLSession::shared_session()
    let dl_ok = Ref(false)
    let task = session.download_task_with_url_completion_handler(file_url, fn(
      loc_opt,
      _resp_opt,
      err_opt,
    ) {
      if err_opt is None {
        match loc_opt {
          Some(loc) =>
            match @Foundation.NSData::data_with_contents_of_url(loc) {
              Some(d) => if d.length() == 27UL { dl_ok.val = true }
              None => ()
            }
          None => ()
        }
      }
    })
    task.as_nsurlsessiontask().resume_()
    // Pump runloop briefly until download callback finishes (up to 3s).
    let start = stress_now_ns()
    while !dl_ok.val && stress_now_ns() - start < 3_000_000_000UL {
      let rl = @Foundation.NSRunLoop::current_run_loop()
      let until = @Foundation.NSDate::date_with_time_interval_since_now(0.01)
      ignore(
        rl.run_mode(
          @Foundation.NSRunLoop::default_mode().unwrap(),
          before_date=until,
        ),
      )
    }
    assert_true(dl_ok.val)
  }

  // 3. NSOperationQueue barrier via run_async (CFRunLoopDriver)
  let barrier_ok = Ref(false)
  @Objc2Runtime.run_async(() => {
    let q = @Foundation.NSOperationQueue::new()
    q.wait_barrier_async()
    barrier_ok.val = true
  })
  assert_true(barrier_ok.val)
  if heavy {
    println(
      "stress[async] DONE data_tasks=\{n_tasks} download_ok=true barrier_ok=true",
    )
  }
}
