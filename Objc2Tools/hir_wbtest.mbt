///|
test "HeaderIr hir roundtrip Tiny.h" {
  let ir = parse_header_file("Objc2Tools/testdata/Tiny.h").unwrap()
  let bytes = ir.to_hir_bytes()
  let ir2 = HeaderIr::from_hir_bytes(bytes).unwrap()
  inspect(ir2.classes.length(), content="2")
  inspect(ir2 == ir, content="true")
}
