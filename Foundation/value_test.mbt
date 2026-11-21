// NSValue, ranges, and geometry.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "value: basic" {
  let val = port_value(b"\x0d\x00\x00\x00", "I")
  assert_eq(val.obj_c_type(), b"I")
  let out = Bytes::make(4, b'\xff')
  val.get_value(out)
  assert_eq(out, b"\x0d\x00\x00\x00")
}

///|
test "value: test_equality" {
  let val1 = port_value(b"\x7b\x00\x00\x00", "I")
  let val2 = port_value(b"\x7b\x00\x00\x00", "I")
  let val3 = port_value(b"\xc8\x01\x00\x00", "I")
  assert_true(val1.is_equal_to_value(val1))
  assert_true(val1.is_equal_to_value(val2))
  assert_false(val1.is_equal_to_value(val3))
}

///|
test "value: test_equality_across_types" {
  let val1 = port_value(b"\x7b\x00\x00\x00", "i")
  let val2 = port_value(b"\x7b\x00\x00\x00", "I")
  assert_false(val1.is_equal_to_value(val2))
}

///|
test "value: store_str and store_cstr" {
  let s = b"abc"
  let val = need(@Foundation.NSValue::value_with_pointer(s), "pointer")
  assert_eq(val.obj_c_type(), b"^v")
  assert_eq(@Objc2Runtime.ptr_read_bytes(val.pointer_value(), 3), s)
  let c = b"test123\x00"
  let cval = need(@Foundation.NSValue::value_with_pointer(c), "cstr")
  assert_eq(@Objc2Runtime.ptr_read_bytes(cval.pointer_value(), 8), c)
}

// ----------------------------------------------------------------- data.rs

///|
test "geometry: test_partial_eq" {
  let eps = 2.220446049250313e-16
  let min_pos = 2.2250738585072014e-308
  let inf = 1.0 / 0.0
  let nan = 0.0 / 0.0
  let cases : Array[(Double, Double)] = [
    (0.0, 0.0),
    (-0.0, -0.0),
    (0.0, -0.0),
    (1.0, 1.0 + eps),
    (0.0, min_pos),
    (0.0, eps),
    (1.0, 1.0),
    (1.0, -1.0),
    (inf, inf),
    (inf, -inf),
    (-inf, -inf),
    (nan, 0.0),
    (nan, 1.0),
    (nan, nan),
    (nan, -nan),
    (-nan, -nan),
    (nan, inf),
  ]
  for case in cases {
    let (a, b) = case
    // MoonBit Double == is IEEE (NaN != NaN, 0.0 == -0.0), like Rust PartialEq.
    let expected = a == a && b == b
    let p = @Foundation.CGPoint::new(a, b)
    assert_eq(@Foundation.ns_equal_points(p, p), expected)
    if a >= 0.0 && b >= 0.0 {
      let s = @Foundation.CGSize::new(a, b)
      assert_eq(@Foundation.ns_equal_sizes(s, s), expected)
      let r = @Foundation.CGRect::new(a, b, a, b)
      assert_eq(@Foundation.ns_equal_rects(r, r), expected)
    }
  }
  // Inequal coordinates are inequal.
  assert_false(
    @Foundation.ns_equal_points(
      @Foundation.CGPoint::new(1.0, 2.0),
      @Foundation.CGPoint::new(1.0, 2.5),
    ),
  )
}

///|
test "NSRange contains and NSValue" {
  let r = @Foundation.NSRange::new(10UL, 10UL)
  assert_false(r.is_empty())
  assert_false(r.contains(9UL))
  assert_true(r.contains(10UL))
  assert_true(r.contains(19UL))
  assert_false(r.contains(20UL))
  assert_eq(r.end(), 20UL)
  let v = need(@Foundation.NSValue::from_range(r), "range")
  let got = v.range()
  assert_eq(got.location, 10UL)
  assert_eq(got.length, 10UL)
}

///|
test "NSPoint is CGPoint" {
  let p = @Foundation.CGPoint::new(1.0, 2.0)
  assert_true(p.x == 1.0)
  assert_true(p.y == 2.0)
  ignore(@Foundation.NS_RECT_EDGE_MIN_X)
}

///|
test "NSValue geometry and checked getters" {
  let p = @Foundation.CGPoint::new(10.5, -20.25)
  let vp = need(@Foundation.NSValue::from_point(p), "from_point")
  let gp = need(vp.get_point(), "get_point")
  assert_eq(gp.x, 10.5)
  assert_eq(gp.y, -20.25)
  assert_true(vp.get_size() is None)
  assert_true(vp.get_rect() is None)
  assert_true(vp.get_range() is None)

  let sz = @Foundation.CGSize::new(300.0, 200.0)
  let vs = need(@Foundation.NSValue::from_size(sz), "from_size")
  let gs = need(vs.get_size(), "get_size")
  assert_eq(gs.width, 300.0)
  assert_eq(gs.height, 200.0)
  assert_true(vs.get_point() is None)

  let rect = @Foundation.CGRect::new(1.0, 2.0, 3.0, 4.0)
  let vr = need(@Foundation.NSValue::from_rect(rect), "from_rect")
  let gr = need(vr.get_rect(), "get_rect")
  assert_eq(gr.origin.x, 1.0)
  assert_eq(gr.origin.y, 2.0)
  assert_eq(gr.size.width, 3.0)
  assert_eq(gr.size.height, 4.0)
  assert_true(vr.get_range() is None)

  let rng = @Foundation.NSRange::new(5UL, 12UL)
  let v_rng = need(@Foundation.NSValue::from_range(rng), "from_range")
  let g_rng = need(v_rng.get_range(), "get_range")
  assert_eq(g_rng.location, 5UL)
  assert_eq(g_rng.length, 12UL)
  assert_true(v_rng.get_point() is None)
  assert_true(v_rng.get_size() is None)
  assert_true(v_rng.get_rect() is None)
}