///|
/// Generate is empty (`located-outside-sdk`). Class lookup is the
/// public cover until XCTest headers emit.
pub fn xctest_case_class() -> Class? {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"XCTestCase"))
}
