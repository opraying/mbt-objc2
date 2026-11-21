///|
/// Black-box NearbyInteraction. No objc2 `src/tests`. `NISession` is
/// `API_UNAVAILABLE(macos)`, so macOS checks only constants and that a
/// session object can be created. On ios-sim
/// (`./scripts/objc2-build.sh test --target ios-sim NearbyInteraction`):
/// device capabilities vs the deprecated `isSupported`, a fresh session's
/// discovery token / configuration / delegate, `NIDLTDOAConfiguration`
/// round-trips, and `NINearbyAccessoryConfiguration initWithData:error:`
/// rejecting garbage with an `NIErrorDomain` error. Nothing is run, so no
/// permission UI. No `/* skip */` in the emit.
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
test "NISession new" {
  let session = need(@NearbyInteraction.NISession::new(), "NISession")
  match @NearbyInteraction.NISession::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  let _ = session
}

///|
test "NearbyInteraction constants" {
  // NIError.h / NINearbyObject.h / NIAlgorithmConvergence.h
  assert_eq(@NearbyInteraction.NIErrorCodeUnsupportedPlatform, -5889L)
  assert_eq(@NearbyInteraction.NIErrorCodeUserDidNotAllow, -5884L)
  assert_eq(
    @NearbyInteraction.NIErrorCodeActiveExtendedDistanceSessionsLimitExceeded,
    -5880L,
  )
  assert_eq(@NearbyInteraction.NINearbyObjectVerticalDirectionEstimateAboveOrBelow, 4L)
  assert_eq(@NearbyInteraction.NIAlgorithmConvergenceStatusConverged, 2L)
  assert_eq(@NearbyInteraction.NIDLTDOADiscoveryMethodBluetoothLowEnergy, 1L)
  match @NearbyInteraction.ni_error_domain() {
    None => assert_true(on_macos())
    Some(d) => assert_eq(d.to_str(), "com.apple.NearbyInteraction")
  }
  match @NearbyInteraction.ni_algorithm_convergence_status_reason_insufficient_lighting() {
    None => assert_true(on_macos())
    Some(r) => assert_eq(r.to_str(), "insufficientLighting")
  }
}

///|
test "NISession capabilities, token, delegate (iOS)" {
  guard !on_macos() else { return }
  let cap = @NearbyInteraction.NIDeviceCapability::from_object(
    need(@NearbyInteraction.NISession::device_capabilities(), "deviceCapabilities").as_object(),
  )
  assert_eq(
    @NearbyInteraction.NISession::is_supported(),
    cap.supports_precise_distance_measurement(),
  )
  let session = need(@NearbyInteraction.NISession::new(), "NISession")
  assert_true(session.configuration() is None)
  if cap.supports_precise_distance_measurement() {
    assert_true(session.discovery_token() is Some(_))
  }
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  session.set_delegate(Some(@NearbyInteraction.NISessionDelegate::from_object(delegate.as_object())))
  assert_true(need(session.delegate(), "delegate back").as_object() == delegate.as_object())
  session.set_delegate(None)
  assert_true(session.delegate() is None)
  session.invalidate()
}

///|
test "NIDLTDOAConfiguration network id and discovery method (iOS)" {
  guard !on_macos() else { return }
  guard @NearbyInteraction.NIDLTDOAConfiguration::static_class() is Some(_) else {
    return
  }
  let conf = need(
    need(@NearbyInteraction.NIDLTDOAConfiguration::alloc(), "alloc").init_with_network_identifier(
      77L,
    ),
    "initWithNetworkIdentifier:",
  )
  assert_eq(conf.network_identifier(), 77L)
  conf.set_network_identifier(1234L)
  assert_eq(conf.network_identifier(), 1234L)
  conf.set_discovery_method(@NearbyInteraction.NIDLTDOADiscoveryMethodBluetoothLowEnergy)
  assert_eq(conf.discovery_method(), 1L)
  let base : @NearbyInteraction.NIConfiguration = conf.as_niconfiguration()
  assert_true(@Foundation.NSObject::from_object(base.as_object()).is_equal(
    @Foundation.NSObject::from_object(conf.as_object()),
  ))
}

///|
test "NINearbyAccessoryConfiguration rejects garbage data (iOS)" {
  guard !on_macos() else { return }
  let alloc = need(@NearbyInteraction.NINearbyAccessoryConfiguration::alloc(), "alloc")
  let junk = need(@Foundation.NSData::from_bytes(b"\x01\x02\x03\x04"), "NSData")
  try alloc.init_with_data_error(junk) catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), "com.apple.NearbyInteraction")
      assert_true(e.code() <= -5880L && e.code() >= -5889L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => fail("garbage accessory data accepted")
    None => fail("nil without error")
  }
}