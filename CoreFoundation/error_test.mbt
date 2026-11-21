// Errors and exceptions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "error: null" {
  // objc2 CFError::__null: domain "__objc2.missingError", code 0.
  let domain = port_str("__objc2.missingError")
  let err = need(@CoreFoundation.cf_error_new(domain.raw(), 0L), "err")
  assert_eq(
    port_to_string(@CoreFoundation.cf_error_get_domain(err.raw())),
    "__objc2.missingError",
  )
  assert_eq(@CoreFoundation.cf_error_get_code(err.raw()), 0L)
  err.release_now()
}

// ------------------------------------------------------------ geometry.rs
