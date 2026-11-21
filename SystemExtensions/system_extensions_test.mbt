///|
/// Black-box SystemExtensions. No objc2 `src/tests`. Requests are built but
/// never submitted (submission needs an entitled app and user approval); the
/// workspace query for a bundle with no extensions; error domain / codes.
/// The request queue is the main dispatch queue reached via
/// `-[NSOperationQueue underlyingQueue]` (that property is not emitted in
/// Foundation, so it is sent by selector).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// System extensions are a macOS API; other SDKs ship the headers only.
fn macos_only() -> Bool {
  if @Objc2Runtime.target_os() is MacOS {
    return true
  }
  println("skip: SystemExtensions is macOS-only")
  false
}

///|
fn main_dispatch_queue() -> @Foundation.NSObject {
  need(
    need(@Foundation.NSOperationQueue::main_queue(), "mainQueue")
    .as_nsobject()
    .perform_selector(@Objc2Runtime.sel_register(b"underlyingQueue")),
    "underlyingQueue",
  )
}

///|
test "OSSystemExtensionManager sharedManager" {
  guard macos_only() else { return }
  let mgr = need(
    @SystemExtensions.OSSystemExtensionManager::shared_manager(),
    "sharedManager",
  )
  let again = need(@SystemExtensions.OSSystemExtensionManager::shared_manager(), "again")
  assert_true(mgr.as_nsobject().is_equal(again.as_nsobject()))
  let desc = need(mgr.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}

///|
test "OSSystemExtensionRequest factories keep the identifier" {
  guard macos_only() else { return }
  let q = main_dispatch_queue()
  let id = @Foundation.NSString::of("com.example.objc2.extension")
  let act = need(
    @SystemExtensions.OSSystemExtensionRequest::activation_request_for_extension_queue(id, q),
    "activation",
  )
  let deact = need(
    @SystemExtensions.OSSystemExtensionRequest::deactivation_request_for_extension_queue(id, q),
    "deactivation",
  )
  let props = need(
    @SystemExtensions.OSSystemExtensionRequest::properties_request_for_extension_queue(id, q),
    "properties",
  )
  for r in [act, deact, props] {
    assert_eq(need(r.identifier(), "identifier").to_str(), "com.example.objc2.extension")
    assert_true(r.delegate() is None)
  }
  assert_false(act.as_nsobject().is_equal(deact.as_nsobject()))
}

///|
test "OSSystemExtensionsWorkspace for an app without extensions" {
  guard macos_only() else { return }
  match @SystemExtensions.OSSystemExtensionsWorkspace::shared_workspace() {
    None => () // macOS < 15
    Some(ws) =>
      try
        ws.system_extensions_for_application_with_bundle_id_error(
          @Foundation.NSString::of("com.example.objc2.no-such-app"),
        )
      catch {
        @Objc2Runtime.Failed(_) as e => {
          // API_UNAVAILABLE(macos): the selector answers nil without writing
          // an error, which the NSError convention reports as missingError.
          let d = e.domain()
          assert_true(
            d ==
            need(@SystemExtensions.os_system_extension_error_domain(), "domain").to_str() ||
            d == "__objc2.missingError",
          )
        }
        e => fail("unexpected \{e}")
      } noraise {
        Some(set) => assert_eq(set.len(), 0)
        None => ()
      }
  }
}

///|
test "error domain and codes" {
  guard macos_only() else { return }
  assert_eq(
    need(@SystemExtensions.os_system_extension_error_domain(), "domain").to_str(),
    "OSSystemExtensionErrorDomain",
  )
  assert_eq(@SystemExtensions.OSSystemExtensionErrorExtensionNotFound, 4L)
  assert_eq(@SystemExtensions.OSSystemExtensionErrorAuthorizationRequired, 13L)
  assert_eq(@SystemExtensions.OSSystemExtensionRequestWillCompleteAfterReboot, 1L)
  assert_eq(
    need(@SystemExtensions.os_bundle_usage_description_key(), "key").to_str(),
    "OSBundleUsageDescription",
  )
}