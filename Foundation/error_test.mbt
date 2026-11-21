// Errors and exceptions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "error: basic" {
  let domain = need(@Foundation.ns_cocoa_error_domain(), "NSCocoaErrorDomain")
  let error = need(@Foundation.NSError::new(-999L, domain), "error")
  assert_eq(
    error.localized_description_str(),
    "The operation couldn’t be completed. (Cocoa error -999.)",
  )
}

///|
test "error: custom_domain" {
  let error = need(@Foundation.NSError::new(42L, port_ns("MyDomain")), "error")
  assert_eq(error.code(), 42L)
  assert_eq(error.domain_str(), "MyDomain")
  assert_eq(
    error.localized_description_str(),
    "The operation couldn’t be completed. (MyDomain error 42.)",
  )
}

///|
test "exception: create_and_query" {
  let exc = need(@Foundation.NSException::new(port_ns("abc"), port_ns("def")), "exc")
  assert_eq(need(exc.name(), "name").to_str(), "abc")
  assert_eq(need(exc.reason(), "reason").to_str(), "def")
  // objc2 asserts userInfo is nil: the nullable arg now takes None.
  assert_true(exc.user_info() is None)
  assert_eq(need(exc.as_nsobject().description(), "description").to_str(), "def")
}

///|
test "exception: unwrap" {
  let exc = need(@Foundation.NSException::new(port_ns("abc"), port_ns("def")), "exc")
  ignore(@Objc2Runtime.take_exception())
  ignore(exc.as_nsobject().perform_selector(@Objc2Runtime.sel_register(b"raise")))
  let caught = need(@Objc2Runtime.take_exception(), "raised NSException")
  let msg = port_exc_text(caught)
  assert_true(msg.contains("abc"), msg~)
  assert_true(msg.contains("def"), msg~)
}

///|
test "exception raised by a run-loop source is parked, not unwound into MoonBit" {
  // performSelector:afterDelay: fires -[NSArray objectAtIndex:] from the run
  // loop with an object pointer as the index: NSRangeException inside
  // CFRunLoopRunInMode. pump_main_run_loop_ms must trap it.
  let arr = need(@Foundation.NSArray::from_objects([]), "empty")
  let arg = @Foundation.NSString::of("not an index")
  ignore(@Objc2Runtime.take_exception())
  arr
  .as_nsobject()
  .perform_selector_with_object_after_delay(
    @Objc2Runtime.sel_register(b"objectAtIndex:"),
    Some(arg.as_nsobject()),
    0.0,
  )
  let mut caught = None
  for _ in 0..<20 {
    @Objc2Runtime.pump_main_run_loop_ms(50)
    caught = @Objc2Runtime.take_exception()
    if caught is Some(_) {
      break
    }
  }
  let caught = need(caught, "run-loop NSRangeException")
  let sb = StringBuilder()
  for b in @Objc2Runtime.exception_message(caught) {
    sb.write_char(b.to_int().unsafe_to_char())
  }
  let msg = sb.to_string()
  assert_true(msg.contains("NSRangeException"), msg~)
}
