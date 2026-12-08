///|
/// Black-box GameController. No objc2 `src/tests` (lib.rs only). No
/// hardware: `+controllerWithExtendedGamepad` / `+controllerWithMicroGamepad`
/// build snapshot controllers whose inputs are writable, so button / axis /
/// d-pad values round-trip, `-capture` copies state, and the physical input
/// profile exposes the same elements by name. Also `GCColor`, the
/// `NSStringFromGCPoint2` C function, and input-name constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "GCController controllers" {
  ignore(@GameController.GCController::controllers().count())
  assert_true(@GameController.GCController::hash() != 0UL)
}

///|
test "snapshot extended gamepad: buttons, triggers, d-pad, thumbstick" {
  let controller = @GameController.GCController::controller_with_extended_gamepad()
  assert_true(controller.is_snapshot())
  assert_false(controller.is_attached_to_device())
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  let a = pad.button_a()
  assert_false(a.is_pressed())
  a.set_value(1.0)
  assert_eq(a.value(), 1.0)
  assert_true(a.is_pressed())
  a.set_value(0.0)
  assert_false(a.is_pressed())

  let rt = pad.right_trigger()
  rt.set_value(0.5)
  assert_eq(rt.value(), 0.5)

  let dpad = pad.dpad()
  dpad.set_value_for_x_axis(1.0, y_axis=-1.0)
  assert_eq(dpad.x_axis().value(), 1.0)
  assert_eq(dpad.y_axis().value(), -1.0)
  assert_true(dpad.right().is_pressed())
  assert_true(dpad.down().is_pressed())
  assert_false(dpad.left().is_pressed())

  let stick = pad.left_thumbstick()
  stick.set_value_for_x_axis(-0.25, y_axis=0.75)
  assert_eq(stick.x_axis().value(), -0.25)
  assert_eq(stick.y_axis().value(), 0.75)

  // The gamepad points back at its controller. That back-reference is weak:
  // `controller` is used again below so Perceus keeps it alive until then.
  let owner = need(pad.controller(), "controller")
  assert_true(owner.is_snapshot())
  assert_true(controller.is_snapshot())
}

///|
test "GCController capture copies the current input state" {
  let controller = @GameController.GCController::controller_with_extended_gamepad()
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  pad.button_x().set_value(1.0)
  pad.right_trigger().set_value(0.25)
  let snap = controller.capture()
  assert_true(snap.is_snapshot())
  let snap_pad = need(snap.extended_gamepad(), "snapshot pad")
  assert_true(snap_pad.button_x().is_pressed())
  assert_eq(snap_pad.right_trigger().value(), 0.25)
  // Later changes to the source do not leak into the capture.
  pad.button_x().set_value(0.0)
  assert_true(snap_pad.button_x().is_pressed())
}

///|
test "physical input profile exposes elements by GCInput name" {
  let controller = @GameController.GCController::controller_with_extended_gamepad()
  let profile = controller.physical_input_profile()
  let name_a = need(@GameController.gc_input_button_a(), "GCInputButtonA")
  let name_a_ns = @Foundation.NSString::of(name_a)
  let buttons = profile.buttons()
  assert_true(buttons.len() >= 4)
  assert_true(buttons.get(name_a_ns) is Some(_))
  let elem = need(profile.object_for_keyed_subscript(name_a_ns), "profile[A]")
  let button : @GameController.GCControllerButtonInput = need(
    @Objc2Runtime.cast(elem.as_nsobject()),
    "cast button",
  )
  button.set_value(1.0)
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  assert_true(pad.button_a().is_pressed())
  assert_true(profile.dpads().len() >= 1)
}

///|
test "snapshot micro gamepad flags round-trip" {
  let controller = @GameController.GCController::controller_with_micro_gamepad()
  assert_true(controller.extended_gamepad() is None)
  let micro = need(controller.micro_gamepad(), "microGamepad")
  micro.set_reports_absolute_dpad_values(true)
  assert_true(micro.reports_absolute_dpad_values())
  micro.set_allows_rotation(true)
  assert_true(micro.allows_rotation())
  let a = micro.button_a()
  a.set_value(1.0)
  assert_true(a.is_pressed())
}

///|
test "GCColor initWithRed:green:blue: round-trip" {
  let color = @GameController.GCColor::alloc().init_with_red(
    1.0,
    green=0.5,
    blue=0.25,
  )
  assert_eq(color.red(), 1.0)
  assert_eq(color.green(), 0.5)
  assert_eq(color.blue(), 0.25)
}

///|
test "NSStringFromGCPoint2 and GCInput name constants" {
  let s = @GameController.ns_string_from_gc_point2((1.5, -2.0))
  assert_eq(s, "{1.5, -2}")
  assert_eq(need(@GameController.gc_input_button_a(), "A"), "Button A")
  assert_eq(
    need(@GameController.gc_input_direction_pad(), "dpad"),
    "Direction Pad",
  )
  assert_eq(
    need(@GameController.gc_product_category_dual_sense(), "DualSense"),
    "DualSense",
  )
  let arcade = need(
    @GameController.gc_input_arcade_button_name(0L, 1L),
    "GCInputArcadeButtonName",
  )
  assert_true(arcade.length() > 0)
}
