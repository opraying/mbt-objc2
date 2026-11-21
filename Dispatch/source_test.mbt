///|
test "DispatchSource timer fires 5 times on a serial queue, cancels itself, cancel handler runs once" {
  let fired = Ref(0)
  let cancels = Ref(0)
  let on_main = Ref(true)
  let me : Ref[@Dispatch.DispatchSource?] = Ref(None)
  let q = @Dispatch.DispatchQueue::serial("com.objc2.source.timer")
  let src = @Dispatch.DispatchSource::timer(q, 5L, 0L, fn() {
    fired.val = fired.val + 1
    on_main.val = @Objc2Runtime.is_main_thread()
    if fired.val == 5 {
      match me.val {
        Some(s) => s.cancel()
        None => ()
      }
    }
  })
  me.val = Some(src)
  src.set_cancel_handler(fn() { cancels.val = cancels.val + 1 })
  assert_false(src.is_cancelled())
  src.resume_()
  src.resume_() // extra resume is ignored, not an over-resume abort
  @Objc2Runtime.run_async(() => {
    let mut spins = 0
    while cancels.val == 0 && spins < 400 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
  })
  me.val = None
  assert_eq(fired.val, 5)
  assert_eq(cancels.val, 1)
  assert_false(on_main.val)
  assert_true(src.is_cancelled())
  src.cancel() // idempotent
}

///|
test "DispatchSource timer on the main queue fires under run_async_with_runloop; suspend/resume_" {
  let fired = Ref(0)
  let all_main = Ref(true)
  let src = @Dispatch.DispatchSource::timer(
    @Dispatch.DispatchQueue::main(),
    10L,
    1L,
    fn() {
      fired.val = fired.val + 1
      if !@Objc2Runtime.is_main_thread() {
        all_main.val = false
      }
    },
  )
  let cancelled = Ref(false)
  src.set_cancel_handler(fn() { cancelled.val = true })
  @Objc2Runtime.run_async_with_runloop(() => {
    src.resume_()
    let mut tries = 0
    while fired.val < 3 && tries < 200 {
      @Objc2Runtime.sleep_ms(10)
      tries = tries + 1
    }
    src.suspend()
    let paused_at = fired.val
    @Objc2Runtime.sleep_ms(60)
    // At most one event already queued before the suspend can still run.
    assert_true(fired.val <= paused_at + 1)
    src.suspend()
    src.resume_()
    src.cancel() // balances the remaining suspend so the cancel handler runs
    tries = 0
    while !cancelled.val && tries < 200 {
      @Objc2Runtime.sleep_ms(10)
      tries = tries + 1
    }
  })
  assert_true(fired.val >= 3)
  assert_true(all_main.val)
  assert_true(cancelled.val)
}

///|
test "DispatchSource cancel of a never-resumed timer still runs the cancel handler" {
  let cancelled = Ref(false)
  let src = @Dispatch.DispatchSource::timer(
    @Dispatch.DispatchQueue::global(),
    1000L,
    0L,
    fn() { () },
  )
  src.set_cancel_handler(fn() { cancelled.val = true })
  src.cancel()
  @Objc2Runtime.run_async(() => {
    let mut spins = 0
    while !cancelled.val && spins < 200 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
  })
  assert_true(cancelled.val)
}

///|
test "DispatchSource::watch_path reports DISPATCH_VNODE_WRITE when a file appears in a directory" {
  let fm = @Foundation.NSFileManager::default_manager().unwrap()
  let tmp = match @Foundation.ns_temporary_directory() {
    Some(s) => s.to_str()
    None => "/tmp"
  }
  let dir = tmp +
    "/objc2-dispatch-vnode-\{@Foundation.NSProcessInfo::process_info().unwrap().process_identifier()}"
  try
    fm.create_directory_at_path_with_intermediate_directories_attributes_error(
      @Foundation.NSString::of(dir),
      true,
      None,
    )
    |> ignore
  catch {
    e => abort("mkdir \{dir}: \{e}")
  }
  assert_true(
    @Dispatch.DispatchSource::watch_path(
      dir + "/does-not-exist",
      @Dispatch.DISPATCH_VNODE_WRITE,
      @Dispatch.DispatchQueue::global(),
      fn(_) { () },
    )
    is None,
  )
  let events : Array[UInt64] = []
  let closed = Ref(false)
  let mask = @Dispatch.DISPATCH_VNODE_WRITE |
    @Dispatch.DISPATCH_VNODE_DELETE |
    @Dispatch.DISPATCH_VNODE_RENAME |
    @Dispatch.DISPATCH_VNODE_EXTEND
  let src = @Dispatch.DispatchSource::watch_path(
    dir,
    mask,
    @Dispatch.DispatchQueue::serial("com.objc2.source.vnode"),
    fn(bits) { events.push(bits) },
  ).unwrap()
  src.set_cancel_handler(fn() { closed.val = true })
  src.resume_()
  let file = dir + "/new-file.txt"
  try
    @Foundation.NSString::of("hello vnode").write_to_file_atomically_encoding_error(
      @Foundation.NSString::of(file),
      false,
      @Foundation.NSUTF8StringEncoding,
    )
    |> ignore
  catch {
    e => abort("write \{file}: \{e}")
  }
  @Objc2Runtime.run_async(() => {
    let mut spins = 0
    while events.is_empty() && spins < 400 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
    src.cancel()
    spins = 0
    while !closed.val && spins < 400 {
      @Objc2Runtime.pump_main_run_loop_ms(5)
      spins = spins + 1
    }
  })
  assert_true(events.length() > 0)
  assert_true((events[0] & @Dispatch.DISPATCH_VNODE_WRITE) != 0UL)
  assert_true(closed.val)
  try fm.remove_item_at_path_error(@Foundation.NSString::of(dir)) |> ignore catch {
    _ => ()
  }
}
