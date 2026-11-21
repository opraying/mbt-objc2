///|
/// Black-box AdServices. No objc2 `src/tests` (lib.rs only). The whole
/// framework is `AAAttribution` + its error domain. Token generation runs
/// on-device (no network); it either returns a token or fails inside
/// `AAAttributionErrorDomain`, so both branches of the `NSError **` strip
/// are checked.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "AAAttribution class description" {
  let desc = need(@AdServices.AAAttribution::description(), "description")
  assert_eq(desc.to_str(), "AAAttribution")
}

///|
test "AAAttributionErrorDomain and error codes match AAAttribution.h" {
  assert_eq(
    need(@AdServices.aa_attribution_error_domain(), "domain").to_str(),
    "com.apple.ap.adservices.attributionError",
  )
  assert_eq(@AdServices.AAAttributionErrorCodeNetworkError, 1L)
  assert_eq(@AdServices.AAAttributionErrorCodeInternalError, 2L)
  assert_eq(@AdServices.AAAttributionErrorCodePlatformNotSupported, 3L)
}

///|
test "attributionTokenWithError: returns a token or an AAAttribution error" {
  try @AdServices.AAAttribution::attribution_token_with_error() catch {
    @Objc2Runtime.Failed(e) => {
      let err = @Foundation.NSError::from_runtime(e)
      assert_eq(
        err.domain_str(),
        need(@AdServices.aa_attribution_error_domain(), "domain").to_str(),
      )
      assert_true(err.code() >= 1L && err.code() <= 3L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(token) => {
      let s = token.to_str()
      assert_true(s.length() > 0)
    }
    None => abort("token nil without error")
  }
}