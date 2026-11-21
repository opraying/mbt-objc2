///|
/// Black-box Automator. No objc2 `src/tests` (lib.rs only). Offline
/// `AMWorkflow` create / write / reload round-trip through a temp
/// `.workflow` bundle, the `NSError **` failure path for a missing file,
/// workflow variables, `AMAction` progress round-trip, and error codes
/// against `AMWorkflow.h` / `AutomatorErrors.h`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn temp_url(name : String) -> @Foundation.NSURL {
  let fm = need(@Foundation.NSFileManager::default(), "NSFileManager")
  let dir = need(fm.temporary_directory(), "temporaryDirectory")
  need(
    dir.url_by_appending_path_component(@Foundation.NSString::of(name)),
    "URLByAppendingPathComponent",
  )
}

///|
test "AMWorkflow new has no actions, file URL, or input" {
  let wf = need(@Automator.AMWorkflow::new(), "AMWorkflow")
  assert_eq(need(wf.actions(), "actions").len(), 0)
  assert_true(wf.file_url() is None)
  assert_true(wf.input() is None)
  wf.set_input(Some(@Foundation.NSString::of("hello").as_nsobject()))
  let input : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(wf.input(), "input")),
    "cast NSString",
  )
  assert_eq(input.to_str(), "hello")
  // No such variable in an empty workflow.
  assert_false(
    wf.set_value_for_variable_with_name(
      Some(@Foundation.NSString::of("x").as_nsobject()),
      @Foundation.NSString::of("NoSuchVariable"),
    ),
  )
  assert_true(
    wf.value_for_variable_with_name(@Foundation.NSString::of("NoSuchVariable"))
    is None,
  )
}

///|
test "AMWorkflow writeToURL:error: then initWithContentsOfURL:error:" {
  let url = temp_url("objc2-automator-roundtrip.workflow")
  let fm = need(@Foundation.NSFileManager::default(), "NSFileManager")
  fm.remove_item_at_url_error(url) catch { _ => () }
  let wf = need(@Automator.AMWorkflow::new(), "AMWorkflow")
  wf.write_to_url_error(url)
  let back = match
    need(@Automator.AMWorkflow::alloc(), "alloc").init_with_contents_of_url_error(
      url,
    ) {
    Some(w) => w
    None => abort("init returned nil")
  }
  let file = need(back.file_url(), "fileURL")
  assert_true(need(file.path_str(), "path").has_suffix("objc2-automator-roundtrip.workflow"))
  assert_eq(need(back.actions(), "actions").len(), 0)
  fm.remove_item_at_url_error(url) catch { _ => () }
}

///|
test "AMWorkflow initWithContentsOfURL:error: fails for a missing file" {
  let url = temp_url("objc2-automator-missing-\{@Foundation.NSUUID::random().unwrap().to_str()}.workflow")
  try
    need(@Automator.AMWorkflow::alloc(), "alloc").init_with_contents_of_url_error(
      url,
    )
  catch {
    Failed(_) as e => {
      // NSFileReadNoSuchFileError
      assert_eq(e.domain(), "NSCocoaErrorDomain")
      assert_eq(e.code(), 260L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => abort("missing workflow loaded")
    None => abort("nil without error")
  }
}

///|
test "AMAction progressValue and output round-trip" {
  let action = need(@Automator.AMAction::new(), "AMAction")
  action.set_progress_value(0.25)
  assert_eq(action.progress_value(), 0.25)
  action.set_progress_value(1.0)
  assert_eq(action.progress_value(), 1.0)
  action.set_output(Some(@Foundation.NSString::of("out").as_nsobject()))
  let out : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(action.output(), "output")),
    "cast NSString",
  )
  assert_eq(out.to_str(), "out")
}

///|
test "Automator error and log constants match headers" {
  assert_eq(@Automator.AMLogLevelDebug, 0UL)
  assert_eq(@Automator.AMLogLevelError, 3UL)
  assert_eq(@Automator.AMWorkflowNewerVersionError, -100L)
  assert_eq(@Automator.AMUserCanceledError, -128L)
  assert_eq(@Automator.AMNoSuchActionError, -200L)
  assert_eq(@Automator.AMActionXPCError, -223L)
  assert_eq(@Automator.AMConversionFailedError, -302L)
}