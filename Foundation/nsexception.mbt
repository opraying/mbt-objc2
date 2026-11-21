///|
/// Handwritten NSException constructors (objc2 `exception.rs`).
/// Class method; no `userInfo`.

///|
pub fn NSException::new(name : NSString, reason : NSString) -> NSException? {
  NSException::exception_with_name_reason_user_info(
    name,
    Some(reason),
    None,
  )
}
