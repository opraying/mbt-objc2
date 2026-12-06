///|
test "Subscription::empty, with_active, and combine" {
  let e = @Objc2Runtime.Subscription::empty()
  assert_false(e.is_active())
  e.cancel()
  assert_false(e.is_active())

  let empty_combined = @Objc2Runtime.Subscription::combine([])
  assert_false(empty_combined.is_active())
  empty_combined.cancel()

  let c1 = Ref(0)
  let c2 = Ref(0)
  let live = Ref(true)
  let s1 = @Objc2Runtime.Subscription::with_active(
    fn() { c1.val = c1.val + 1 },
    fn() { live.val },
  )
  let s2 = @Objc2Runtime.Subscription::new(fn() { c2.val = c2.val + 1 })
  let combined = @Objc2Runtime.Subscription::combine([s1, s2])
  assert_true(combined.is_active())
  live.val = false
  assert_false(s1.is_active())
  assert_true(combined.is_active())
  combined.cancel()
  combined.cancel()
  assert_false(combined.is_active())
  assert_false(s2.is_active())
  assert_eq(c1.val, 1)
  assert_eq(c2.val, 1)
}

///|
test "on_timeout once=true, ms<=0 clamping, and once=false multi-fire + cancel" {
  let once_hits = Ref(0)
  let once_sub = @Objc2Runtime.on_timeout(10, fn() {
    once_hits.val = once_hits.val + 1
  })
  assert_true(once_sub.is_active())

  let zero_hits = Ref(0)
  let zero_sub = @Objc2Runtime.on_timeout(0, fn() {
    zero_hits.val = zero_hits.val + 1
  })
  let neg_hits = Ref(0)
  let neg_sub = @Objc2Runtime.on_timeout(-5, fn() {
    neg_hits.val = neg_hits.val + 1
  })

  let mut ticks = 0
  while (once_hits.val == 0 || zero_hits.val == 0 || neg_hits.val == 0) &&
        ticks < 100 {
    @Objc2Runtime.pump_main_run_loop_ms(10)
    ticks = ticks + 1
  }
  assert_eq(once_hits.val, 1)
  assert_eq(zero_hits.val, 1)
  assert_eq(neg_hits.val, 1)
  assert_false(once_sub.is_active())
  assert_false(zero_sub.is_active())
  assert_false(neg_sub.is_active())

  // Pump again to verify one-shot timers do not re-fire
  @Objc2Runtime.pump_main_run_loop_ms(20)
  assert_eq(once_hits.val, 1)

  let rep_hits = Ref(0)
  let rep_sub = @Objc2Runtime.on_timeout(
    5,
    fn() { rep_hits.val = rep_hits.val + 1 },
    once=false,
  )
  assert_true(rep_sub.is_active())
  let mut rep_ticks = 0
  while rep_hits.val < 3 && rep_ticks < 100 {
    @Objc2Runtime.pump_main_run_loop_ms(10)
    rep_ticks = rep_ticks + 1
  }
  assert_true(rep_hits.val >= 3)
  rep_sub.cancel()
  assert_false(rep_sub.is_active())
  let after_cancel = rep_hits.val
  @Objc2Runtime.pump_main_run_loop_ms(25)
  @Objc2Runtime.pump_main_run_loop_ms(25)
  assert_eq(rep_hits.val, after_cancel)
}

///|
test "MainLoopWaker coalesces 100 wakes into 1 callback, re-arms, and closes" {
  let hits = Ref(0)
  let waker = @Objc2Runtime.MainLoopWaker::new(fn() { hits.val = hits.val + 1 })
  assert_true(waker.is_active())

  for _i in 0..<100 {
    waker.wake()
  }
  let mut ticks = 0
  while hits.val == 0 && ticks < 50 {
    @Objc2Runtime.pump_main_run_loop_ms(10)
    ticks = ticks + 1
  }
  assert_eq(hits.val, 1)

  // Pump again without waking: should remain 1
  @Objc2Runtime.pump_main_run_loop_ms(10)
  assert_eq(hits.val, 1)

  // Re-arm and wake again
  waker.wake()
  let mut ticks2 = 0
  while hits.val < 2 && ticks2 < 50 {
    @Objc2Runtime.pump_main_run_loop_ms(10)
    ticks2 = ticks2 + 1
  }
  assert_eq(hits.val, 2)

  // Close stops further wakes (including via to_subscription)
  let sub = waker.to_subscription()
  assert_true(sub.is_active())
  sub.cancel()
  assert_false(sub.is_active())
  assert_false(waker.is_active())
  waker.wake()
  @Objc2Runtime.pump_main_run_loop_ms(15)
  assert_eq(hits.val, 2)
}

///|
fn drop_uncancelled_timer_and_waker(
  timer_hits : Ref[Int32],
  waker_hits : Ref[Int32],
) -> Unit raise {
  let _t = @Objc2Runtime.on_timeout(
    5,
    fn() { timer_hits.val = timer_hits.val + 1 },
    once=false,
  )
  let w = @Objc2Runtime.MainLoopWaker::new(fn() {
    waker_hits.val = waker_hits.val + 1
  })
  assert_false(w.raw_handle().is_null())
  w.wake()
  // Drop both `_t` and `w` without explicit cancel()/close().
}

///|
test "Dropped repeating Timer and MainLoopWaker auto-invalidate without leaking" {
  let timer_hits = Ref(0)
  let waker_hits = Ref(0)
  drop_uncancelled_timer_and_waker(timer_hits, waker_hits)
  // Pump main run loop so async finalizer teardown runs cleanly.
  @Objc2Runtime.pump_main_run_loop_ms(30)
  @Objc2Runtime.pump_main_run_loop_ms(30)
  assert_eq(timer_hits.val, 0)
  assert_eq(waker_hits.val, 0)
}
