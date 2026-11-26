///|
test "CLLocationCoordinate2D validity" {
  let c = @CoreLocation.CLLocationCoordinate2D::new(35.0, 139.0)
  assert_true(c.is_valid())
  assert_false(@CoreLocation.CLLocationCoordinate2D::new(91.0, 0.0).is_valid())
  assert_false(
    @CoreLocation.CLLocationCoordinate2D::new(0.0, 0.0 / 0.0).is_valid(),
  )
}
