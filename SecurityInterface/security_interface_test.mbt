///|
/// Black-box SecurityInterface. No objc2 `src/tests` (lib.rs only).
/// macOS-only AppKit panels and views; nothing is run modally, shown as a
/// sheet, or authorized (that would block on the user / authd). Tested:
/// shared panel singletons and their domain / help settings, the trust panel's
/// upcast, `SFCertificateView` display flags, and constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
test "SFCertificatePanel shared" {
  let panel = need(
    @SecurityInterface.SFCertificatePanel::shared_certificate_panel(),
    "sharedCertificatePanel",
  )
  assert_true(
    panel
    .as_nspanel()
    .as_nsobject()
    .is_kind_of_class(@SecurityInterface.SFCertificatePanel::class()),
  )
  let again = need(
    @SecurityInterface.SFCertificatePanel::shared_certificate_panel(),
    "again",
  )
  assert_true(again.as_nspanel().as_nsobject().is_equal(panel.as_nspanel().as_nsobject()))
}

///|
test "SFCertificatePanel help settings round-trip" {
  let panel = need(
    @SecurityInterface.SFCertificatePanel::shared_certificate_panel(),
    "sharedCertificatePanel",
  )
  panel.set_shows_help(true)
  assert_true(panel.shows_help())
  // The panel does not retain its help anchor (Apple stores it unretained),
  // so keep the string alive across the read.
  let anchor = ns("objc2-cert-help")
  panel.set_help_anchor(anchor)
  assert_eq(need(panel.help_anchor(), "helpAnchor").to_str(), anchor.to_str())
  panel.set_shows_help(false)
  assert_false(panel.shows_help())
}

///|
test "SFCertificateTrustPanel upcast to SFCertificatePanel" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let panel = need(
    @SecurityInterface.SFCertificateTrustPanel::new_on_main(mtm),
    "SFCertificateTrustPanel",
  )
  // informativeText lives in the (unloaded) nib, so it reads back nil
  // until the panel is shown; only check it does not crash.
  panel.set_informative_text(ns("Do you trust this server?"))
  let _ = panel.informative_text()
  // Upcast to the certificate panel keeps the same object.
  let base = panel.as_sfcertificatepanel()
  base.set_shows_help(true)
  assert_true(base.shows_help())
}

///|
test "SFChooseIdentityPanel domain and help round-trip" {
  let panel = need(
    @SecurityInterface.SFChooseIdentityPanel::shared_choose_identity_panel(),
    "sharedChooseIdentityPanel",
  )
  panel.set_domain(ns("example.com"))
  assert_eq(need(panel.domain(), "domain").to_str(), "example.com")
  let anchor = ns("identity-help")
  panel.set_help_anchor(anchor)
  assert_eq(need(panel.help_anchor(), "helpAnchor").to_str(), anchor.to_str())
  panel.set_shows_help(true)
  assert_true(panel.shows_help())
  panel.set_shows_help(false)
  assert_false(panel.shows_help())
}

///|
test "SFCertificateView display flags round-trip" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let view = need(
    @SecurityInterface.SFCertificateView::new_on_main(mtm),
    "SFCertificateView",
  )
  view.set_display_trust(true)
  assert_true(view.is_trust_displayed())
  view.set_display_trust(false)
  assert_false(view.is_trust_displayed())
  view.set_editable_trust(true)
  assert_true(view.is_editable())
  view.set_display_details(true)
  assert_true(view.details_displayed())
  view.set_details_disclosed(true)
  assert_true(view.details_disclosed())
  view.set_details_disclosed(false)
  assert_false(view.details_disclosed())
  view.set_policies_disclosed(true)
  assert_true(view.policies_disclosed())
}

///|
test "SecurityInterface constants match headers" {
  assert_eq(@SecurityInterface.SFButtonTypeCancel, 0U)
  assert_eq(@SecurityInterface.SFButtonTypeOK, 1U)
  assert_eq(@SecurityInterface.SFButtonTypeLogin, 1U)
  assert_eq(@SecurityInterface.SFViewTypeCredentials, 1U)
  assert_eq(@SecurityInterface.SFAuthorizationViewUnlockedState, 3U)
  assert_eq(
    need(
      @SecurityInterface.sf_certificate_view_disclosure_state_did_change(),
      "notification",
    ).to_str(),
    "SFCertificateViewDisclosureStateDidChange",
  )
  assert_eq(
    need(@SecurityInterface.sf_authorization_plugin_view_user_name_key(), "key").to_str(),
    "UserName",
  )
}