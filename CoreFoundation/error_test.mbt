// Errors and exceptions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "error: null" {
  // objc2 CFError::__null: domain "__objc2.missingError", code 0.
  let domain = port_str("__objc2.missingError")
  let err = need(@CoreFoundation.cf_error_new(domain.raw(), 0L), "err")
  assert_eq(
    port_to_string(
      @CoreFoundation.CFString::from_cftype(
        @CoreFoundation.cf_error_get_domain(err.raw()),
      ),
    ),
    "__objc2.missingError",
  )
  assert_eq(@CoreFoundation.cf_error_get_code(err.raw()), 0L)
  err.release()
}

// ------------------------------------------------------------ geometry.rs

///|
test "CFErrorRef * out raises CocoaError::Failed" {
  let url = need(
    @CoreFoundation.cf_url_from_string(
      "file:///nonexistent/objc2-cferror-probe",
    ),
    "url",
  )
  let got = try {
    @CoreFoundation.cfurl_resource_is_reachable(url.raw()) |> ignore
    "no error"
  } catch {
    Failed(err) => @Objc2Runtime.CocoaError::Failed(err).to_string()
    e => "other: \{e}"
  }
  // NSCocoaErrorDomain 260: NSFileReadNoSuchFileError.
  inspect(
    got.contains("NSCocoaErrorDomain") && got.contains("260"),
    content="true",
  )
  // The slot is consumed by the raise.
  assert_true(@Objc2Runtime.take_cferror() is None)
}
