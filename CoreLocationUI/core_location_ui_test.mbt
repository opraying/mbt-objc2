///|
/// Black-box CoreLocationUI. No objc2 `src/tests` (lib.rs only). The only
/// class is `CLLocationButton` (a `UIControl`): absent on macOS, live on the
/// iOS Simulator. Creating and styling the button is offline and does not
/// request location authorization (only a user tap does).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CoreLocationUI reexports Class" {
  let _cls : @CoreLocationUI.Class = @Objc2Runtime.class_get(b"NSObject")
}

///|
test "CLLocationButton icon / label / font / corner radius round-trip" {
  // macOS (non-Catalyst) has no CoreLocationUI classes.
  if @CoreLocationUI.CLLocationButton::static_class() is None {
    return
  }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let button = need(
    @CoreLocationUI.CLLocationButton::new_on_main(mtm),
    "CLLocationButton",
  )
  button.set_icon(@CoreLocationUI.CLLocationButtonIconArrowOutline)
  assert_eq(button.icon(), @CoreLocationUI.CLLocationButtonIconArrowOutline)
  button.set_label(@CoreLocationUI.CLLocationButtonLabelShareMyCurrentLocation)
  assert_eq(
    button.label(),
    @CoreLocationUI.CLLocationButtonLabelShareMyCurrentLocation,
  )
  button.set_font_size(21.0)
  assert_eq(button.font_size(), 21.0)
  button.set_corner_radius(6.5)
  assert_eq(button.corner_radius(), 6.5)
  // UIControl upcast keeps the same object.
  let control = button.as_uicontrol()
  control.set_enabled(false)
  assert_false(control.is_enabled())
  assert_true(core_location_ui_version() > 0.0)
}

///|
fn core_location_ui_version() -> Double {
  @CoreLocationUI.core_location_ui_version_number()
}

///|
test "CLLocationButton enum constants match CLLocationButton.h" {
  assert_eq(@CoreLocationUI.CLLocationButtonIconNone, 0L)
  assert_eq(@CoreLocationUI.CLLocationButtonIconArrowFilled, 1L)
  assert_eq(@CoreLocationUI.CLLocationButtonIconArrowOutline, 2L)
  assert_eq(@CoreLocationUI.CLLocationButtonLabelNone, 0L)
  assert_eq(@CoreLocationUI.CLLocationButtonLabelCurrentLocation, 1L)
  assert_eq(@CoreLocationUI.CLLocationButtonLabelSendMyCurrentLocation, 3L)
  assert_eq(@CoreLocationUI.CLLocationButtonLabelShareMyCurrentLocation, 5L)
}