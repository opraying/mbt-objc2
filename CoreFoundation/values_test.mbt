///|
test "CG geometry value structs" {
  let r = @CoreFoundation.CGRect::new(1.0, 2.0, 3.0, 4.0)
  assert_eq(r, {
    origin: { x: 1.0, y: 2.0, },
    size: { width: 3.0, height: 4.0, },
  })
  assert_eq(r.max_x(), 4.0)
  assert_eq(@CoreFoundation.CGRect::zero().size, @CoreFoundation.CGSize::zero())
  assert_eq(@CoreFoundation.CGAffineTransform::identity().d, 1.0)
  assert_eq(@CoreFoundation.CFRange::new(2, 3).length, 3L)
  inspect(
    r,
    content="CGRect { origin: CGPoint { x: 1, y: 2 }, size: CGSize { width: 3, height: 4 } }",
  )
}
