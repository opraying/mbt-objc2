///|
/// Black-box ThreadNetwork. No upstream objc2 `src/tests`.
/// Live tests exercise `THClient::new()`, `T::cast` upcast/downcast,
/// `THClient` availability twins, `THCredentials::supports_secure_coding()`,
/// and class/selector metadata on macOS (absent on iOS Simulator where tests
/// return early).
/// XPC daemon calls on `THClient` are intentionally not invoked because
/// Apple's restricted `com.apple.developer.networking.manage-thread-network-credentials`
/// entitlement cannot be ad-hoc signed (AMFI kills unprovisioned binaries with
/// SIGKILL, same pattern as `ExposureNotification::ENManager`).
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
test "THClient new and cast round-trip" {
  guard @ThreadNetwork.THClient::static_class() is Some(_) else { return }
  let client = @ThreadNetwork.THClient::new()
  let desc = need(client.as_nsobject().description(), "description")
  assert_true(desc.length() > 0)
  let as_obj = client.as_nsobject()
  assert_true(@ThreadNetwork.THClient::cast(as_obj) is Some(_))
  assert_true(@ThreadNetwork.THCredentials::cast(as_obj) is None)
  // Availability twins are callable without entitlement.
  ignore(
    @ThreadNetwork.THClient::enable_credential_sharing_mode_for_extended_panid_async_available(),
  )
  ignore(
    @ThreadNetwork.THClient::retrieve_active_credentials_for_nearby_networks_async_available(),
  )
}

///|
test "THClient and THCredentials class metadata, secure coding, and selectors" {
  guard @ThreadNetwork.THClient::static_class() is Some(_) else { return }
  assert_true(@ThreadNetwork.THCredentials::static_class() is Some(_))
  assert_true(@ThreadNetwork.THCredentials::supports_secure_coding())
  assert_true(
    @ThreadNetwork.THClient::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"retrievePreferredCredentials:"),
    ),
  )
  assert_true(
    @ThreadNetwork.THClient::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"isPreferredNetworkAvailableWithCompletion:"),
    ),
  )
  for
    sel in [
      b"networkName", b"extendedPANID", b"borderAgentID", b"activeOperationalDataSet",
      b"channel", b"panID", b"PSKC",
    ] {
    assert_true(
      @ThreadNetwork.THCredentials::instances_respond_to_selector(
        @Objc2Runtime.sel_register(sel),
      ),
    )
  }
}
