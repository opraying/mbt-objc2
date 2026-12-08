///|
/// Black-box CompositorServices. No objc2 `src/tests`. Every entry point
/// needs a `cp_layer_renderer_t` handed out by a visionOS / macOS immersive
/// space; there is no constructor, and on macOS `cp_time_to_cf_time_interval`
/// is an inert stub (always 0). Only constants and the error domain are
/// honestly testable here, so the package stays `smoke`.
// port-status: smoke

///|
test "CompositorServices enum constants match the SDK headers" {
  assert_eq(@CompositorServices.cp_axis_direction_convention_right_up_back, 0)
  assert_eq(
    @CompositorServices.cp_axis_direction_convention_right_up_forward, 1,
  )
  assert_eq(@CompositorServices.cp_axis_direction_convention_right_down_back, 2)
  assert_eq(
    @CompositorServices.cp_axis_direction_convention_right_down_forward, 3,
  )
  assert_eq(@CompositorServices.cp_layer_renderer_state_paused, 1U)
  assert_eq(@CompositorServices.cp_layer_renderer_state_running, 2U)
  assert_eq(@CompositorServices.cp_layer_renderer_state_invalidated, 3U)
  assert_eq(@CompositorServices.cp_layer_renderer_layout_dedicated, 0U)
  assert_eq(@CompositorServices.cp_layer_renderer_layout_shared, 1U)
  assert_eq(@CompositorServices.cp_layer_renderer_layout_layered, 2U)
  assert_eq(@CompositorServices.cp_drawable_state_available, 0U)
  assert_eq(@CompositorServices.cp_drawable_state_rendering, 1U)
  assert_eq(@CompositorServices.cp_drawable_state_presenting, 2U)
  assert_eq(@CompositorServices.cp_drawable_target_built_in, 0U)
  assert_eq(@CompositorServices.cp_drawable_target_capture, 1U)
}

///|
test "cp_layer_renderer_configuration_error_domain" {
  match @CompositorServices.cp_layer_renderer_configuration_error_domain() {
    Some(cf) =>
      assert_eq(
        @Objc2Runtime.cfstring_to_string(cf.as_cftype()),
        "com.apple.compositor.layer_configuration",
      )
    // Platforms without the framework (iOS) resolve no symbol.
    None => ()
  }
}

///|
test "CompositorServices availability twins and CpDrawable handle wrapper" {
  ignore(@CompositorServices.cp_drawable_get_state_available())
  ignore(@CompositorServices.cp_drawable_get_target_available())
  let p1 = @CompositorServices.CpDrawable::from_ptr(@Objc2Runtime.Ptr::null())
  let p2 = @CompositorServices.CpDrawable::from_ptr(@Objc2Runtime.Ptr::null())
  assert_true(p1 == p2)
  assert_true(p1.as_ptr().is_null())
}
