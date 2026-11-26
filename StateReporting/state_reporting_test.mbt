///|
/// Black-box StateReporting. No objc2 `src/tests`. `SRStateReporter`
/// per-domain factory (cached per domain), domain round-trip, and state /
/// volatile-metadata reports that must not raise (the reports themselves
/// go to the system and cannot be read back).
// port-status: accepted

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
test "SRStateReporter for domain" {
  let domain = ns("com.objc2.port")
  let reporter = @StateReporting.SRStateReporter::reporter_for_domain(domain)
  let got = reporter.domain()
  assert_eq(got, "com.objc2.port")
}

///|
test "SRStateReporter is cached per domain" {
  let a = @StateReporting.SRStateReporter::reporter_for_domain(
    ns("com.objc2.a"),
  )
  let again = @StateReporting.SRStateReporter::reporter_for_domain(
    ns("com.objc2.a"),
  )
  let c = @StateReporting.SRStateReporter::reporter_for_domain(
    ns("com.objc2.c"),
  )
  assert_true(a.as_object() == again.as_object())
  assert_true(a.as_object() != c.as_object())
  assert_eq(c.domain(), "com.objc2.c")
}

///|
test "SRStateReporter reports do not raise" {
  let r = @StateReporting.SRStateReporter::reporter_for_domain(
    ns("com.objc2.reports"),
  )
  let stable = @Foundation.NSDictionaryOf::from_pairs([
    (ns("version"), ns("v1").as_nsobject()),
  ])
  ignore(@Objc2Runtime.take_exception())
  r.report_transition_to_state_label(
    state_label=ns("running"),
    stable_metadata=stable,
  )
  r.report_volatile_metadata_update(updated_metadata=stable)
  r.report_transition_to_state_label()
  assert_true(@Objc2Runtime.take_exception() is None)
}
