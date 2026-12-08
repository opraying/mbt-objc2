///|
/// - **Overlay**: swift-bridge (widget_kit_bridge.swift)
///
/// The app side of WidgetKit: tell the system your data changed so widget
/// timelines (and iOS 18 controls) reload, and see which widgets the user
/// placed. Widget UI is SwiftUI in the app's widget extension; `kind` is
/// the extension's widget `kind` string.

///|
/// `WidgetFamily`.
#derive(Eq, Debug)
pub(all) enum WidgetFamily {
  SystemSmall
  SystemMedium
  SystemLarge
  SystemExtraLarge
  AccessoryCircular
  AccessoryRectangular
  AccessoryInline
  AccessoryCorner
  /// A family this binding does not know yet (its Swift name).
  OtherFamily(String)
}

///|
fn family_of(name : String) -> WidgetFamily {
  match name {
    "systemSmall" => SystemSmall
    "systemMedium" => SystemMedium
    "systemLarge" => SystemLarge
    "systemExtraLarge" => SystemExtraLarge
    "accessoryCircular" => AccessoryCircular
    "accessoryRectangular" => AccessoryRectangular
    "accessoryInline" => AccessoryInline
    "accessoryCorner" => AccessoryCorner
    other => OtherFamily(other)
  }
}

///|
/// A widget the user added (`WidgetInfo`).
#derive(Eq, Debug)
pub(all) struct WidgetInfo {
  kind : String
  family : WidgetFamily
}

///|
extern "C" fn wk_supported() -> Bool = "objc2_wk_supported"

///|
#borrow(kind)
extern "C" fn wk_reload_timelines(kind : @Objc2Runtime.Object) -> Unit = "objc2_wk_reload_timelines"

///|
extern "C" fn wk_invalidate_recommendations() -> Unit = "objc2_wk_invalidate_recommendations"

///|
#borrow(kind)
extern "C" fn wk_reload_controls(kind : @Objc2Runtime.Object) -> Bool = "objc2_wk_reload_controls"

///|
#borrow(done)
extern "C" fn wk_current_configurations(done : @Objc2Runtime.Block) -> Unit = "objc2_wk_current_configurations"

///|
fn kind_object(kind : String?) -> @Objc2Runtime.Object {
  @Objc2Runtime.object_or_none(kind.map(@Objc2Runtime.nsstring_from_string))
}

///|
/// Whether WidgetKit exists here (not on tvOS or visionOS before 26).
pub fn is_supported() -> Bool {
  wk_supported()
}

///|
/// Reload the timelines of widgets of `kind`, or of every widget.
pub fn reload_timelines(kind? : String) -> Unit {
  wk_reload_timelines(kind_object(kind))
}

///|
/// Reload controls of `kind`, or all (`ControlCenter`, iOS 18 / macOS 26 /
/// watchOS 26). False where controls do not exist.
pub fn reload_controls(kind? : String) -> Bool {
  wk_reload_controls(kind_object(kind))
}

///|
/// Ask the system to fetch the widget's recommended configurations again
/// (iOS / watchOS).
pub fn invalidate_configuration_recommendations() -> Unit {
  wk_invalidate_recommendations()
}

///|
/// The widgets of this app the user has placed.
pub async fn current_configurations() -> Array[WidgetInfo] raise @Objc2Runtime.CocoaError {
  let box = @Objc2Runtime.AsyncBox::new()
  wk_current_configurations(box.block_id_error())
  let text = match box.wait_id_error() {
    Some(s) => @Objc2Runtime.nsstring_to_string(s)
    None => "[]"
  }
  let out = []
  let json = @json.parse(text) catch { _ => return out }
  if json is Array(items) {
    for item in items {
      if item is Object(fields) &&
        fields.get("kind") is Some(String(kind)) &&
        fields.get("family") is Some(String(family)) {
        out.push({ kind, family: family_of(family), })
      }
    }
  }
  out
}
