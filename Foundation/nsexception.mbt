///|
/// Handwritten NSException constructors (objc2 `exception.rs`).
/// Class method; no `userInfo`.

///|
/// New exception named `name` with `reason` and no user info (`exceptionWithName:reason:userInfo:`). The exception is only created, not raised.
pub fn[N : ToNSString, S : ToNSString] NSException::new(
  name : N,
  reason : S,
) -> NSException? {
  NSException::exception_with_name_reason_user_info(
    name,
    Some(reason.to_nsstring()),
    None,
  )
}
