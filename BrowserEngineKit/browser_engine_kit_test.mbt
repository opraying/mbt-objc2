///|
/// Black-box BrowserEngineKit. No objc2 `src/tests` (thin `lib.rs`).
/// `BEWebAppManifest` and `BEProcessCapability` run on macOS and iOS. The
/// UIKit text classes (`BETextSuggestion`, `BETextDocumentContext`) are
/// iOS-only and skip themselves on macOS (`static_class()` is `None`). Process launch, layer hosting and
/// content filters need browser entitlements and are not called.
/// Skips: none in generate. `BETextDocumentRequest` is system-created
/// (`init` / `new` are NS_UNAVAILABLE) so it is not constructed here.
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
fn bek_present() -> Bool {
  // UIKit-backed text classes exist only on iOS; macOS ships a partial
  // BrowserEngineKit (BEWebAppManifest, BEProcessCapability, a stub
  // BETextSuggestion whose init does not work).
  @BrowserEngineKit.BETextDocumentContext::static_class() is Some(_)
}

///|
test "BrowserEngineKit class presence" {
  guard platform_has(["BEWebAppManifest","BEProcessCapability"]) else { return }
  // Present on both macOS 26 and iOS 26.
  assert_true(@BrowserEngineKit.BEWebAppManifest::static_class() is Some(_))
  assert_true(@BrowserEngineKit.BEProcessCapability::static_class() is Some(_))
  // The UIKit text-input classes come together.
  let ctx = @BrowserEngineKit.BETextDocumentContext::static_class() is Some(_)
  let req = @BrowserEngineKit.BETextDocumentRequest::static_class() is Some(_)
  assert_eq(ctx, req)
}

///|
test "BETextSuggestion input text" {
  guard bek_present() else { return }
  let s = need(
    need(@BrowserEngineKit.BETextSuggestion::alloc(), "alloc").init_with_input_text(
      @Foundation.NSString::of("hello"),
    ),
    "initWithInputText:",
  )
  assert_eq(need(s.input_text(), "inputText").to_str(), "hello")
}

///|
test "BEWebAppManifest JSON data and URL round-trip" {
  guard platform_has(["BEWebAppManifest"]) else { return }
  let json = b"{\"name\":\"objc2\",\"start_url\":\"/\"}"
  let data = need(@Foundation.NSData::from_bytes(json), "NSData")
  let url = need(
    @Foundation.NSURL::parse("https://example.com/manifest.json"),
    "NSURL",
  )
  let manifest = need(
    need(@BrowserEngineKit.BEWebAppManifest::alloc(), "alloc").init_with_json_data(
      data,
      manifest_url=url,
    ),
    "initWithJSONData:manifestURL:",
  )
  assert_eq(need(manifest.json_data(), "jsonData").to_bytes(), json)
  assert_eq(
    need(need(manifest.manifest_url(), "manifestURL").absolute_str(), "abs"),
    "https://example.com/manifest.json",
  )
}

///|
test "BETextDocumentContext autocorrected ranges" {
  guard bek_present() else { return }
  let ctx = need(
    need(@BrowserEngineKit.BETextDocumentContext::alloc(), "alloc").init_with_selected_text(
      Some(@Foundation.NSString::of("sel")),
      context_before=Some(@Foundation.NSString::of("before ")),
      context_after=Some(@Foundation.NSString::of(" after")),
      marked_text=None,
      selected_range_in_marked_text=@Foundation.NSRange::new(0UL, 0UL),
    ),
    "BETextDocumentContext",
  )
  ctx.add_text_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 12.0),
    for_character_range=@Foundation.NSRange::new(0UL, 3UL),
  )
  ctx.set_autocorrected_ranges(
    @Foundation.NSArrayOf::from_array([need(@Foundation.NSValue::value_with_range(@Foundation.NSRange::new(0UL, 3UL)), "range value")]),
  )
  assert_eq(need(ctx.autocorrected_ranges(), "autocorrectedRanges").count(), 1UL)
}

///|
test "BEProcessCapability factories and enum constants" {
  assert_eq(@BrowserEngineKit.BEGestureTypeOneFingerTap, 1L)
  assert_eq(@BrowserEngineKit.BEGestureTypeForceTouch, 15L)
  assert_eq(@BrowserEngineKit.BESelectionTouchPhaseEndedNotMoving, 5L)
  assert_eq(@BrowserEngineKit.BESelectionFlags::phrase_boundary_changed().bits(), 4L)
  assert_eq(@BrowserEngineKit.BEAccessibilityContainerType::alert().bits(), 1024L)
  guard platform_has(["BEProcessCapability"]) else { return }
  let bg = need(@BrowserEngineKit.BEProcessCapability::background(), "background")
  let fg = need(@BrowserEngineKit.BEProcessCapability::foreground(), "foreground")
  assert_true(!bg.as_nsobject().is_equal(fg.as_nsobject()))
  ignore(need(@BrowserEngineKit.BEProcessCapability::suspended(), "suspended"))
}