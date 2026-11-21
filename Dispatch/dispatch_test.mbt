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
