// Notification center.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "NSNotificationCenter synchronous post_name and block observer" {
  let center = @Foundation.NSNotificationCenter::default()
  let uid = @Foundation.NSUUID::random().to_str()
  let note_name = "com.objc2.test.notification.\{uid}"
  let sender = @Foundation.NSString::of("payload-sender")
  let count = Ref(0)
  let seen_name = Ref("")
  let seen_sender_matches = Ref(false)

  let token = center.observe_name(note_name, fn(note) {
    count.val = count.val + 1
    seen_name.val = note.name()
    match note.object() {
      Some(o) => seen_sender_matches.val = o == sender.as_nsobject()
      None => seen_sender_matches.val = false
    }
  })

  center.post_name(note_name, Some(sender.as_nsobject()))
  assert_eq(count.val, 1)
  assert_eq(seen_name.val, note_name)
  assert_true(seen_sender_matches.val)

  center.post_name(note_name, None)
  assert_eq(count.val, 2)
  assert_false(seen_sender_matches.val)

  center.remove_observer(token)
  center.post_name(note_name, Some(sender.as_nsobject()))
  assert_eq(count.val, 2)
}

///|
test "NSNotificationCenter notifications AsyncStream burst from background NSOperationQueue" {
  @Objc2Runtime.run_async(() => {
    let center = @Foundation.NSNotificationCenter::default()
    let sub = center.notifications("com.objc2.test.AsyncStreamBurst")
    defer sub.close()
    assert_false(sub.is_closed())

    let q = @Foundation.NSOperationQueue::new()
    let post_blk = need(
      @Objc2Runtime.with_any_thread_block(fn() {
        @Objc2Runtime.block_void(fn() {
          let bg_center = @Foundation.NSNotificationCenter::default()
          let payloads = ["msg-0", "msg-1", "msg-2", "msg-3", "msg-4"]
          let mut k = 0
          while k < 5 {
            let sender = @Foundation.NSString::of(payloads[k])
            bg_center.post_name(
              "com.objc2.test.AsyncStreamBurst",
              Some(sender.as_nsobject()),
            )
            k = k + 1
          }
        })
      }),
      "post_blk",
    )
    q.add_operation_with_block_raw(post_blk)

    let expected_msgs = ["msg-0", "msg-1", "msg-2", "msg-3", "msg-4"]
    let mut idx = 0
    while idx < 5 {
      let note = need(sub.next(), "expected notification " + idx.to_string())
      assert_eq(note.name(), "com.objc2.test.AsyncStreamBurst")
      let sender_obj = need(note.object(), "notification sender object")
      let sender_str : @Foundation.NSString = need(
        @Objc2Runtime.cast(sender_obj),
        "cast sender NSString",
      )
      assert_eq(sender_str.to_string(), expected_msgs[idx])
      idx = idx + 1
    }

    sub.close()
    assert_true(sub.is_closed())

    let sixth = @Foundation.NSString::of("msg-5")
    center.post_name(
      "com.objc2.test.AsyncStreamBurst",
      Some(sixth.as_nsobject()),
    )
    assert_true(sub.next() is None)

    q.wait_barrier_async()
  })
}

///|
test "NSNotificationCenter notifications sender object filter and buffered drain" {
  @Objc2Runtime.run_async(() => {
    let center = @Foundation.NSNotificationCenter::default()
    let uid = @Foundation.NSUUID::random().to_str()
    let note_name = "com.objc2.test.AsyncStreamFilter." + uid
    let wanted_sender = @Foundation.NSObject::new()
    let other_sender = @Foundation.NSObject::new()

    let sub = center.notifications(note_name, object=wanted_sender)
    defer sub.close()

    center.post_name(note_name, Some(other_sender))
    center.post_name(note_name, None)
    center.post_name(note_name, Some(wanted_sender))
    center.post_name(note_name, Some(other_sender))
    center.post_name(note_name, Some(wanted_sender))

    // Close after posting; buffered matching notifications still drain in FIFO order
    sub.close()
    assert_true(sub.is_closed())

    let first = need(sub.next(), "first filtered notification")
    assert_true(need(first.object(), "first sender") == wanted_sender)
    let second = need(sub.next(), "second filtered notification")
    assert_true(need(second.object(), "second sender") == wanted_sender)
    assert_true(sub.next() is None)
    // Idempotent second close
    sub.close()
  })
}

///|
test "NSNotificationCenter on_notification Subscription cancel is idempotent" {
  let center = @Foundation.NSNotificationCenter::default()
  let uid = @Foundation.NSUUID::random().to_str()
  let note_name = "com.objc2.test.on_notification.\{uid}"
  let sender = @Foundation.NSObject::new()
  let count = Ref(0)
  let sub = center.on_notification(note_name, object=sender, fn(_note) {
    count.val = count.val + 1
  })
  assert_true(sub.is_active())
  center.post_name(note_name, Some(sender))
  assert_eq(count.val, 1)
  center.post_name(note_name, None)
  assert_eq(count.val, 1)

  sub.cancel()
  assert_false(sub.is_active())
  sub.cancel()
  center.post_name(note_name, Some(sender))
  assert_eq(count.val, 1)
}

///|
test "NSNotificationCenter::with_notifications auto-closes on scope exit" {
  @Objc2Runtime.run_async(() => {
    let center = @Foundation.NSNotificationCenter::default()
    let uid = @Foundation.NSUUID::random().to_str()
    let note_name = "com.objc2.test.with_notifications.\{uid}"
    let captured : Ref[@Foundation.NotificationStream?] = Ref(None)
    let got = center.with_notifications(note_name, async fn(stream) {
      captured.val = Some(stream)
      center.post_name(
        note_name,
        Some(@Foundation.NSString::of("scoped-ping").as_nsobject()),
      )
      let note = need(stream.next(), "expected scoped notification")
      let s : @Foundation.NSString = need(
        note.object().bind(fn(o) { @Foundation.NSString::cast(o) }),
        "sender string",
      )
      s.to_string()
    })
    assert_eq(got, "scoped-ping")
    assert_true(need(captured.val, "stream").is_closed())
  })
}
