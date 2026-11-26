///|
test "scalar extern constants and trailing scalar out runs" {
  let out = emit(
    parse_header_file("Objc2Tools/testdata/ScalarOut.h").unwrap(),
    "so.generated.m",
  ).unwrap()
  // `Boolean *` is a truth-value out, not a C string.
  inspect(
    out.mbt.contains(
      "pub fn cf_host_get_addressing(the_host : @Objc2Runtime.CFHost) -> (@Objc2Runtime.CFArray, Bool)",
    ),
    content="true",
  )
  // Two trailing plain scalar pointers: results.
  inspect(
    out.mbt.contains("pub fn eagl_get_version() -> (UInt, UInt)"),
    content="true",
  )
  // Sizes and single pointers stay caller buffers.
  inspect(out.mbt.contains("oldlenp : Bytes"), content="true")
  inspect(out.mbt.contains("takes(x : Bytes)"), content="true")
  // Scalar `extern const` variables read through dlsym at their width.
  inspect(
    out.mbt.contains(
      "pub fn k_some_domain() -> Int32 {\n  @Objc2Runtime.symbol_int(b\"kSomeDomain\", 'i'.to_int()).to_int()",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn k_some_float() -> Double {\n  @Objc2Runtime.symbol_f32(b\"kSomeFloat\")",
    ),
    content="true",
  )
  inspect(out.mbt.contains("pub fn k_some_wide() -> Int64"), content="true")
  inspect(
    out.mbt.contains(
      "pub fn k_some_flag() -> Bool {\n  @Objc2Runtime.symbol_int(b\"kSomeFlag\", 'C'.to_int()) != 0L",
    ),
    content="true",
  )
}
