///|
/// Black-box LocalAuthenticationEmbeddedUI. No objc2 `src/tests`. macOS-only
/// `LAAuthenticationView` built from an `LAContext` on the main thread
/// without presenting it or evaluating a policy (no Touch ID prompt):
/// context identity, control size, and the `NSView` upcast. iOS has no
/// such framework. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `LAAuthenticationView` is an AppKit view; other SDKs ship the framework
/// without it.
fn macos_only() -> Bool {
  if @Objc2Runtime.target_os() is MacOS {
    return true
  }
  println("skip: LAAuthenticationView is macOS-only")
  false
}

///|
fn same(a : @Objc2Runtime.Object, b : @Objc2Runtime.Object) -> Bool {
  @Foundation.NSObject::from_object(a).is_equal(@Foundation.NSObject::from_object(b))
}

///|
test "LAAuthenticationView initWithContext" {
  guard macos_only() else { return }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let ctx = need(@LocalAuthentication.LAContext::new(), "LAContext")
  ctx.set_localized_cancel_title(Some(@Foundation.NSString::of("Not now")))
  let alloc = need(
    @LocalAuthenticationEmbeddedUI.LAAuthenticationView::alloc_on_main(mtm),
    "alloc",
  )
  let view = need(alloc.init_with_context(ctx), "initWithContext")
  let back = need(view.context(), "context")
  assert_true(same(back.as_object(), ctx.as_object()))
  assert_eq(
    need(back.localized_cancel_title(), "localizedCancelTitle").to_str(),
    "Not now",
  )
  assert_eq(view.control_size(), @AppKit.NSControlSizeRegular)
  let ns_view = view.as_nsview()
  assert_false(ns_view.is_hidden())
}

///|
test "LAAuthenticationView initWithContext:controlSize:" {
  guard macos_only() else { return }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let ctx = need(@LocalAuthentication.LAContext::new(), "LAContext")
  let small = need(
    need(
      @LocalAuthenticationEmbeddedUI.LAAuthenticationView::alloc_on_main(mtm),
      "alloc",
    ).init_with_context_control_size(ctx, @AppKit.NSControlSizeSmall),
    "initWithContext:controlSize: small",
  )
  assert_eq(small.control_size(), 1UL)
  let large = need(
    need(
      @LocalAuthenticationEmbeddedUI.LAAuthenticationView::alloc_on_main(mtm),
      "alloc",
    ).init_with_context_control_size(ctx, @AppKit.NSControlSizeLarge),
    "initWithContext:controlSize: large",
  )
  assert_eq(large.control_size(), 3UL)
  assert_true(same(need(large.context(), "context").as_object(), ctx.as_object()))
}