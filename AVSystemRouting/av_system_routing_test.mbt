///|
/// Stays `smoke`: AVSystemRouting is an iOS 27 device-only framework
/// (`API_UNAVAILABLE(macos, macCatalyst, ...)`; present in iPhoneOS.sdk, absent
/// from iPhoneSimulator.sdk and MacOSX.sdk). Generate binds it from an extra
/// iOS *device* slice used for device-only units (Objc2Tools
/// `with_device_fallback`), but there is no device here to run it on: on
/// macOS / the Simulator every class lookup is `None`.
/// Test binaries also cross-link for the iOS device slice
/// (`objc2-build.sh test --target ios`, build-only); running them on a paired
/// device needs an app bundle + development signing, which the harness does
/// not do, so no live round-trip exists yet.
// port-status: smoke

///|
test "AVSystemRouting reexports Class" {
  let _cls : @AVSystemRouting.Class = @Objc2Runtime.class_get(b"NSObject")
}

///|
test "AVSystemRouting classes are bound but absent off-device" {
  assert_true(@AVSystemRouting.AVSystemRouteController::static_class() is None)
  assert_true(@AVSystemRouting.AVSystemRoute::static_class() is None)
  assert_true(@AVSystemRouting.av_system_routing_error_domain() is None)
  ignore(@AVSystemRouting.AVSystemRoute::alloc_available())
  ignore(@AVSystemRouting.AVSystemRouteController::alloc_available())
}

///|
test "AVSystemRouting enum and error constants match the SDK headers" {
  assert_eq(@AVSystemRouting.AVSystemRouteEventReasonActivate, 0L)
  assert_eq(@AVSystemRouting.AVSystemRouteEventReasonDeactivate, 1L)
  assert_eq(@AVSystemRouting.AVSystemRouteLaunchModeApplication, 0L)
  assert_eq(@AVSystemRouting.AVSystemRouteLaunchModePlayer, 1L)
  assert_eq(@AVSystemRouting.AVSystemRoutingErrorConnectionFailed, -73985L)
}
