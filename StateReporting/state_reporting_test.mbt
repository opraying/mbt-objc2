///|
/// Black-box StateReporting. No objc2 `src/tests`. `SRStateReporter`
/// per-domain factory (cached per domain), domain round-trip, and state /
/// volatile-metadata reports that must not raise (the reports themselves
/// go to the system and cannot be read back).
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
test "SRStateReporter for domain" {
  let domain = ns("com.objc2.port")
  let reporter = need(
    @StateReporting.SRStateReporter::reporter_for_domain(domain),
    "SRStateReporter",
  )
  let got = need(reporter.domain(), "domain")
  assert_true(got.is_equal(domain))
}

///|
test "SRStateReporter is cached per domain" {
  let a = need(
    @StateReporting.SRStateReporter::reporter_for_domain(ns("com.objc2.a")),
    "reporter a",
  )
  let again = need(
    @StateReporting.SRStateReporter::reporter_for_domain(ns("com.objc2.a")),
    "reporter a again",
  )
  let c = need(
    @StateReporting.SRStateReporter::reporter_for_domain(ns("com.objc2.c")),
    "reporter c",
  )
  assert_true(a.as_object() == again.as_object())
  assert_true(a.as_object() != c.as_object())
  assert_eq(need(c.domain(), "domain").to_str(), "com.objc2.c")
}

///|
test "SRStateReporter reports do not raise" {
  let r = need(
    @StateReporting.SRStateReporter::reporter_for_domain(ns("com.objc2.reports")),
    "reporter",
  )
  let stable = @Foundation.NSDictionaryOf::from_pairs([
    (ns("version"), ns("v1").as_nsobject()),
  ])
  ignore(@Objc2Runtime.take_exception())
  r.report_transition_to_state_label_stable_metadata_volatile_metadata(
    Some(ns("running")),
    Some(stable),
    None,
  )
  r.report_volatile_metadata_update(Some(stable))
  r.report_transition_to_state_label_stable_metadata_volatile_metadata(
    None,
    None,
    None,
  )
  assert_true(@Objc2Runtime.take_exception() is None)
}
