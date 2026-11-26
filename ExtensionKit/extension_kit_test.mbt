///|
/// Black-box ExtensionKit. No objc2 `src/tests`. `EXHostViewController`
/// without an extension configuration: placeholder view / delegate
/// round-trips and `makeXPCConnectionWithError:` reporting an NSError (no
/// extension is running). Does not present UI or launch an extension.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "EXHostViewController placeholder view and delegate round-trip" {
  // The emitted superclass is AppKit's NSViewController (macOS slice); on
  // iOS the same class derives from UIViewController, so this is macOS-only.
  guard @AppKit.NSView::static_class() is Some(_) else { return }
  let vc = @ExtensionKit.EXHostViewController::new()
  assert_true(vc.delegate() is None)
  let placeholder = @AppKit.NSView::new()
  vc.set_placeholder_view(placeholder.as_nsobject())
  let got = vc.placeholder_view()
  assert_true(got.as_object() == placeholder.as_object())
  let delegate = @Foundation.NSObject::new()
  vc.set_delegate(
    Some(
      @ExtensionKit.EXHostViewControllerDelegate::from_object(
        delegate.as_object(),
      ),
    ),
  )
  // delegate is weak; `delegate` is still alive here.
  assert_true(
    need(vc.delegate(), "delegate").as_object() == delegate.as_object(),
  )
  vc.set_delegate(None)
  assert_true(vc.delegate() is None)
  // It is a real NSViewController subclass.
  let cls = need(@ExtensionKit.EXHostViewController::static_class(), "class")
  assert_true(vc.as_nsviewcontroller().as_nsobject().is_kind_of_class(cls))
}

///|
test "EXHostViewController makeXPCConnection without an extension fails" {
  let vc = @ExtensionKit.EXHostViewController::new()
  try vc.make_xpc_connection_with() catch {
    @Objc2Runtime.Failed(raw) => {
      let err = @Foundation.NSError::from_runtime(raw)
      assert_true(err.domain_str().length() > 0)
      assert_true(err.localized_description_str().length() > 0)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => abort("no extension is configured; connection must fail")
  }
}

///|
test "EXAppExtensionBrowserViewController" {
  guard @AppKit.NSView::static_class() is Some(_) else { return }
  let browser = @ExtensionKit.EXAppExtensionBrowserViewController::new()
  let cls = need(
    @ExtensionKit.EXAppExtensionBrowserViewController::static_class(),
    "class",
  )
  assert_true(browser.as_nsviewcontroller().as_nsobject().is_kind_of_class(cls))
}
