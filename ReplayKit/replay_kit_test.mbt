///|
/// Black-box ReplayKit. No objc2 `src/tests` (lib.rs only). Recording
/// and broadcasting need user consent (TCC / system UI), so nothing is
/// started. Tested offline: the shared recorder's idle state and settings,
/// `RPBroadcastConfiguration` round-trip, `RPSystemBroadcastPickerView`
/// (iOS) properties, and the error domain / code constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "RPScreenRecorder sharedRecorder" {
  let rec = need(@ReplayKit.RPScreenRecorder::shared_recorder(), "sharedRecorder")
  assert_false(rec.is_recording())
  let again = need(@ReplayKit.RPScreenRecorder::shared_recorder(), "again")
  assert_true(again.as_nsobject().is_equal(rec.as_nsobject()))
  let ctrl = need(@ReplayKit.RPBroadcastController::new(), "RPBroadcastController")
  assert_false(ctrl.is_broadcasting())
  assert_false(ctrl.is_paused())
  assert_true(ctrl.broadcast_url() is None)
}

///|
test "RPScreenRecorder settings round-trip without recording" {
  let rec = need(@ReplayKit.RPScreenRecorder::shared_recorder(), "sharedRecorder")
  // Setting the flags does not start capture or prompt; only
  // -startRecording does.
  rec.set_microphone_enabled(false)
  assert_false(rec.is_microphone_enabled())
  if @Objc2Runtime.target_os() is VisionOS {
    // No selectable recording camera: the position stays unset.
    println("skip: RPScreenRecorder camera position unavailable on visionOS")
  } else {
    rec.set_camera_position(@ReplayKit.RPCameraPositionBack)
    assert_eq(rec.camera_position(), @ReplayKit.RPCameraPositionBack)
    rec.set_camera_position(@ReplayKit.RPCameraPositionFront)
    assert_eq(rec.camera_position(), @ReplayKit.RPCameraPositionFront)
  }
  assert_true(rec.delegate() is None)
  assert_false(rec.is_recording())
}

///|
test "RPBroadcastConfiguration clip duration and compression properties" {
  let cfg = need(@ReplayKit.RPBroadcastConfiguration::new(), "RPBroadcastConfiguration")
  cfg.set_clip_duration(2.5)
  assert_eq(cfg.clip_duration(), 2.5)
  let key = @Foundation.NSString::of("AverageBitRate")
  cfg.set_video_compression_properties(
    Some(
      @Foundation.NSDictionary::of_pairs([
        (key, need(@Foundation.NSNumber::new_i64(4_000_000L), "bitrate")),
      ]),
    ),
  )
  let props = need(cfg.video_compression_properties(), "props")
  let rate : @Foundation.NSNumber = need(props.get_as(key), "AverageBitRate")
  assert_eq(rate.as_i64(), 4_000_000L)
  cfg.set_video_compression_properties(None)
  assert_true(cfg.video_compression_properties() is None)
}

///|
test "RPSystemBroadcastPickerView properties (iOS)" {
  if @ReplayKit.RPSystemBroadcastPickerView::static_class() is None {
    return
  }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let picker = need(
    @ReplayKit.RPSystemBroadcastPickerView::new_on_main(mtm),
    "RPSystemBroadcastPickerView",
  )
  picker.set_preferred_extension(Some(@Foundation.NSString::of("com.example.upload")))
  assert_eq(
    need(picker.preferred_extension(), "preferredExtension").to_str(),
    "com.example.upload",
  )
  picker.set_shows_microphone_button(false)
  assert_false(picker.shows_microphone_button())
  picker.set_shows_microphone_button(true)
  assert_true(picker.shows_microphone_button())
}

///|
test "ReplayKit error domain and constants match RPError.h" {
  assert_eq(
    need(@ReplayKit.rp_recording_error_domain(), "RPRecordingErrorDomain").to_str(),
    "com.apple.ReplayKit.RPRecordingErrorDomain",
  )
  assert_eq(@ReplayKit.RPRecordingErrorUnknown, -5800L)
  assert_eq(@ReplayKit.RPRecordingErrorUserDeclined, -5801L)
  assert_eq(@ReplayKit.RPRecordingErrorAttemptToStopNonRecording, -5829L)
  assert_eq(@ReplayKit.RPRecordingErrorExportClipToURLInProgress, -5836L)
  assert_eq(@ReplayKit.RPSampleBufferTypeAudioMic, 3L)
  assert_eq(@ReplayKit.RPCameraPositionBack, 2L)
}
