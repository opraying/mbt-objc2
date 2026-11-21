///|
/// Handwritten NSError constructors (objc2 `error.rs`).

///|
/// `errorWithDomain:code:userInfo:` with an empty `userInfo`.
pub fn NSError::new(code : Int64, domain : NSString) -> NSError? {
  NSError::error_with_domain_code_user_info(domain, code, None)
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
  match self.domain() {
    Some(d) => NSString::from_object(d.as_object()).to_str()
    None => ""
  }
}

///|
/// `localizedDescription` as a MoonBit `String` (empty when nil).
pub fn NSError::localized_description_str(self : NSError) -> String {
  match self.localized_description() {
    Some(s) => s.to_str()
    None => ""
  }
}
