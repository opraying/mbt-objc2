///|
/// Black-box WatchConnectivity (iOS / watchOS; absent on macOS, where
/// `WCSession` does not resolve). No objc2 `src/tests`. On iOS Simulator:
/// `isSupported`, default session state before activation (not activated,
/// not paired, empty contexts), and `updateApplicationContext:error:` on an
/// inactive session -> `WCErrorDomain` 7004 (Result error round-trip).
/// Never activates (needs a delegate and a paired watch). Enum values vs
/// `WCError.h` / `WCSession.h` everywhere. No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "WatchConnectivity Object wrap" {
  let obj = need(@Foundation.NSObject::new(), "NSObject")
  let o : @WatchConnectivity.Object = obj.as_object()
  let back = @Foundation.NSObject::from_object(o)
  assert_true(obj.is_equal(back))
}

///|
test "WCSession default session before activation" {
  guard @WatchConnectivity.WCSession::static_class() is Some(_) else {
    // macOS: framework not present.
    return
  }
  guard @WatchConnectivity.WCSession::is_supported() else { return }
  let session = need(@WatchConnectivity.WCSession::default_session(), "defaultSession")
  assert_eq(
    session.activation_state(),
    @WatchConnectivity.WCSessionActivationStateNotActivated,
  )
  assert_false(session.is_reachable())
  assert_true(session.delegate() is None)
  let again = need(@WatchConnectivity.WCSession::default_session(), "defaultSession")
  assert_true(session.as_nsobject().is_equal(again.as_nsobject()))
  let ctx = @Foundation.NSDictionary::of_pairs([
    (@Foundation.NSString::of("k"), @Foundation.NSString::of("v")),
  ])
  try session.update_application_context_error(ctx) catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), need(@WatchConnectivity.wc_error_domain(), "domain").to_str())
      assert_eq(e.code(), @WatchConnectivity.WCErrorCodeSessionNotActivated)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an error on an inactive session")
  }
}

///|
test "WatchConnectivity enum values" {
  assert_eq(@WatchConnectivity.WCErrorCodeGenericError, 7001L)
  assert_eq(@WatchConnectivity.WCErrorCodeSessionNotActivated, 7004L)
  assert_eq(@WatchConnectivity.WCErrorCodeWatchOnlyApp, 7019L)
  assert_eq(@WatchConnectivity.WCSessionActivationStateActivated, 2L)
}