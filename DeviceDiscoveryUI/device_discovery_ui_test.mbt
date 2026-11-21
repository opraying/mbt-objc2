///|
/// Black-box DeviceDiscoveryUI. No objc2 `src/tests`. The API
/// (`isSupportedForBrowseDescriptor:parameters:`,
/// `initWithBrowseDescriptor:parameters:`, `setDevicePickerCompletionHandler:`)
/// is tvOS-only; on iOS every initializer is `NS_UNAVAILABLE` and on macOS
/// the class is absent, so only class lookup runs there. In the tvOS
/// Simulator: support query and picker construction with Network.framework
/// application-service browse descriptors / parameters (`nw_*` objects as
/// `NSObject`), plus a completion-handler Block. The picker is never
/// presented (needs a user and a nearby device), so the completion handler
/// is not invoked.
// port-status: accepted

///|
test "DDDevicePickerViewController class lookup" {
  let raw = @Objc2Runtime.adopt_class(
    @Objc2Runtime.class_get(b"DDDevicePickerViewController"),
  )
  match @DeviceDiscoveryUI.DDDevicePickerViewController::static_class() {
    None => assert_true(raw is None)
    Some(cls) => {
      assert_true(raw is Some(_))
      assert_true(
        @DeviceDiscoveryUI.DDDevicePickerViewController::is_subclass_of_class(
          @Objc2Runtime.class_get(b"UIViewController"),
        ),
      )
      assert_true(@DeviceDiscoveryUI.DDDevicePickerViewController::class() == cls)
    }
  }
}
///|
fn on_tvos() -> Bool {
  match @DeviceDiscoveryUI.DDDevicePickerViewController::static_class() {
    None => false
    Some(_) =>
      match @UIKit.UIDevice::current_device() {
        Some(d) => d.user_interface_idiom() == @UIKit.UIUserInterfaceIdiomTV
        None => false
      }
  }
}

///|
test "DDDevicePickerViewController support query and construction (tvOS)" {
  guard on_tvos() else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let desc = match @Network.nw_browse_descriptor_create_application_service("MoonService") {
    Some(d) => d
    None => abort("nw_browse_descriptor_create_application_service")
  }
  let params = @Network.nw_parameters_create_application_service()
  let supported = @DeviceDiscoveryUI.DDDevicePickerViewController::is_supported_for_browse_descriptor_parameters(
    desc,
    parameters?=params,
  )
  // The test binary's Info.plist declares no NSApplicationServices, so the
  // service is not supported (a real answer from DeviceDiscoveryUI).
  assert_false(supported)
  let picker = match
    @DeviceDiscoveryUI.DDDevicePickerViewController::alloc_on_main(mtm).bind(a => a.init_with_browse_descriptor_parameters(
      desc,
      parameters?=params,
    )) {
    Some(p) => p
    None => abort("initWithBrowseDescriptor:parameters:")
  }
  assert_true(
    @Objc2Runtime.object_is_kind_of(
      picker.as_object(),
      @Objc2Runtime.class_get(b"UIViewController"),
    ),
  )
  // Completion handler: void (^)(nw_endpoint_t, NSError *). Not invoked
  // without user interaction; setting it must not throw.
  let box = @Objc2Runtime.AsyncBox::new()
  picker.set_device_picker_raw(box.block_id_error())
}