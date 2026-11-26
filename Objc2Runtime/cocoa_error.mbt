///|
/// The `CocoaError` inside an untyped `Error` (an `async () -> X`
/// closure, `@async.Task::wait`, a task group). Generated companions and
/// `AsyncBox::wait_*` already raise `CocoaError` directly.
pub fn CocoaError::from_error(e : Error) -> CocoaError? {
  match e {
    Failed(x) => Some(Failed(x))
    Thrown(x) => Some(Thrown(x))
    _ => None
  }
}

///|
#borrow(o)
extern "C" fn objc2_object_as_nserror(o : Object) -> NSError = "objc2_clone_gc_handle"

///|
#borrow(err)
extern "C" fn objc2_stash_out_wrapped(idx : Int32, err : NSError) = "objc2_stash_out_wrapped"

///|
#borrow(exc)
extern "C" fn objc2_stash_out_exception_error(idx : Int32, exc : Exception) = "objc2_stash_out_exception_error"

///|
/// The error a typed Block closure with an `NSError **` parameter raised:
/// parked in out-id slot 3 for the generated invoke, which stores it
/// (autoreleased) through the pointer and returns nil / NO / 0. A
/// `Thrown` exception becomes an `NSError` (domain = exception name,
/// description = reason).
pub fn block_error_out(e : CocoaError) -> Unit {
  match e {
    Failed(err) => objc2_stash_out_wrapped(3, err)
    Thrown(exc) => objc2_stash_out_exception_error(3, exc)
  }
}

///|
/// The `NSError *` argument of a completion Block as `Failed(err)`;
/// `None` (no error) stays `None`. Typed Block closures use it for their
/// `NSError *` parameters.
pub fn CocoaError::from_object(err : Object?) -> CocoaError? {
  match err {
    None => None
    Some(o) => Some(Failed(objc2_object_as_nserror(o)))
  }
}

///|
/// `true` when `self` represents cancellation (`NSCocoaErrorDomain` /
/// `NSUserCancelledError` 3072, `NSURLErrorDomain` / `NSURLErrorCancelled`
/// -999, or `NSPOSIXErrorDomain` / `ECANCELED` 89).
pub fn CocoaError::is_cancelled(self : CocoaError) -> Bool {
  match self {
    Failed(_) => {
      let d = self.domain()
      let c = self.code()
      (d == "NSCocoaErrorDomain" && c == 3072L) ||
      (d == "NSURLErrorDomain" && c == -999L) ||
      (d == "NSPOSIXErrorDomain" && c == 89L)
    }
    Thrown(_) => false
  }
}

///|
#borrow(err)
extern "C" fn objc2_nserror_failure_reason(err : NSError) -> NullableObject = "objc2_nserror_failure_reason"

///|
#borrow(err)
extern "C" fn objc2_nserror_recovery_suggestion(
  err : NSError,
) -> NullableObject = "objc2_nserror_recovery_suggestion"

///|
#borrow(err)
extern "C" fn objc2_nserror_help_anchor(err : NSError) -> NullableObject = "objc2_nserror_help_anchor"

///|
#borrow(err)
extern "C" fn objc2_nserror_user_info(err : NSError) -> NullableObject = "objc2_nserror_user_info"

///|
#borrow(exc)
extern "C" fn objc2_exception_reason_obj(exc : Exception) -> NullableObject = "objc2_exception_reason_obj"

///|
#borrow(exc)
extern "C" fn objc2_exception_user_info(exc : Exception) -> NullableObject = "objc2_exception_user_info"

///|
#borrow(dict, key)
extern "C" fn objc2_dict_string_for_key(
  dict : Object,
  key : Object,
) -> NullableObject = "objc2_dict_string_for_key"

///|
#borrow(dict)
extern "C" fn objc2_dict_underlying_nserror(dict : Object) -> NullableObject = "objc2_dict_underlying_nserror"

///|
fn adopt_opt_nsstring(p : NullableObject) -> String? {
  match adopt_object(p) {
    None => None
    Some(o) => Some(nsstring_to_string(o))
  }
}

///|
/// `NSError.localizedFailureReason` for `Failed`, or `NSException.reason` for
/// `Thrown` (`None` when absent).
pub fn CocoaError::failure_reason(self : CocoaError) -> String? {
  match self {
    Failed(e) => adopt_opt_nsstring(objc2_nserror_failure_reason(e))
    Thrown(e) => adopt_opt_nsstring(objc2_exception_reason_obj(e))
  }
}

///|
/// `NSError.localizedRecoverySuggestion` (`None` when absent or `Thrown`).
pub fn CocoaError::recovery_suggestion(self : CocoaError) -> String? {
  match self {
    Failed(e) => adopt_opt_nsstring(objc2_nserror_recovery_suggestion(e))
    Thrown(_) => None
  }
}

///|
/// `NSError.helpAnchor` (`None` when absent or `Thrown`).
pub fn CocoaError::help_anchor(self : CocoaError) -> String? {
  match self {
    Failed(e) => adopt_opt_nsstring(objc2_nserror_help_anchor(e))
    Thrown(_) => None
  }
}

///|
/// Raw `NSDictionary *` `userInfo` of the underlying `NSError` or `NSException`.
pub fn CocoaError::user_info(self : CocoaError) -> Object? {
  match self {
    Failed(e) => adopt_object(objc2_nserror_user_info(e))
    Thrown(e) => adopt_object(objc2_exception_user_info(e))
  }
}

///|
/// Read a string entry `userInfo[key]` (`None` if absent or non-`NSString`).
pub fn CocoaError::user_info_string(self : CocoaError, key : String) -> String? {
  match self.user_info() {
    None => None
    Some(dict) =>
      adopt_opt_nsstring(
        objc2_dict_string_for_key(dict, nsstring_from_string(key)),
      )
  }
}

///|
/// Extract `NSUnderlyingErrorKey` from `userInfo` as `Failed(err)`, if present.
pub fn CocoaError::underlying_error(self : CocoaError) -> CocoaError? {
  match self.user_info() {
    None => None
    Some(dict) =>
      match adopt_nserror(objc2_dict_underlying_nserror(dict)) {
        None => None
        Some(err) => Some(Failed(err))
      }
  }
}
