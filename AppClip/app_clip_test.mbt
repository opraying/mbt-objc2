///|
/// Black-box AppClip. No objc2 `src/tests`. iOS-only framework: the macOS
/// SDK has no AppClip.framework, so on macOS the class must not resolve and
/// the error-domain symbol must be absent. On ios-sim
/// (`./scripts/objc2-build.sh test --target ios-sim AppClip`) the class
/// resolves and `APActivationPayloadErrorDomain` round-trips through an
/// `NSError`. `APActivationPayload` has `init` / `new` NS_UNAVAILABLE and
/// is only handed to a launched App Clip, so it is not constructed here.
/// No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "APActivationPayloadErrorCode values" {
  // APActivationPayload.h
  assert_eq(@AppClip.APActivationPayloadErrorCodeDisallowed, 1L)
  assert_eq(@AppClip.APActivationPayloadErrorCodeDoesNotMatch, 2L)
}

///|
test "APActivationPayload class presence matches the platform" {
  match @AppClip.APActivationPayload::static_class() {
    None => assert_true(on_macos())
    Some(_) => {
      assert_false(on_macos())
      assert_true(
        @AppClip.APActivationPayload::is_subclass_of_class(
          @Foundation.NSObject::class_cls(),
        ),
      )
    }
  }
}

///|
test "APActivationPayloadErrorDomain NSError round-trip" {
  match @AppClip.ap_activation_payload_error_domain() {
    None => assert_true(on_macos())
    Some(domain) => {
      assert_eq(domain.to_str(), "APActivationPayloadErrorDomain")
      let err = need(
        @Foundation.NSError::error_with_domain_code_user_info(
          domain,
          @AppClip.APActivationPayloadErrorCodeDoesNotMatch,
          None,
        ),
        "NSError",
      )
      assert_eq(err.code(), 2L)
      assert_eq(err.domain_str(), "APActivationPayloadErrorDomain")
    }
  }
}
///|
test "NSUserActivity appClipActivationPayload category" {
  // Category on a Foundation class: emitted as a free function. Only an App
  // Clip launch carries a payload; a fresh activity has none (iOS only).
  if on_macos() {
    return
  }
  let act = need(
    need(@Foundation.NSUserActivity::alloc(), "alloc").init_with_activity_type(
      @Foundation.NSString::of("com.example.objc2.appclip"),
    ),
    "NSUserActivity",
  )
  assert_true(@AppClip.ns_user_activity_app_clip_activation_payload(act) is None)
}