///|
/// Black-box XCUIAutomation. No objc2 `src/tests`. Runs outside a UI-test
/// bundle, so no app is launched and no event is synthesized (no GUI runner,
/// no TCC): keyboard-key / attribute-name string constants, the default
/// gesture velocity, enum values, the `XCUIDevice` / `XCUIScreen`
/// singletons, and `XCUIApplication` init raising "not configured for UI
/// testing" (caught by `OBJC2_TRY`, so `None`). Orientation is a UIKit
/// extra (`src/orientation.rs`) and emits as a plain `Int64` property.
/// No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn str(s : @Foundation.NSString?, what : String) -> String {
  need(s, what).to_str()
}

///|
test "XCUIElement class" {
  assert_true(@XCUIAutomation.xcui_element_class() is Some(_))
  assert_true(@XCUIAutomation.XCUIElementQuery::static_class() is Some(_))
}

///|
test "keyboard key and attribute name constants" {
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_delete(), "delete"), "\u{7f}")
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_return(), "return"), "\r")
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_tab(), "tab"), "\t")
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_space(), "space"), " ")
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_escape(), "escape"), "\u{1b}")
  // NSF1FunctionKey and the private command-key code point.
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_f1(), "f1"), "\u{f704}")
  assert_eq(str(@XCUIAutomation.xcui_keyboard_key_command(), "command"), "\u{f884}")
  assert_eq(str(@XCUIAutomation.xcui_element_attribute_name_identifier(), "id"), "identifier")
  assert_eq(str(@XCUIAutomation.xcui_element_attribute_name_label(), "label"), "label")
  assert_eq(str(@XCUIAutomation.xcui_element_attribute_name_frame(), "frame"), "frame")
  assert_eq(@XCUIAutomation.xcui_gesture_velocity_default(), -10.0)
}

///|
test "XCUIAutomation enum values" {
  assert_eq(@XCUIAutomation.XCUIElementTypeButton, 9UL)
  assert_eq(@XCUIAutomation.XCUIElementTypeStaticText, 48UL)
  assert_eq(@XCUIAutomation.XCUIApplicationStateRunningForeground, 4UL)
  assert_eq(@XCUIAutomation.XCUIKeyModifierFlags::command().bits(), 16L)
  assert_eq(@XCUIAutomation.XCUIKeyModifierFlags::alternate(), @XCUIAutomation.XCUIKeyModifierFlags::option())
  assert_eq(@XCUIAutomation.XCUIAccessibilityAuditType::all().bits(), -1L)
  assert_eq(@XCUIAutomation.XCUIAccessibilityAuditType::parent_child().bits(), (1L << 33))
  assert_eq(@XCUIAutomation.XCUIProtectedResourceAppleEvents, 1073741830L)
  assert_eq(@XCUIAutomation.XCUIDeviceButtonCamera, 5L)
}

///|
test "XCUIDevice and XCUIScreen singletons" {
  let dev = need(@XCUIAutomation.XCUIDevice::shared_device(), "sharedDevice")
  let again = need(@XCUIAutomation.XCUIDevice::shared_device(), "sharedDevice again")
  assert_true(
    @Foundation.NSObject::from_object(dev.as_object()).is_equal(
      @Foundation.NSObject::from_object(again.as_object()),
    ),
  )
  let appearance = dev.appearance()
  assert_true(
    appearance.0 >= @XCUIAutomation.XCUIDeviceAppearanceUnspecified &&
    appearance.0 <= @XCUIAutomation.XCUIDeviceAppearanceDark,
  )
  assert_true(@XCUIAutomation.XCUIScreen::main_screen() is Some(_))
}

///|
test "XCUIApplication outside a UI test bundle" {
  // Raises NSInternalInconsistencyException; OBJC2_TRY turns it into None.
  let app = need(@XCUIAutomation.XCUIApplication::alloc(), "alloc").init_with_bundle_identifier(
    @Foundation.NSString::of("com.apple.TextEdit"),
  )
  assert_true(app is None)
}