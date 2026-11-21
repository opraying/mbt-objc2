///|
/// Black-box ThreadNetwork. No objc2 `src/tests`; THClient construction only.
/// Stays smoke: `THCredentials` has no public initializer (`init` / `new`
/// are NS_UNAVAILABLE), and every `THClient` call needs the Thread
/// credentials entitlement — without it the completion handler is never
/// called (checked with a plain ObjC probe), so no round-trip is possible
/// in a test process (re-checked 2026-11-19 with a plain ObjC probe: no
/// completion within 6 s for retrievePreferredCredentials /
/// retrieveAllCredentials / isPreferredNetworkAvailable /
/// checkPreferredNetwork...). The entitlement is restricted: an ad-hoc
/// signature carrying it is killed by AMFI at launch (SIGKILL), so it needs
/// a provisioning profile from a paid team. Framework is absent from the iOS
/// Simulator SDK; there the test returns early.
// port-status: smoke

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "THClient new" {
  guard @ThreadNetwork.THClient::static_class() is Some(_) else { return }
  let client = need(@ThreadNetwork.THClient::new(), "THClient")
  let desc = need(client.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}