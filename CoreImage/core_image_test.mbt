///|
/// Black-box CoreImage. No objc2 `src/tests`; CIColor, CIVector, solid CIImage
/// cropping, CIFilter pipeline, and CFRetained CGImage rendering via CIContext.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CIColor red" {
  let c = need(
    @CoreImage.CIColor::color_with_red_green_blue(1.0, 0.0, 0.0),
    "CIColor",
  )
  assert_eq(c.red(), 1.0)
  assert_eq(c.green(), 0.0)
  assert_eq(c.blue(), 0.0)
}

///|
test "CIVector count" {
  let v = need(@CoreImage.CIVector::vector_with_x_y(1.0, 2.0), "CIVector")
  assert_eq(v.count(), 2UL)
  assert_eq(v.x(), 1.0)
  assert_eq(v.y(), 2.0)
}

///|
test "CIImage solid color crop, CIFilter pipeline, and CIContext CGImage render" {
  let color = need(
    @CoreImage.CIColor::color_with_red_green_blue_alpha(0.25, 0.5, 0.75, 1.0),
    "CIColor",
  )
  let infinite_img = need(
    @CoreImage.CIImage::image_with_color(color),
    "image_with_color",
  )
  let area = @CoreFoundation.CGRect::new(0.0, 0.0, 32.0, 24.0)
  let cropped = need(
    infinite_img.image_by_cropping_to_rect(area),
    "image_by_cropping_to_rect",
  )
  assert_eq(cropped.extent(), area)

  let invert = need(
    @CoreImage.CIFilter::filter_with_name(@Foundation.NSString::of("CIColorInvert")),
    "CIColorInvert",
  )
  invert.set_input("inputImage", cropped)
  let inverted = need(invert.output_image(), "inverted output_image")
  assert_eq(inverted.extent(), area)

  let blur = need(@CoreImage.CIFilter::named("CIGaussianBlur"), "CIGaussianBlur")
  blur.set_input("inputImage", inverted)
  let radius = need(@Foundation.NSNumber::number_with_double(2.0), "radius")
  blur.set_input("inputRadius", radius)
  let blurred = need(blur.output_image(), "blurred output_image")
  let blurred_cropped = need(
    blurred.image_by_cropping_to_rect(area),
    "blurred_cropped",
  )
  assert_eq(blurred_cropped.extent(), area)

  let ctx = need(@CoreImage.CIContext::context(), "CIContext")
  let cg_img : @Objc2Runtime.CFRetained[@CoreGraphics.CGImage] = need(
    @Objc2Runtime.CFRetained::adopt(
      ctx.create_cg_image_from_rect(blurred_cropped, area),
    ),
    "CFRetained CGImage",
  )
  assert_false(cg_img.is_released())
  let roundtrip_ci = need(
    @CoreImage.CIImage::image_with_cg_image(cg_img.raw()),
    "image_with_cg_image",
  )
  assert_eq(roundtrip_ci.extent(), area)
  cg_img.release_now()
  assert_true(cg_img.is_released())

  // ci.mbt helper: same render, adopted for us.
  let half = @CoreFoundation.CGRect::new(0.0, 0.0, 16.0, 12.0)
  let cg_half = need(
    ctx.create_cg_image_retained(blurred_cropped, half),
    "create_cg_image_retained",
  )
  let half_ci = need(
    @CoreImage.CIImage::image_with_cg_image(cg_half.raw()),
    "half image_with_cg_image",
  )
  assert_eq(half_ci.extent(), half)
  cg_half.release_now()
}
