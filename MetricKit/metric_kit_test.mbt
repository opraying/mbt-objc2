///|
/// Black-box MetricKit. No objc2 `src/tests` (lib.rs only). Payloads only
/// come from the OS once a day, so tests use what is offline: the custom
/// `NSDimension` units (`MXUnitSignalBars`, `MXUnitAveragePixelLuminance`)
/// with `NSMeasurement`, the shared manager's past payload lists, and the
/// `NSError **` launch-task class methods (`MXErrorDomain`).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "MXMetricManager shared" {
  let mgr = need(@MetricKit.MXMetricManager::shared_manager(), "sharedManager")
  match @MetricKit.MXMetricManager::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  // A test binary has received no daily payloads.
  assert_eq(need(mgr.past_payloads(), "pastPayloads").len(), 0)
  assert_eq(need(mgr.past_diagnostic_payloads(), "pastDiagnosticPayloads").len(), 0)
  let again = need(@MetricKit.MXMetricManager::shared_manager(), "sharedManager")
  assert_true(again.as_nsobject().is_equal(mgr.as_nsobject()))
}

///|
test "MXUnitSignalBars and MXUnitAveragePixelLuminance as NSDimension" {
  let bars = need(@MetricKit.MXUnitSignalBars::bars(), "bars")
  assert_eq(need(bars.as_nsdimension().as_nsunit().symbol(), "symbol").to_str(), "bars")
  let apl = need(@MetricKit.MXUnitAveragePixelLuminance::apl(), "apl")
  assert_eq(need(apl.as_nsdimension().as_nsunit().symbol(), "symbol").to_str(), "apl")
  let m = need(
    need(@Foundation.NSMeasurement::alloc(), "alloc").init_with_double_value_unit(
      3.0,
      @Foundation.NSUnit::from_object(bars.as_nsdimension().as_nsunit().as_object()),
    ),
    "NSMeasurement",
  )
  assert_eq(m.double_value(), 3.0)
  assert_true(m.can_be_converted_to_unit(bars.as_nsdimension().as_nsunit()))
  assert_false(m.can_be_converted_to_unit(apl.as_nsdimension().as_nsunit()))
}

///|
test "launch-task class methods report MXErrorDomain errors" {
  let domain = need(@MetricKit.mx_error_domain(), "MXErrorDomain").to_str()
  let id = @Foundation.NSString::of("objc2.metrickit.never-started").as_nsobject()
  // Finishing a task that was never extended is an error.
  try @MetricKit.MXMetricManager::finish_extended_launch_measurement_for_task_id_error(@Foundation.NSString::from_object(id.as_object())) catch {
    // Launch measurement is an iOS API: tvOS answers NO without an error.
    @Objc2Runtime.Failed(_) as e if @Objc2Runtime.target_os() is TvOS &&
      e.domain() == "__objc2.missingError" => {
      println("skip: extended launch measurement unavailable on tvOS")
      return
    }
    @Objc2Runtime.Failed(_) as e => assert_eq(e.domain(), domain)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("finish of unknown task succeeded")
  }
  // Outside an app launch the OS may accept or refuse the extension; any
  // refusal (of extend or of the matching finish) is an MXErrorDomain error.
  let task = @Foundation.NSString::of("objc2.metrickit.task").as_nsobject()
  try @MetricKit.MXMetricManager::extend_launch_measurement_for_task_id_error(@Foundation.NSString::from_object(task.as_object())) catch {
    @Objc2Runtime.Failed(_) as e => assert_eq(e.domain(), domain)
    e => fail("unexpected \{e}")
  } noraise {
    _ =>
      try @MetricKit.MXMetricManager::finish_extended_launch_measurement_for_task_id_error(@Foundation.NSString::from_object(task.as_object())) catch {
        @Objc2Runtime.Failed(_) as e => assert_eq(e.domain(), domain)
        e => fail("unexpected \{e}")
      }
  }
}

///|
test "MetricKit error codes match MXError.h" {
  assert_eq(need(@MetricKit.mx_error_domain(), "domain").to_str(), "MXErrorDomain")
  assert_eq(@MetricKit.MXErrorLaunchTaskInvalidID, 0L)
  assert_eq(@MetricKit.MXErrorLaunchTaskMaxCount, 1L)
  assert_eq(@MetricKit.MXErrorLaunchTaskPastDeadline, 2L)
  assert_eq(@MetricKit.MXErrorLaunchTaskDuplicated, 3L)
  assert_eq(@MetricKit.MXErrorLaunchTaskInternalFailure, 5L)
}