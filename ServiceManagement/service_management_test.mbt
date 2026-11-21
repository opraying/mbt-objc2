///|
/// Black-box ServiceManagement. No objc2 `src/tests` (thin `lib.rs`).
/// Read-only / failing-path only: `SMAppService` factories and `status`,
/// `unregister` of an agent that was never registered (`NSError **`
/// error path), legacy `SMCopyAllJobDictionaries` on the user launchd
/// domain, and the CF / NS error-domain constants. Never registers or
/// opens System Settings (would prompt).
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SMAppService mainAppService status" {
  let svc = need(
    @ServiceManagement.SMAppService::main_app_service(),
    "mainAppService",
  )
  let status = svc.status()
  assert_true(status.0 >= 0L && status.0 <= 3L)
}
///|
test "SMAppService agent with missing plist" {
  let svc = need(
    @ServiceManagement.SMAppService::agent_service_with_plist_name(
      @Foundation.NSString::of("objc2.port.missing.plist"),
    ),
    "agentServiceWithPlistName:",
  )
  let status = svc.status()
  assert_true(
    status == @ServiceManagement.SMAppServiceStatusNotFound ||
    status == @ServiceManagement.SMAppServiceStatusNotRegistered,
  )
  try svc.unregister_and_return_error() catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_true(e.domain().length() > 0)
      assert_true(e.code() != 0L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("unregister of a never-registered agent should fail")
  }
}

///|
test "SMAppService login item and daemon factories" {
  let login = need(
    @ServiceManagement.SMAppService::login_item_service_with_identifier(
      @Foundation.NSString::of("objc2.port.missing.helper"),
    ),
    "loginItemServiceWithIdentifier:",
  )
  let daemon = need(
    @ServiceManagement.SMAppService::daemon_service_with_plist_name(
      @Foundation.NSString::of("objc2.port.missing.daemon.plist"),
    ),
    "daemonServiceWithPlistName:",
  )
  assert_true(login.status() != @ServiceManagement.SMAppServiceStatusEnabled)
  assert_true(daemon.status() != @ServiceManagement.SMAppServiceStatusEnabled)
  assert_true(login != daemon)
}

///|
test "SMCopyAllJobDictionaries user domain" {
  let domain = need(
    @ServiceManagement.k_sm_domain_user_launchd(),
    "kSMDomainUserLaunchd",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(domain), "kSMDomainUserLaunchd")
  match
    @ServiceManagement.sm_copy_all_job_dictionaries(domain) {
    None => ()
    Some(jobs) => {
      assert_true(@CoreFoundation.cf_array_count(jobs.raw()) >= 0L)
    }
  }
}

///|
test "ServiceManagement error domains and codes" {
  assert_eq(
    need(@ServiceManagement.sm_app_service_error_domain(), "domain").to_str(),
    "SMAppServiceErrorDomain",
  )
  let fw = need(@ServiceManagement.k_sm_error_domain_framework(), "framework")
  assert_eq(@CoreFoundation.cfstring_to_string(fw), "kSMErrorDomainFramework")
  assert_eq(@ServiceManagement.kSMErrorJobNotFound, 6U)
  assert_eq(@ServiceManagement.kSMErrorAlreadyRegistered, 12U)
  assert_eq(@ServiceManagement.SMAppServiceStatusRequiresApproval, 2L)
}