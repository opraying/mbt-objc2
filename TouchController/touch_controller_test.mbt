///|
/// Black-box TouchController. No objc2 `src/tests`. iOS 26+ only (no macOS
/// framework): on macOS the classes must not resolve. On ios-sim
/// (`./scripts/objc2-build.sh test --target ios-sim TouchController`) the
/// standard `TCControlLabel`s, a custom label, and the button / thumbstick /
/// controller descriptors round-trip. Building a live `TCTouchController`
/// needs an `MTLDevice` (and `isSupported` is false on the Simulator), so
/// it is not constructed. Public `Object` comes from `pub using`.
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
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "TouchController Object wrap" {
  let obj = need(@Foundation.NSObject::new(), "NSObject")
  let o : @TouchController.Object = obj.as_object()
  let back = @Foundation.NSObject::from_object(o)
  assert_true(obj.is_equal(back))
}

///|
test "TouchController class presence matches the platform" {
  let present = @TouchController.TCControlLabel::static_class() is Some(_)
  assert_eq(present, !on_macos())
  assert_eq(@TouchController.TCButtonDescriptor::static_class() is Some(_), present)
}

///|
test "TCControlLabel standard and custom labels (iOS)" {
  guard @TouchController.TCControlLabel::static_class() is Some(_) else { return }
  let a = need(@TouchController.TCControlLabel::button_a(), "buttonA")
  assert_eq(need(a.name(), "name").to_str(), "Button A")
  assert_eq(a.role(), @TouchController.TCControlLabelRoleButton)
  let dpad = need(@TouchController.TCControlLabel::direction_pad(), "directionPad")
  assert_eq(need(dpad.name(), "name").to_str(), "Direction Pad")
  assert_eq(dpad.role(), @TouchController.TCControlLabelRoleDirectionPad)
  assert_eq(
    need(need(@TouchController.TCControlLabel::left_thumbstick(), "ls").name(), "name").to_str(),
    "Left Thumbstick",
  )
  let jump = need(
    need(@TouchController.TCControlLabel::alloc(), "alloc").init_with_name_role(
      @Foundation.NSString::of("Jump"),
      @TouchController.TCControlLabelRoleButton,
    ),
    "initWithName:role:",
  )
  assert_eq(need(jump.name(), "name").to_str(), "Jump")
  assert_eq(jump.role(), 0L)
  // The touch controller itself is unsupported on the Simulator.
  ignore(@TouchController.TCTouchController::is_supported())
}

///|
test "TCButtonDescriptor defaults and round-trip (iOS)" {
  guard @TouchController.TCButtonDescriptor::static_class() is Some(_) else { return }
  let b = need(@TouchController.TCButtonDescriptor::new(), "TCButtonDescriptor")
  assert_true(b.label() is None)
  assert_eq(b.anchor(), @TouchController.TCControlLayoutAnchorTopLeft)
  // `highlightDuration` is a `float`: 0.1f widened to double.
  assert_true((b.highlight_duration() - 0.1).abs() < 1.0e-6)
  b.set_label(need(@TouchController.TCControlLabel::button_b(), "buttonB"))
  b.set_anchor(@TouchController.TCControlLayoutAnchorBottomRight)
  b.set_anchor_coordinate_system(@TouchController.TCControlLayoutAnchorCoordinateSystemAbsolute)
  b.set_offset(@CoreFoundation.CGPoint::new(-80.0, -120.0))
  b.set_size(@CoreFoundation.CGSize::new(64.0, 48.0))
  b.set_z_index(3L)
  b.set_collider_shape(@TouchController.TCColliderShapeRect)
  b.set_highlight_duration(0.25)
  assert_eq(need(need(b.label(), "label").name(), "name").to_str(), "Button B")
  assert_eq(b.anchor(), 8L)
  assert_eq(b.anchor_coordinate_system(), 1L)
  assert_eq(b.offset(), @CoreFoundation.CGPoint::new(-80.0, -120.0))
  assert_eq(b.size(), @CoreFoundation.CGSize::new(64.0, 48.0))
  assert_eq(b.z_index(), 3L)
  assert_eq(b.collider_shape(), 1L)
  assert_eq(b.highlight_duration(), 0.25)
}

///|
test "TCTouchControllerDescriptor and TCThumbstickDescriptor (iOS)" {
  guard @TouchController.TCTouchControllerDescriptor::static_class() is Some(_) else {
    return
  }
  let d = need(@TouchController.TCTouchControllerDescriptor::new(), "descriptor")
  assert_true(d.device() is None)
  assert_eq(d.sample_count(), 0UL)
  d.set_size(@CoreFoundation.CGSize::new(390.0, 844.0))
  d.set_drawable_size(@CoreFoundation.CGSize::new(1170.0, 2532.0))
  d.set_sample_count(4UL)
  d.set_color_pixel_format(80UL) // MTLPixelFormatBGRA8Unorm
  assert_eq(d.size(), @CoreFoundation.CGSize::new(390.0, 844.0))
  assert_eq(d.drawable_size(), @CoreFoundation.CGSize::new(1170.0, 2532.0))
  assert_eq(d.sample_count(), 4UL)
  assert_eq(d.color_pixel_format(), 80UL)

  let t = need(@TouchController.TCThumbstickDescriptor::new(), "TCThumbstickDescriptor")
  t.set_label(need(@TouchController.TCControlLabel::right_thumbstick(), "rs"))
  t.set_hides_when_not_pressed(true)
  t.set_stick_size(@CoreFoundation.CGSize::new(40.0, 40.0))
  t.set_collider_shape(@TouchController.TCColliderShapeRightSide)
  assert_true(t.hides_when_not_pressed())
  assert_eq(t.stick_size(), @CoreFoundation.CGSize::new(40.0, 40.0))
  assert_eq(t.collider_shape(), 3L)
  assert_eq(need(need(t.label(), "label").name(), "name").to_str(), "Right Thumbstick")
}