///|
/// Black-box ExecutionPolicy. No objc2 `src/tests`; `EPDeveloperTool`
/// status is one of the enum values, `addPolicyExceptionForURL:error:` on a
/// file URL goes through the `Result` error path, enum / domain
/// values vs `EPError.h` / `EPDeveloperTool.h`. Never requests developer
/// tool access (would open System Settings). No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "EPExecutionPolicy new and EPDeveloperTool status" {
  let p = @ExecutionPolicy.EPExecutionPolicy::new()
  assert_true(p.as_nsobject().hash() != 0UL)
  let tool = @ExecutionPolicy.EPDeveloperTool::new()
  let status = tool.authorization_status()
  assert_true(
    status.0 >= @ExecutionPolicy.EPDeveloperToolStatusNotDetermined &&
    status.0 <= @ExecutionPolicy.EPDeveloperToolStatusAuthorized,
  )
}

///|
test "addPolicyExceptionForURL: Ok, or an NSError (not a crash)" {
  // macOS 26 reports success (YES, nil error) for any file URL from a
  // non-developer-tool process; macOS 27 refuses with NSPOSIXErrorDomain
  // EPERM. Either way the BOOL + NSError** pair maps to Ok / CocoaError.
  let p = @ExecutionPolicy.EPExecutionPolicy::new()
  for path in ["/nonexistent/moonbit-objc2/not-a-binary"] {
    let url = @Foundation.NSURL::file_url_with_path(path)
    p.add_policy_exception_for_url(url) catch {
      e => {
        assert_true(e.domain().length() > 0)
        assert_true(e.code() != 0L)
      }
    }
  }
}

///|
test "ExecutionPolicy enum values and error domain" {
  assert_eq(@ExecutionPolicy.EPDeveloperToolStatusNotDetermined, 0L)
  assert_eq(@ExecutionPolicy.EPDeveloperToolStatusRestricted, 1L)
  assert_eq(@ExecutionPolicy.EPDeveloperToolStatusDenied, 2L)
  assert_eq(@ExecutionPolicy.EPDeveloperToolStatusAuthorized, 3L)
  assert_eq(@ExecutionPolicy.EPErrorGeneric, 1L)
  assert_eq(@ExecutionPolicy.EPErrorNotADeveloperTool, 2L)
  assert_eq(
    need(@ExecutionPolicy.ep_error_domain(), "EPErrorDomain"),
    "EPErrorDomain",
  )
}
