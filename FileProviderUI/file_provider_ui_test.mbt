///|
/// Black-box FileProviderUI. No objc2 `src/tests`. Outside a File Provider
/// UI extension the action view controller can still be built and its
/// NSViewController surface round-trips; the extension context is nil.
/// Does not present an action UI.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "FPUIActionExtensionContext class" {
  assert_true(
    @FileProviderUI.FPUIActionExtensionContext::is_subclass_of_class(
      @Foundation.NSExtensionContext::class(),
    ),
  )
}

///|
test "FPUIErrorDomain and FPUIExtensionErrorCode" {
  assert_eq(@FileProviderUI.FPUIExtensionErrorCodeUserCancelled, 0UL)
  assert_eq(@FileProviderUI.FPUIExtensionErrorCodeFailed, 1UL)
  assert_eq(
    need(@FileProviderUI.fpui_error_domain(), "FPUIErrorDomain").to_str(),
    "com.apple.FileProviderUI",
  )
}

///|
test "FPUIActionExtensionViewController outside an extension" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let vc = need(
    @FileProviderUI.FPUIActionExtensionViewController::new_on_main(mtm),
    "FPUIActionExtensionViewController",
  )
  let cls = need(
    @FileProviderUI.FPUIActionExtensionViewController::static_class(),
    "class",
  )
  assert_true(@Foundation.NSObject::from_object(vc.as_object()).is_kind_of_class(cls))
  // No host: the extension context is nil.
  assert_true(vc.extension_context() is None)
  let nsvc = vc.as_nsviewcontroller()
  nsvc.set_title(Some(@Foundation.NSString::of("Share")))
  assert_eq(need(nsvc.title(), "title").to_str(), "Share")
  nsvc.set_title(None)
  assert_true(nsvc.title() is None)
  // Default implementations are no-ops.
  vc.prepare_for_action_with_identifier_item_identifiers(
    @Foundation.NSString::of("com.example.action"),
    @Foundation.NSArrayOf::from_array([@Foundation.NSString::of("item-1")]),
  )
}