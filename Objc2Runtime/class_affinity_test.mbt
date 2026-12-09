///|
fn affinity_sel(s : String) -> @Objc2Runtime.Sel {
  @Objc2Runtime.sel_register(@Objc2Runtime.cstring(s))
}

///|
test "§22.2 R3: MainOnly ClassDecl holds 0 GIL sources; AnyThread classes count" {
  let before = @Objc2Runtime.gil_source_count()
  let decl = @Objc2Runtime.ClassDecl::new("Obc2AffinityMainOnly").with_methods(fn(
    m,
  ) {
    m.add_void_id("ping:", fn(_me, _a) { () })
  })
  let cls = decl.register().unwrap()
  assert_false(@Objc2Runtime.class_is_any_thread(cls))
  let obj = decl.instance().unwrap()
  ignore(decl.register_default())
  let anon = @Objc2Runtime.ClassDecl::anonymous()
    .with_methods(fn(m) { m.add_void_id("ping:", fn(_me, _a) { () }) })
    .instance()
    .unwrap()
  let with_init = decl.instance_with(fn(o) {
    @Objc2Runtime.msg_send_id_object(o, affinity_sel("init"), Init)
  })
  assert_true(with_init is Some(_))
  assert_eq(@Objc2Runtime.gil_source_count(), before)
  ignore(obj)
  ignore(anon)
  // AnyThread: the class-level default host and each live instance count.
  let any_decl = @Objc2Runtime.ClassDecl::new("Obc2AffinityAnyThread")
    .with_methods(fn(m) { m.add_void_id("ping:", fn(_me, _a) { () }) })
    .any_thread()
  assert_true(any_decl.is_any_thread())
  let any_obj = any_decl.instance().unwrap()
  assert_true(@Objc2Runtime.class_is_any_thread(any_decl.register().unwrap()))
  assert_true(@Objc2Runtime.gil_source_count() >= before + 2L)
  ignore(any_obj)
}

///|
test "§22.2 R3: background void IMPs on a MainOnly class hop to main (fixed shape + forwardInvocation:)" {
  let fixed_main = Ref(0)
  let fwd_main = Ref(0)
  let off_main = Ref(0)
  let obj = @Objc2Runtime.ClassDecl::new("Obc2AffinityHop")
    .with_methods(fn(m) {
      m
      .add_void_id("ping:", fn(_me, arg) {
        if @Objc2Runtime.is_main_thread() && arg is Some(_) {
          fixed_main.val += 1
        } else {
          off_main.val += 1
        }
      })
      .add_invocation("fwd:", b"v@:@", fn(_me, inv) {
        if @Objc2Runtime.is_main_thread() && inv.arg_object(0) is Some(_) {
          fwd_main.val += 1
        } else {
          off_main.val += 1
        }
      })
    })
    .instance()
    .unwrap()
  let arg = @Objc2Runtime.nsstring_from_string("payload")
  @Objc2Runtime.main_hop_reset()
  @Objc2Runtime.affinity_violation_reset()
  @Objc2Runtime.foreign_entry_reset()
  let sources = @Objc2Runtime.gil_source_count()
  @Objc2Runtime.stress_send_void_id(obj, affinity_sel("ping:"), arg, 2, 5)
  @Objc2Runtime.stress_send_void_id(obj, affinity_sel("fwd:"), arg, 2, 3)
  for _ in 0..<200 {
    if fixed_main.val >= 10 && fwd_main.val >= 6 {
      break
    }
    @Objc2Runtime.pump_main_run_loop_ms(5)
  }
  assert_eq(fixed_main.val, 10)
  assert_eq(fwd_main.val, 6)
  assert_eq(off_main.val, 0)
  assert_eq(@Objc2Runtime.main_hop_count(), 16L)
  let report = @Objc2Runtime.main_hop_report()
  assert_true(report.contains("imp:ping:=10"))
  assert_true(report.contains("imp:fwd:=6"))
  assert_eq(@Objc2Runtime.affinity_violation_count(), 0L)
  assert_eq(@Objc2Runtime.foreign_entry_count(), 0L)
  assert_eq(@Objc2Runtime.gil_source_count(), sources)
  @Objc2Runtime.main_hop_reset()
}

///|
test "§22.2 R3: background non-void IMP on a MainOnly class is a violation (nil/0, no MoonBit run)" {
  let ran = Ref(false)
  let obj = @Objc2Runtime.ClassDecl::new("Obc2AffinityValue")
    .with_methods(fn(m) {
      m
      .add_i64("answer", fn(_me) {
        ran.val = true
        42L
      })
      .add_id("make", fn(_me) {
        ran.val = true
        Some(@Objc2Runtime.nsstring_from_string("made"))
      })
    })
    .instance()
    .unwrap()
  // On main: runs normally.
  assert_eq(@Objc2Runtime.msg_send_i64(obj, affinity_sel("answer")), 42L)
  ran.val = false
  @Objc2Runtime.with_affinity_abort(false, fn() raise {
    @Objc2Runtime.affinity_violation_reset()
    defer @Objc2Runtime.affinity_violation_reset()
    let got = Ref(-1L)
    let caller = @Objc2Runtime.with_any_thread_block(fn() {
      @Objc2Runtime.block_void(fn() {
        got.val = @Objc2Runtime.msg_send_i64(obj, affinity_sel("answer"))
      })
    }).unwrap()
    let grp = @Objc2Runtime.stress_dispatch_start(caller, 1, 1)
    @Objc2Runtime.stress_dispatch_wait(grp)
    assert_eq(got.val, 0L)
    assert_false(ran.val)
    assert_eq(@Objc2Runtime.affinity_violation_count(), 1L)
  })
  // OBJC2_AFFINITY_ABORT=1 child: SIGABRT naming the selector.
  match @Objc2Runtime.affinity_abort_probe_send(obj, affinity_sel("make")) {
    Signaled(signal~, stderr~) => {
      assert_eq(signal, 6)
      assert_true(
        stderr.contains("objc2: fatal: MainOnly Block/IMP 'imp:make'"),
      )
    }
    Exited(code~, stderr~) =>
      fail("child exited \{code} without aborting: \{stderr}")
    ProbeFailed => fail("affinity_abort_probe_send: fork/pipe failed")
    Skipped => ()
  }
  assert_false(ran.val)
}

///|
fn affinity_bg_owned_instance(tracker : Ref[Int32]) -> @Objc2Runtime.Ptr {
  let obj = @Objc2Runtime.ClassDecl::anonymous()
    .with_methods(fn(m) {
      m.add_void_id("bump:", fn(_me, _a) { tracker.val += 1 })
    })
    .instance()
    .unwrap()
  @Objc2Runtime.stress_bg_release_start(obj)
}

///|
test "§22.2 R3: last release of a MainOnly instance off-main defers the host decref to the main thread" {
  let tracker = Ref(0)
  let rc0 = @Objc2Runtime.stress_ref_rc(tracker)
  let sources = @Objc2Runtime.gil_source_count()
  let h = affinity_bg_owned_instance(tracker)
  // Flush wrapper releases so the background thread holds the last reference.
  @Objc2Runtime.drain_deferred_releases()
  assert_true(@Objc2Runtime.stress_ref_rc(tracker) > rc0)
  @Objc2Runtime.affinity_violation_reset()
  assert_true(@Objc2Runtime.stress_bg_release_finish(h))
  // -dealloc ran on the background thread: the host is queued, not freed.
  assert_true(@Objc2Runtime.deferred_release_pending() > 0L)
  assert_true(@Objc2Runtime.stress_ref_rc(tracker) > rc0)
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(@Objc2Runtime.stress_ref_rc(tracker), rc0)
  assert_eq(@Objc2Runtime.gil_source_count(), sources)
  assert_eq(@Objc2Runtime.affinity_violation_count(), 0L)
  assert_eq(tracker.val, 0)
}

///|
test "§22.2 R3: forwarded void method with a stack replyHandler hops after -retainArguments (WCSessionDelegate shape)" {
  let on_main = Ref(0)
  let obj = @Objc2Runtime.ClassDecl::new("Obc2AffinityReply")
    .with_methods(fn(m) {
      m.add_invocation("message:replyHandler:", b"v@:@@?", fn(_me, inv) {
        if @Objc2Runtime.is_main_thread() {
          on_main.val += 1
        }
        match inv.arg_block(1) {
          Some(reply) => @Objc2Runtime.block_call_id(reply, inv.arg_object(0))
          None => ()
        }
      })
    })
    .instance()
    .unwrap()
  let before = @Objc2Runtime.stress_reply_calls()
  @Objc2Runtime.main_hop_reset()
  @Objc2Runtime.affinity_violation_reset()
  @Objc2Runtime.stress_send_with_stack_reply(
    obj,
    affinity_sel("message:replyHandler:"),
    @Objc2Runtime.nsstring_from_string("hello"),
  )
  for _ in 0..<200 {
    if on_main.val >= 1 {
      break
    }
    @Objc2Runtime.pump_main_run_loop_ms(5)
  }
  assert_eq(on_main.val, 1)
  // The stack Block survived its background frame (copied by
  // -retainArguments) and ran on main.
  assert_eq(@Objc2Runtime.stress_reply_calls(), before + 1L)
  assert_true(
    @Objc2Runtime.main_hop_report().contains("imp:message:replyHandler:=1"),
  )
  assert_eq(@Objc2Runtime.affinity_violation_count(), 0L)
  @Objc2Runtime.main_hop_reset()
}

///|
test "§22.2 R3: forwarded non-void method off-main is a violation, not a hop" {
  let ran = Ref(false)
  let obj = @Objc2Runtime.ClassDecl::new("Obc2AffinityFwdBool")
    .with_methods(fn(m) {
      m.add_invocation("shouldAccept:", b"B@:@", fn(_me, inv) {
        ran.val = true
        inv.set_return_bool(true)
      })
    })
    .instance()
    .unwrap()
  @Objc2Runtime.with_affinity_abort(false, fn() raise {
    @Objc2Runtime.affinity_violation_reset()
    defer @Objc2Runtime.affinity_violation_reset()
    @Objc2Runtime.main_hop_reset()
    let r = @Objc2Runtime.stress_send_bool_id_bg(
      obj,
      affinity_sel("shouldAccept:"),
      @Objc2Runtime.nsstring_from_string("x"),
    )
    assert_eq(r, 0)
    @Objc2Runtime.pump_main_run_loop_ms(20)
    assert_false(ran.val)
    assert_eq(@Objc2Runtime.main_hop_count(), 0L)
    assert_eq(@Objc2Runtime.affinity_violation_count(), 1L)
  })
}
