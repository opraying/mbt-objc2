///|
/// Black-box IOBluetoothUI. No objc2 `src/tests` (lib.rs only). The
/// selector / pairing / service-browser window controllers are built from
/// their nibs and configured (title, header, prompt, cancel, description,
/// options, allowed UUIDs) without `runModal`, so no window is shown and
/// no Bluetooth inquiry starts. Plus the `IOBluetoothUI` header constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "IOBluetoothDeviceSelectorController deviceSelector" {
  let ctrl = need(
    @IOBluetoothUI.IOBluetoothDeviceSelectorController::device_selector(),
    "deviceSelector",
  )
  assert_true(
    ctrl
    .as_nswindowcontroller()
    .as_nsobject()
    .is_kind_of_class(
      @IOBluetoothUI.IOBluetoothDeviceSelectorController::class(),
    ),
  )
}

///|
test "IOBluetoothDeviceSelectorController text and options round-trip" {
  let ctrl = need(
    @IOBluetoothUI.IOBluetoothDeviceSelectorController::device_selector(),
    "deviceSelector",
  )
  ctrl.set_title(@Foundation.NSString::of("Pick a headset"))
  assert_eq(need(ctrl.get_title(), "getTitle").to_str(), "Pick a headset")
  ctrl.set_header(@Foundation.NSString::of("Nearby devices"))
  assert_eq(need(ctrl.get_header(), "getHeader").to_str(), "Nearby devices")
  ctrl.set_description_text(@Foundation.NSString::of("Choose one device."))
  assert_eq(
    need(ctrl.get_description_text(), "getDescriptionText").to_str(),
    "Choose one device.",
  )
  ctrl.set_prompt(@Foundation.NSString::of("Connect"))
  assert_eq(need(ctrl.get_prompt(), "getPrompt").to_str(), "Connect")
  ctrl.set_cancel(@Foundation.NSString::of("Not now"))
  assert_eq(need(ctrl.get_cancel(), "getCancel").to_str(), "Not now")
  ctrl.set_options(
    @IOBluetoothUI.kIOBluetoothServiceBrowserControllerOptionsAutoStartInquiry,
  )
  assert_eq(ctrl.get_options(), 1)
  // Serial Port Profile 0x1101, Audio Sink 0x110B.
  ctrl.add_allowed_uuid(need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x1101), "SPP"))
  ctrl.add_allowed_uuid_array(
    @Foundation.NSArray::of([
      need(@IOBluetooth.IOBluetoothSDPUUID::uuid16(0x110B), "A2DP sink"),
    ]),
  )
  ctrl.clear_allowed_uuids()
  assert_true(ctrl.get_results() is None)
}

///|
test "IOBluetoothPairingController and IOBluetoothServiceBrowserController configure" {
  let pair = need(
    @IOBluetoothUI.IOBluetoothPairingController::pairing_controller(),
    "pairingController",
  )
  pair.set_title(@Foundation.NSString::of("Pair keyboard"))
  assert_eq(need(pair.get_title(), "pair title").to_str(), "Pair keyboard")
  pair.set_prompt(@Foundation.NSString::of("Pair"))
  assert_eq(need(pair.get_prompt(), "pair prompt").to_str(), "Pair")
  pair.set_options(0)
  assert_eq(pair.get_options(), 0)

  let browser = need(
    @IOBluetoothUI.IOBluetoothServiceBrowserController::service_browser_controller(
      @IOBluetoothUI.kIOBluetoothServiceBrowserControllerOptionsDisconnectWhenDone,
    ),
    "serviceBrowserController:",
  )
  assert_eq(browser.get_options(), 2)
  browser.set_options(0)
  assert_eq(browser.get_options(), 0)
  browser.set_description_text(@Foundation.NSString::of("Pick a service"))
  assert_eq(
    need(browser.get_description_text(), "browser description").to_str(),
    "Pick a service",
  )
}

///|
test "IOBluetoothUI constants match IOBluetoothUIUserLib.h" {
  assert_eq(@IOBluetoothUI.kIOBluetoothUISuccess, -1000)
  assert_eq(@IOBluetoothUI.kIOBluetoothUIUserCanceledErr, -1001)
  assert_eq(@IOBluetoothUI.kIOBluetoothServiceBrowserControllerOptionsNone, 0U)
  assert_eq(@IOBluetoothUI.kBluetoothKeyboardISOReturn, 1U)
  assert_eq(@IOBluetoothUI.kBluetoothKeyboardNoReturn, 3U)
}