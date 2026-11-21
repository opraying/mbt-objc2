///|
test "CocoaError::from_error recovers Cocoa errors only" {
  @Objc2Runtime.stash_nserror_failed(None, true)
  let ns = @Objc2Runtime.take_nserror().unwrap()
  let e : Error = @Objc2Runtime.Failed(ns)
  match @Objc2Runtime.CocoaError::from_error(e) {
    Some(c) => assert_eq(c.domain(), "__objc2.missingError")
    None => fail("expected CocoaError")
  }
  let other : Error = Failure("x")
  assert_true(@Objc2Runtime.CocoaError::from_error(other) is None)
}

///|
test "(BOOL, NSError *) completion returns the BOOL; only an error raises" {
  @Objc2Runtime.run_async(() => {
    // granted = NO, error = nil: a normal "denied" answer.
    let denied = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.block_call_bool_id(denied.block_bool_error(), false, None)
    assert_false(denied.wait_bool_error())
    let granted = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.block_call_bool_id(granted.block_bool_error(), true, None)
    assert_true(granted.wait_bool_error())
    // A non-nil error raises CocoaError::Failed.
    let err = @Objc2Runtime.msg_send_id_id_i64_id_class(
      @Objc2Runtime.class_get(b"NSError"),
      @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
      @Objc2Runtime.nsstring_from_utf8(b"objc2.test"),
      3L,
      @Objc2Runtime.object_or_none(None),
      @Objc2Runtime.Other,
    )
    let failed = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.block_call_bool_id(failed.block_bool_error(), true, err)
    // Typed: `e` is a CocoaError, so domain / code / message are direct.
    let raised = try failed.wait_bool_error() catch {
      e => e.code() == 3L && e.domain() == "objc2.test"
    } noraise {
      _ => false
    }
    assert_true(raised)
  })
}
///|
test "block_i64_id and CocoaError::from_object (typed completion closures)" {
  let err = @Objc2Runtime.msg_send_id_id_i64_id_class(
    @Objc2Runtime.class_get(b"NSError"),
    @Objc2Runtime.sel_register(b"errorWithDomain:code:userInfo:"),
    @Objc2Runtime.nsstring_from_utf8(b"objc2.test"),
    7L,
    @Objc2Runtime.object_or_none(None),
    @Objc2Runtime.Other,
  )
  assert_true(@Objc2Runtime.CocoaError::from_object(None) is None)
  let seen : Ref[(Int64, String)] = Ref((0L, ""))
  let b = @Objc2Runtime.block_i64_id(fn(n, e) {
    let text = match @Objc2Runtime.CocoaError::from_object(e) {
      Some(c) => "\{c.domain()}:\{c.code()}"
      None => "none"
    }
    seen.val = (n, text)
  }).unwrap()
  inspect(@Objc2Runtime.block_signature(b), content="b\"v24@?0q8@16\"")
  @Objc2Runtime.block_call_i64_id(b, 42L, err)
  assert_eq(seen.val, (42L, "objc2.test:7"))
  @Objc2Runtime.block_call_i64_id(b, -1L, None)
  assert_eq(seen.val, (-1L, "none"))
  // On the main thread the hopping variant runs inline.
  let main_seen = Ref(0L)
  let m = @Objc2Runtime.block_main_i64_id(fn(n, _e) { main_seen.val = n }).unwrap()
  @Objc2Runtime.block_call_i64_id(m, 5L, None)
  assert_eq(main_seen.val, 5L)
}
///|
test "cancelling an AsyncBox wait propagates the cancellation signal" {
  @Objc2Runtime.run_async(() => {
    // The completion never fires: only cancellation can end the wait.
    let pending = @Objc2Runtime.AsyncBox::new()
    let _blk = pending.block_id_error()
    let caught = Ref(false)
    let cleaned = Ref(false)
    let after = Ref(false)
    let r = @Objc2Runtime.with_timeout_ms(20, () => {
      defer {
        cleaned.val = true
      }
      // A typed CocoaError catch must not observe cancellation.
      try ignore(pending.wait_id_error()) catch {
        _ => caught.val = true
      }
      after.val = true
    })
    assert_true(r is None)
    assert_false(caught.val)
    assert_false(after.val)
    assert_true(cleaned.val)
    // Same for the run-loop pumping wait and the stream.
    let pending2 = @Objc2Runtime.AsyncBox::new()
    let _blk2 = pending2.block_error()
    let r2 = @Objc2Runtime.with_timeout_ms(20, () => {
      try pending2.wait_runloop_error() catch {
        _ => caught.val = true
      }
      after.val = true
    })
    assert_true(r2 is None)
    let stream = @Objc2Runtime.AsyncStream::new()
    let r3 = @Objc2Runtime.with_timeout_ms(20, () => {
      ignore(stream.next_id())
      after.val = true
    })
    assert_true(r3 is None)
    assert_false(caught.val)
    assert_false(after.val)
    // A completion that does fire still resolves normally afterwards.
    let ok = @Objc2Runtime.AsyncBox::new()
    @Objc2Runtime.block_call_bool_id(ok.block_bool_error(), true, None)
    assert_true(ok.wait_bool_error())
  })
}
