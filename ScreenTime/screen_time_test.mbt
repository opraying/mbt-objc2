///|
/// Black-box ScreenTime. No objc2 `src/tests`. Offline: configuration object
/// and the `STWebpageController` state a browser reports (URL, video / PiP
/// flags, usage-recording suppression). Web history fetch / delete and the
/// configuration observer need Screen Time state and are not called.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "STScreenTimeConfiguration class (init/new are NS_UNAVAILABLE)" {
  // Instances only come from STScreenTimeConfigurationObserver.configuration.
  assert_true(@ScreenTime.STScreenTimeConfiguration::static_class() is Some(_))
  assert_true(
    @ScreenTime.STScreenTimeConfiguration::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"enforcesChildRestrictions"),
    ),
  )
}

///|
test "STWebpageController reports page state" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let page = need(
    @ScreenTime.STWebpageController::new_on_main(mtm),
    "STWebpageController",
  )
  assert_true(page.url() is None)
  page.set_url(@Foundation.NSURL::parse("https://example.com/watch"))
  assert_eq(
    need(need(page.url(), "url").absolute_string(), "abs").to_str(),
    "https://example.com/watch",
  )
  page.set_url_is_playing_video(true)
  assert_true(page.url_is_playing_video())
  page.set_url_is_picture_in_picture(true)
  assert_true(page.url_is_picture_in_picture())
  page.set_url_is_playing_video(false)
  assert_false(page.url_is_playing_video())
  page.set_suppress_usage_recording(true)
  assert_true(page.suppress_usage_recording())
  // No Screen Time limits apply to the test host.
  assert_false(page.url_is_blocked())
  page.set_url(None)
  assert_true(page.url() is None)
}