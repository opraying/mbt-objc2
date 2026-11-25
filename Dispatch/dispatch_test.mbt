///|
test "DispatchQueue main, global QoS tiers, serial & concurrent labels, and ObjCObject traits" {
  let main_q = @Dispatch.DispatchQueue::main()
  let main_q2 = @Dispatch.DispatchQueue::main()
  assert_true(main_q == main_q2)
  assert_eq(main_q.hash(), main_q2.hash())
  assert_true(main_q.label().contains("main-thread"))
  assert_true(main_q.to_string().length() > 0)

  let qos_tiers : Array[@Dispatch.DispatchQoS] = [
    UserInteractive,
    UserInitiated,
    Default,
    Utility,
    Background,
  ]
  for qos in qos_tiers {
    let gq = @Dispatch.DispatchQueue::global(qos~)
    assert_true(gq.label().length() > 0)
    assert_true(gq == @Dispatch.DispatchQueue::global(qos~))
    assert_true(qos.to_string().length() > 0)
  }
  assert_true(
    @Dispatch.DispatchQoS::UserInteractive != @Dispatch.DispatchQoS::Background,
  )

  let sq = @Dispatch.DispatchQueue::serial("com.objc2.serial", qos=UserInitiated)
  let cq = @Dispatch.DispatchQueue::concurrent(
    "com.objc2.concurrent",
    qos=Utility,
  )
  assert_eq(sq.label(), "com.objc2.serial")
  assert_eq(cq.label(), "com.objc2.concurrent")
  assert_true(sq != cq)

  // Verify ObjCObject dynamic cast round-trip and negative cast check
  let sq_obj = sq.as_object()
  let roundtrip : @Dispatch.DispatchQueue? = @Objc2Runtime.cast(sq_obj)
  match roundtrip {
    Some(q) => assert_true(q == sq)
    None => abort("expected cast[Object, DispatchQueue] to succeed")
  }
  let wrong_cast : @Dispatch.DispatchGroup? = @Objc2Runtime.cast(sq)
  match wrong_cast {
    None => ()
    Some(_) => abort("expected cast[DispatchQueue, DispatchGroup] to be None")
  }

  // Verify synchronous block execution on serial queue
  let sync_val = Ref(0)
  match @Objc2Runtime.block_void(fn() { sync_val.val = 77 }) {
    Some(b) => sq.sync_block(b)
    None => abort("block_void returned None")
  }
  assert_eq(sync_val.val, 77)
}

///|
test "DispatchQueue serial strict FIFO ordering and barrier_async inside run_async" {
  let fifo_log : Array[Int] = []
  @Objc2Runtime.run_async(() => {
    let sq = @Dispatch.DispatchQueue::serial(
      "com.objc2.serial.fifo",
      qos=UserInitiated,
    )
    let mut i = 1
    while i <= 6 {
      let step = i * 10
      // `block_main_void` executes pure C on `sq` in strict FIFO order and posts
      // each step onto `dispatch_get_main_queue()` in that exact sequence.
      match @Objc2Runtime.block_main_void(fn() { fifo_log.push(step) }) {
        Some(b) => sq.async_block(b)
        None => abort("block_main_void returned None")
      }
      i = i + 1
    }
    // `barrier_async` cannot complete until all 6 prior blocks on `sq` have run
    sq.barrier_async()
    let mut spins = 0
    while fifo_log.length() < 6 && spins < 50 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
    assert_eq(fifo_log, [10, 20, 30, 40, 50, 60])

    // Concurrent queue barrier guarantees all prior tasks complete before barrier resumes
    let cq = @Dispatch.DispatchQueue::concurrent(
      "com.objc2.concurrent.barrier",
      qos=UserInitiated,
    )
    let phase1 : Array[@Objc2Runtime.AsyncBox] = []
    let mut k = 0
    while k < 4 {
      let box = @Objc2Runtime.AsyncBox::new()
      phase1.push(box)
      cq.async_block(box.block_void())
      k = k + 1
    }
    cq.barrier_async()
    for box in phase1 {
      assert_true(box.is_ready())
    }
  })
}

///|
test "DispatchGroup fan-out across 6 concurrent background tasks, manual enter/leave, and after_ms_async" {
  @Objc2Runtime.run_async(() => {
    let group = @Dispatch.DispatchGroup::new()
    assert_true(group.to_string().length() > 0)
    let grp_roundtrip : @Dispatch.DispatchGroup? = @Objc2Runtime.cast(
      group.as_object(),
    )
    match grp_roundtrip {
      Some(g) => assert_true(g == group)
      None => abort("expected cast[Object, DispatchGroup] to succeed")
    }

    let cq = @Dispatch.DispatchQueue::concurrent(
      "com.objc2.group.fanout",
      qos=UserInitiated,
    )
    let boxes : Array[@Objc2Runtime.AsyncBox] = []
    let mut i = 0
    while i < 6 {
      let box = @Objc2Runtime.AsyncBox::new()
      boxes.push(box)
      group.async_block(cq, box.block_void())
      i = i + 1
    }
    group.wait_async(queue=cq)
    assert_eq(boxes.length(), 6)
    for box in boxes {
      assert_true(box.is_ready())
    }

    // Verify manual enter/leave holds group open across `after_ms_async(15L)`
    let manual_group = @Dispatch.DispatchGroup::new()
    manual_group.enter()
    let notify_box = @Objc2Runtime.AsyncBox::new()
    manual_group.notify_block(
      @Dispatch.DispatchQueue::global(qos=Default),
      notify_box.block_void(),
    )
    cq.after_ms_async(15L)
    assert_false(notify_box.is_ready())
    manual_group.leave()
    manual_group.wait_async()
    notify_box.wait_void()
    assert_true(notify_box.is_ready())
  })
}

///|
test "run_async_with_runloop drives DispatchQueue::async_main and after_ms_main strictly on main thread" {
  let events : Array[String] = []
  let async_on_main = Ref(false)
  let after_on_main = Ref(false)

  @Objc2Runtime.run_async_with_runloop(() => {
    @Dispatch.DispatchQueue::async_main(fn() {
      async_on_main.val = @Objc2Runtime.is_main_thread()
      events.push("async_main")
    })
    @Dispatch.DispatchQueue::after_ms_main(15L, fn() {
      after_on_main.val = @Objc2Runtime.is_main_thread()
      events.push("after_ms_main")
    })

    let mut tries = 0
    while events.length() < 2 && tries < 100 {
      @Objc2Runtime.sleep_ms(10)
      tries = tries + 1
    }
  })

  assert_true(async_on_main.val)
  assert_true(after_on_main.val)
  assert_eq(events, ["async_main", "after_ms_main"])
}

///|
priv suberror DispatchTestBoom {
  DispatchTestBoom(String)
}

///|
test "OC-12 DispatchQueue exec_sync, exec_sync_try, exec_barrier_sync, exec_async, submit_async, and DispatchGroup::notify" {
  let sq = @Dispatch.DispatchQueue::serial("com.objc2.oc12.serial", qos=UserInitiated)
  let cq = @Dispatch.DispatchQueue::concurrent("com.objc2.oc12.concurrent", qos=UserInitiated)

  // Typed sync return
  let sum = sq.exec_sync(fn() { 19 + 23 })
  assert_eq(sum, 42)

  // Typed sync with error propagation
  let ok_fn : () -> Int raise DispatchTestBoom = fn() raise DispatchTestBoom {
    if false {
      raise DispatchTestBoom("unreachable")
    }
    99
  }
  let ok_res : Result[Int, DispatchTestBoom] = try Ok(sq.exec_sync_try(ok_fn)) catch {
    e => Err(e)
  }
  match ok_res {
    Ok(v) => assert_eq(v, 99)
    Err(_) => abort("expected Ok(99)")
  }
  let err_res : Result[Int, DispatchTestBoom] = try
    Ok(
      sq.exec_sync_try(fn() -> Int raise DispatchTestBoom {
        raise DispatchTestBoom("boom")
      }),
    )
  catch {
    e => Err(e)
  }
  match err_res {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "boom")
    Ok(_) => abort("expected DispatchTestBoom")
  }

  // Barrier sync on concurrent queue
  let shared : Array[Int] = []
  let barrier_len = cq.exec_barrier_sync(fn() {
    shared.push(7)
    shared.length()
  })
  assert_eq(barrier_len, 1)
  assert_eq(shared, [7])

  // Coroutine submit_async + DispatchQueue::async_background + DispatchGroup::exec_async/notify
  @Objc2Runtime.run_async(() => {
    let computed = cq.submit_async(fn() { "from-gcd-worker" })
    assert_eq(computed, "from-gcd-worker")

    let bg_box = @Objc2Runtime.AsyncBox::new()
    @Dispatch.DispatchQueue::async_background(fn() {
      @Objc2Runtime.block_call_void(bg_box.block_void())
    })
    bg_box.wait_void()
    assert_true(bg_box.is_ready())

    let grp = @Dispatch.DispatchGroup::new()
    let hits = Ref(0)
    grp.exec_async(cq, fn() { hits.val = hits.val + 1 })
    grp.exec_async(cq, fn() { hits.val = hits.val + 1 })
    let done_box = @Objc2Runtime.AsyncBox::new()
    grp.notify(sq, fn() { @Objc2Runtime.block_call_void(done_box.block_void()) })
    done_box.wait_void()
    assert_eq(hits.val, 2)
  })
}

///|
test "Wave 22 DispatchQueue apply, apply_auto, map_batch, sync_main, exec_sync_global, exec_barrier_sync_try" {
  let cq = @Dispatch.DispatchQueue::concurrent("com.objc2.wave22.apply", qos=UserInitiated)
  let visited = FixedArray::make(32, 0)
  cq.apply(32, fn(i) { visited[i] = i * 3 + 1 })
  for i in 0..<32 {
    assert_eq(visited[i], i * 3 + 1)
  }

  let auto_sum = Ref(0)
  @Dispatch.DispatchQueue::apply_auto(16, fn(i) { auto_sum.val = auto_sum.val + i })
  assert_eq(auto_sum.val, 120)

  let inputs : Array[Int] = Array(capacity=64)
  for i in 0..<64 {
    inputs.push(i)
  }
  let mapped = cq.map_batch(inputs, fn(x) { "item-\{x * x}" })
  assert_eq(mapped.length(), 64)
  assert_eq(mapped[0], "item-0")
  assert_eq(mapped[9], "item-81")
  assert_eq(mapped[63], "item-3969")

  // sync_main on main thread must not deadlock
  assert_eq(@Dispatch.DispatchQueue::sync_main(fn() { 123 }), 123)
  let try_ok : Result[Int, DispatchTestBoom] = try
    Ok(
      @Dispatch.DispatchQueue::sync_main_try(fn() raise DispatchTestBoom {
        if false {
          raise DispatchTestBoom("nope")
        }
        456
      }),
    )
  catch {
    e => Err(e)
  }
  assert_true(try_ok is Ok(456))

  let g_val = @Dispatch.DispatchQueue::exec_sync_global(qos=UserInitiated, fn() {
    "global-ok"
  })
  assert_eq(g_val, "global-ok")

  let bar_err : Result[Int, DispatchTestBoom] = try
    Ok(
      cq.exec_barrier_sync_try(fn() -> Int raise DispatchTestBoom {
        raise DispatchTestBoom("barrier-boom")
      }),
    )
  catch {
    e => Err(e)
  }
  match bar_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "barrier-boom")
    Ok(_) => abort("expected DispatchTestBoom")
  }

  // sync_main from a real GCD worker thread hops onto main thread safely
  @Objc2Runtime.run_async_with_runloop(() => {
    let hopped = cq.submit_async(fn() {
      @Dispatch.DispatchQueue::sync_main(fn() { @Objc2Runtime.is_main_thread() })
    })
    assert_true(hopped)
  })
}

///|
test "DispatchQueue::sync returns value and propagates raised errors" {
  let sq = @Dispatch.DispatchQueue::serial("objc2.sync.test")
  let sum = sq.sync(fn() { 10 + 32 })
  assert_eq(sum, 42)
  let err_res : Result[Int, DispatchTestBoom] = try
    Ok(sq.sync(fn() -> Int raise DispatchTestBoom {
      raise DispatchTestBoom("sync-err")
    }))
  catch {
    e => Err(e)
  }
  match err_res {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "sync-err")
    Ok(_) => fail("expected DispatchTestBoom")
  }
}

///|
test "DispatchQueue raise? polymorphism across exec_sync, exec_barrier_sync, sync_main, exec_sync_global, apply, apply_auto, and map_batch" {
  let sq = @Dispatch.DispatchQueue::serial("com.objc2.raise.serial", qos=UserInitiated)
  let cq = @Dispatch.DispatchQueue::concurrent("com.objc2.raise.concurrent", qos=UserInitiated)

  let exec_err : Result[Int, DispatchTestBoom] = try
    Ok(
      sq.exec_sync(fn() -> Int raise DispatchTestBoom {
        raise DispatchTestBoom("exec-sync-boom")
      }),
    )
  catch {
    e => Err(e)
  }
  match exec_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "exec-sync-boom")
    Ok(_) => fail("expected exec-sync-boom")
  }

  let barrier_err : Result[Int, DispatchTestBoom] = try
    Ok(
      cq.exec_barrier_sync(fn() -> Int raise DispatchTestBoom {
        raise DispatchTestBoom("barrier-sync-boom")
      }),
    )
  catch {
    e => Err(e)
  }
  match barrier_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "barrier-sync-boom")
    Ok(_) => fail("expected barrier-sync-boom")
  }

  let main_err : Result[Int, DispatchTestBoom] = try
    Ok(
      @Dispatch.DispatchQueue::sync_main(fn() -> Int raise DispatchTestBoom {
        raise DispatchTestBoom("sync-main-boom")
      }),
    )
  catch {
    e => Err(e)
  }
  match main_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "sync-main-boom")
    Ok(_) => fail("expected sync-main-boom")
  }

  // sync_main from a worker thread propagates raised error back across main queue hop
  @Objc2Runtime.run_async_with_runloop(() => {
    let hopped_err = cq.submit_async(fn() {
      try
        Ok(
          @Dispatch.DispatchQueue::sync_main(fn() -> Int raise DispatchTestBoom {
            raise DispatchTestBoom("worker-main-boom")
          }),
        )
      catch {
        e => Err(e)
      }
    })
    match hopped_err {
      Err(DispatchTestBoom(msg)) => assert_eq(msg, "worker-main-boom")
      Ok(_) => fail("expected worker-main-boom")
    }
  })

  let global_err : Result[Int, DispatchTestBoom] = try
    Ok(
      @Dispatch.DispatchQueue::exec_sync_global(
        qos=UserInitiated,
        fn() -> Int raise DispatchTestBoom {
          raise DispatchTestBoom("global-boom")
        },
      ),
    )
  catch {
    e => Err(e)
  }
  match global_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "global-boom")
    Ok(_) => fail("expected global-boom")
  }

  let apply_err : Result[Unit, DispatchTestBoom] = try
    Ok(
      cq.apply(8, fn(i) raise DispatchTestBoom {
        if i == 5 {
          raise DispatchTestBoom("apply-boom")
        }
      }),
    )
  catch {
    e => Err(e)
  }
  match apply_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "apply-boom")
    Ok(_) => fail("expected apply-boom")
  }

  let auto_err : Result[Unit, DispatchTestBoom] = try
    Ok(
      @Dispatch.DispatchQueue::apply_auto(8, fn(i) raise DispatchTestBoom {
        if i == 3 {
          raise DispatchTestBoom("auto-boom")
        }
      }),
    )
  catch {
    e => Err(e)
  }
  match auto_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "auto-boom")
    Ok(_) => fail("expected auto-boom")
  }

  let map_ok = cq.map_batch([1, 2, 3], fn(x) -> Int raise DispatchTestBoom {
    if false {
      raise DispatchTestBoom("never")
    }
    x * 10
  })
  assert_eq(map_ok, [10, 20, 30])

  let map_err : Result[Array[Int], DispatchTestBoom] = try
    Ok(
      cq.map_batch([1, 2, 3, 4], fn(x) -> Int raise DispatchTestBoom {
        if x == 3 {
          raise DispatchTestBoom("map-boom")
        }
        x * 10
      }),
    )
  catch {
    e => Err(e)
  }
  match map_err {
    Err(DispatchTestBoom(msg)) => assert_eq(msg, "map-boom")
    Ok(_) => fail("expected map-boom")
  }
}
