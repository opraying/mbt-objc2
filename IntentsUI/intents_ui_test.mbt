///|
/// Black-box IntentsUI. No objc2 `src/tests` (lib.rs only). Offline on
/// the main thread: `INUIAddVoiceShortcutButton` style / corner radius /
/// `INShortcut` round-trip, the style / context / behavior enums, and
/// `IntentsUIVersionNumber`. `-[INUIAddVoiceShortcutViewController
/// initWithShortcut:]` segfaults outside an app bundle (macOS, also from
/// plain Objective-C; and the iOS Simulator test process), so the view
/// controllers are not built.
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
fn sample_shortcut() -> @Intents.INShortcut {
  let activity = need(
    need(@Foundation.NSUserActivity::alloc(), "NSUserActivity::alloc").init_with_activity_type(
      @Foundation.NSString::of("dev.objc2.order-coffee"),
    ),
    "initWithActivityType:",
  )
  activity.set_title(Some(@Foundation.NSString::of("Order coffee")))
  need(
    need(@Intents.INShortcut::alloc(), "INShortcut::alloc").init_with_user_activity(
      activity,
    ),
    "initWithUserActivity:",
  )
}

///|
test "INUIAddVoiceShortcutButton class" {
  guard platform_has(["INUIAddVoiceShortcutButton"]) else { return }
  ignore(@IntentsUI.INUIAddVoiceShortcutButton::is_compatible_with_responsive_scrolling())
  assert_true(@IntentsUI.INUIAddVoiceShortcutButton::hash() != 0UL)
}

///|
test "INUIAddVoiceShortcutButton style, cornerRadius, shortcut round-trip" {
  guard platform_has(["INUIAddVoiceShortcutButton"]) else { return }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let button = need(
    need(@IntentsUI.INUIAddVoiceShortcutButton::alloc_on_main(mtm), "alloc").init_with_style(
      @IntentsUI.INUIAddVoiceShortcutButtonStyleBlack,
    ),
    "initWithStyle:",
  )
  assert_eq(button.style(), 2UL)
  button.set_style(@IntentsUI.INUIAddVoiceShortcutButtonStyleWhiteOutline)
  assert_eq(button.style(), 1UL)
  button.set_corner_radius(6.0)
  assert_eq(button.corner_radius(), 6.0)
  assert_true(button.shortcut() is None)
  button.set_shortcut(Some(sample_shortcut()))
  let back = need(button.shortcut(), "shortcut")
  let activity = need(back.user_activity(), "userActivity")
  assert_eq(
    need(activity.activity_type(), "activityType").to_str(),
    "dev.objc2.order-coffee",
  )
  button.set_shortcut(None)
  assert_true(button.shortcut() is None)
}

///|
test "IntentsUI enums and version number" {
  assert_eq(@IntentsUI.INUIAddVoiceShortcutButtonStyleWhite, 0UL)
  assert_eq(@IntentsUI.INUIAddVoiceShortcutButtonStyleBlackOutline, 3UL)
  assert_eq(@IntentsUI.INUIAddVoiceShortcutButtonStyleAutomaticOutline, 5UL)
  assert_eq(@IntentsUI.INUIHostedViewContextMapsCard, 1UL)
  assert_eq(@IntentsUI.INUIInteractiveBehaviorGenericAction, 3UL)
  assert_true(@IntentsUI.intents_ui_version_number() > 0.0)
}