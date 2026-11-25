///|
/// - **Overlay**: builder-values
///
/// Handwritten NSError constructors (objc2 `error.rs`).

///|
/// `errorWithDomain:code:userInfo:` with an empty `userInfo`.
pub fn[S : ToNSString] NSError::new(code : Int64, domain : S) -> NSError {
  NSError::error_with_domain(domain, code=code)
}

///|
/// Convert a `@Objc2Runtime.NSError` (from generated `Result[T, @Objc2Runtime.NSError]`)
/// into the full `@Foundation.NSError` class wrapper.
pub fn NSError::from_runtime(err : @Objc2Runtime.NSError) -> NSError {
  NSError::from_object(err.as_object())
}

///|
/// Error domain as a MoonBit `String` (empty when nil).
pub fn NSError::domain_str(self : NSError) -> String {
  self.domain()
}

///|
/// `localizedDescription` as a MoonBit `String` (empty when nil).
pub fn NSError::localized_description_str(self : NSError) -> String {
  self.localized_description()
}