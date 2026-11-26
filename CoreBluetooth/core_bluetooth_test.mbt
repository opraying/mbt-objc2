///|
/// Black-box CoreBluetooth. No objc2 `src/tests` (lib.rs only). Offline
/// GATT model: `CBUUID` string / data / NSUUID round-trips, mutable
/// service / characteristic / descriptor construction, and the header
/// constants. No central / peripheral manager is instantiated: that asks
/// for Bluetooth (TCC) permission. Only the class-level `authorization`
/// status is read.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn uuid(s : String) -> @CoreBluetooth.CBUUID {
  @CoreBluetooth.CBUUID::uuid_with_string(s)
}

///|
test "CBUUID 16-bit, 128-bit, data, and NSUUID round-trips" {
  let hr = uuid("180D")
  assert_eq(hr.uuid_string(), "180D")
  assert_eq(hr.data().to_bytes(), b"\x18\x0d")
  let from_data = @CoreBluetooth.CBUUID::uuid_with_data(
    @Foundation.NSData::from_bytes(b"\x2a\x37"),
  )
  assert_eq(from_data.uuid_string(), "2A37")
  assert_true(from_data.as_nsobject().is_equal(uuid("2a37").as_nsobject()))
  assert_false(from_data.as_nsobject().is_equal(hr.as_nsobject()))
  let text = "6E400001-B5A3-F393-E0A9-E50E24DCCA9E"
  let ns_uuid = need(@Foundation.NSUUID::from_string(text), "NSUUID")
  let full = @CoreBluetooth.CBUUID::uuid_with_nsuuid(ns_uuid)
  assert_eq(full.uuid_string(), text)
  assert_eq(full.data().len(), 16L)
  assert_true(full.as_nsobject().is_equal(uuid(text).as_nsobject()))
}

///|
test "CBMutableService, CBMutableCharacteristic, CBMutableDescriptor" {
  let props = @CoreBluetooth.CBCharacteristicProperties::read() |
    @CoreBluetooth.CBCharacteristicProperties::notify()
  let perms = @CoreBluetooth.CBAttributePermissions::readable()
  let chr = @CoreBluetooth.CBMutableCharacteristic::alloc().init_with_type(
    uuid("2A37"),
    properties=props,
    permissions=perms,
  )
  assert_eq(chr.properties().bits(), 18L)
  assert_eq(chr.permissions().bits(), 1L)
  assert_true(chr.value() is None)
  chr.set_value(Some(@Foundation.NSData::from_bytes(b"\x00\x48")))
  assert_eq(need(chr.value(), "value").to_bytes(), b"\x00\x48")
  chr.set_properties(props | @CoreBluetooth.CBCharacteristicProperties::write())
  assert_eq(chr.as_cbcharacteristic().properties().bits(), 26L)
  let desc_uuid = uuid(
    need(
      @CoreBluetooth.cbuuid_characteristic_user_description_string(),
      "CBUUIDCharacteristicUserDescriptionString",
    ),
  )
  let desc = @CoreBluetooth.CBMutableDescriptor::alloc().init_with_type(
    desc_uuid,
    value=@Foundation.NSString::of("Heart Rate").as_nsobject(),
  )
  let desc_val : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(desc.as_cbdescriptor().value(), "descriptor value")),
    "cast descriptor value",
  )
  assert_eq(desc_val.to_string(), "Heart Rate")
  chr.set_descriptors(
    Some(@Foundation.NSArrayOf::from_array([desc.as_cbdescriptor()])),
  )
  assert_eq(need(chr.descriptors(), "descriptors").count(), 1UL)

  let svc = @CoreBluetooth.CBMutableService::alloc().init_with_type(
    uuid("180D"),
    primary=true,
  )
  assert_true(svc.as_cbservice().is_primary())
  assert_true(svc.characteristics() is None)
  svc.set_characteristics(
    Some(@Foundation.NSArrayOf::from_array([chr.as_cbcharacteristic()])),
  )
  assert_eq(need(svc.characteristics(), "characteristics").count(), 1UL)
  let svc_uuid = svc.as_cbattribute().uuid()
  assert_eq(svc_uuid.uuid_string(), "180D")
  let chr_uuid = chr.as_cbattribute().uuid()
  assert_eq(chr_uuid.uuid_string(), "2A37")
}

///|
test "CoreBluetooth constants and class-level authorization" {
  assert_eq(
    need(@CoreBluetooth.cb_error_domain(), "CBErrorDomain"),
    "CBErrorDomain",
  )
  assert_eq(
    need(@CoreBluetooth.cbatt_error_domain(), "CBATTErrorDomain"),
    "CBATTErrorDomain",
  )
  assert_eq(
    need(
      @CoreBluetooth.cbuuid_client_characteristic_configuration_string(),
      "CCCD",
    ),
    "2902",
  )
  assert_eq(
    need(@CoreBluetooth.cbuuid_characteristic_user_description_string(), "CUD"),
    "2901",
  )
  assert_eq(
    need(@CoreBluetooth.cb_advertisement_data_local_name_key(), "local name"),
    "kCBAdvDataLocalName",
  )
  assert_eq(@CoreBluetooth.CBManagerStatePoweredOn, 5L)
  assert_eq(@CoreBluetooth.CBErrorConnectionTimeout, 6L)
  assert_eq(@CoreBluetooth.CBATTErrorInsufficientEncryption, 15L)
  assert_eq(@CoreBluetooth.CBCharacteristicProperties::indicate().bits(), 32L)
  // CBManagerAuthorization: NotDetermined 0 .. AllowedAlways 3. Reading the
  // class property does not prompt.
  let auth = @CoreBluetooth.CBCentralManager::authorization()
  assert_true(auth.0 >= 0L && auth.0 <= 3L)
}
