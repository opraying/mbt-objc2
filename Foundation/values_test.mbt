///|
test "NSRange and NSEdgeInsets value structs" {
  let r = @Foundation.NSRange::new(2, 3)
  assert_eq(r.end(), 5UL)
  assert_true(r.contains(4UL))
  assert_false(r.contains(5UL))
  assert_eq(@Foundation.NSEdgeInsets::new(1.0, 2.0, 3.0, 4.0).right, 4.0)
}
