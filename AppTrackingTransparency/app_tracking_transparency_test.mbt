///|
/// Black-box AppTrackingTransparency. No objc2 `src/tests`. The whole
/// public surface is `ATTrackingManager` (status read + TCC request) plus the
/// `ATTrackingManagerAuthorizationStatus` enum and the framework version.
/// `requestTrackingAuthorization*` shows a TCC prompt and is never called.
// port-status: accepted

///|
test "ATTrackingManagerAuthorizationStatus values match ATTrackingManager.h" {
  assert_eq(
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusNotDetermined,
    0UL,
  )
  assert_eq(
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusRestricted,
    1UL,
  )
  assert_eq(
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusDenied,
    2UL,
  )
  assert_eq(
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusAuthorized,
    3UL,
  )
}

///|
test "ATTrackingManager class lookup and trackingAuthorizationStatus" {
  let cls = match @AppTrackingTransparency.ATTrackingManager::static_class() {
    Some(c) => c
    None => abort("ATTrackingManager not registered")
  }
  assert_true(
    @AppTrackingTransparency.ATTrackingManager::is_subclass_of_class(
      @Objc2Runtime.class_get(b"NSObject"),
    ),
  )
  assert_true(@AppTrackingTransparency.ATTrackingManager::class() == cls)
  let name = match @AppTrackingTransparency.ATTrackingManager::description() {
    Some(s) => s
    None => abort("description")
  }
  assert_eq(name, "ATTrackingManager")
  // Reading the status does not prompt. A test process has no consent
  // record, so it is one of the four documented values.
  let status = @AppTrackingTransparency.ATTrackingManager::tracking_authorization_status()
  assert_true(
    status.0 >=
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusNotDetermined &&
    status.0 <=
    @AppTrackingTransparency.ATTrackingManagerAuthorizationStatusAuthorized,
  )
  // Stable across calls.
  assert_eq(
    @AppTrackingTransparency.ATTrackingManager::tracking_authorization_status(),
    status,
  )
}

///|
test "AppTrackingTransparencyVersionNumber" {
  assert_true(
    @AppTrackingTransparency.app_tracking_transparency_version_number() > 0.0,
  )
}
