///|
/// Black-box SensitiveContentAnalysis. No objc2 `src/tests`. A test binary
/// has no `com.apple.developer.sensitivecontentanalysis.client` entitlement,
/// so the analyzer policy is `Disabled` and analysis fails cleanly:
/// `analyzeImageFile:completionHandler:` on a missing file completes with an
/// `NSError` (Block arg via `AsyncBox`), and on ios-sim
/// `SCVideoStreamAnalyzer initWithParticipantUUID:streamDirection:error:`
/// returns `Err`. Plus content-type / policy constants. No `/* skip */`.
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
test "SCSensitivityAnalyzer policy without entitlement" {
  let analyzer = need(
    @SensitiveContentAnalysis.SCSensitivityAnalyzer::new(),
    "SCSensitivityAnalyzer",
  )
  assert_eq(
    analyzer.analysis_policy(),
    @SensitiveContentAnalysis.SCSensitivityAnalysisPolicyDisabled,
  )
}

///|
test "SensitiveContentAnalysis constants" {
  assert_eq(@SensitiveContentAnalysis.SCSensitivityAnalysisPolicyDisabled, 0L)
  assert_eq(
    @SensitiveContentAnalysis.SCSensitivityAnalysisPolicyDescriptiveInterventions,
    2L,
  )
  assert_eq(@SensitiveContentAnalysis.SCVideoStreamAnalyzerStreamDirectionIncoming, 2L)
  assert_eq(
    need(
      @SensitiveContentAnalysis.sc_sensitive_content_type_sexually_explicit(),
      "SCSensitiveContentTypeSexuallyExplicit",
    ).to_str(),
    "SexuallyExplicit",
  )
  assert_eq(
    need(
      @SensitiveContentAnalysis.sc_sensitive_content_type_gore_or_violence(),
      "SCSensitiveContentTypeGoreOrViolence",
    ).to_str(),
    "GoreOrViolence",
  )
}

///|
test "analyzeImageFile on a missing file completes with an NSError" {
  @Objc2Runtime.run_async(() => {
    let analyzer = need(
      @SensitiveContentAnalysis.SCSensitivityAnalyzer::new(),
      "SCSensitivityAnalyzer",
    )
    let url = need(
      @Foundation.NSURL::file_path("/nonexistent/objc2-sca-missing.png"),
      "NSURL",
    )
    let box = @Objc2Runtime.AsyncBox::new()
    analyzer.analyze_image_file_completion_handler_raw(url, box.block_id_error())
    try
      @Objc2Runtime.with_timeout_ms(10000, () => box.wait_runloop_id_error())
    catch {
      @Objc2Runtime.Failed(_) as e => {
        assert_eq(e.domain(), "com.apple.SensitiveContentAnalysis")
        assert_true(e.code() != 0L)
      }
      e => fail("unexpected \{e}")
    } noraise {
      None => fail("analyzeImageFile timed out")
      Some(_) => fail("analysis unexpectedly succeeded")
    }
  })
}

///|
test "SCVideoStreamAnalyzer init fails without entitlement (iOS)" {
  guard !on_macos() else { return }
  guard @SensitiveContentAnalysis.SCVideoStreamAnalyzer::static_class() is Some(_) else {
    return
  }
  let alloc = need(@SensitiveContentAnalysis.SCVideoStreamAnalyzer::alloc(), "alloc")
  try
    alloc.init_with_participant_uuid_stream_direction_error(
      @Foundation.NSString::of("participant-1"),
      @SensitiveContentAnalysis.SCVideoStreamAnalyzerStreamDirectionIncoming,
    )
  catch {
    @Objc2Runtime.Failed(_) as e =>
      assert_eq(e.domain(), "com.apple.SensitiveContentAnalysis")
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => fail("video analyzer created without entitlement")
    None => fail("nil without error")
  }
}
