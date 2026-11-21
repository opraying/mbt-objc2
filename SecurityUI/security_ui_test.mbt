///|
/// Black-box SecurityUI. No objc2 `src/tests`. `SFCertificatePresentation`
/// title / message / help-URL round-trips without presenting a sheet.
/// `-init` / `+new` are NS_UNAVAILABLE (not emitted) and
/// `initWithTrust:` needs a `SecTrust` from the Security package, which
/// SecurityUI does not import, so the tests send `+new` through the runtime.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// macOS and iOS ship every class these tests use; tvOS, watchOS and
/// visionOS lack some. There a missing class skips the test.
fn platform_has(names : Array[String]) -> Bool {
  if @Objc2Runtime.target_os() is (MacOS | IOS | MacCatalyst) {
    return true
  }
  for n in names {
    if @Objc2Runtime.Class::lookup_str(n) is None {
      println("skip: \{n} unavailable on this platform")
      return false
    }
  }
  true
}

///|
fn sheet_new() -> @SecurityUI.SFCertificatePresentation? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"SFCertificatePresentation"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(@SecurityUI.SFCertificatePresentation::from_object(o))
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
test "SFCertificatePresentation title round-trip" {
  guard platform_has(["SFCertificatePresentation"]) else { return }
  let sheet = need(
    sheet_new(),
    "SFCertificatePresentation",
  )
  let title = ns("objc2 cert")
  sheet.set_title(Some(title))
  let got = need(sheet.title(), "title")
  assert_true(got.as_object() == title.as_object())
  sheet.set_title(None)
  assert_true(sheet.title() is None)
}

///|
test "SFCertificatePresentation message and helpURL round-trip" {
  guard platform_has(["SFCertificatePresentation"]) else { return }
  let sheet = need(
    sheet_new(),
    "SFCertificatePresentation",
  )
  assert_true(sheet.message() is None)
  assert_true(sheet.help_url() is None)
  sheet.set_message(Some(ns("The certificate for example.com is not trusted.")))
  assert_eq(
    need(sheet.message(), "message").to_str(),
    "The certificate for example.com is not trusted.",
  )
  let help = need(@Foundation.NSURL::parse("https://support.example.com/certs"), "url")
  sheet.set_help_url(Some(help))
  assert_eq(
    need(need(sheet.help_url(), "helpURL").absolute_string(), "absoluteString").to_str(),
    "https://support.example.com/certs",
  )
  sheet.set_help_url(None)
  assert_true(sheet.help_url() is None)
}