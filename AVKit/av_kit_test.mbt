///|
/// Black-box AVKit. No objc2 `src/tests`; offline round-trips through
/// `AVPlaybackSpeed`, `AVPlayerView` / `AVRoutePickerView` (macOS),
/// `AVPlayerViewController` (iOS), and SDK enum / error-domain constants.
/// AppKit-only classes are guarded by `static_class()` so the same file
/// runs on the iOS Simulator (AppKit-only classes exist privately on iOS, so
/// the guard is `NSView`).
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
test "AVKit constants match AVKitDefines.h / AVPlayerView.h" {
  assert_eq(@AVKit.AVKitErrorUnknown, -1000L)
  assert_eq(@AVKit.AVKitErrorPictureInPictureStartFailed, -1001L)
  assert_eq(@AVKit.AVKitErrorContentRatingUnknown, -1100L)
  assert_eq(@AVKit.AVKitErrorRecordingFailed, -1200L)
  assert_eq(@AVKit.AVPlayerViewControlsStyleNone, 0L)
  assert_eq(@AVKit.AVPlayerViewControlsStyleInline, 1L)
  assert_eq(@AVKit.AVPlayerViewControlsStyleDefault, 1L)
  assert_eq(@AVKit.AVPlayerViewControlsStyleFloating, 2L)
  assert_eq(@AVKit.AVPlayerViewControlsStyleMinimal, 3L)
  assert_eq(@AVKit.AVRoutePickerViewButtonStateActiveHighlighted, 3L)
  assert_eq(@AVKit.AVVideoFrameAnalysisType::machine_readable_code().bits(), 16L)
  // `AVKitErrorDomain` is exported by the iOS slice only; the macOS SDK
  // declares it nowhere, so the lazy dlsym accessor yields None there.
  match @AVKit.av_kit_error_domain() {
    Some(domain) => assert_eq(domain.to_str(), "AVKitErrorDomain")
    None => assert_true(@AppKit.NSView::static_class() is Some(_))
  }
}

///|
test "AVPlaybackSpeed init and systemDefaultSpeeds" {
  guard platform_has(["AVPlaybackSpeed"]) else { return }
  let speed = need(
    need(@AVKit.AVPlaybackSpeed::alloc(), "alloc").init_with_rate_localized_name(
      1.5,
      @Foundation.NSString::of("One and a half"),
    ),
    "initWithRate:localizedName:",
  )
  assert_eq(speed.rate(), 1.5)
  assert_eq(need(speed.localized_name(), "localized_name").to_str(), "One and a half")
  let defaults = need(
    @AVKit.AVPlaybackSpeed::system_default_speeds(),
    "systemDefaultSpeeds",
  )
  assert_true(defaults.count() > 1UL)
  let mut has_normal = false
  for i in 0UL..<defaults.count() {
    let s : @AVKit.AVPlaybackSpeed = need(
      @Objc2Runtime.cast(need(defaults.object_at_index(i), "speeds[i]")),
      "cast AVPlaybackSpeed",
    )
    assert_true(s.rate() > 0.0)
    if s.rate() == 1.0 {
      has_normal = true
    }
  }
  assert_true(has_normal)
}

///|
test "AVPlayerView properties round-trip (macOS)" {
  guard @AppKit.NSView::static_class() is Some(_) else { return }
  let view = need(@AVKit.AVPlayerView::new(), "AVPlayerView")
  assert_true(view.player() is None)
  let player = need(@AVFoundation.AVPlayer::new(), "AVPlayer")
  view.set_player(Some(player))
  assert_true(need(view.player(), "player").as_object() == player.as_object())
  view.set_player(None)
  assert_true(view.player() is None)

  view.set_controls_style(@AVKit.AVPlayerViewControlsStyleFloating)
  assert_eq(view.controls_style(), @AVKit.AVPlayerViewControlsStyleFloating)
  view.set_controls_style(@AVKit.AVPlayerViewControlsStyleNone)
  assert_eq(view.controls_style(), @AVKit.AVPlayerViewControlsStyleNone)

  view.set_shows_frame_stepping_buttons(true)
  assert_true(view.shows_frame_stepping_buttons())
  view.set_shows_frame_stepping_buttons(false)
  assert_false(view.shows_frame_stepping_buttons())
  view.set_shows_timecodes(true)
  assert_true(view.shows_timecodes())

  let fill = need(
    @AVFoundation.av_layer_video_gravity_resize_aspect_fill(),
    "AVLayerVideoGravityResizeAspectFill",
  )
  view.set_video_gravity(fill)
  let gravity : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(view.video_gravity(), "video_gravity")),
    "cast NSString",
  )
  assert_eq(gravity.to_str(), fill.to_str())

  let speed = need(
    need(@AVKit.AVPlaybackSpeed::alloc(), "alloc").init_with_rate_localized_name(
      2.0,
      @Foundation.NSString::of("Double"),
    ),
    "speed",
  )
  view.set_speeds(@Foundation.NSArrayOf::from_array([speed]))
  assert_eq(need(view.speeds(), "speeds").count(), 1UL)
}

///|
test "AVRoutePickerView style round-trip (macOS)" {
  guard @AppKit.NSView::static_class() is Some(_) else { return }
  let picker = need(@AVKit.AVRoutePickerView::new(), "AVRoutePickerView")
  picker.set_route_picker_button_bordered(false)
  assert_false(picker.is_route_picker_button_bordered())
  picker.set_route_picker_button_bordered(true)
  assert_true(picker.is_route_picker_button_bordered())
  picker.set_prioritizes_video_devices(true)
  assert_true(picker.prioritizes_video_devices())
  let player = need(@AVFoundation.AVPlayer::new(), "AVPlayer")
  picker.set_player(Some(player))
  assert_true(need(picker.player(), "player").as_object() == player.as_object())
}
///|
test "AVPlayerViewController properties round-trip (iOS)" {
  guard @UIKit.UIViewController::static_class() is Some(_) else { return }
  guard platform_has(["AVPlayerViewController"]) else { return }
  let controller = need(
    @AVKit.AVPlayerViewController::new(),
    "AVPlayerViewController",
  )
  assert_true(controller.player() is None)
  let player = need(@AVFoundation.AVPlayer::new(), "AVPlayer")
  controller.set_player(Some(player))
  assert_true(need(controller.player(), "player").as_object() == player.as_object())

  controller.set_shows_playback_controls(false)
  assert_false(controller.shows_playback_controls())
  controller.set_shows_playback_controls(true)
  assert_true(controller.shows_playback_controls())
  controller.set_requires_linear_playback(true)
  assert_true(controller.requires_linear_playback())
  controller.set_allows_picture_in_picture_playback(false)
  assert_false(controller.allows_picture_in_picture_playback())
  controller.set_enters_full_screen_when_playback_begins(true)
  assert_true(controller.enters_full_screen_when_playback_begins())
}