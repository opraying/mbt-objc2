///|
/// Input struct arrays with a following count (`testdata/StructPtr.h`).
test "const struct array + count: Array of tuples, count filled from length" {
  let out = emit(
    parse_header_file("Objc2Tools/testdata/StructPtr.h").unwrap(),
    "sa.generated.m",
  ).unwrap()
  // C function: lanes + length in, heap T[n] rebuilt, count passed through.
  inspect(
    out.mbt.contains("points : ArrayView[@CoreFoundation.CGPoint]"),
    content="true",
  )
  inspect(out.mbt.contains("points.length().to_int64()"), content="true")
  inspect(
    out.c.contains(
      "objc2_struct_CGPoint *points __attribute__((cleanup(objc2_free_cleanup)))",
    ),
    content="true",
  )
  inspect(
    out.c.contains("points[points_k].f0 = (double)points_d[points_k * 2 + 0];"),
    content="true",
  )
  inspect(
    out.c.contains("static inline void objc2_free_cleanup"),
    content="true",
  )
  // ObjC method: same shape, count hidden from the public signature.
  inspect(
    out.mbt.contains(
      "pub fn Host::draw_rects_count(self : Host, rects : ArrayView[@CoreFoundation.CGRect]) -> Unit",
    ),
    content="true",
  )
  // Scalar array + count.
  inspect(
    out.mbt.contains("lengths : ArrayView[Double]) -> Unit"),
    content="true",
  )
  inspect(
    out.c.contains("lengths[lengths_k] = (double)lengths_d[lengths_k * 1 + 0];"),
    content="true",
  )
  // `const CGFloat *` without count: optional when nullable, -1 → NULL.
  inspect(out.mbt.contains("components : ArrayView[Double]?)"), content="true")
  inspect(
    out.mbt.contains(
      "if components is Some(_) { objc2_components_arr.length().to_int64() } else { -1L }",
    ),
    content="true",
  )
  inspect(out.c.contains("components_n < 0 ? NULL :"), content="true")
  // Two arrays sharing a count: count stays public, lengths are checked.
  inspect(
    out.mbt.contains(
      "glyphs : ArrayView[Int32], positions : ArrayView[@CoreFoundation.CGPoint], count : UInt64)",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains("if glyphs.length().to_uint64() < count {"),
    content="true",
  )
  inspect(
    out.mbt.contains("if positions.length().to_uint64() < count {"),
    content="true",
  )
  // A non-const output buffer breaks the group: characters stays Bytes.
  inspect(
    out.mbt.contains("characters : Bytes, glyphs : Bytes, count : Int64"),
    content="true",
  )
  // A C array without a count stays untyped.
  inspect(out.mbt.contains("buffer : ArrayView["), content="false")
}
