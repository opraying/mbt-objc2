///|
/// Black-box ExceptionHandling. No objc2 `src/tests` (lib.rs only).
/// `NSExceptionHandler` singleton, handling / hanging mask round-trips
/// (originals restored), delegate round-trip, and the header constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NSExceptionHandler defaultExceptionHandler is a singleton" {
  let a = need(
    @ExceptionHandling.NSExceptionHandler::default_exception_handler(),
    "NSExceptionHandler",
  )
  let b = need(
    @ExceptionHandling.NSExceptionHandler::default_exception_handler(),
    "NSExceptionHandler again",
  )
  assert_true(a.as_object() == b.as_object())
  assert_true(
    a.as_nsobject().is_kind_of_class(@ExceptionHandling.NSExceptionHandler::class()),
  )
}

///|
test "NSExceptionHandler handling and hanging masks round-trip" {
  let h = need(
    @ExceptionHandling.NSExceptionHandler::default_exception_handler(),
    "NSExceptionHandler",
  )
  let orig = h.exception_handling_mask()
  let mask = @ExceptionHandling.NSLogUncaughtExceptionMask |
    @ExceptionHandling.NSLogTopLevelExceptionMask |
    @ExceptionHandling.NSLogOtherExceptionMask
  h.set_exception_handling_mask(mask.to_uint64())
  assert_eq(h.exception_handling_mask(), 321UL)
  h.set_exception_handling_mask(0UL)
  assert_eq(h.exception_handling_mask(), 0UL)
  h.set_exception_handling_mask(orig)
  assert_eq(h.exception_handling_mask(), orig)

  let orig_hang = h.exception_hanging_mask()
  h.set_exception_hanging_mask(
    (
      @ExceptionHandling.NSHangOnUncaughtExceptionMask |
      @ExceptionHandling.NSHangOnOtherExceptionMask
    ).to_uint64(),
  )
  assert_eq(h.exception_hanging_mask(), 17UL)
  h.set_exception_hanging_mask(orig_hang)
  assert_eq(h.exception_hanging_mask(), orig_hang)
}

///|
test "NSExceptionHandler delegate round-trip" {
  let h = need(
    @ExceptionHandling.NSExceptionHandler::default_exception_handler(),
    "NSExceptionHandler",
  )
  let old = h.delegate()
  let d = need(@Foundation.NSObject::new(), "delegate")
  h.set_delegate(d)
  assert_true(need(h.delegate(), "delegate()").as_object() == d.as_object())
  match old {
    Some(o) => h.set_delegate(o)
    None => ()
  }
}

///|
test "ExceptionHandling constants match NSExceptionHandler.h" {
  assert_eq(
    need(@ExceptionHandling.ns_uncaught_system_exception_exception(), "sys").to_str(),
    "NSUncaughtSystemExceptionException",
  )
  assert_eq(
    need(@ExceptionHandling.ns_uncaught_runtime_error_exception(), "rt").to_str(),
    "NSUncaughtRuntimeErrorException",
  )
  assert_eq(need(@ExceptionHandling.ns_stack_trace_key(), "key").to_str(), "NSStackTraceKey")
  assert_eq(@ExceptionHandling.NSHandleUncaughtExceptionMask, 2U)
  assert_eq(@ExceptionHandling.NSHandleOtherExceptionMask, 512U)
  assert_eq(@ExceptionHandling.NSHangOnTopLevelExceptionMask, 8U)
}