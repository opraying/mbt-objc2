///|
/// Black-box ImageCaptureCore. No objc2 `src/tests`. Offline:
/// `ICDeviceBrowser` configuration (never started, so no device access or
/// TCC), `@sym:` string constants, and enum values against the SDK headers.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "ICDeviceBrowser browsedDeviceTypeMask round-trip without browsing" {
  let browser = need(@ImageCaptureCore.ICDeviceBrowser::new(), "ICDeviceBrowser")
  assert_false(browser.is_browsing())
  assert_false(browser.is_suspended())
  assert_true(browser.preferred_device() is None)
  assert_true(browser.delegate() is None)
  // Default mask is local cameras.
  assert_eq(
    browser.browsed_device_type_mask(),
    @ImageCaptureCore.ICDeviceTypeMaskCamera |
    @ImageCaptureCore.ICDeviceLocationTypeMaskLocal,
  )
  let mask = @ImageCaptureCore.ICDeviceTypeMaskScanner |
    @ImageCaptureCore.ICDeviceLocationTypeMaskShared |
    @ImageCaptureCore.ICDeviceLocationTypeMaskBonjour
  browser.set_browsed_device_type_mask(mask)
  assert_eq(browser.browsed_device_type_mask(), 1538UL)
  // Nothing is discovered before -start.
  match browser.devices() {
    None => ()
    Some(devs) => assert_eq(devs.count(), 0UL)
  }
  assert_false(browser.is_browsing())
}

///|
test "ImageCaptureCore string constants" {
  let s = fn(o : @Foundation.NSString?, what : String) { need(o, what).to_str() }
  assert_eq(s(@ImageCaptureCore.ic_transport_type_usb(), "USB"), "ICTransportTypeUSB")
  assert_eq(
    s(@ImageCaptureCore.ic_transport_type_mass_storage(), "MassStorage"),
    "ICTransportTypeMassStorage",
  )
  assert_eq(s(@ImageCaptureCore.ic_error_domain(), "ICErrorDomain"), "com.apple.ImageCaptureCore")
  assert_eq(s(@ImageCaptureCore.ic_delete_successful(), "ICDeleteSuccessful"), "ICDeleteSuccessful")
  assert_eq(s(@ImageCaptureCore.ic_overwrite(), "ICOverwrite"), "ICOverwrite")
}

///|
test "ImageCaptureCore enum values match ICCommonConstants.h" {
  assert_eq(@ImageCaptureCore.ICDeviceTypeCamera, 1UL)
  assert_eq(@ImageCaptureCore.ICDeviceTypeScanner, 2UL)
  assert_eq(@ImageCaptureCore.ICDeviceLocationTypeLocal, 0x100UL)
  assert_eq(@ImageCaptureCore.ICDeviceLocationTypeBluetooth, 0x800UL)
  assert_eq(@ImageCaptureCore.ICDeviceLocationTypeMaskRemote, 0xFE00UL)
  assert_eq(@ImageCaptureCore.ICEXIFOrientation8, 8UL)
  assert_eq(@ImageCaptureCore.ICReturnCodeThumbnailOffset, -21000L)
  assert_eq(@ImageCaptureCore.ICReturnConnectionDriverExited, -21350L)
  assert_eq(@ImageCaptureCore.ICLegacyReturnCodeCommunicationErr, -9900L)
}