///|
/// Black-box AdSupport. No objc2 `src/tests`; the whole framework is
/// `ASIdentifierManager`. Checks the singleton, the identifier's UUID
/// shape and NSUUID round-trip, and the documented "tracking disabled =>
/// all-zero identifier" contract. Never touches AppTrackingTransparency
/// (no consent prompt).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
let zero_uuid = "00000000-0000-0000-0000-000000000000"

///|
test "ASIdentifierManager sharedManager class" {
  // Not asserted to be pointer-identical: macOS hands out a fresh instance.
  let a = need(@AdSupport.ASIdentifierManager::shared_manager(), "sharedManager")
  let cls = need(@AdSupport.ASIdentifierManager::static_class(), "static_class")
  assert_true(a.as_nsobject().is_kind_of_class(cls))
}

///|
test "advertisingIdentifier is a well-formed, stable UUID" {
  let mgr = need(@AdSupport.ASIdentifierManager::shared_manager(), "sharedManager")
  let ident = need(mgr.advertising_identifier(), "advertisingIdentifier")
  let s = need(ident.uuid_string(), "uuidString").to_str()
  assert_eq(s.length(), 36)
  for i in [8, 13, 18, 23] {
    assert_eq(s[i], '-')
  }
  // Same identifier on a second read.
  let again = need(mgr.advertising_identifier(), "advertisingIdentifier")
  assert_eq(need(again.uuid_string(), "uuidString").to_str(), s)
  // NSUUID string round-trip.
  let parsed = need(
    need(@Foundation.NSUUID::alloc(), "NSUUID alloc").init_with_uuid_string(
      @Foundation.NSString::of(s),
    ),
    "initWithUUIDString:",
  )
  assert_eq(parsed.compare(ident), 0L)
  assert_true(parsed.as_nsobject().is_equal(ident.as_nsobject()))
}

///|
test "advertisingTrackingEnabled agrees with the zero identifier" {
  let mgr = need(@AdSupport.ASIdentifierManager::shared_manager(), "sharedManager")
  let s = need(
    need(mgr.advertising_identifier(), "advertisingIdentifier").uuid_string(),
    "uuidString",
  ).to_str()
  // ASIdentifierManager.h: when tracking is not authorized the identifier
  // is all zeros. A test process is never authorized.
  if !mgr.is_advertising_tracking_enabled() {
    assert_eq(s, zero_uuid)
  } else {
    assert_true(s != zero_uuid)
  }
}
