///|
/// - **Overlay**: higher-order

///|
/// Trait bitmask: `UITraitUserInterfaceStyle` (Light / Dark appearance).
pub const UI_TRAIT_USER_INTERFACE_STYLE : UInt32 = 1U

///|
/// Trait bitmask: `UITraitHorizontalSizeClass` (Compact / Regular width).
pub const UI_TRAIT_HORIZONTAL_SIZE_CLASS : UInt32 = 2U

///|
/// Trait bitmask: `UITraitVerticalSizeClass` (Compact / Regular height).
pub const UI_TRAIT_VERTICAL_SIZE_CLASS : UInt32 = 4U

///|
/// Trait bitmask: `UITraitPreferredContentSizeCategory` (Dynamic Type scale).
pub const UI_TRAIT_PREFERRED_CONTENT_SIZE_CATEGORY : UInt32 = 8U

///|
/// Trait bitmask: `UITraitLayoutDirection` (LTR / RTL).
pub const UI_TRAIT_LAYOUT_DIRECTION : UInt32 = 16U

///|
/// Trait bitmask: `UITraitAccessibilityContrast` (Normal / High contrast).
pub const UI_TRAIT_ACCESSIBILITY_CONTRAST : UInt32 = 32U

///|
/// Trait bitmask: `UITraitDisplayScale` (screen pixel scale factor).
pub const UI_TRAIT_DISPLAY_SCALE : UInt32 = 64U

///|
/// Combined bitmask covering appearance, size classes, Dynamic Type, layout
/// direction, accessibility contrast, and display scale.
pub const UI_TRAIT_ENVIRONMENT_ALL : UInt32 = 127U

///|
#borrow(target, blk)
extern "C" fn objc2_uikit_register_trait_changes(
  target : Object,
  trait_mask : UInt32,
  blk : @Objc2Runtime.Block,
) -> NullableObject = "objc2_uikit_register_trait_changes"

///|
#borrow(view, reg)
extern "C" fn objc2_uikit_unregister_trait_changes(
  view : Object,
  reg : Object,
) -> Unit = "objc2_uikit_unregister_trait_changes"

///|
/// Snapshot of the key UIKit environment traits decoded from a
/// `UITraitCollection` (appearance, size classes, Dynamic Type category and
/// numeric scale, layout direction, contrast, and display scale).
#derive(Eq, Debug)
pub(all) struct UITraitSnapshot {
  is_dark : Bool
  user_interface_style : UIUserInterfaceStyle
  horizontal_size_class : UIUserInterfaceSizeClass
  vertical_size_class : UIUserInterfaceSizeClass
  preferred_content_size_category : String
  dynamic_type_scale : Double
  is_rtl : Bool
  high_contrast : Bool
  display_scale : Double
}

///|
pub extend UITraitSnapshot with Eq::{equal, not_equal}

///|
pub extend UITraitSnapshot with @debug.Debug::{to_repr}

///|
pub impl Show for UITraitSnapshot with fn output(self, logger) {
  logger.write_string(
    "UITraitSnapshot(dark=\{self.is_dark}, h_size=\{self.horizontal_size_class.to_raw()}, v_size=\{self.vertical_size_class.to_raw()}, category=\{self.preferred_content_size_category}, scale=\{self.dynamic_type_scale})",
  )
}

///|
pub extend UITraitSnapshot with Show::{output, to_string}

///|
/// Default neutral `UITraitSnapshot` returned on plain macOS hosts without UIKit.
pub fn UITraitSnapshot::default() -> UITraitSnapshot {
  {
    is_dark: false,
    user_interface_style: UIUserInterfaceStyle::unspecified(),
    horizontal_size_class: UIUserInterfaceSizeClass::unspecified(),
    vertical_size_class: UIUserInterfaceSizeClass::unspecified(),
    preferred_content_size_category: "UICTContentSizeCategoryL",
    dynamic_type_scale: 1.0,
    is_rtl: false,
    high_contrast: false,
    display_scale: 1.0,
  }
}

///|
/// Decode `self` into a typed `UITraitSnapshot`, including the numeric
/// Dynamic Type scale factor from `UIFontMetrics::default_metrics()`.
/// Returns `UITraitSnapshot::default()` on plain macOS without UIKit.
pub fn UITraitCollection::snapshot(self : UITraitCollection) -> UITraitSnapshot {
  guard is_uikit_available() else { return UITraitSnapshot::default() }
  let style = self.user_interface_style()
  let scaled = UIFontMetrics::default_metrics().scaled_value_for_value_compatible_with_trait_collection(
    16.0,
    trait_collection=self,
  )
  let dynamic_type_scale = if scaled > 0.0 { scaled / 16.0 } else { 1.0 }
  let ds = self.display_scale()
  {
    is_dark: style == UIUserInterfaceStyle::dark(),
    user_interface_style: style,
    horizontal_size_class: self.horizontal_size_class(),
    vertical_size_class: self.vertical_size_class(),
    preferred_content_size_category: self.preferred_content_size_category(),
    dynamic_type_scale,
    is_rtl: self.layout_direction() ==
    UITraitEnvironmentLayoutDirection::right_to_left(),
    high_contrast: self.accessibility_contrast() ==
    UIAccessibilityContrast::high(),
    display_scale: if ds > 0.0 {
      ds
    } else {
      1.0
    },
  }
}

///|
/// Read the current `UITraitSnapshot` from `self.traitCollection`.
/// Returns `UITraitSnapshot::default()` on plain macOS without UIKit.
pub fn UIView::trait_snapshot(self : UIView) -> UITraitSnapshot {
  guard is_uikit_available() else { return UITraitSnapshot::default() }
  self.as_uitraitenvironment().trait_collection().snapshot()
}

///|
/// Read the current `UITraitSnapshot` from `self.traitCollection`.
/// Returns `UITraitSnapshot::default()` on plain macOS without UIKit.
pub fn UIViewController::trait_snapshot(
  self : UIViewController,
) -> UITraitSnapshot {
  guard is_uikit_available() else { return UITraitSnapshot::default() }
  self.as_uitraitenvironment().trait_collection().snapshot()
}

///|
fn register_trait_changes_on_object(
  target_obj : Object,
  traits : UInt32,
  on_change : (Object) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() && traits != 0U else {
    return @Objc2Runtime.Subscription::empty()
  }
  let blk = match
    @Objc2Runtime.block_id_id(fn(env_opt, _prev) {
      match env_opt {
        Some(o) => on_change(o)
        None => ()
      }
    }) {
    Some(b) => b
    None => return @Objc2Runtime.Subscription::empty()
  }
  match
    @Objc2Runtime.adopt_object(
      objc2_uikit_register_trait_changes(target_obj, traits, blk),
    ) {
    Some(reg) => {
      let target_ref = @Objc2Runtime.WeakRef::new(target_obj)
      let reg_slot : Ref[Object?] = { val: Some(reg), }
      let dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let teardown = fn() {
        match reg_slot.val {
          Some(r) => {
            reg_slot.val = None
            match target_ref.get() {
              Some(t) => objc2_uikit_unregister_trait_changes(t, r)
              None => ()
            }
          }
          None => ()
        }
        match dealloc_slot.val {
          Some(d) => {
            dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
      }
      dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(target_obj, fn() { teardown() }),
      )
      @Objc2Runtime.Subscription::with_active(teardown, fn() {
        !(reg_slot.val is None)
      })
    }
    None => @Objc2Runtime.Subscription::empty()
  }
}

///|
/// Observe any combination of iOS 17+ `UITrait` changes (`UI_TRAIT_*` bitmask,
/// defaulting to `UI_TRAIT_ENVIRONMENT_ALL`) on `self` via
/// `registerForTraitChanges:withHandler:`, delivering `(view, snapshot)` on
/// every matching trait change until `Subscription::cancel()` or `self`
/// deallocates. On macOS without UIKit, returns an inactive subscription.
pub fn UIView::on_trait_changes(
  self : UIView,
  handler : (UIView, UITraitSnapshot) -> Unit,
  traits~ : UInt32 = UI_TRAIT_ENVIRONMENT_ALL,
) -> @Objc2Runtime.Subscription {
  register_trait_changes_on_object(self.as_object(), traits, fn(o) {
    let v = UIView::from_object(o)
    handler(v, v.trait_snapshot())
  })
}

///|
/// Observe `UITraitHorizontalSizeClass` and `UITraitVerticalSizeClass` changes
/// on `self`, invoking `handler(view, horizontal_size_class, vertical_size_class)`.
/// On macOS without UIKit, returns an inactive subscription.
pub fn UIView::on_size_class_change(
  self : UIView,
  handler : (UIView, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass) -> Unit,
) -> @Objc2Runtime.Subscription {
  self.on_trait_changes(
    traits=UI_TRAIT_HORIZONTAL_SIZE_CLASS | UI_TRAIT_VERTICAL_SIZE_CLASS,
    fn(v, snap) {
      handler(v, snap.horizontal_size_class, snap.vertical_size_class)
    },
  )
}

///|
/// Observe `UITraitPreferredContentSizeCategory` (Dynamic Type) changes on
/// `self`, invoking `handler(view, category, dynamic_type_scale)`.
/// On macOS without UIKit, returns an inactive subscription.
pub fn UIView::on_content_size_category_change(
  self : UIView,
  handler : (UIView, String, Double) -> Unit,
) -> @Objc2Runtime.Subscription {
  self.on_trait_changes(traits=UI_TRAIT_PREFERRED_CONTENT_SIZE_CATEGORY, fn(
    v,
    snap,
  ) {
    handler(v, snap.preferred_content_size_category, snap.dynamic_type_scale)
  })
}

///|
/// Observe `UITraitUserInterfaceStyle` trait changes on `self`
/// (`registerForTraitChanges:withHandler:` on iOS 17+ / tvOS 17+ / visionOS 1+).
/// Returns an idempotent `@Objc2Runtime.Subscription` whose `cancel()` calls
/// `unregisterForTraitChanges:`. Automatically binds to `self` via `on_dealloc`
/// so discarding the `Subscription` cleans up the registration state when
/// `self` deallocates. On macOS or unsupported OS versions, returns an inactive
/// subscription.
pub fn UIView::on_user_interface_style_change(
  self : UIView,
  handler : (UIView) -> Unit,
) -> @Objc2Runtime.Subscription {
  register_trait_changes_on_object(
    self.as_object(),
    UI_TRAIT_USER_INTERFACE_STYLE,
    fn(o) { handler(UIView::from_object(o)) },
  )
}

///|
/// Observe any combination of iOS 17+ `UITrait` changes (`UI_TRAIT_*` bitmask,
/// defaulting to `UI_TRAIT_ENVIRONMENT_ALL`) on `self` via
/// `registerForTraitChanges:withHandler:`, delivering `(vc, snapshot)` until
/// `Subscription::cancel()` or `self` deallocates.
/// On macOS without UIKit, returns an inactive subscription.
pub fn UIViewController::on_trait_changes(
  self : UIViewController,
  handler : (UIViewController, UITraitSnapshot) -> Unit,
  traits~ : UInt32 = UI_TRAIT_ENVIRONMENT_ALL,
) -> @Objc2Runtime.Subscription {
  register_trait_changes_on_object(self.as_object(), traits, fn(o) {
    let vc = UIViewController::from_object(o)
    handler(vc, vc.trait_snapshot())
  })
}

///|
/// Observe `UITraitUserInterfaceStyle` trait changes on `self`.
/// On macOS without UIKit, returns an inactive subscription.
pub fn UIViewController::on_user_interface_style_change(
  self : UIViewController,
  handler : (UIViewController) -> Unit,
) -> @Objc2Runtime.Subscription {
  register_trait_changes_on_object(
    self.as_object(),
    UI_TRAIT_USER_INTERFACE_STYLE,
    fn(o) { handler(UIViewController::from_object(o)) },
  )
}
