///|
/// Black-box XCTest. No objc2 `src/tests`. Standalone XCTest value types
/// and the synchronous `XCTWaiter` (no test bundle, no GUI runner):
/// expectations completed / timed out / inverted / partially fulfilled,
/// `XCTAttachment`, `XCTIssue`, `XCTSourceCodeLocation`,
/// `XCTMeasureOptions`, and the SDK constants. Skip triage: va_list
/// `testLogWithFormat:arguments:` stays skipped (Cannot).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn expectation(desc : String) -> @XCTest.XCTestExpectation {
  need(
    need(@XCTest.XCTestExpectation::alloc(), "alloc").init_with_description(ns(desc)),
    "initWithDescription:",
  )
}

///|
test "XCTestCase class" {
  match @XCTest.xctest_case_class() {
    None => abort("XCTestCase")
    Some(_) => ()
  }
}

///|
test "XCTest constants" {
  assert_eq(@XCTest.XCTWaiterResultCompleted, 1L)
  assert_eq(@XCTest.XCTWaiterResultTimedOut, 2L)
  assert_eq(@XCTest.XCTWaiterResultInvertedFulfillment, 4L)
  assert_eq(@XCTest.XCTIssueTypeUncaughtException, 2L)
  assert_eq(@XCTest.XCTIssueSeverityError, 8L)
  assert_eq(@XCTest.XCTPerformanceMeasurementPolarityPrefersSmaller, -1L)
  assert_eq(
    need(@XCTest.xc_test_error_domain(), "XCTestErrorDomain").to_str(),
    "com.apple.XCTestErrorDomain",
  )
  assert_eq(
    need(@XCTest.xct_performance_metric_wall_clock_time(), "WallClockTime").to_str(),
    "com.apple.XCTPerformanceMetric_WallClockTime",
  )
}

///|
test "XCTestExpectation properties" {
  let e = expectation("load finished")
  assert_eq(need(e.expectation_description(), "description").to_str(), "load finished")
  assert_eq(e.expected_fulfillment_count(), 1UL)
  assert_false(e.is_inverted())
  e.set_expected_fulfillment_count(3UL)
  assert_eq(e.expected_fulfillment_count(), 3UL)
  e.set_inverted(true)
  assert_true(e.is_inverted())
  e.set_expectation_description(ns("renamed"))
  assert_eq(need(e.expectation_description(), "description").to_str(), "renamed")
}

///|
test "XCTWaiter results: completed, timed out, inverted, partial" {
  let done = expectation("done")
  done.fulfill()
  assert_eq(
    @XCTest.XCTWaiter::wait_for_expectations_timeout_cls(
      @Foundation.NSArrayOf::from_array([done]),
      1.0,
    ),
    @XCTest.XCTWaiterResultCompleted,
  )
  let never = expectation("never")
  assert_eq(
    @XCTest.XCTWaiter::wait_for_expectations_timeout_cls(
      @Foundation.NSArrayOf::from_array([never]),
      0.1,
    ),
    @XCTest.XCTWaiterResultTimedOut,
  )
  // An inverted expectation that is never fulfilled completes.
  let inverted = expectation("inverted")
  inverted.set_inverted(true)
  assert_eq(
    @XCTest.XCTWaiter::wait_for_expectations_timeout_cls(
      @Foundation.NSArrayOf::from_array([inverted]),
      0.1,
    ),
    @XCTest.XCTWaiterResultCompleted,
  )
  // One of two required fulfillments is not enough.
  let two = expectation("two")
  two.set_expected_fulfillment_count(2UL)
  two.fulfill()
  let waiter = need(
    need(@XCTest.XCTWaiter::alloc(), "alloc").init_with_delegate(None),
    "initWithDelegate:",
  )
  assert_eq(
    waiter.wait_for_expectations_timeout(@Foundation.NSArrayOf::from_array([two]), 0.1),
    @XCTest.XCTWaiterResultTimedOut,
  )
  assert_eq(need(waiter.fulfilled_expectations(), "fulfilledExpectations").count(), 0UL)
}

///|
test "XCTAttachment, XCTIssue, XCTSourceCodeLocation, XCTMeasureOptions" {
  let att = need(@XCTest.XCTAttachment::attachment_with_string(ns("hello")), "attachmentWithString:")
  assert_eq(need(att.uniform_type_identifier(), "UTI").to_str(), "public.plain-text")
  att.set_name(Some(ns("log")))
  assert_eq(need(att.name(), "name").to_str(), "log")
  att.set_lifetime(@XCTest.XCTAttachmentLifetimeDeleteOnSuccess)
  assert_eq(att.lifetime(), @XCTest.XCTAttachmentLifetimeDeleteOnSuccess)

  let issue = need(
    need(@XCTest.XCTIssue::alloc(), "alloc").init_with_type(
      @XCTest.XCTIssueTypeThrownError,
      compact_description=ns("boom"),
    ),
    "XCTIssue",
  )
  assert_eq(issue.type_(), @XCTest.XCTIssueTypeThrownError)
  assert_eq(need(issue.compact_description(), "compactDescription").to_str(), "boom")

  let loc = need(
    need(@XCTest.XCTSourceCodeLocation::alloc(), "alloc").init_with_file_path(
      ns("/tmp/objc2/x_test.mbt"),
      line_number=42L,
    ),
    "XCTSourceCodeLocation",
  )
  assert_eq(loc.line_number(), 42L)
  assert_eq(
    need(need(loc.file_url(), "fileURL").absolute_string(), "absoluteString").to_str(),
    "file:///tmp/objc2/x_test.mbt",
  )

  let opts = need(@XCTest.XCTMeasureOptions::default_options(), "defaultOptions")
  assert_eq(opts.iteration_count(), 5UL)
  assert_eq(opts.invocation_options(), @XCTest.XCTMeasurementInvocationOptions::none())
  opts.set_iteration_count(10UL)
  assert_eq(opts.iteration_count(), 10UL)
}