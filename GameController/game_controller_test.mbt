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
  match @GameController.GCController::controllers() {
    None => abort("GCController.controllers")
    Some(arr) => ignore(arr.count())
  }
  assert_true(@GameController.GCController::hash() != 0UL)
}

///|
test "snapshot extended gamepad: buttons, triggers, d-pad, thumbstick" {
  let controller = need(
    @GameController.GCController::controller_with_extended_gamepad(),
    "controllerWithExtendedGamepad",
  )
  assert_true(controller.is_snapshot())
  assert_false(controller.is_attached_to_device())
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  let a = need(pad.button_a(), "buttonA")
  assert_false(a.is_pressed())
  a.set_value(1.0)
  assert_eq(a.value(), 1.0)
  assert_true(a.is_pressed())
  a.set_value(0.0)
  assert_false(a.is_pressed())

  let rt = need(pad.right_trigger(), "rightTrigger")
  rt.set_value(0.5)
  assert_eq(rt.value(), 0.5)

  let dpad = need(pad.dpad(), "dpad")
  dpad.set_value_for_x_axis(1.0, y_axis=-1.0)
  assert_eq(need(dpad.x_axis(), "xAxis").value(), 1.0)
  assert_eq(need(dpad.y_axis(), "yAxis").value(), -1.0)
  assert_true(need(dpad.right(), "right").is_pressed())
  assert_true(need(dpad.down(), "down").is_pressed())
  assert_false(need(dpad.left(), "left").is_pressed())

  let stick = need(pad.left_thumbstick(), "leftThumbstick")
  stick.set_value_for_x_axis(-0.25, y_axis=0.75)
  assert_eq(need(stick.x_axis(), "stick x").value(), -0.25)
  assert_eq(need(stick.y_axis(), "stick y").value(), 0.75)

  // The gamepad points back at its controller.
  let owner = need(pad.controller(), "controller")
  assert_true(owner.is_snapshot())
}

///|
test "GCController capture copies the current input state" {
  let controller = need(
    @GameController.GCController::controller_with_extended_gamepad(),
    "controllerWithExtendedGamepad",
  )
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  need(pad.button_x(), "buttonX").set_value(1.0)
  need(pad.right_trigger(), "rightTrigger").set_value(0.25)
  let snap = need(controller.capture(), "capture")
  assert_true(snap.is_snapshot())
  let snap_pad = need(snap.extended_gamepad(), "snapshot pad")
  assert_true(need(snap_pad.button_x(), "snap buttonX").is_pressed())
  assert_eq(need(snap_pad.right_trigger(), "snap trigger").value(), 0.25)
  // Later changes to the source do not leak into the capture.
  need(pad.button_x(), "buttonX").set_value(0.0)
  assert_true(need(snap_pad.button_x(), "snap buttonX").is_pressed())
}

///|
test "physical input profile exposes elements by GCInput name" {
  let controller = need(
    @GameController.GCController::controller_with_extended_gamepad(),
    "controllerWithExtendedGamepad",
  )
  let profile = need(controller.physical_input_profile(), "physicalInputProfile")
  let name_a = need(@GameController.gc_input_button_a(), "GCInputButtonA")
  let buttons = need(profile.buttons(), "buttons")
  assert_true(buttons.len() >= 4)
  assert_true(buttons.get(name_a) is Some(_))
  let elem = need(profile.object_for_keyed_subscript(name_a), "profile[A]")
  let button : @GameController.GCControllerButtonInput = need(
    @Objc2Runtime.cast(elem.as_nsobject()),
    "cast button",
  )
  button.set_value(1.0)
  let pad = need(controller.extended_gamepad(), "extendedGamepad")
  assert_true(need(pad.button_a(), "buttonA").is_pressed())
  assert_true(need(profile.dpads(), "dpads").len() >= 1)
}

///|
test "snapshot micro gamepad flags round-trip" {
  let controller = need(
    @GameController.GCController::controller_with_micro_gamepad(),
    "controllerWithMicroGamepad",
  )
  assert_true(controller.extended_gamepad() is None)
  let micro = need(controller.micro_gamepad(), "microGamepad")
  micro.set_reports_absolute_dpad_values(true)
  assert_true(micro.reports_absolute_dpad_values())
  micro.set_allows_rotation(true)
  assert_true(micro.allows_rotation())
  let a = need(micro.button_a(), "buttonA")
  a.set_value(1.0)
  assert_true(a.is_pressed())
}

///|
test "GCColor initWithRed:green:blue: round-trip" {
  let color = need(
    need(@GameController.GCColor::alloc(), "alloc").init_with_red(
      1.0,
      green=0.5,
      blue=0.25,
    ),
    "GCColor",
  )
  assert_eq(color.red(), 1.0)
  assert_eq(color.green(), 0.5)
  assert_eq(color.blue(), 0.25)
}

///|
test "NSStringFromGCPoint2 and GCInput name constants" {
  let s = need(
    @GameController.ns_string_from_gc_point2((1.5, -2.0)),
    "NSStringFromGCPoint2",
  )
  assert_eq(s.to_str(), "{1.5, -2}")
  assert_eq(need(@GameController.gc_input_button_a(), "A").to_str(), "Button A")
  assert_eq(need(@GameController.gc_input_direction_pad(), "dpad").to_str(), "Direction Pad")
  assert_eq(
    need(@GameController.gc_product_category_dual_sense(), "DualSense").to_str(),
    "DualSense",
  )
  let arcade = need(
    @GameController.gc_input_arcade_button_name(0L, 1L),
    "GCInputArcadeButtonName",
  )
  assert_true(arcade.to_str().length() > 0)
}