///|
/// Black-box MediaSetup. The framework exists only in the iOS *device* SDK
/// (no macOS, no iOS Simulator headers). Generate binds it from an extra iOS
/// device slice for device-only units (Objc2Tools `with_device_fallback`),
/// but nothing is runnable here: off-device every class lookup is `None`.
/// Covers `pub using` Class.
/// Test binaries also cross-link for the iOS device slice
/// (`objc2-build.sh test --target ios`, build-only); running them on a paired
/// device needs an app bundle + development signing, which the harness does
/// not do, so no live round-trip exists yet.
// port-status: smoke

test "using Class" {
  let cls : @MediaSetup.Class = @Foundation.NSObject::class_cls()
  assert_true(@Foundation.NSObject::is_subclass_of_class(cls))
}

///|
test "MediaSetup classes are bound but absent off-device" {
  assert_true(@MediaSetup.MSSetupSession::static_class() is None)
  assert_true(@MediaSetup.MSServiceAccount::static_class() is None)
  assert_true(
    @MediaSetup.MSAuthenticationPresentationContext::static_class() is None,
  )
  // Version symbols resolve to 0 / empty off-device when weak-linked.
  assert_eq(@MediaSetup.media_setup_version_number(), 0.0)
  assert_eq(@MediaSetup.media_setup_version_string().length(), 0)
}

///|
test "MSAuthenticationPresentationContext ClassDecl protocol hook works off-device" {
  let called = Ref(false)
  let decl = @Objc2Runtime.ClassDecl::new("Obc2MediaSetupContextProbe")
    |> @MediaSetup.MSAuthenticationPresentationContext::on_presentation_anchor(fn(
      _self,
    ) {
      called.val = true
      None
    })
  let obj = decl.instance().unwrap()
  let ctx = @MediaSetup.MSAuthenticationPresentationContext::from_object(obj)
  assert_true(ctx.presentation_anchor() is None)
  assert_true(called.val)
}

///|
test "MSServiceAccount round-trip when present on device" {
  guard @MediaSetup.MSServiceAccount::static_class() is Some(_) else { return }
  let acct = @MediaSetup.MSServiceAccount::new_with_service_name(
    "Music",
    account_name="user@example.com",
  )
  assert_eq(acct.service_name(), "Music")
  assert_eq(acct.account_name(), "user@example.com")
}
