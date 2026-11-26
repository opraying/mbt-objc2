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
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn new_device() -> @DeviceDiscoveryExtension.DDDevice {
  let alloc = @DeviceDiscoveryExtension.DDDevice::alloc()
  alloc.init_with_display_name(
    ns("Living Room TV"),
    category=@DeviceDiscoveryExtension.DDDeviceCategoryTV,
    protocol_type=need(@UniformTypeIdentifiers.ut_type_data(), "UTTypeData"),
    identifier=ns("dev-0001"),
  )
}

///|
test "DD*ToString C functions" {
  let m = @DeviceDiscoveryExtension.dd_device_protocol_to_string
  assert_eq(m(@DeviceDiscoveryExtension.DDDeviceProtocolInvalid), "Invalid")
  assert_eq(m(@DeviceDiscoveryExtension.DDDeviceProtocolDIAL), "DIAL")
  assert_eq(
    @DeviceDiscoveryExtension.dd_device_category_to_string(
      @DeviceDiscoveryExtension.DDDeviceCategoryTV,
    ),
    "TV",
  )
  assert_true(@DeviceDiscoveryExtension.DDDevice::hash() != 0UL)
}

///|
test "DD constants match the headers" {
  assert_eq(
    need(@DeviceDiscoveryExtension.dd_device_protocol_string_dial(), "DIAL"),
    "DIAL",
  )
  assert_eq(
    need(
      @DeviceDiscoveryExtension.dd_device_protocol_string_invalid(),
      "Invalid",
    ),
    "Invalid",
  )
  assert_eq(
    need(@DeviceDiscoveryExtension.dd_error_domain(), "DDErrorDomain"),
    "DDErrorDomain",
  )
  assert_eq(@DeviceDiscoveryExtension.DDDeviceStateActivated, 20L)
  assert_eq(@DeviceDiscoveryExtension.DDDeviceStateAuthorized, 25L)
  assert_eq(@DeviceDiscoveryExtension.DDErrorCodeUnknown, 350000L)
  assert_eq(@DeviceDiscoveryExtension.DDErrorCodeMissingEntitlement, 350005L)
  assert_eq(@DeviceDiscoveryExtension.DDEventTypeDeviceFound, 40L)
  assert_eq(
    @DeviceDiscoveryExtension.DDDeviceSupports::bluetooth_hid().bits(),
    8L,
  )
  assert_eq(
    @DeviceDiscoveryExtension.DDDeviceWiFiAwareServiceRolePublisher,
    20L,
  )
}

///|
test "DDDevice designated init and property round-trips" {
  let d = new_device()
  assert_eq(d.display_name(), "Living Room TV")
  assert_eq(d.identifier(), "dev-0001")
  assert_eq(d.category(), @DeviceDiscoveryExtension.DDDeviceCategoryTV)
  assert_eq(d.protocol_type().identifier(), "public.data")

  d.set_display_name(ns("Bedroom TV"))
  d.set_category(@DeviceDiscoveryExtension.DDDeviceCategoryHiFiSpeaker)
  d.set_state(@DeviceDiscoveryExtension.DDDeviceStateActivated)
  d.set_protocol(@DeviceDiscoveryExtension.DDDeviceProtocolDIAL)
  d.set_media_playback_state(
    @DeviceDiscoveryExtension.DDDeviceMediaPlaybackStatePlaying,
  )
  d.set_media_content_title(Some(ns("Nocturne")))
  d.set_media_content_subtitle(Some(ns("Op. 9 No. 2")))
  d.set_supports_grouping(true)
  d.set_ssid(Some(ns("objc2-net")))
  d.set_txt_record_data(Some(@Foundation.NSData::from_bytes(b"\x04a=b1")))
  assert_eq(d.display_name(), "Bedroom TV")
  assert_eq(d.category(), 0L)
  assert_eq(d.state(), 20L)
  assert_eq(d.protocol(), 1L)
  assert_eq(d.media_playback_state(), 2L)
  assert_eq(need(d.media_content_title(), "title"), "Nocturne")
  assert_eq(need(d.media_content_subtitle(), "subtitle"), "Op. 9 No. 2")
  assert_true(d.supports_grouping())
  assert_eq(need(d.ssid(), "ssid"), "objc2-net")
  assert_eq(need(d.txt_record_data(), "txt").to_bytes(), b"\x04a=b1")
  let bt = @Foundation.NSUUID::random()
  d.set_bluetooth_identifier(Some(bt))
  assert_eq(need(d.bluetooth_identifier(), "bt").to_str(), bt.to_str())
  d.set_url(
    need(@Foundation.NSURL::parse("http://192.168.1.20:8008/apps"), "NSURL"),
  )
  assert_eq(
    need(d.url().absolute_str(), "abs"),
    "http://192.168.1.20:8008/apps",
  )
  d.set_media_content_title(None)
  assert_true(d.media_content_title() is None)
}

///|
test "DDDeviceEvent wraps type and device" {
  let d = new_device()
  let alloc = @DeviceDiscoveryExtension.DDDeviceEvent::alloc()
  let ev = alloc.init_with_event_type(
    @DeviceDiscoveryExtension.DDEventTypeDeviceChanged,
    device=d,
  )
  assert_eq(ev.event_type(), 42L)
  let back = ev.device()
  assert_eq(back.identifier(), "dev-0001")
}
