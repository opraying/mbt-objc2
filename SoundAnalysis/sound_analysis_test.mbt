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
  let raw = need(
    @SoundAnalysis.SNTimeDurationConstraint::alloc(),
    "SNTimeDurationConstraint::alloc",
  )
  // CMTimeFlags: 1 = kCMTimeFlags_Valid
  let c = need(
    raw.init_with_duration_range(
      @CoreMedia.CMTimeRange::new(
        @CoreMedia.CMTime::new(500L, 1000),
        @CoreMedia.CMTime::new(5000L, 1000),
      ),
    ),
    "init_with_duration_range",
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
  let raw = need(
    @SoundAnalysis.SNClassifySoundRequest::alloc(),
    "SNClassifySoundRequest::alloc",
  )
  let v1 = need(
    @SoundAnalysis.sn_classifier_identifier_version1(),
    "sn_classifier_identifier_version1",
  )
  let err_domain = need(@SoundAnalysis.sn_error_domain(), "sn_error_domain")
  assert_true(err_domain.length() > 0UL)
  let req = need(
    raw.init_with_classifier_identifier_error(v1),
    "SNClassifySoundRequest returned nil",
  )

  let known = need(req.known_classifications(), "known_classifications")
  assert_true(known.count() >= 100UL)

  req.set_overlap_factor(0.5)
  assert_eq(req.overlap_factor(), 0.5)

  let window = req.window_duration()
  assert_true(window.value > 0L)
  assert_true(window.timescale > 0)
  assert_true(window.flags.contains(@CoreMedia.CMTimeFlags::valid()))

  let constraint = need(
    req.window_duration_constraint(),
    "window_duration_constraint",
  )
  assert_true(constraint.type_() == 1L || constraint.type_() == 2L)

  // Invalid classifier identifier raises Failed(NSError)
  let bad_raw = need(
    @SoundAnalysis.SNClassifySoundRequest::alloc(),
    "SNClassifySoundRequest::alloc bad",
  )
  let bad_id = @Foundation.NSString::of("com.invalid.nonexistent.classifier")
  try bad_raw.init_with_classifier_identifier_error(bad_id) catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError for invalid classifier identifier")
  }
}

///|
test "SNAudioStreamAnalyzer with AVAudioFormat and SNAudioFileAnalyzer invalid URL error" {
  let fmt_alloc = need(
    @AVFAudio.AVAudioFormat::alloc(),
    "AVAudioFormat::alloc",
  )
  let fmt = need(
    fmt_alloc.init_standard_format_with_sample_rate_channels(44100.0, 1),
    "init_standard_format_with_sample_rate_channels",
  )
  let stream_alloc = need(
    @SoundAnalysis.SNAudioStreamAnalyzer::alloc(),
    "SNAudioStreamAnalyzer::alloc",
  )
  let analyzer = need(
    stream_alloc.init_with_format(fmt),
    "SNAudioStreamAnalyzer::init_with_format",
  )
  analyzer.remove_all_requests()
  analyzer.complete_analysis()

  // Nonexistent audio file URL raises Failed(NSError)
  let file_alloc = need(
    @SoundAnalysis.SNAudioFileAnalyzer::alloc(),
    "SNAudioFileAnalyzer::alloc",
  )
  let missing_url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/nonexistent/objc2_missing_audio.wav"),
    ),
    "missing_url",
  )
  try file_alloc.init_with_url_error(missing_url) catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError for nonexistent audio file")
  }
}