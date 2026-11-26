///|
test "CATransform3D identity" {
  assert_eq(@QuartzCore.CATransform3D::identity().m44, 1.0)
  assert_eq(@QuartzCore.CATransform3D::identity().m12, 0.0)
}

///|
test "OC-10: CAFrameRateRange value struct" {
  let r = @QuartzCore.CAFrameRateRange::new(30.0, 120.0, 60.0)
  assert_eq(r.to_tuple(), (30.0, 120.0, 60.0))
  assert_eq(@QuartzCore.CAFrameRateRange::from_tuple((30.0, 120.0, 60.0)), r)
  assert_true(r.to_string().contains("CAFrameRateRange"))
  let anim = @QuartzCore.CAAnimation::new()
  anim.set_preferred_frame_rate_range(r.to_tuple())
  assert_eq(
    @QuartzCore.CAFrameRateRange::from_tuple(anim.preferred_frame_rate_range()),
    r,
  )
  let _ : (@QuartzCore.CADisplayLink, @QuartzCore.CAFrameRateRange) -> Unit = fn(
    dl,
    range,
  ) {
    dl.set_preferred_frame_rate_range_struct(range)
  }
}
