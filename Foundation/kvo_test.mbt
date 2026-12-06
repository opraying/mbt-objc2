///|
/// End-to-end Foundation Key-Value Observing (KVO) test exercising
/// `NSObject::on_observe_value_for_key_path`, `add_observer`,
/// `remove_observer_for_key_path_context`, and raw `@Objc2Runtime.Ptr` context
/// passing.

///|
test "KVO: observeValueForKeyPath receives Ptr context and change dict until removed" {
  let events : Array[(String, String, String, Int64)] = []
  let ctx_a = @Objc2Runtime.Ptr::from_addr(0xCAFEBABEL)
  let new_key = @Foundation.NSString::of(
    @Foundation.ns_key_value_change_new_key().unwrap(),
  ).as_nsobject()
  let old_key = @Foundation.NSString::of(
    @Foundation.ns_key_value_change_old_key().unwrap(),
  ).as_nsobject()
  let str_cls = @Foundation.NSString::static_class().unwrap()

  let observer_decl = @Objc2Runtime.ClassDecl::new("Obc2FoundationKvoObserver")
    |> @Foundation.NSObject::on_observe_value_for_key_path(fn(
      _me,
      key_path,
      _obj,
      change,
      ctx,
    ) {
      let kp = match key_path {
        Some(s) => s.to_string()
        None => "<nil>"
      }
      let new_s = match change {
        Some(d) =>
          match d.object_for_key(new_key) {
            Some(v) =>
              @Foundation.NSString::from_object(v.as_object()).to_string()
            None => "<none>"
          }
        None => "<nodict>"
      }
      let old_s = match change {
        Some(d) =>
          match d.object_for_key(old_key) {
            Some(v) =>
              if v.is_kind_of_class(str_cls) {
                @Foundation.NSString::from_object(v.as_object()).to_string()
              } else {
                "<null>"
              }
            None => "<none>"
          }
        None => "<nodict>"
      }
      events.push((kp, old_s, new_s, ctx.addr()))
    })
  let observer = @Foundation.NSObject::from_object(
    observer_decl.instance().unwrap(),
  )
  let target_dict = @Foundation.NSMutableDictionary::dictionary()
  let target = @Foundation.NSObject::from_object(target_dict.as_object())
  let key = @Foundation.NSString::of("title").as_nsobject()
  let opts = @Foundation.NSKeyValueObservingOptions::new() |
    @Foundation.NSKeyValueObservingOptions::old()

  target.add_observer(
    observer,
    for_key_path="title",
    options=opts,
    context=ctx_a,
  )
  target_dict.set_object_for_key(
    @Foundation.NSString::of("first").as_nsobject(),
    key,
  )
  target_dict.set_object_for_key(
    @Foundation.NSString::of("second").as_nsobject(),
    key,
  )
  target.remove_observer_for_key_path_context(observer, "title", ctx_a)
  target_dict.set_object_for_key(
    @Foundation.NSString::of("third").as_nsobject(),
    key,
  )

  assert_eq(events.length(), 2)
  assert_eq(events[0], ("title", "<null>", "first", 0xCAFEBABEL))
  assert_eq(events[1], ("title", "first", "second", 0xCAFEBABEL))
}

///|
test "KVO: 1-line NSObject::observe_key_path with initial and Subscription::cancel" {
  let dict = @Foundation.NSMutableDictionary::dictionary()
  dict.put_str("status", @Foundation.NSString::of("idle"))
  let target = dict.as_nsobject()

  let seen : Array[String] = []
  let sub = target.observe_key_path("status", initial=true, fn(val) {
    match val.bind(fn(v) { @Foundation.NSString::cast(v) }) {
      Some(s) => seen.push(s.to_string())
      None => seen.push("<none>")
    }
  })
  assert_true(sub.is_active())
  dict.put_str("status", @Foundation.NSString::of("running"))
  dict.put_str("status", @Foundation.NSNull::null())
  dict.put_str("status", @Foundation.NSString::of("done"))

  sub.cancel()
  assert_false(sub.is_active())
  // Subsequent mutations must not trigger the cancelled handler.
  dict.put_str("status", @Foundation.NSString::of("after-cancel"))
  sub.cancel()

  assert_eq(seen, ["idle", "running", "<none>", "done"])
}

///|
fn kvo_observe_and_drop_subscription(
  target : @Foundation.NSObject,
  hits : Ref[Int32],
) -> Unit {
  let _sub = target.observe_key_path("status", fn(_val) {
    hits.val = hits.val + 1
  })
  // Intentionally drop `_sub` without calling `cancel()`.
}

///|
test "P1-8: KVO Subscription auto-removes observer when dropped and holds target weakly" {
  let weak_box : Ref[@Objc2Runtime.WeakRef[@Objc2Runtime.Object]?] = Ref(None)
  let hits = Ref(0)
  @Objc2Runtime.autoreleasepool(() => {
    let dict = @Foundation.NSMutableDictionary::dictionary()
    let target = dict.as_nsobject()
    weak_box.val = Some(@Objc2Runtime.WeakRef::new(target.as_object()))
    // 1. Drop Subscription while target is still alive -> auto-removes observer.
    kvo_observe_and_drop_subscription(target, hits)
    @Objc2Runtime.drain_deferred_releases()
    dict.put_str("status", @Foundation.NSString::of("after-drop"))
    assert_eq(hits.val, 0)
    // 2. Target now deallocates cleanly with zero KVO NSInternalInconsistencyException.
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_true(weak_box.val.unwrap().get() is None)
}
