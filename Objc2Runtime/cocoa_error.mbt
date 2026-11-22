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
extern "C" fn objc2_stash_out_wrapped(idx : Int, err : NSError) = "objc2_stash_out_wrapped"

///|
#borrow(exc)
extern "C" fn objc2_stash_out_exception_error(idx : Int, exc : Exception) = "objc2_stash_out_exception_error"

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
