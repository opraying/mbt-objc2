///|
/// Black-box MetalFX. No objc2 `src/tests`. Spatial / temporal scaler
/// descriptors round-trip (including float `f` scales), and real scalers are
/// built on the system Metal device when `supportsDevice:` says so; their
/// `MTLFXSpatialScalerBase` / `MTLFXTemporalScalerBase` properties must
/// reflect the descriptor. No GPU work is encoded. The iOS Simulator has no
/// MetalFX classes, so the tests skip there.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn system_ns_device() -> @Foundation.NSObject {
  let dev = need(@Metal.mtl_create_system_default_device(), "no Metal device")
  @Foundation.NSObject::from_object(dev.as_object())
}

///|
/// MetalFX classes are absent in the iOS Simulator runtime.
fn metalfx_present() -> Bool {
  @MetalFX.MTLFXSpatialScalerDescriptor::static_class() is Some(_)
}

///|
fn spatial_desc() -> @MetalFX.MTLFXSpatialScalerDescriptor {
  let desc = @MetalFX.MTLFXSpatialScalerDescriptor::new()
  desc.set_input_width(64UL)
  desc.set_input_height(32UL)
  desc.set_output_width(128UL)
  desc.set_output_height(64UL)
  desc.set_color_texture_format(@Metal.MTLPixelFormatBGRA8Unorm)
  desc.set_output_texture_format(@Metal.MTLPixelFormatBGRA8Unorm)
  desc.set_color_processing_mode(
    @MetalFX.MTLFXSpatialScalerColorProcessingModePerceptual,
  )
  desc
}

///|
test "MTLFXSpatialScalerDescriptor size round-trip" {
  guard metalfx_present() else { return }
  let desc = spatial_desc()
  assert_eq(desc.input_width(), 64UL)
  assert_eq(desc.input_height(), 32UL)
  assert_eq(desc.output_width(), 128UL)
  assert_eq(desc.output_height(), 64UL)
  assert_eq(desc.color_texture_format(), @Metal.MTLPixelFormatBGRA8Unorm)
  assert_eq(desc.output_texture_format(), @Metal.MTLPixelFormatBGRA8Unorm)
  desc.set_color_processing_mode(
    @MetalFX.MTLFXSpatialScalerColorProcessingModeHDR,
  )
  assert_eq(
    desc.color_processing_mode(),
    @MetalFX.MTLFXSpatialScalerColorProcessingModeHDR,
  )
  assert_eq(@MetalFX.MTLFXSpatialScalerColorProcessingModeLinear, 1L)
}

///|
test "MTLFXSpatialScaler built from the descriptor mirrors it" {
  guard metalfx_present() else { return }
  let device = system_ns_device()
  guard @MetalFX.MTLFXSpatialScalerDescriptor::supports_device(
    @Metal.MTLDevice::from_object(device.as_object()),
  ) else {
    return
  }
  let scaler_obj = need(
    spatial_desc().new_spatial_scaler_with_device(
      @Metal.MTLDevice::from_object(device.as_object()),
    ),
    "newSpatialScalerWithDevice:",
  )
  let scaler = @MetalFX.MTLFXSpatialScalerBase::from_object(
    scaler_obj.as_object(),
  )
  assert_eq(scaler.input_width(), 64UL)
  assert_eq(scaler.input_height(), 32UL)
  assert_eq(scaler.output_width(), 128UL)
  assert_eq(scaler.output_height(), 64UL)
  assert_eq(scaler.color_texture_format(), @Metal.MTLPixelFormatBGRA8Unorm)
  assert_eq(
    scaler.color_processing_mode(),
    @MetalFX.MTLFXSpatialScalerColorProcessingModePerceptual,
  )
  assert_true(!scaler.color_texture_usage().is_empty())
  scaler.set_input_content_width(48UL)
  scaler.set_input_content_height(24UL)
  assert_eq(scaler.input_content_width(), 48UL)
  assert_eq(scaler.input_content_height(), 24UL)
  assert_true(scaler.color_texture() is None)
}

///|
test "MTLFXTemporalScalerDescriptor round-trip and temporal scaler" {
  guard metalfx_present() else { return }
  let desc = @MetalFX.MTLFXTemporalScalerDescriptor::new()
  desc.set_input_width(64UL)
  desc.set_input_height(64UL)
  desc.set_output_width(128UL)
  desc.set_output_height(128UL)
  desc.set_color_texture_format(@Metal.MTLPixelFormatRGBA16Float)
  desc.set_depth_texture_format(@Metal.MTLPixelFormatDepth32Float)
  desc.set_motion_texture_format(@Metal.MTLPixelFormatRG16Float)
  desc.set_output_texture_format(@Metal.MTLPixelFormatRGBA16Float)
  desc.set_auto_exposure_enabled(true)
  desc.set_input_content_properties_enabled(true)
  desc.set_input_content_min_scale(1.0)
  desc.set_input_content_max_scale(2.5)
  assert_eq(desc.depth_texture_format(), @Metal.MTLPixelFormatDepth32Float)
  assert_eq(desc.motion_texture_format(), @Metal.MTLPixelFormatRG16Float)
  assert_true(desc.is_auto_exposure_enabled())
  assert_true(desc.is_input_content_properties_enabled())
  assert_eq(desc.input_content_min_scale(), 1.0)
  assert_eq(desc.input_content_max_scale(), 2.5)

  let device = system_ns_device()
  guard @MetalFX.MTLFXTemporalScalerDescriptor::supports_device(
    @Metal.MTLDevice::from_object(device.as_object()),
  ) else {
    return
  }
  let lo = @MetalFX.MTLFXTemporalScalerDescriptor::supported_input_content_min_scale_for_device(
    @Metal.MTLDevice::from_object(device.as_object()),
  )
  let hi = @MetalFX.MTLFXTemporalScalerDescriptor::supported_input_content_max_scale_for_device(
    @Metal.MTLDevice::from_object(device.as_object()),
  )
  assert_true(lo >= 1.0 && hi >= lo)
  desc.set_input_content_properties_enabled(false)
  let scaler = @MetalFX.MTLFXTemporalScalerBase::from_object(
    need(
      desc.new_temporal_scaler_with_device(
        @Metal.MTLDevice::from_object(device.as_object()),
      ),
      "newTemporalScalerWithDevice:",
    ).as_object(),
  )
  assert_eq(scaler.color_texture_format(), @Metal.MTLPixelFormatRGBA16Float)
  assert_eq(scaler.depth_texture_format(), @Metal.MTLPixelFormatDepth32Float)
  scaler.set_jitter_offset_x(0.25)
  scaler.set_jitter_offset_y(-0.5)
  scaler.set_pre_exposure(1.5)
  scaler.set_motion_vector_scale_x(64.0)
  assert_eq(scaler.jitter_offset_x(), 0.25)
  assert_eq(scaler.jitter_offset_y(), -0.5)
  assert_eq(scaler.pre_exposure(), 1.5)
  assert_eq(scaler.motion_vector_scale_x(), 64.0)
  scaler.set_reset(true)
  assert_true(scaler.reset())
  scaler.set_depth_reversed(true)
  assert_true(scaler.is_depth_reversed())
}
