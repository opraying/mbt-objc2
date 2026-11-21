///|
/// Black-box DeviceDiscoveryExtension. No objc2 `src/tests`. `DDDevice`
/// designated init + property round-trips, `DDDeviceEvent`, the
/// `DD*ToString` C functions, protocol string / error-domain constants, and
/// enum values against `DDDevice.h` / `DDErrors.h` / `DDEvent.h`. A
/// `DDDiscoverySession` only exists inside an extension, so `reportEvent:`
/// is not called. Runs on macOS and ios-sim. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `DD*ToString` return a bare `NullableObject` (an `NSString *`).
fn c_str(p : @Foundation.NSString?, what : String) -> String {
  need(p, what).to_str()
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn new_device() -> @DeviceDiscoveryExtension.DDDevice {
  let alloc = need(@DeviceDiscoveryExtension.DDDevice::alloc(), "DDDevice::alloc")
  need(
    alloc.init_with_display_name_category_protocol_type_identifier(
      ns("Living Room TV"),
      @DeviceDiscoveryExtension.DDDeviceCategoryTV,
      need(@UniformTypeIdentifiers.ut_type_data(), "UTTypeData"),
      ns("dev-0001"),
    ),
    "initWithDisplayName:category:protocolType:identifier:",
  )
}

///|
test "DD*ToString C functions" {
  let m = @DeviceDiscoveryExtension.dd_device_protocol_to_string
  assert_eq(c_str(m(@DeviceDiscoveryExtension.DDDeviceProtocolInvalid), "protocol"), "Invalid")
  assert_eq(c_str(m(@DeviceDiscoveryExtension.DDDeviceProtocolDIAL), "protocol"), "DIAL")
  assert_eq(
    c_str(
      @DeviceDiscoveryExtension.dd_device_category_to_string(
        @DeviceDiscoveryExtension.DDDeviceCategoryTV,
      ),
      "category",
    ),
    "TV",
  )
  assert_true(@DeviceDiscoveryExtension.DDDevice::hash() != 0UL)
}

///|
test "DD constants match the headers" {
  assert_eq(
    need(@DeviceDiscoveryExtension.dd_device_protocol_string_dial(), "DIAL").to_str(),
    "DIAL",
  )
  assert_eq(
    need(@DeviceDiscoveryExtension.dd_device_protocol_string_invalid(), "Invalid").to_str(),
    "Invalid",
  )
  assert_eq(
    need(@DeviceDiscoveryExtension.dd_error_domain(), "DDErrorDomain").to_str(),
    "DDErrorDomain",
  )
  assert_eq(@DeviceDiscoveryExtension.DDDeviceStateActivated, 20L)
  assert_eq(@DeviceDiscoveryExtension.DDDeviceStateAuthorized, 25L)
  assert_eq(@DeviceDiscoveryExtension.DDErrorCodeUnknown, 350000L)
  assert_eq(@DeviceDiscoveryExtension.DDErrorCodeMissingEntitlement, 350005L)
  assert_eq(@DeviceDiscoveryExtension.DDEventTypeDeviceFound, 40L)
  assert_eq(@DeviceDiscoveryExtension.DDDeviceSupports::bluetooth_hid().bits(), 8L)
  assert_eq(@DeviceDiscoveryExtension.DDDeviceWiFiAwareServiceRolePublisher, 20L)
}

///|
test "DDDevice designated init and property round-trips" {
  let d = new_device()
  assert_eq(need(d.display_name(), "displayName").to_str(), "Living Room TV")
  assert_eq(need(d.identifier(), "identifier").to_str(), "dev-0001")
  assert_eq(d.category(), @DeviceDiscoveryExtension.DDDeviceCategoryTV)
  assert_eq(
    need(need(d.protocol_type(), "protocolType").identifier(), "id").to_str(),
    "public.data",
  )

  d.set_display_name(ns("Bedroom TV"))
  d.set_category(@DeviceDiscoveryExtension.DDDeviceCategoryHiFiSpeaker)
  d.set_state(@DeviceDiscoveryExtension.DDDeviceStateActivated)
  d.set_protocol(@DeviceDiscoveryExtension.DDDeviceProtocolDIAL)
  d.set_media_playback_state(@DeviceDiscoveryExtension.DDDeviceMediaPlaybackStatePlaying)
  d.set_media_content_title(Some(ns("Nocturne")))
  d.set_media_content_subtitle(Some(ns("Op. 9 No. 2")))
  d.set_supports_grouping(true)
  d.set_ssid(Some(ns("objc2-net")))
  d.set_txt_record_data(@Foundation.NSData::from_bytes(b"\x04a=b1"))
  assert_eq(need(d.display_name(), "displayName").to_str(), "Bedroom TV")
  assert_eq(d.category(), 0L)
  assert_eq(d.state(), 20L)
  assert_eq(d.protocol(), 1L)
  assert_eq(d.media_playback_state(), 2L)
  assert_eq(need(d.media_content_title(), "title").to_str(), "Nocturne")
  assert_eq(need(d.media_content_subtitle(), "subtitle").to_str(), "Op. 9 No. 2")
  assert_true(d.supports_grouping())
  assert_eq(need(d.ssid(), "ssid").to_str(), "objc2-net")
  assert_eq(need(d.txt_record_data(), "txt").to_bytes(), b"\x04a=b1")
  let bt = need(@Foundation.NSUUID::random(), "NSUUID")
  d.set_bluetooth_identifier(Some(bt))
  assert_eq(need(d.bluetooth_identifier(), "bt").to_str(), bt.to_str())
  d.set_url(need(@Foundation.NSURL::parse("http://192.168.1.20:8008/apps"), "NSURL"))
  assert_eq(need(need(d.url(), "url").absolute_str(), "abs"), "http://192.168.1.20:8008/apps")
  d.set_media_content_title(None)
  assert_true(d.media_content_title() is None)
}

///|
test "DDDeviceEvent wraps type and device" {
  let d = new_device()
  let alloc = need(@DeviceDiscoveryExtension.DDDeviceEvent::alloc(), "DDDeviceEvent::alloc")
  let ev = need(
    alloc.init_with_event_type_device(
      @DeviceDiscoveryExtension.DDEventTypeDeviceChanged,
      d,
    ),
    "initWithEventType:device:",
  )
  assert_eq(ev.event_type(), 42L)
  let back = need(ev.device(), "device")
  assert_eq(need(back.identifier(), "identifier").to_str(), "dev-0001")
}