///|
test "struct return + struct out-param: ((ret), out) with outs in later lanes" {
  let out = emit(
    parse_header_file("Objc2Tools/testdata/StructPtr.h").unwrap(),
    "sro.generated.m",
  ).unwrap()
  // Method: NSRange return (lanes 0..1) + NSRangePointer out (lanes 2..3).
  inspect(
    out.mbt.contains(
      "pub fn Host::glyph_range_for_character_range_actual_character_range(self : Host, char_range : @Foundation.NSRange) -> (@Foundation.NSRange, @Foundation.NSRange) {",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "(objc2_ret, ({ location: (@Objc2Runtime.lane_i64(2)).reinterpret_as_uint64(), length: (@Objc2Runtime.lane_i64(3)).reinterpret_as_uint64() } : @Foundation.NSRange))",
    ),
    content="true",
  )
  inspect(
    out.c.contains(
      "objc2_set_lane_i64(2, (int64_t)(actual_char_range.location));",
    ),
    content="true",
  )
  // No per-field accessors that would drop the out.
  inspect(
    out.mbt.contains(
      "glyph_range_for_character_range_actual_character_range_f0(",
    ),
    content="false",
  )
  // C function: CGSize return + CFRange out.
  inspect(
    out.mbt.contains("-> (@CoreFoundation.CGSize, @CoreFoundation.CFRange) {"),
    content="true",
  )
  inspect(
    out.c.contains("objc2_set_lane_i64(2, (int64_t)(fit_range.location));"),
    content="true",
  )
}
