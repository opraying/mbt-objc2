///|
/// Black-box DeviceCheck. No objc2 `src/tests`. `DCDevice` token
/// generation (local; a non-empty opaque token where supported, else
/// `DCErrorFeatureUnsupported`) and `DCAppAttestService` key generation,
/// which an unsigned test process cannot use, so it must fail with
/// `DCErrorFeatureUnsupported`. Nothing is sent to Apple's servers.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "DeviceCheck constants" {
  assert_eq(@DeviceCheck.DCErrorUnknownSystemFailure, 0L)
  assert_eq(@DeviceCheck.DCErrorFeatureUnsupported, 1L)
  assert_eq(@DeviceCheck.DCErrorInvalidInput, 2L)
  assert_eq(@DeviceCheck.DCErrorInvalidKey, 3L)
  assert_eq(@DeviceCheck.DCErrorServerUnavailable, 4L)
  assert_eq(
    need(@DeviceCheck.dc_error_domain(), "DCErrorDomain").to_str(),
    "com.apple.devicecheck.error",
  )
}

///|
test "DCDevice generateToken agrees with isSupported" {
  @Objc2Runtime.run_async(() => {
    let dev = need(@DeviceCheck.DCDevice::current_device(), "DCDevice")
    let supported = dev.is_supported()
    try dev.generate_token_async() catch {
      @Objc2Runtime.Failed(raw) => {
        let err = @Foundation.NSError::from_runtime(raw)
        assert_false(supported)
        assert_eq(err.domain_str(), "com.apple.devicecheck.error")
        assert_eq(err.code(), @DeviceCheck.DCErrorFeatureUnsupported)
      }
      e => fail("unexpected \{e}")
    } noraise {
      token => {
        assert_true(supported)
        assert_true(need(token, "token").length() > 0UL)
      }
    }
  })
}

///|
test "DCAppAttestService generateKey fails unsupported in a test process" {
  @Objc2Runtime.run_async(() => {
    let service = need(
      @DeviceCheck.DCAppAttestService::shared_service(),
      "sharedService",
    )
    // App Attest needs a signed app with the entitlement.
    assert_false(service.is_supported())
    try service.generate_key_async() catch {
      @Objc2Runtime.Failed(raw) => {
        let err = @Foundation.NSError::from_runtime(raw)
        assert_eq(err.domain_str(), "com.apple.devicecheck.error")
        assert_eq(err.code(), @DeviceCheck.DCErrorFeatureUnsupported)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => abort("generateKey should fail without App Attest support")
    }
  })
}