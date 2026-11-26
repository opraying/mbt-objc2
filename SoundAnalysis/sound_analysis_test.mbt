///|
/// Black-box SoundAnalysis. `SNTimeDurationConstraint` CMTimeRange round-trip,
/// `SNClassifySoundRequest` built-in classifier version 1 (`knownClassifications`,
/// `windowDuration`, `overlapFactor`, invalid identifier error),
/// `SNAudioStreamAnalyzer`, and `SNAudioFileAnalyzer` error handling.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SNTimeDurationConstraint initWithDurationRange and CMTimeRange round-trip" {
  let raw = @SoundAnalysis.SNTimeDurationConstraint::alloc()
  let c = raw.init_with_duration_range(
    @CoreMedia.CMTimeRange::new(
      @CoreMedia.CMTime::new(500L, 1000),
      @CoreMedia.CMTime::new(5000L, 1000),
    ),
  )
  // SNTimeDurationConstraintTypeRange == 2
  assert_eq(c.type_(), 2L)
  let range = c.duration_range()
  assert_eq(range.start.value, 500L)
  assert_eq(range.start.timescale, 1000)
  assert_true(range.start.flags.contains(@CoreMedia.CMTimeFlags::valid()))
  assert_eq(range.duration.value, 5000L)
  assert_eq(range.duration.timescale, 1000)
  assert_true(range.duration.flags.contains(@CoreMedia.CMTimeFlags::valid()))
}

///|
test "SNClassifySoundRequest version1 knownClassifications, overlapFactor, and invalid identifier error" {
  let raw = @SoundAnalysis.SNClassifySoundRequest::alloc()
  let v1 = need(
    @SoundAnalysis.sn_classifier_identifier_version1(),
    "sn_classifier_identifier_version1",
  )
  let err_domain = need(@SoundAnalysis.sn_error_domain(), "sn_error_domain")
  assert_true(err_domain.length() > 0)
  let req = raw.init_with_classifier_identifier(v1)

  let known = req.known_classifications()
  assert_true(known.count() >= 100UL)

  req.set_overlap_factor(0.5)
  assert_eq(req.overlap_factor(), 0.5)

  let window = req.window_duration()
  assert_true(window.value > 0L)
  assert_true(window.timescale > 0)
  assert_true(window.flags.contains(@CoreMedia.CMTimeFlags::valid()))

  let constraint = req.window_duration_constraint()
  assert_true(constraint.type_() == 1L || constraint.type_() == 2L)

  // Invalid classifier identifier raises Failed(NSError)
  let bad_raw = @SoundAnalysis.SNClassifySoundRequest::alloc()
  let bad_id = @Foundation.NSString::of("com.invalid.nonexistent.classifier")
  try bad_raw.init_with_classifier_identifier(bad_id) catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError for invalid classifier identifier")
  }
}

///|
test "SNAudioStreamAnalyzer with AVAudioFormat and SNAudioFileAnalyzer invalid URL error" {
  let fmt_alloc = @AVFAudio.AVAudioFormat::alloc()
  let fmt = need(
    fmt_alloc.init_standard_format_with_sample_rate_channels(44100.0, 1),
    "init_standard_format_with_sample_rate_channels",
  )
  let stream_alloc = @SoundAnalysis.SNAudioStreamAnalyzer::alloc()
  let analyzer = stream_alloc.init_with_format(fmt)
  analyzer.remove_all_requests()
  analyzer.complete_analysis()

  // Nonexistent audio file URL raises Failed(NSError)
  let file_alloc = @SoundAnalysis.SNAudioFileAnalyzer::alloc()
  let missing_url = @Foundation.NSURL::file_url_with_path(
    @Foundation.NSString::of("/nonexistent/objc2_missing_audio.wav"),
  )
  try file_alloc.init_with_url(missing_url) catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError for nonexistent audio file")
  }
}
