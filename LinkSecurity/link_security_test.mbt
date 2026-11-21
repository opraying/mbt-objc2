///|
/// Black-box LinkSecurity. No objc2 `src/tests`. Flag a URL and read it
/// back through `checkIsFlaggedURL:completion:` (async Block round-trip).
/// The store persists per executable and has no removal API, so the test
/// always flags the same fixed URL (idempotent) and probes a fresh random
/// one that must not be flagged.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// macOS only: on the iOS Simulator the completion handler is never called
/// (checked with a plain ObjC probe), so the async tests would hang.
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.class_name(@Objc2Runtime.class_get(b"NSAppleScript")) ==
  b"NSAppleScript"
}

///|
fn url(s : String) -> @Foundation.NSURL {
  need(@Foundation.NSURL::parse(s), "NSURL")
}

///|
test "LSLinkSecurityManager flag and check round-trip" {
  guard on_macos() else { return }
  @Objc2Runtime.run_async(() => {
    let mgr = need(
      @LinkSecurity.LSLinkSecurityManager::shared_manager(),
      "sharedManager",
    )
    let flagged = url("https://flagged.objc2-moonbit.invalid/login")
    mgr.add_flagged_url(flagged)
    assert_true(mgr.check_is_flagged_url_async(flagged))
    let uuid = need(
      need(@Foundation.NSUUID::new(), "NSUUID").uuid_string(),
      "uuidString",
    ).to_str()
    let fresh = url("https://\{uuid}.objc2-moonbit.invalid/")
    assert_false(mgr.check_is_flagged_url_async(fresh))
    assert_true(mgr.has_flagged_urls())
  })
}

///|
test "LSLinkSecurityManager addFlaggedURLs batch" {
  guard on_macos() else { return }
  @Objc2Runtime.run_async(() => {
    let mgr = need(
      @LinkSecurity.LSLinkSecurityManager::shared_manager(),
      "sharedManager",
    )
    let a = url("https://batch-a.objc2-moonbit.invalid/")
    let b = url("https://batch-b.objc2-moonbit.invalid/")
    mgr.add_flagged_urls(@Foundation.NSArrayOf::from_array([a, b]))
    assert_true(mgr.check_is_flagged_url_async(a))
    assert_true(mgr.check_is_flagged_url_async(b))
  })
}