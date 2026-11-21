///|
/// Convenience class lookup for `XCUIElement` (the generated bindings
/// also expose `XCUIElement::static_class`).
pub fn xcui_element_class() -> Class? {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"XCUIElement"))
}
