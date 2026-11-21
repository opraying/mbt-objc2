///|
test "MTLRegion value struct" {
  let r = @Metal.MTLRegion::new_2d(1, 2, 3, 4)
  assert_eq(r.origin, @Metal.MTLOrigin::new(1, 2, 0))
  assert_eq(r.size, @Metal.MTLSize::new(3, 4, 1))
}
