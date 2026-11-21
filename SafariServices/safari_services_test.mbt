///|
/// Black-box SafariServices. No objc2 `src/tests`. `SSReadingList
/// supportsURL:` and `SFSafariViewControllerConfiguration` round-trips
/// (iOS Simulator), default value objects, and the error-code / domain
/// constants. No view controller is presented and no reading-list item is
/// added.
///
/// `SFContentBlockerManager getStateOfContentBlocker…:completionHandler:`
/// forwards the completion Block over NSXPCConnection; runtime Blocks carry
/// an extended type signature, so the async wrapper completes.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn on_macos() -> Bool {
  @AppKit.NSView::static_class() is Some(_)
}

///|
test "SafariServices constants" {
  assert_eq(@SafariServices.SFErrorNoExtensionFound, 1L)
  assert_eq(@SafariServices.SFErrorMissingEntitlement, 5L)
  assert_eq(@SafariServices.SFErrorMaximumAttemptsExceeded, 6L)
  assert_eq(@SafariServices.SFSafariViewControllerDismissButtonStyleCancel, 2L)
  assert_eq(need(@SafariServices.sf_error_domain(), "SFErrorDomain").to_str(), "SFErrorDomain")
  assert_eq(
    need(@SafariServices.sf_extension_message_key(), "SFExtensionMessageKey").to_str(),
    "message",
  )
}

///|
test "SFContentBlockerState / SFSafariPageProperties defaults" {
  let state = need(
    @SafariServices.SFContentBlockerState::new(),
    "SFContentBlockerState",
  )
  assert_false(state.is_enabled())
  if on_macos() {
    let props = need(
      @SafariServices.SFSafariPageProperties::new(),
      "SFSafariPageProperties",
    )
    assert_false(props.is_active())
    assert_true(props.url() is None)
  }
}

///|
test "SSReadingList supportsURL and SFSafariViewControllerConfiguration (iOS)" {
  guard @UIKit.UIView::static_class() is Some(_) else { return }
  let https = need(@Foundation.NSURL::parse("https://example.com/article"), "url")
  let ftp = need(@Foundation.NSURL::parse("ftp://example.com/file"), "url")
  assert_true(@SafariServices.SSReadingList::supports_url(https))
  assert_false(@SafariServices.SSReadingList::supports_url(ftp))
  let config = need(
    @SafariServices.SFSafariViewControllerConfiguration::new(),
    "SFSafariViewControllerConfiguration",
  )
  assert_false(config.enters_reader_if_available())
  assert_true(config.bar_collapsing_enabled())
  config.set_enters_reader_if_available(true)
  config.set_bar_collapsing_enabled(false)
  assert_true(config.enters_reader_if_available())
  assert_false(config.bar_collapsing_enabled())
}
///|
test "SFContentBlockerManager state completion arrives (no hang)" {
  // The completion Block is forwarded over NSXPCConnection, which requires an
  // extended Block type signature; an unknown identifier completes with an
  // error (or a state), never hangs.
  @Objc2Runtime.run_async(() => {
    let id = @Foundation.NSString::of("com.example.objc2.no-such-blocker")
    try
      @SafariServices.SFContentBlockerManager::get_state_of_content_blocker_with_identifier_async(
        id,
      )
    catch {
      @Objc2Runtime.Failed(_) as e => assert_true(e.code() != 0L)
      e => fail("unexpected \{e}")
    } noraise {
      Some(state) => ignore(state.is_enabled())
      None => ()
    }
  })
}