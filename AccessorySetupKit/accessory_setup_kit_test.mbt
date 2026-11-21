///|
/// Black-box AccessorySetupKit. No objc2 `src/tests` (lib.rs only).
/// iOS 18+ only: on macOS the classes are absent (`static_class()` is
/// `None`) and the live tests return early; on the iOS Simulator they
/// round-trip offline value objects (`ASDiscoveryDescriptor`,
/// `ASPropertyCompareString`, `ASAccessorySettings`,
/// `ASPickerDisplaySettings`, `ASMigrationDisplayItem`). Sessions and the
/// picker need UI / user consent and are not exercised.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn has_kit() -> Bool {
  @AccessorySetupKit.ASDiscoveryDescriptor::static_class() is Some(_)
}

///|
test "AccessorySetupKit classes are present together or absent together" {
  let present = has_kit()
  assert_eq(@AccessorySetupKit.ASAccessory::static_class() is Some(_), present)
  assert_eq(
    @AccessorySetupKit.ASAccessorySession::static_class() is Some(_),
    present,
  )
  assert_eq(
    @AccessorySetupKit.ASAccessorySettings::static_class() is Some(_),
    present,
  )
  assert_eq(
    @AccessorySetupKit.ASPickerDisplayItem::static_class() is Some(_),
    present,
  )
}

///|
test "ASDiscoveryDescriptor Bluetooth and Wi-Fi properties round-trip" {
  guard has_kit() else { return }
  let d = need(@AccessorySetupKit.ASDiscoveryDescriptor::new(), "descriptor")
  d.set_bluetooth_company_identifier(0x004C)
  assert_eq(d.bluetooth_company_identifier(), 0x004C)
  d.set_bluetooth_name_substring(Some(@Foundation.NSString::of("Lamp")))
  assert_eq(need(d.bluetooth_name_substring(), "name substring").to_str(), "Lamp")
  d.set_bluetooth_name_substring_compare_options(
    @Foundation.NSStringCompareOptions::case_insensitive_search(),
  )
  assert_eq(
    d.bluetooth_name_substring_compare_options(),
    @Foundation.NSStringCompareOptions::case_insensitive_search(),
  )
  d.set_bluetooth_range(@AccessorySetupKit.ASDiscoveryDescriptorRangeImmediate)
  assert_eq(d.bluetooth_range(), 10L)
  d.set_supported_options(
    @AccessorySetupKit.ASAccessorySupportOptions::bluetooth_pairing_le() |
    @AccessorySetupKit.ASAccessorySupportOptions::bluetooth_hid(),
  )
  assert_eq(d.supported_options().bits(), 10L)
  let blob = need(@Foundation.NSData::from_bytes(b"\x01\x02\x03"), "blob")
  let mask = need(@Foundation.NSData::from_bytes(b"\xff\xff\x00"), "mask")
  d.set_bluetooth_manufacturer_data_blob(Some(blob))
  d.set_bluetooth_manufacturer_data_mask(Some(mask))
  assert_eq(
    need(d.bluetooth_manufacturer_data_blob(), "blob").to_bytes(),
    b"\x01\x02\x03",
  )
  assert_eq(
    need(d.bluetooth_manufacturer_data_mask(), "mask").to_bytes(),
    b"\xff\xff\x00",
  )
  d.set_ssid(Some(@Foundation.NSString::of("Lamp-Setup")))
  assert_eq(need(d.ssid(), "ssid").to_str(), "Lamp-Setup")
  d.set_ssid(None)
  assert_true(d.ssid() is None)
  d.set_ssid_prefix(Some(@Foundation.NSString::of("Lamp-")))
  assert_eq(need(d.ssid_prefix(), "ssid_prefix").to_str(), "Lamp-")
}

///|
test "ASPropertyCompareString and Wi-Fi Aware matchers" {
  guard has_kit() else { return }
  let alloc = need(@AccessorySetupKit.ASPropertyCompareString::alloc(), "alloc")
  let cmp = need(
    alloc.init_with_string_compare_options(
      @Foundation.NSString::of("Acme"),
      compare_options=@Foundation.NSStringCompareOptions::case_insensitive_search(),
    ),
    "initWithString:compareOptions:",
  )
  assert_eq(need(cmp.string(), "string").to_str(), "Acme")
  assert_eq(
    cmp.compare_options(),
    @Foundation.NSStringCompareOptions::case_insensitive_search(),
  )
  let d = need(@AccessorySetupKit.ASDiscoveryDescriptor::new(), "descriptor")
  d.set_wifi_aware_service_name(Some(@Foundation.NSString::of("_acme._tcp")))
  assert_eq(need(d.wifi_aware_service_name(), "service").to_str(), "_acme._tcp")
  d.set_wifi_aware_service_role(
    @AccessorySetupKit.ASDiscoveryDescriptorWiFiAwareServiceRolePublisher,
  )
  assert_eq(d.wifi_aware_service_role(), 20L)
  d.set_wifi_aware_vendor_name_match(Some(cmp))
  let back = need(d.wifi_aware_vendor_name_match(), "vendor match")
  assert_eq(need(back.string(), "vendor string").to_str(), "Acme")
}

///|
test "ASAccessorySettings, ASPickerDisplaySettings, ASMigrationDisplayItem" {
  guard has_kit() else { return }
  let s = need(@AccessorySetupKit.ASAccessorySettings::default_settings(), "defaultSettings")
  assert_true(s.ssid() is None)
  s.set_ssid(Some(@Foundation.NSString::of("Home")))
  assert_eq(need(s.ssid(), "ssid").to_str(), "Home")
  let bridge = need(@Foundation.NSData::from_bytes(b"\xaa\xbb"), "bridge")
  s.set_bluetooth_transport_bridging_identifier(Some(bridge))
  assert_eq(
    need(s.bluetooth_transport_bridging_identifier(), "bridging").to_bytes(),
    b"\xaa\xbb",
  )
  let p = need(
    @AccessorySetupKit.ASPickerDisplaySettings::default_settings(),
    "picker defaultSettings",
  )
  p.set_discovery_timeout(@AccessorySetupKit.as_picker_display_settings_discovery_timeout_long())
  assert_eq(
    p.discovery_timeout(),
    @AccessorySetupKit.as_picker_display_settings_discovery_timeout_long(),
  )
  p.set_options(
    @AccessorySetupKit.ASPickerDisplaySettingsOptions::filter_discovery_results(),
  )
  assert_eq(p.options().bits(), 1L)
  assert_true(
    @AccessorySetupKit.as_picker_display_settings_discovery_timeout_short() <
    @AccessorySetupKit.as_picker_display_settings_discovery_timeout_long(),
  )
  let m = need(@AccessorySetupKit.ASMigrationDisplayItem::new(), "migration")
  let id = need(@Foundation.NSUUID::random(), "uuid")
  m.set_peripheral_identifier(Some(id))
  assert_eq(need(m.peripheral_identifier(), "peripheral").to_str(), id.to_str())
  m.set_hotspot_ssid(Some(@Foundation.NSString::of("Cam-AP")))
  assert_eq(need(m.hotspot_ssid(), "hotspot").to_str(), "Cam-AP")
  m.as_aspickerdisplayitem().set_setup_options(
    @AccessorySetupKit.ASPickerDisplayItemSetupOptions::rename(),
  )
  assert_eq(m.as_aspickerdisplayitem().setup_options().bits(), 1L)
}

///|
test "ASErrorDomain and enum values match AccessorySetupKit headers" {
  assert_eq(@AccessorySetupKit.ASErrorCodeUserCancelled, 700L)
  assert_eq(@AccessorySetupKit.ASErrorCodePickerAlreadyActive, 500L)
  assert_eq(@AccessorySetupKit.ASAccessoryStateAuthorized, 20L)
  assert_eq(@AccessorySetupKit.ASAccessoryEventTypeActivated, 10L)
  assert_eq(@AccessorySetupKit.ASAccessoryEventTypePickerDidDismiss, 50L)
  assert_eq(@AccessorySetupKit.ASAccessorySupportOptions::bluetooth_transport_bridging().bits(), 4L)
  guard has_kit() else { return }
  assert_eq(
    need(@AccessorySetupKit.as_error_domain(), "ASErrorDomain").to_str(),
    "ASErrorDomain",
  )
}