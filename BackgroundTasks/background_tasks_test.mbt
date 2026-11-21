///|
/// Black-box BackgroundTasks. No objc2 `src/tests`. Offline task requests
/// (`BGAppRefreshTaskRequest`, `BGProcessingTaskRequest`,
/// `BGContinuedProcessingTaskRequest`) identifier / date / flag round-trips,
/// error and strategy constants, and a `submitTaskRequest:error:` that must
/// fail cleanly from a test binary (no permitted identifiers in Info.plist).
/// The framework is `API_UNAVAILABLE(macos)` but the classes resolve there;
/// the same tests run on ios-sim. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "BGAppRefreshTaskRequest identifier and earliest begin date" {
  let alloc = need(
    @BackgroundTasks.BGAppRefreshTaskRequest::alloc(),
    "BGAppRefreshTaskRequest::alloc",
  )
  let req = need(
    alloc.init_with_identifier(@Foundation.NSString::of("com.objc2.refresh")),
    "initWithIdentifier:",
  )
  let base = req.as_bgtaskrequest()
  assert_eq(need(base.identifier(), "identifier").to_str(), "com.objc2.refresh")
  assert_true(base.earliest_begin_date() is None)
  let when = need(
    @Foundation.NSDate::date_with_time_interval_since_reference_date(
      800000000.0,
    ),
    "NSDate",
  )
  base.set_earliest_begin_date(Some(when))
  let back = need(base.earliest_begin_date(), "earliestBeginDate")
  assert_eq(back.time_interval_since_reference_date(), 800000000.0)
  base.set_earliest_begin_date(None)
  assert_true(base.earliest_begin_date() is None)
}

///|
test "BGProcessingTaskRequest network and power flags" {
  let alloc = need(
    @BackgroundTasks.BGProcessingTaskRequest::alloc(),
    "BGProcessingTaskRequest::alloc",
  )
  let req = need(
    alloc.init_with_identifier(@Foundation.NSString::of("com.objc2.process")),
    "initWithIdentifier:",
  )
  assert_false(req.requires_network_connectivity())
  assert_false(req.requires_external_power())
  req.set_requires_network_connectivity(true)
  req.set_requires_external_power(true)
  assert_true(req.requires_network_connectivity())
  assert_true(req.requires_external_power())
  req.set_requires_external_power(false)
  assert_true(req.requires_network_connectivity())
  assert_false(req.requires_external_power())
  assert_eq(
    need(req.as_bgtaskrequest().identifier(), "identifier").to_str(),
    "com.objc2.process",
  )
}

///|
test "BGContinuedProcessingTaskRequest title, strategy, resources" {
  // iOS 26+ only; absent elsewhere.
  guard @BackgroundTasks.BGContinuedProcessingTaskRequest::static_class()
    is Some(_) else {
    return
  }
  let alloc = need(
    @BackgroundTasks.BGContinuedProcessingTaskRequest::alloc(),
    "BGContinuedProcessingTaskRequest::alloc",
  )
  let req = need(
    alloc.init_with_identifier_title_subtitle(
      @Foundation.NSString::of("com.objc2.continued"),
      @Foundation.NSString::of("Exporting"),
      @Foundation.NSString::of("0 of 10"),
    ),
    "initWithIdentifier:title:subtitle:",
  )
  assert_eq(need(req.title(), "title").to_str(), "Exporting")
  assert_eq(need(req.subtitle(), "subtitle").to_str(), "0 of 10")
  req.set_subtitle(@Foundation.NSString::of("5 of 10"))
  assert_eq(need(req.subtitle(), "subtitle").to_str(), "5 of 10")
  req.set_strategy(
    @BackgroundTasks.BGContinuedProcessingTaskRequestSubmissionStrategyQueue,
  )
  assert_eq(req.strategy(), 1L)
  req.set_required_resources(
    @BackgroundTasks.BGContinuedProcessingTaskRequestResources::default(),
  )
  assert_eq(req.required_resources().bits(), 0L)
}

///|
test "BGTaskScheduler constants and error domain" {
  // BGTaskScheduler.h / BGTaskRequest.h
  assert_eq(@BackgroundTasks.BGTaskSchedulerErrorCodeUnavailable, 1L)
  assert_eq(
    @BackgroundTasks.BGTaskSchedulerErrorCodeTooManyPendingTaskRequests,
    2L,
  )
  assert_eq(@BackgroundTasks.BGTaskSchedulerErrorCodeNotPermitted, 3L)
  assert_eq(@BackgroundTasks.BGTaskSchedulerErrorCodeImmediateRunIneligible, 4L)
  assert_eq(
    @BackgroundTasks.BGContinuedProcessingTaskRequestSubmissionStrategyFail,
    0L,
  )
  assert_eq(@BackgroundTasks.BGContinuedProcessingTaskRequestResources::gpu().bits(), 1L)
  let domain = need(
    @BackgroundTasks.bg_task_scheduler_error_domain(),
    "BGTaskSchedulerErrorDomain",
  )
  assert_eq(domain.to_str(), "BGTaskSchedulerErrorDomain")
}

///|
test "BGTaskScheduler submit fails without permitted identifiers" {
  let sched = need(
    @BackgroundTasks.BGTaskScheduler::shared_scheduler(),
    "sharedScheduler",
  )
  let alloc = need(
    @BackgroundTasks.BGAppRefreshTaskRequest::alloc(),
    "BGAppRefreshTaskRequest::alloc",
  )
  let req = need(
    alloc.init_with_identifier(@Foundation.NSString::of("com.objc2.unlisted")),
    "initWithIdentifier:",
  )
  try sched.submit_task_request_error(req.as_bgtaskrequest()) catch {
    @Objc2Runtime.Failed(raw) => {
      let err = @Foundation.NSError::from_runtime(raw)
      assert_eq(err.domain_str(), "BGTaskSchedulerErrorDomain")
      let code = err.code()
      assert_true(
        code == @BackgroundTasks.BGTaskSchedulerErrorCodeUnavailable ||
        code == @BackgroundTasks.BGTaskSchedulerErrorCodeNotPermitted,
      )
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => abort("submit unexpectedly succeeded")
  }
  // Cancelling an unknown identifier is a no-op.
  sched.cancel_task_request_with_identifier(
    @Foundation.NSString::of("com.objc2.unlisted"),
  )
}
