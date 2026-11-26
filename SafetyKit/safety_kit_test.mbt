///|
/// Black-box SafetyKit. No objc2 `src/tests`. Without the Crash Detection
/// entitlement `+[SACrashDetectionManager isAvailable]` and `-init` raise
/// `NSInternalInconsistencyException`; `OBJC2_TRY` turns that into
/// `false` / `None` instead of aborting. `SAEmergencyResponseManager` needs
/// no entitlement until it dials, so its delegate round-trips. Plus error /
/// status constants. Authorization is never requested (no prompt).
/// `SACrashDetectionEvent` has `init` / `new` NS_UNAVAILABLE and is only
/// delivered by the system. Runs on macOS and ios-sim. No `/* skip */`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SACrashDetectionEvent class" {
  let desc = need(
    @SafetyKit.SACrashDetectionEvent::description(),
    "description",
  )
  assert_eq(desc, "SACrashDetectionEvent")
  assert_true(
    @SafetyKit.SACrashDetectionEvent::is_subclass_of_class(
      @Foundation.NSObject::class_cls(),
    ),
  )
}

///|
test "SACrashDetectionManager without entitlement" {
  // `new()` raises an ObjC exception without the entitlement and is
  // non-null, so it would abort (Swift trap); only availability is checked.
  assert_false(@SafetyKit.SACrashDetectionManager::is_available())
}

///|
test "SAEmergencyResponseManager delegate" {
  let mgr = @SafetyKit.SAEmergencyResponseManager::new()
  assert_true(mgr.delegate() is None)
  let delegate = @Foundation.NSObject::new()
  mgr.set_delegate(
    Some(
      @SafetyKit.SAEmergencyResponseDelegate::from_object(delegate.as_object()),
    ),
  )
  assert_true(
    need(mgr.delegate(), "delegate back").as_object() == delegate.as_object(),
  )
  mgr.set_delegate(None)
  assert_true(mgr.delegate() is None)
}

///|
test "SafetyKit constants" {
  // SAError.h / SAAuthorizationStatus.h / SAEmergencyResponseManager.h
  assert_eq(@SafetyKit.SAErrorNotAuthorized, 1L)
  assert_eq(@SafetyKit.SAErrorOperationFailed, 4L)
  assert_eq(@SafetyKit.SAAuthorizationStatusAuthorized, 2L)
  assert_eq(@SafetyKit.SACrashDetectionEventResponseDisabled, 1L)
  assert_eq(@SafetyKit.SAEmergencyResponseManagerVoiceCallStatusFailed, 3L)
  assert_eq(
    need(@SafetyKit.sa_error_domain(), "SAErrorDomain"),
    "SAErrorDomain",
  )
}
