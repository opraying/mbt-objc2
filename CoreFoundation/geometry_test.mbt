// Geometry.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "geometry: test_cgsize_new" {
  let neg_zero = -0.0
  let cases = [
    (1.0, 1.0),
    (0.0, neg_zero),
    (neg_zero, 0.0),
    (neg_zero, neg_zero),
    (-1.0, -1.0),
    (-1.0, 1.0),
    (1.0, -1.0),
  ]
  for c in cases {
    let (w, h) = c
    let s = @CoreFoundation.CGSize::new(w, h)
    assert_true(s.width == w)
    assert_true(s.height == h)
    // Sign of zero is preserved (no normalisation in the constructor).
    assert_true(1.0 / s.width == 1.0 / w)
    assert_true(1.0 / s.height == 1.0 / h)
  }
}

// ------------------------------------------------------------ number.rs

///|
test "CGPoint CGSize CGRect" {
  let p = @CoreFoundation.CGPoint::new(10.0, -2.3)
  assert_true(p.x == 10.0)
  assert_true(p.y == -2.3)
  let z = @CoreFoundation.CGPoint::zero()
  assert_true(z.x == 0.0)
  let r = @CoreFoundation.CGRect::new(1.0, 2.0, 3.0, 4.0)
  assert_true(r.origin.x == 1.0)
  assert_true(r.size.width == 3.0)
}
