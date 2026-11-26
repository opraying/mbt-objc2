///|
test "subclasses inherit instancetype -init… and factories, typed as the subclass" {
  let out = emit(
    parse_header_file("Objc2Tools/testdata/InheritInit.h").unwrap(),
    "ii.generated.m",
  ).unwrap()
  inspect(
    out.mbt.contains(
      "pub fn Sectioned::init_with_identifier(self : Sectioned, identifier : NSString) -> Sectioned",
    ),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn Sectioned::item_named(name : NSString) -> Sectioned?",
    ),
    content="true",
  )
  // Not init family.
  inspect(out.mbt.contains("Sectioned::initial_value_like"), content="false")
  // Marked unavailable on the subclass.
  inspect(out.mbt.contains("Locked::init_with_identifier"), content="false")
}
