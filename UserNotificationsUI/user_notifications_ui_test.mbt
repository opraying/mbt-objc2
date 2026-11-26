///|
/// Black-box UserNotificationsUI. No objc2 `src/tests`. The framework is
/// the `UNNotificationContentExtension` protocol (implemented by apps) plus
/// its enums. The test defines a runtime class that adopts the protocol and
/// drives it through the generated protocol wrapper, so each binding's
/// selector and ABI are checked against a live implementation.
/// `mediaPlayPauseButtonFrame` (CGRect return IMP) and
/// `didReceiveNotification:` (no public `UNNotification` initializer) are
/// not driven. The `NSExtensionContext (UNNotificationContentExtension)`
/// category is not emitted (see report).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "UNNotificationContentExtension enum values match the SDK header" {
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionMediaPlayPauseButtonTypeNone,
    0UL,
  )
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionMediaPlayPauseButtonTypeDefault,
    1UL,
  )
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionMediaPlayPauseButtonTypeOverlay,
    2UL,
  )
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionResponseOptionDoNotDismiss,
    0UL,
  )
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionResponseOptionDismiss,
    1UL,
  )
  assert_eq(
    @UserNotificationsUI.UNNotificationContentExtensionResponseOptionDismissAndForwardAction,
    2UL,
  )
}

///|
test "UNNotificationContentExtension wrapper drives a runtime implementation" {
  let nso = @Objc2Runtime.class_get(b"NSObject")
  let cls = need(
    @Objc2Runtime.define_class(b"MBTNotificationContentExtension", nso),
    "define_class",
  )
  let proto = need(
    @Objc2Runtime.protocol_get(b"UNNotificationContentExtension"),
    "protocol",
  )
  assert_true(@Objc2Runtime.class_add_protocol(cls, proto))
  let plays = Ref(0)
  let pauses = Ref(0)
  let overlay = @UserNotificationsUI.UNNotificationContentExtensionMediaPlayPauseButtonTypeOverlay.reinterpret_as_int64()
  let methods = match
    @Objc2Runtime.Methods::new().add_protocol_i64(
      proto,
      "mediaPlayPauseButtonType",
      fn(_me) { overlay },
    ) {
    Ok(m) => m
    Err(why) => abort(why)
  }
  let methods = match
    methods.add_protocol_void(proto, "mediaPlay", fn(_me) {
      plays.val = plays.val + 1
    }) {
    Ok(m) => m
    Err(why) => abort(why)
  }
  let methods = match
    methods.add_protocol_void(proto, "mediaPause", fn(_me) {
      pauses.val = pauses.val + 1
    }) {
    Ok(m) => m
    Err(why) => abort(why)
  }
  assert_true(methods.install(cls))
  @Objc2Runtime.register_class_pair(cls)
  assert_true(@Objc2Runtime.class_conforms_to_protocol(cls, proto))
  let inst = need(@Objc2Runtime.class_new(cls, methods.host()), "instance")
  let ext = @UserNotificationsUI.UNNotificationContentExtension::from_object(
    inst,
  )
  assert_eq(
    ext.media_play_pause_button_type(),
    @UserNotificationsUI.UNNotificationContentExtensionMediaPlayPauseButtonTypeOverlay,
  )
  ext.media_play()
  ext.media_play()
  ext.media_pause()
  assert_eq(plays.val, 2)
  assert_eq(pauses.val, 1)
  // The wrapper is the same object.
  assert_true(ext.as_object() == inst)
}
