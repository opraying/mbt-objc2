///|
/// Black-box LocalAuthentication. No objc2 `src/tests`; LAContext properties,
/// `canEvaluatePolicy:error:` preflight (never prompts UI), and `invalidate`.
/// Do NOT call `evaluatePolicy:localizedReason:reply:`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "LAContext new biometryType" {
  let ctx = need(@LocalAuthentication.LAContext::new(), "LAContext")
  let t = ctx.biometry_type()
  // LABiometryTypeNone/TouchID/FaceID/OpticID
  assert_true(t.0 >= 0L && t.0 <= 4L)
  match @LocalAuthentication.LAContext::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
}

///|
test "LAContext localized properties, canEvaluatePolicy preflight, and invalidate" {
  let domain = need(@LocalAuthentication.la_error_domain(), "LAErrorDomain")
  assert_eq(domain.to_str(), "com.apple.LocalAuthentication")
  // Touch ID reuse is a macOS / iOS constant; tvOS and watchOS lack it.
  if @Objc2Runtime.target_os() is (TvOS | WatchOS) &&
    !@Objc2Runtime.symbol_available(
      b"LATouchIDAuthenticationMaximumAllowableReuseDuration",
    ) {
    println("skip: LATouchIDAuthenticationMaximumAllowableReuseDuration unavailable on this platform")
  } else {
    assert_true(
      @LocalAuthentication.la_touch_id_authentication_maximum_allowable_reuse_duration() >
      0.0,
    )
  }

  let ctx = need(@LocalAuthentication.LAContext::new(), "LAContext")
  ctx.set_localized_reason_str("Verify offline LocalAuthentication bindings")
  ctx.set_localized_cancel_title_str("Cancel Test")
  ctx.set_localized_fallback_title_str("Enter Passcode")
  ctx.set_interaction_not_allowed(true)

  assert_eq(
    need(ctx.localized_reason_str(), "localized_reason"),
    "Verify offline LocalAuthentication bindings",
  )
  assert_eq(
    need(ctx.localized_cancel_title_str(), "localized_cancel_title"),
    "Cancel Test",
  )
  assert_eq(
    need(ctx.localized_fallback_title_str(), "localized_fallback_title"),
    "Enter Passcode",
  )
  assert_true(ctx.interaction_not_allowed())

  // Check both biometrics and device-owner authentication preflight (does not prompt UI)
  for
    policy in [
      @LocalAuthentication.LAPolicyDeviceOwnerAuthenticationWithBiometrics,
      @LocalAuthentication.LAPolicyDeviceOwnerAuthentication,
    ] {
    ctx.can_evaluate_policy_error(policy) catch {
      // tvOS / watchOS lack these policies and answer NO without an error.
      @Objc2Runtime.Failed(_) as e if @Objc2Runtime.target_os() is (TvOS | WatchOS) &&
        e.domain() == "__objc2.missingError" =>
        println("skip: LAPolicy " + policy.to_string() + " preflight gives no error on this platform")
      @Objc2Runtime.Failed(raw_err) => {
        let err = @Foundation.NSError::from_runtime(raw_err)
        assert_eq(err.domain_str(), "com.apple.LocalAuthentication")
        assert_true(err.code() < 0L)
        assert_true(err.localized_description_str().length() > 0)
      }
      e => fail("unexpected \{e}")
    }
  }

  // Invalidate context and verify subsequent preflight does not crash
  ctx.invalidate()
  ctx.can_evaluate_policy(
    @LocalAuthentication.LAPolicyDeviceOwnerAuthentication,
  ) catch {
    Failed(_) as err if @Objc2Runtime.target_os() is (TvOS | WatchOS) &&
      err.domain() == "__objc2.missingError" =>
      println("skip: invalidated LAContext preflight gives no error on this platform")
    Failed(_) as err => {
      assert_eq(err.domain(), "com.apple.LocalAuthentication")
      assert_true(err.code() < 0L)
    }
    e => fail("unexpected \{e}")
  }
}

///|
test "LAContext evaluate_policy_async on invalidated context completes via background XPC without UI prompt" {
  @Objc2Runtime.run_async(() => {
    let ctx = need(@LocalAuthentication.LAContext::new(), "LAContext")
    ctx.invalidate()
    try
      ctx.evaluate_policy_async(
        @LocalAuthentication.LAPolicyDeviceOwnerAuthentication,
        "objc2 invalidated context async test",
      )
    catch {
      @Objc2Runtime.Failed(raw_err) => {
        let err = @Foundation.NSError::from_runtime(raw_err)
        assert_eq(err.domain_str(), "com.apple.LocalAuthentication")
        assert_eq(err.code(), @LocalAuthentication.LAErrorInvalidContext)
        assert_eq(err.code(), -10L)
        assert_true(err.localized_description_str().length() > 0)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed(LAErrorInvalidContext) on invalidated LAContext")
    }
  })
}