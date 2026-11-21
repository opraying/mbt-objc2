///|
/// Black-box ExternalAccessory. No objc2 `src/tests`. No accessory hardware:
/// the shared manager's connected list, local-notification registration,
/// `-[EAAccessory init]` raising `EAAccessoryInitException` (caught by
/// `OBJC2_TRY`, so `new()` is `None` instead of aborting the process),
/// notification / key / error-domain constants, enum values, and on ios-sim
/// the Wi-Fi accessory browser's delegate without starting a search.
/// No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "EAAccessoryManager connected accessories" {
  let mgr = need(
    @ExternalAccessory.EAAccessoryManager::shared_accessory_manager(),
    "EAAccessoryManager",
  )
  let again = need(
    @ExternalAccessory.EAAccessoryManager::shared_accessory_manager(),
    "EAAccessoryManager again",
  )
  assert_true(mgr.as_nsobject().is_equal(again.as_nsobject()))
  mgr.register_for_local_notifications()
  let arr = need(mgr.connected_accessories(), "connectedAccessories")
  // Any accessory that is listed must report itself connected.
  arr.each(fn(acc) {
    assert_true(acc.is_connected()) catch { _ => abort("is_connected") }
  })
  mgr.unregister_for_local_notifications()
}

///|
test "EAAccessory init raises and is caught" {
  // "-init not supported. EAAccessoryManager is responsible for creating all objects."
  assert_true(@ExternalAccessory.EAAccessory::new() is None)
}

///|
test "ExternalAccessory constants" {
  assert_eq(
    need(@ExternalAccessory.ea_accessory_did_connect_notification(), "connect").to_str(),
    "EAAccessoryDidConnectNotification",
  )
  assert_eq(
    need(@ExternalAccessory.ea_accessory_did_disconnect_notification(), "disconnect").to_str(),
    "EAAccessoryDidDisconnectNotification",
  )
  assert_eq(need(@ExternalAccessory.ea_accessory_key(), "key").to_str(), "EAAccessoryKey")
  assert_eq(
    need(
      @ExternalAccessory.ea_bluetooth_accessory_picker_error_domain(),
      "domain",
    ).to_str(),
    "EABluetoothAccessoryPickerErrorDomain",
  )
  match @ExternalAccessory.ea_accessory_selected_key() {
    // `__MAC_NA`: iOS / tvOS only.
    None => assert_true(on_macos())
    Some(k) => assert_eq(k.to_str(), "EAAccessorySelectedKey")
  }
  assert_eq(@ExternalAccessory.EAConnectionIDNone, 0U)
  assert_eq(@ExternalAccessory.EABluetoothAccessoryPickerResultCancelled, 2L)
  assert_eq(@ExternalAccessory.EAWiFiUnconfiguredAccessoryBrowserStateConfiguring, 3L)
  assert_eq(@ExternalAccessory.EAWiFiUnconfiguredAccessoryProperties::supports_home_kit().bits(), 4L)
}

///|
test "EAWiFiUnconfiguredAccessoryBrowser delegate without searching (iOS)" {
  guard !on_macos() else { return }
  // iOS-only class: tvOS answers alloc / init but keeps no delegate.
  guard @Objc2Runtime.target_os() is (IOS | VisionOS) else {
    println("skip: EAWiFiUnconfiguredAccessoryBrowser is iOS-only")
    return
  }
  let alloc = need(
    @ExternalAccessory.EAWiFiUnconfiguredAccessoryBrowser::alloc(),
    "browser alloc",
  )
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  let browser = need(
    alloc.init_with_delegate_queue(Some(@ExternalAccessory.EAWiFiUnconfiguredAccessoryBrowserDelegate::from_object(delegate.as_object())), None),
    "initWithDelegate:queue:",
  )
  assert_true(need(browser.delegate(), "delegate").as_object() == delegate.as_object())
  browser.set_delegate(None)
  assert_true(browser.delegate() is None)
  let found = need(browser.unconfigured_accessories(), "unconfiguredAccessories")
  assert_eq(found.count(), 0UL)
}