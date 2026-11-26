///|
fn sel_of(s : String) -> @Objc2Runtime.Sel {
  @Objc2Runtime.sel_register(@Objc2Runtime.cstring(s))
}

///|
test "ClassDecl: fixed-shape method, protocol, reuse by name" {
  let decl = @Objc2Runtime.ClassDecl::new("Obc2DeclAnswer")
    .conform("NSCopying")
    .with_methods(fn(m) { m.add_i64("answer", fn(_me) { 42L }) })
  let obj = decl.instance().unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(obj, sel_of("answer")), 42L)
  let cls = decl.register().unwrap()
  assert_eq(cls.name_str(), "Obc2DeclAnswer")
  assert_true(
    @Objc2Runtime.class_conforms_to_protocol(
      cls,
      @Objc2Runtime.protocol_get_str("NSCopying").unwrap(),
    ),
  )
  // Same name, another instance with its own closure and an extra method.
  let other = @Objc2Runtime.ClassDecl::new("Obc2DeclAnswer")
    .with_methods(fn(m) {
      m.add_i64("answer", fn(_me) { 7L }).add_i64("extra", fn(_me) { 9L })
    })
    .instance()
    .unwrap()
  assert_eq(@Objc2Runtime.msg_send_i64(other, sel_of("answer")), 7L)
  assert_eq(@Objc2Runtime.msg_send_i64(other, sel_of("extra")), 9L)
  assert_eq(@Objc2Runtime.msg_send_i64(obj, sel_of("answer")), 42L)
}

///|
test "ClassDecl: invocation methods read BOOL / object args and set results" {
  let seen : Array[String] = []
  let obj = @Objc2Runtime.ClassDecl::new("Obc2DeclInvocation")
    .with_methods(fn(m) {
      m.add_invocation("check:flag:", b"B@:@B", fn(_me, inv) {
        assert_eq(inv.arg_count(), 2) catch {
          _ => abort("arg_count")
        }
        let has = inv.arg_object(0) is Some(_)
        let flag = inv.arg_bool(1)
        seen.push("\{has},\{flag}")
        inv.set_return_bool(has && flag)
      })
    })
    .instance()
    .unwrap()
  let s = sel_of("check:flag:")
  assert_true(
    @Objc2Runtime.msg_send_bool_sel(obj, sel_of("respondsToSelector:"), s),
  )
  assert_false(
    @Objc2Runtime.msg_send_bool_sel(
      obj,
      sel_of("respondsToSelector:"),
      sel_of("nope:"),
    ),
  )
  assert_true(@Objc2Runtime.msg_send_bool_id_bool(obj, s, obj, true))
  assert_false(@Objc2Runtime.msg_send_bool_id_bool(obj, s, obj, false))
  assert_eq(seen, ["true,true", "true,false"])
}

///|
test "ClassDecl: invocation Block argument called later (completion handler)" {
  let stored : Array[@Objc2Runtime.Block] = []
  let obj = @Objc2Runtime.ClassDecl::new("Obc2DeclBlockArg")
    .with_methods(fn(m) {
      m.add_invocation("runWith:", b"v@:@?", fn(_me, inv) {
        match inv.arg_block(0) {
          Some(b) => stored.push(b)
          None => ()
        }
      })
    })
    .instance()
    .unwrap()
  let got : Ref[Int64] = { val: 0L, }
  let blk = @Objc2Runtime.block_i64(fn(x) { got.val = x }).unwrap()
  @Objc2Runtime.msg_send_void_block(obj, sel_of("runWith:"), blk)
  assert_eq(stored.length(), 1)
  @Objc2Runtime.block_call_i64(stored[0], 42L)
  assert_eq(got.val, 42L)
}

///|
test "AsyncBox::cancel_with: a cancelled wait sends -cancel, a completed one does not" {
  let cancels : Array[String] = []
  let op = @Objc2Runtime.ClassDecl::new("Obc2TestCancellableOp")
    .with_methods(fn(m) {
      m.add_void("cancel", fn(_me) { cancels.push("cancel") })
    })
    .instance()
    .unwrap()
  @Objc2Runtime.run_async(() => {
    // 1. Timeout before the completion: the operation is cancelled.
    let slow = @Objc2Runtime.AsyncBox::new()
    slow.cancel_with(op)
    let r = @Objc2Runtime.with_timeout_ms(10, () => {
      slow.wait_void()
      1
    })
    assert_eq(r, None) catch {
      _ => abort("timeout result")
    }
    assert_eq(cancels, ["cancel"]) catch {
      _ => abort("cancel sent")
    }
    // Late completion after cancellation is harmless.
    @Objc2Runtime.block_call_void(slow.block_void())
    // 2. Completed in time: no -cancel.
    let fast = @Objc2Runtime.AsyncBox::new()
    fast.cancel_with(op)
    @Objc2Runtime.block_call_void(fast.block_void())
    let r2 = @Objc2Runtime.with_timeout_ms(1000, () => {
      fast.wait_void()
      2
    })
    assert_eq(r2, Some(2)) catch {
      _ => abort("fast result")
    }
    assert_eq(cancels.length(), 1) catch {
      _ => abort("no extra cancel")
    }
  })
}
