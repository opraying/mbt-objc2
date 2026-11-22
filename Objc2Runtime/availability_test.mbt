///|
test "require_os: floor met is a no-op; above the running OS raises is_unavailable" {
  let v = @Objc2Runtime.os_version()
  assert_true(v >= 100000) // at least 10.0 on every platform
  // 0 everywhere: nothing required.
  @Objc2Runtime.require_os("Probe::none", 0, 0, 0, 0, 0, 0)
  // The running version itself is enough.
  @Objc2Runtime.require_os("Probe::now", v, v, v, v, v, v)
  let raised = try {
    @Objc2Runtime.require_os("Probe::future", 990000, 990000, 990000, 990000, 990000, 990000)
    None
  } catch {
    e => Some(e)
  }
  match raised {
    Some(e) => {
      assert_true(e.is_unavailable())
      assert_false(e.is_timeout())
      assert_eq(e.domain(), "NSCocoaErrorDomain")
      assert_eq(e.code(), 3328L)
      let m = e.message()
      assert_true(m.contains("Probe::future requires "))
      assert_true(m.contains(" 99.0, running "))
    }
    None => fail("expected require_os to raise")
  }
}

///|
test "with_timeout: a completion that never fires raises is_timeout and cancels the operation" {
  // The operation a generated companion started: an NSProgress it would
  // `cancel_with`.
  let cls = @Objc2Runtime.class_get(b"NSProgress")
  let progress = @Objc2Runtime.msg_send_id(cls, @Objc2Runtime.sel_register(b"new"), @Objc2Runtime.New).unwrap()
  let result : Ref[String] = Ref("")
  @Objc2Runtime.run_async(() => {
    let never = @Objc2Runtime.AsyncBox::new()
    let _blk = never.block_id_error()
    never.cancel_with(progress)
    let r = @Objc2Runtime.with_timeout(30, () => never.wait_id_error()) catch {
      e => {
        result.val = if e.is_timeout() { "timeout: \{e.message()}" } else { "other: \{e}" }
        None
      }
    }
    if r is Some(_) {
      result.val = "completed"
    }
    // A wait that completes in time returns its value; CocoaErrors pass through.
    let ok = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.block_call_bool_id(ok.block_bool_error(), true, None)
    let granted = @Objc2Runtime.with_timeout(1000, () => ok.wait_bool_error()) catch {
      _ => false
    }
    assert_true(granted) catch { _ => abort("granted") }
  })
  assert_eq(result.val, "timeout: Timed out after 30 ms")
  assert_true(@Objc2Runtime.msg_send_bool(progress, @Objc2Runtime.sel_register(b"isCancelled")))
}

///|
test "AsyncStream capacity: drop oldest / drop newest, pending and dropped counters" {
  @Objc2Runtime.run_async(() => {
    let oldest = @Objc2Runtime.AsyncStream::new(capacity=2)
    let push = oldest.block_i64()
    for i in 1..=5 {
      @Objc2Runtime.block_call_i64(push, i.to_int64())
    }
    assert_eq(oldest.pending(), 2) catch { _ => abort("pending") }
    assert_eq(oldest.dropped(), 3L) catch { _ => abort("dropped") }
    oldest.close()
    let got : Array[Int64] = []
    while oldest.next_i64() is Some(v) {
      got.push(v)
    }
    assert_eq(got, [4L, 5L]) catch { _ => abort("drop oldest keeps the newest") }
    let newest = @Objc2Runtime.AsyncStream::new(capacity=2, drop_newest=true)
    let push2 = newest.block_i64()
    for i in 1..=5 {
      @Objc2Runtime.block_call_i64(push2, i.to_int64())
    }
    newest.close()
    let got2 : Array[Int64] = []
    while newest.next_i64() is Some(v) {
      got2.push(v)
    }
    assert_eq(got2, [1L, 2L]) catch { _ => abort("drop newest keeps the oldest") }
    assert_eq(newest.dropped(), 3L) catch { _ => abort("dropped newest") }
    // Unbounded default: nothing dropped; a timed-out next leaves items.
    let open = @Objc2Runtime.AsyncStream::new()
    let r = @Objc2Runtime.with_timeout_ms(20, () => open.next_i64())
    assert_true(r is None) catch { _ => abort("idle next times out") }
    @Objc2Runtime.block_call_i64(open.block_i64(), 7L)
    assert_eq(open.pending(), 1) catch { _ => abort("pending after timeout") }
    assert_eq(open.next_i64(), Some(7L)) catch { _ => abort("item kept") }
    assert_eq(open.dropped(), 0L) catch { _ => abort("unbounded drops nothing") }
  })
}
