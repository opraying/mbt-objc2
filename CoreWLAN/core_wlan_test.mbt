///|
/// Black-box CoreWLAN. No objc2 `src/tests`; offline
/// `CWMutableNetworkProfile` / `CWMutableConfiguration` round-trips and
/// copies, shared Wi-Fi client interface names, enum values vs
/// `CoreWLANTypes.h`. Does not scan, associate, read SSID (location TCC),
/// or touch the keychain. No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn profile(
  ssid : Bytes,
  security : Int64,
) -> @CoreWLAN.CWMutableNetworkProfile {
  let p = need(
    @CoreWLAN.CWMutableNetworkProfile::network_profile(),
    "CWMutableNetworkProfile",
  )
  p.set_ssid_data(@Foundation.NSData::from_bytes(ssid))
  p.set_security(security)
  p
}

///|
test "CWWiFiClient shared interface names" {
  let client = need(@CoreWLAN.CWWiFiClient::shared_wi_fi_client(), "CWWiFiClient")
  match client.interface_names() {
    None => abort("interfaceNames")
    Some(names) => ignore(names.count())
  }
  assert_true(@CoreWLAN.CWWiFiClient::interface_names_cls() is Some(_))
}

///|
test "CWMutableNetworkProfile ssidData, security, copy, equality" {
  // macOS 26 normalizes WPA2Personal (4) to WPA3Transition (13); use WPA3Personal.
  let p = profile(b"MoonNet", @CoreWLAN.kCWSecurityWPA3Personal)
  assert_eq(need(p.ssid_data(), "ssidData").to_bytes(), b"MoonNet")
  assert_eq(p.security(), @CoreWLAN.kCWSecurityWPA3Personal)
  let immutable = need(
    @CoreWLAN.CWNetworkProfile::network_profile_with_network_profile(
      p.as_cwnetworkprofile(),
    ),
    "networkProfileWithNetworkProfile",
  )
  assert_eq(need(immutable.ssid(), "ssid").to_str(), "MoonNet")
  assert_eq(immutable.security(), 11L)
  assert_true(immutable.is_equal_to_network_profile(p.as_cwnetworkprofile()))
  let other = profile(b"OtherNet", @CoreWLAN.kCWSecurityNone)
  assert_false(immutable.is_equal_to_network_profile(other.as_cwnetworkprofile()))
}

///|
test "CWMutableConfiguration flags and network profiles" {
  let cfg = need(
    @CoreWLAN.CWMutableConfiguration::configuration(),
    "CWMutableConfiguration",
  )
  cfg.set_require_administrator_for_association(true)
  cfg.set_require_administrator_for_power(false)
  cfg.set_require_administrator_for_ibss_mode(true)
  cfg.set_remember_joined_networks(false)
  assert_true(cfg.require_administrator_for_association())
  assert_false(cfg.require_administrator_for_power())
  assert_true(cfg.require_administrator_for_ibss_mode())
  assert_false(cfg.remember_joined_networks())

  let a = profile(b"Alpha", @CoreWLAN.kCWSecurityWPA3Personal)
  let b = profile(b"Beta", @CoreWLAN.kCWSecurityNone)
  cfg.set_network_profiles(
    @Foundation.NSOrderedSetOf::from_array([a.as_cwnetworkprofile(), b.as_cwnetworkprofile()]),
  )
  let profiles = need(cfg.network_profiles(), "networkProfiles")
  assert_eq(profiles.count(), 2UL)
  let first = need(profiles.object_at_index(0UL), "profiles[0]")
  assert_eq(need(first.ssid(), "first ssid").to_str(), "Alpha")
  assert_eq(first.security(), @CoreWLAN.kCWSecurityWPA3Personal)

  let copy = need(
    @CoreWLAN.CWConfiguration::configuration_with_configuration(
      cfg.as_cwconfiguration(),
    ),
    "configurationWithConfiguration",
  )
  assert_true(copy.is_equal_to_configuration(cfg.as_cwconfiguration()))
  assert_true(copy.require_administrator_for_association())
  cfg.set_remember_joined_networks(true)
  assert_false(copy.is_equal_to_configuration(cfg.as_cwconfiguration()))
}

///|
test "CoreWLAN enum values and constants" {
  assert_eq(@CoreWLAN.kCWSecurityNone, 0L)
  assert_eq(@CoreWLAN.kCWSecurityWPA2Personal, 4L)
  assert_eq(@CoreWLAN.kCWSecurityWPA3Transition, 13L)
  assert_eq(@CoreWLAN.kCWPHYMode11ax, 6L)
  assert_eq(@CoreWLAN.kCWInterfaceModeHostAP, 3L)
  assert_eq(@CoreWLAN.kCWInvalidParameterErr, -3900L)
  assert_eq(@CoreWLAN.CWEventTypeLinkQualityDidChange, 6L)
  assert_eq(need(@CoreWLAN.cw_error_domain(), "CWErrorDomain").to_str(), "com.apple.coreWLAN.error")
}