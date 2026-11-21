///|
/// Black-box IOUSBHost. No objc2 `src/tests` (lib.rs only: `uuid_t` and
/// bit macros, no tests). No device is attached in CI, so tests stay on the
/// offline surface: the class tree, `+createMatchingDictionary...` built
/// from `NSNumber` arguments and read back as a `CFDictionary`, the
/// `NSError **` failure for `IO_OBJECT_NULL`, and the key / domain / option
/// constants against `IOUSBHostDefinitions.h`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn num(v : Int64) -> @Foundation.NSNumber {
  need(@Foundation.NSNumber::new_i64(v), "NSNumber")
}

///|
fn[D : @CoreFoundation.AsCFDictionary] dict_i64(dict : D, key : @Foundation.NSString?) -> Int64 {
  let key = need(key, "matching key")
  let v = need(
    @CoreFoundation.cf_dictionary_get(dict, @Objc2Runtime.bridge_to_cf(key).raw()),
    "dict[key]",
  )
  @CoreFoundation.cf_number_get_i64(@CoreFoundation.CFNumber::from_cftype(v))
}

///|
test "IOUSBHostObject class" {
  assert_true(@IOUSBHost.IOUSBHostObject::hash() != 0UL)
  assert_true(@IOUSBHost.IOUSBHostDevice::hash() != 0UL)
  let root = need(@IOUSBHost.IOUSBHostObject::static_class(), "IOUSBHostObject")
  assert_true(@IOUSBHost.IOUSBHostDevice::is_subclass_of_class(root))
  assert_true(@IOUSBHost.IOUSBHostInterface::is_subclass_of_class(root))
  let io_source = need(@IOUSBHost.IOUSBHostIOSource::static_class(), "IOSource")
  assert_true(@IOUSBHost.IOUSBHostPipe::is_subclass_of_class(io_source))
  assert_false(@IOUSBHost.IOUSBHostPipe::is_subclass_of_class(root))
}

///|
test "IOUSBHostDevice createMatchingDictionary round-trips vendor / product / class" {
  let raw = @IOUSBHost.IOUSBHostDevice::create_matching_dictionary_with_vendor_id_product_id_bcd_device_device_class_device_subclass_device_protocol_speed_product_id_array(
    Some(num(0x05ACL)),
    Some(num(0x12A8L)),
    None,
    Some(num(9L)),
    None,
    None,
    None,
    None,
  )
  assert_false(@Objc2Runtime.cftype_is_null(raw))
  // Returned as CFMutableDictionaryRef (+1).
  let dict = need(
    @Objc2Runtime.CFRetained::adopt(raw),
    "matching dict",
  )
  let d = dict.raw()
  assert_eq(dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_vendor_id()), 0x05ACL)
  assert_eq(dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_product_id()), 0x12A8L)
  assert_eq(dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_device_class()), 9L)
  // Unset criteria are absent.
  assert_true(
    @CoreFoundation.cf_dictionary_get(
      d,
      @Objc2Runtime.bridge_to_cf(
        need(@IOUSBHost.iousb_host_matching_property_key_speed(), "speed"),
      ).raw(),
    )
    is None,
  )
}

///|
test "IOUSBHostInterface createMatchingDictionary carries interface fields" {
  let raw = @IOUSBHost.IOUSBHostInterface::create_matching_dictionary_with_vendor_id_product_id_bcd_device_interface_number_configuration_value_interface_class_interface_subclass_interface_protocol_speed_product_id_array(
    Some(num(0x1234L)),
    None,
    None,
    Some(num(2L)),
    Some(num(1L)),
    Some(num(3L)),
    None,
    None,
    None,
    None,
  )
  let dict = need(
    @Objc2Runtime.CFRetained::adopt(raw),
    "matching dict",
  )
  let d = dict.raw()
  assert_eq(dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_vendor_id()), 0x1234L)
  assert_eq(
    dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_interface_number()),
    2L,
  )
  assert_eq(
    dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_configuration_value()),
    1L,
  )
  assert_eq(dict_i64(d, @IOUSBHost.iousb_host_matching_property_key_interface_class()), 3L)
}

///|
test "IOUSBHostDevice initWithIOService:IO_OBJECT_NULL fails with an NSError" {
  let handler = fn(_obj, _message_type : UInt, _arg) { () }
  let dev = need(@IOUSBHost.IOUSBHostDevice::alloc(), "alloc").as_iousbhostobject()
  try dev.init_with_io_service_queue_error_interest_handler(0, None, handler) catch {
    @Objc2Runtime.Failed(e) => {
      let err = @Foundation.NSError::from_runtime(e)
      assert_eq(
        err.domain_str(),
        need(@IOUSBHost.iousb_host_error_domain(), "domain").to_str(),
      )
      assert_true(err.code() != 0L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => abort("IO_OBJECT_NULL produced a device")
    None => abort("nil without error")
  }
}

///|
test "IOUSBHost constants match IOUSBHostDefinitions.h" {
  assert_eq(
    need(@IOUSBHost.iousb_host_matching_property_key_vendor_id(), "vid").to_str(),
    "idVendor",
  )
  assert_eq(
    need(@IOUSBHost.iousb_host_matching_property_key_product_id(), "pid").to_str(),
    "idProduct",
  )
  assert_eq(
    need(@IOUSBHost.iousb_host_property_key_location_id(), "locationID").to_str(),
    "locationID",
  )
  assert_eq(need(@IOUSBHost.iousb_host_error_domain(), "domain").to_str(), "IOUSBHostErrorDomain")
  assert_eq(@IOUSBHost.iousb_host_default_control_completion_timeout(), 5.0)
  assert_true(@IOUSBHost.iousb_host_version_number() > 0.0)
  assert_eq(@IOUSBHost.IOUSBHostObjectInitOptions::device_seize().bits(), 2L)
  assert_eq(@IOUSBHost.IOUSBHostAbortOptionSynchronous, 1UL)
  assert_eq(@IOUSBHost.IOUSBHostCIMessageTypePortEvent, 8U)
}