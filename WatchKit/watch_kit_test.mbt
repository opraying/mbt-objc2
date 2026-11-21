///|
/// Black-box WatchKit. Upstream has no tests; `src/application.rs` is the
/// `WKApplicationMain` cover (bound as `wk_application_main`, never called
/// in a test: it does not return). In the watchOS Simulator:
/// `WKInterfaceDevice` (system name, model, CGRect screen bounds, scale,
/// battery state while unmonitored, semantic layout direction), `WKPickerItem` +
/// `WKImage` secure-coding round-trip, `WKAccessibilityImageRegion` CGRect
/// property, `WKAlertAction` with a Block handler. Other platforms do not
/// register the classes; live tests return early. No `/* skip */`.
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
fn on_watchos() -> Bool {
  @WatchKit.WKInterfaceDevice::static_class() is Some(_)
}

///|
test "WatchKit Object wrap" {
  let obj = need(@Foundation.NSObject::new(), "NSObject")
  let o : @WatchKit.Object = obj.as_object()
  let back = @Foundation.NSObject::from_object(o)
  assert_true(obj.is_equal(back))
}

///|
test "WatchKit enum values match the SDK headers" {
  assert_eq(@WatchKit.WKHapticTypeNotification, 0L)
  assert_eq(@WatchKit.WKHapticTypeClick, 8L)
  assert_eq(@WatchKit.WKAlertActionStyleDestructive, 2L)
  assert_eq(@WatchKit.WKInterfaceLayoutDirectionRightToLeft, 1L)
  assert_eq(@WatchKit.WKInterfaceDeviceBatteryStateUnknown, 0L)
}

///|
test "WKInterfaceDevice current device" {
  guard on_watchos() else { return }
  let dev = need(@WatchKit.WKInterfaceDevice::current_device(), "currentDevice")
  assert_eq(need(dev.system_name(), "systemName").to_str(), "watchOS")
  assert_true(need(dev.model(), "model").to_str().contains("Watch"))
  assert_true(need(dev.system_version(), "systemVersion").to_str().length() > 0)
  let bounds = dev.screen_bounds()
  assert_eq(bounds.origin, @CoreFoundation.CGPoint::zero())
  assert_true(bounds.size.width > 100.0 && bounds.size.height > 100.0)
  assert_true(dev.screen_scale() >= 2.0)
  // Battery monitoring is off (the Simulator ignores enabling it): level -1,
  // state unknown.
  dev.set_battery_monitoring_enabled(false)
  assert_false(dev.is_battery_monitoring_enabled())
  assert_eq(dev.battery_level(), -1.0)
  assert_eq(dev.battery_state(), @WatchKit.WKInterfaceDeviceBatteryStateUnknown)
  // UISemanticContentAttributeForceRightToLeft = 4, ForceLeftToRight = 3.
  assert_eq(
    @WatchKit.WKInterfaceDevice::interface_layout_direction_for_semantic_content_attribute(4L),
    @WatchKit.WKInterfaceLayoutDirectionRightToLeft,
  )
  assert_eq(
    @WatchKit.WKInterfaceDevice::interface_layout_direction_for_semantic_content_attribute(3L),
    @WatchKit.WKInterfaceLayoutDirectionLeftToRight,
  )
}

///|
test "WKPickerItem and WKImage secure-coding round-trip" {
  guard on_watchos() else { return }
  let item = need(@WatchKit.WKPickerItem::new(), "WKPickerItem")
  item.set_title(Some(ns("Espresso")))
  item.set_caption(Some(ns("Coffee")))
  let img = need(@WatchKit.WKImage::image_with_image_name(ns("cup")), "WKImage")
  assert_eq(need(img.image_name(), "imageName").to_str(), "cup")
  item.set_accessory_image(Some(img))
  assert_eq(need(item.title(), "title").to_str(), "Espresso")
  assert_eq(need(item.caption(), "caption").to_str(), "Coffee")
  assert_true(item.content_image() is None)
  assert_true(@WatchKit.WKPickerItem::supports_secure_coding())
  let data = need(
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      item.as_nsobject(),
      true,
    ),
    "archive WKPickerItem",
  )
  let back = @WatchKit.WKPickerItem::from_object(
    need(
      @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
        need(@WatchKit.WKPickerItem::static_class(), "WKPickerItem class"),
        data,
      ),
      "unarchive WKPickerItem",
    ).as_object(),
  )
  assert_eq(need(back.title(), "title").to_str(), "Espresso")
  assert_eq(need(back.caption(), "caption").to_str(), "Coffee")
  assert_eq(
    need(need(back.accessory_image(), "accessoryImage").image_name(), "imageName").to_str(),
    "cup",
  )
}

///|
test "WKAccessibilityImageRegion frame and WKAlertAction" {
  guard on_watchos() else { return }
  let region = need(@WatchKit.WKAccessibilityImageRegion::new(), "region")
  region.set_frame(@CoreFoundation.CGRect::new(1.0, 2.0, 30.0, 40.0))
  region.set_label(ns("dial"))
  assert_eq(region.frame(), @CoreFoundation.CGRect::new(1.0, 2.0, 30.0, 40.0))
  assert_eq(region.frame().size.height, 40.0)
  assert_eq(need(region.label(), "label").to_str(), "dial")
  let handler = need(@Objc2Runtime.block_void(() => ()), "block")
  let action = @WatchKit.WKAlertAction::action_with_title_style_handler_raw(
    ns("Delete"),
    @WatchKit.WKAlertActionStyleDestructive,
    handler,
  )
  assert_true(action is Some(_))
}