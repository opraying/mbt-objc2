///|
test "CATransform3D identity" {
  assert_eq(@QuartzCore.CATransform3D::identity().m44, 1.0)
  assert_eq(@QuartzCore.CATransform3D::identity().m12, 0.0)
}
