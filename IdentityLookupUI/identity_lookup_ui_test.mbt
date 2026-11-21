///|
/// Black-box IdentityLookupUI. No objc2 `src/tests`. iOS / Mac Catalyst
/// only (`API_UNAVAILABLE(macos)`): on macOS the classes must not resolve.
/// On ios-sim (`./scripts/objc2-build.sh test --target ios-sim
/// IdentityLookupUI`) the extension view controller is created on the main
/// thread outside an extension (no `extensionContext`), and
/// `ILClassificationUIExtensionContext.readyForClassificationResponse`
/// round-trips. No `/* skip */` in the emit.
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
test "IdentityLookupUI class presence matches the platform" {
  let vc = @IdentityLookupUI.ILClassificationUIExtensionViewController::static_class()
  let ctx = @IdentityLookupUI.ILClassificationUIExtensionContext::static_class()
  if on_macos() {
    assert_true(vc is None)
    assert_true(ctx is None)
  } else {
    assert_true(vc is Some(_))
    assert_true(ctx is Some(_))
  }
}

///|
test "ILClassificationUIExtensionViewController outside an extension (iOS)" {
  guard !on_macos() else { return }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let vc = need(
    @IdentityLookupUI.ILClassificationUIExtensionViewController::new_on_main(mtm),
    "ILClassificationUIExtensionViewController",
  )
  assert_true(vc.extension_context() is None)
  let ui : @UIKit.UIViewController = vc.as_uiviewcontroller()
  assert_true(
    ui.as_nsobject().is_equal(@Foundation.NSObject::from_object(vc.as_object())),
  )
}

///|
test "ILClassificationUIExtensionContext readyForClassificationResponse (iOS)" {
  guard !on_macos() else { return }
  let ctx = need(
    @IdentityLookupUI.ILClassificationUIExtensionContext::new(),
    "ILClassificationUIExtensionContext",
  )
  assert_false(ctx.is_ready_for_classification_response())
  ctx.set_ready_for_classification_response(true)
  assert_true(ctx.is_ready_for_classification_response())
  ctx.set_ready_for_classification_response(false)
  assert_false(ctx.is_ready_for_classification_response())
}
