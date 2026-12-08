///|
test "ir_cache_path is stable for same inputs" {
  let a = ir_cache_path(
    "Foundation/Foundation.h", "#import <Foundation/Foundation.h>\n", "/SDKs/MacOSX27.2.sdk",
    "arm64-apple-macos11.0", false, "-DFOO=1",
  )
  let b = ir_cache_path(
    "Foundation/Foundation.h", "#import <Foundation/Foundation.h>\n", "/SDKs/MacOSX27.2.sdk",
    "arm64-apple-macos11.0", false, "-DFOO=1",
  )
  inspect(a == b, content="true")
  inspect(a.has_prefix("_cache/clang-ir/vhir31/"), content="true")
  inspect(a.has_suffix(".hir"), content="true")
}

///|
test "ir_cache_path changes with flags / triple / schema inputs" {
  let base = ir_cache_path("h", "s", "/SDKs/MacOSX.sdk", "t1", false, "")
  let flags = ir_cache_path("h", "s", "/SDKs/MacOSX.sdk", "t1", false, "-DX")
  let trip = ir_cache_path("h", "s", "/SDKs/MacOSX.sdk", "t2", false, "")
  let cat = ir_cache_path("h", "s", "/SDKs/MacOSX.sdk", "t1", true, "")
  let fw = ir_cache_path(
    "h",
    "s",
    "/SDKs/MacOSX.sdk",
    "t1",
    false,
    "",
    target_fw="WebKit",
  )
  inspect(base != flags, content="true")
  inspect(base != trip, content="true")
  inspect(base != cat, content="true")
  inspect(base != fw, content="true")
}

///|
test "parse_header Tiny.h round-trips through cache" {
  ir_cache_reset_stats()
  // Warm (miss or hit if a prior run filled `_cache/`).
  let ir1 = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  inspect(ir1.classes.length(), content="2")
  let (h1, m1) = ir_cache_stats()
  inspect(h1 + m1 >= 1, content="true")
  // Second parse must hit the disk cache.
  ir_cache_reset_stats()
  let ir2 = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  inspect(ir2.classes.length(), content="2")
  let (h2, m2) = ir_cache_stats()
  inspect(h2 >= 1, content="true")
  inspect(m2, content="0")
}
