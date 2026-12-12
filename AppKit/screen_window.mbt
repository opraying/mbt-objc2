///|
/// - **Overlay**: builder-values
///
/// Multi-screen enumeration (`NSScreen`) and secondary `NSWindow` lifecycle
/// helpers for macOS desktop applications.

///|
/// `NSNormalWindowLevel` (0).
pub const NS_WINDOW_LEVEL_NORMAL : Int64 = 0L

///|
/// `NSFloatingWindowLevel` (3).
pub const NS_WINDOW_LEVEL_FLOATING : Int64 = 3L

///|
/// `NSModalPanelWindowLevel` (8).
pub const NS_WINDOW_LEVEL_MODAL_PANEL : Int64 = 8L

///|
/// `NSMainMenuWindowLevel` (24).
pub const NS_WINDOW_LEVEL_MAIN_MENU : Int64 = 24L

///|
/// `NSStatusWindowLevel` (25).
pub const NS_WINDOW_LEVEL_STATUS : Int64 = 25L

///|
/// `NSPopUpMenuWindowLevel` (101).
pub const NS_WINDOW_LEVEL_POP_UP_MENU : Int64 = 101L

///|
/// `NSScreenSaverWindowLevel` (1000).
pub const NS_WINDOW_LEVEL_SCREEN_SAVER : Int64 = 1000L

///|
/// Snapshot of an `NSScreen`'s bounds, work area, scale factor, and identity.
#derive(Eq)
pub(all) struct ScreenInfo {
  index : Int32
  is_primary : Bool
  is_main : Bool
  name : String
  frame : @CoreFoundation.CGRect
  visible_frame : @CoreFoundation.CGRect
  backing_scale_factor : Double
  max_fps : Int32
  screen : NSScreen
}

///|
pub extend ScreenInfo with Eq::{equal, not_equal}

///|
pub impl Show for ScreenInfo with fn output(self, logger) {
  logger.write_string(
    "ScreenInfo { index: \{self.index}, name: \{self.name}, scale: \{self.backing_scale_factor} }",
  )
}

///|
pub extend ScreenInfo with Show::{output, to_string}

///|
/// Return all connected `NSScreen`s in AppKit order (`screens[0]` is primary).
pub fn NSScreen::all_screens() -> Array[NSScreen] {
  let arr = NSScreen::screens()
  let n = arr.len()
  let out : Array[NSScreen] = Array(capacity=n)
  for i in 0..<n {
    match arr.get_as(i) {
      Some(s) => out.push(s)
      None => ()
    }
  }
  out
}

///|
/// Return the primary display (`NSScreen.screens[0]`), if any display exists.
pub fn NSScreen::primary_screen() -> NSScreen? {
  NSScreen::screens().get_as(0)
}

///|
/// Return the `CGDirectDisplayID` (`NSScreenNumber`) backing `self`, if present
/// in `self.device_description()`.
pub fn NSScreen::display_id(self : NSScreen) -> UInt32? {
  match self.device_description().get_str("NSScreenNumber") {
    Some(obj) =>
      match @Foundation.NSNumber::cast(obj) {
        Some(num) => Some(num.unsigned_int_value())
        None => None
      }
    None => None
  }
}

///|
/// Return the `NSScreen` whose global screen `frame` contains `point`.
pub fn NSScreen::screen_at_point(point : @CoreFoundation.CGPoint) -> NSScreen? {
  for sc in NSScreen::all_screens() {
    let f = sc.frame()
    if point.x >= f.origin.x &&
      point.x < f.origin.x + f.size.width &&
      point.y >= f.origin.y &&
      point.y < f.origin.y + f.size.height {
      return Some(sc)
    }
  }
  None
}

///|
/// Return the `NSScreen` containing the current mouse cursor (`NSEvent::mouse_location`),
/// falling back to `NSScreen::main_screen()` and then `NSScreen::primary_screen()`.
pub fn NSScreen::screen_for_mouse() -> NSScreen? {
  match NSScreen::screen_at_point(NSEvent::mouse_location()) {
    Some(sc) => Some(sc)
    None =>
      match NSScreen::main_screen() {
        Some(sc) => Some(sc)
        None => NSScreen::primary_screen()
      }
  }
}

///|
/// Read display metadata (`frame`, `visible_frame`, `backing_scale_factor`,
/// `max_fps`, `name`) for `self`.
pub fn NSScreen::info(self : NSScreen, index~ : Int32 = 0) -> ScreenInfo {
  let is_main = match NSScreen::main_screen() {
    Some(m) => m == self
    None => false
  }
  {
    index,
    is_primary: index == 0,
    is_main,
    name: self.localized_name(),
    frame: self.frame(),
    visible_frame: self.visible_frame(),
    backing_scale_factor: self.backing_scale_factor(),
    max_fps: self.maximum_frames_per_second().to_int(),
    screen: self,
  }
}

///|
/// Enumerate all connected `NSScreen`s with their bounds and backing scale
/// factors.
pub fn NSScreen::enumerate_screens() -> Array[ScreenInfo] {
  let screens = NSScreen::all_screens()
  let out : Array[ScreenInfo] = Array(capacity=screens.length())
  for i, scr in screens {
    out.push(scr.info(index=i))
  }
  out
}

///|
/// Create a GC-safe secondary `NSWindow` (`defer = true`,
/// `releasedWhenClosed = false`) with ergonomic style, level, and screen
/// placement options.
pub fn NSWindow::create_secondary(
  width : Double,
  height : Double,
  title~ : String = "",
  x? : Double,
  y? : Double,
  screen? : NSScreen,
  style_mask? : @Objc2Runtime.Bitflags[NSWindowStyleMask],
  resizable~ : Bool = true,
  closable~ : Bool = true,
  miniaturizable~ : Bool = true,
  borderless~ : Bool = false,
  floating~ : Bool = false,
  center_on_screen~ : Bool = true,
) -> NSWindow {
  let mask = match style_mask {
    Some(m) => m
    None =>
      if borderless {
        NSWindowStyleMask::borderless()
      } else {
        let mut m = NSWindowStyleMask::titled()
        if closable {
          m = m | NSWindowStyleMask::closable()
        }
        if miniaturizable {
          m = m | NSWindowStyleMask::miniaturizable()
        }
        if resizable {
          m = m | NSWindowStyleMask::resizable()
        }
        m
      }
  }
  let w = if width > 0.0 { width } else { 1.0 }
  let h = if height > 0.0 { height } else { 1.0 }
  let win = NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, w, h),
    mask,
  )
  if title.length() > 0 {
    win.set_title(title)
  }
  if floating {
    win.set_level(NS_WINDOW_LEVEL_FLOATING)
  }
  match screen {
    Some(scr) =>
      match (x, y) {
        (Some(px), Some(py)) => {
          let sf = scr.frame()
          win.set_frame_origin(
            @CoreFoundation.CGPoint::new(sf.origin.x + px, sf.origin.y + py),
          )
        }
        (Some(px), None) => {
          let vf = scr.visible_frame()
          win.set_frame_origin(
            @CoreFoundation.CGPoint::new(
              vf.origin.x + px,
              vf.origin.y + (vf.size.height - h) * 0.5,
            ),
          )
        }
        (None, Some(py)) => {
          let vf = scr.visible_frame()
          win.set_frame_origin(
            @CoreFoundation.CGPoint::new(
              vf.origin.x + (vf.size.width - w) * 0.5,
              vf.origin.y + py,
            ),
          )
        }
        (None, None) =>
          if center_on_screen {
            win.move_to_screen(scr, center=true)
          } else {
            win.move_to_screen(scr, center=false)
          }
      }
    None =>
      match (x, y) {
        (Some(px), Some(py)) =>
          win.set_frame_origin(@CoreFoundation.CGPoint::new(px, py))
        (Some(px), None) =>
          win.set_frame_origin(@CoreFoundation.CGPoint::new(px, 0.0))
        (None, Some(py)) =>
          win.set_frame_origin(@CoreFoundation.CGPoint::new(0.0, py))
        (None, None) => if center_on_screen { win.center() }
      }
  }
  win
}

///|
/// Show `self` (`makeKeyAndOrderFront:` when `make_key` is `true`, otherwise
/// `orderFront:`).
pub fn NSWindow::show_window(self : NSWindow, make_key~ : Bool = true) -> Unit {
  if make_key {
    self.make_key_and_order_front()
  } else {
    self.order_front()
  }
}

///|
/// Hide `self` without closing it (`orderOut:`).
pub fn NSWindow::hide_window(self : NSWindow) -> Unit {
  self.order_out()
}

///|
/// Close `self` (`-[NSWindow close]`). Safe when `releasedWhenClosed == false`.
pub fn NSWindow::close_window(self : NSWindow) -> Unit {
  self.close()
}

///|
/// Attach `child` as a child window of `self` (`addChildWindow:ordered:`).
pub fn NSWindow::attach_child(
  self : NSWindow,
  child : NSWindow,
  above~ : Bool = true,
) -> Unit {
  let order = if above {
    NSWindowOrderingMode::above()
  } else {
    NSWindowOrderingMode::below()
  }
  self.add_child_window(child, ordered=order)
}

///|
/// Detach `child` from `self` (`removeChildWindow:`).
pub fn NSWindow::detach_child(self : NSWindow, child : NSWindow) -> Unit {
  self.remove_child_window(child)
}

///|
/// Return all attached child windows of `self`.
pub fn NSWindow::child_window_list(self : NSWindow) -> Array[NSWindow] {
  match self.child_windows() {
    None => []
    Some(arr) => {
      let n = arr.len()
      let out : Array[NSWindow] = Array(capacity=n)
      for i in 0..<n {
        match arr.get_as(i) {
          Some(w) => out.push(w)
          None => ()
        }
      }
      out
    }
  }
}

///|
/// Move `self` onto `screen`, optionally centering it inside
/// `screen.visible_frame()`.
pub fn NSWindow::move_to_screen(
  self : NSWindow,
  screen : NSScreen,
  center~ : Bool = true,
) -> Unit {
  let wf = self.frame()
  let vf = screen.visible_frame()
  let next_origin = if center {
    @CoreFoundation.CGPoint::new(
      vf.origin.x + (vf.size.width - wf.size.width) * 0.5,
      vf.origin.y + (vf.size.height - wf.size.height) * 0.5,
    )
  } else {
    vf.origin
  }
  self.set_frame_origin(next_origin)
}

///|
fn window_notification_sub(
  win : NSWindow,
  name : String,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(win)
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=win.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => handler(NSWindow::from_object(obj.as_object()))
        None =>
          match weak_self.get() {
            Some(w) => handler(w)
            None => ()
          }
      }
    },
  )
}

///|
/// Subscribe to `NSWindowDidBecomeKeyNotification` for `self`.
pub fn NSWindow::on_did_become_key(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let name = ns_window_did_become_key_notification().unwrap_or(
    "NSWindowDidBecomeKeyNotification",
  )
  window_notification_sub(self, name, handler)
}

///|
/// Subscribe to `NSWindowDidResignKeyNotification` for `self`.
pub fn NSWindow::on_did_resign_key(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let name = ns_window_did_resign_key_notification().unwrap_or(
    "NSWindowDidResignKeyNotification",
  )
  window_notification_sub(self, name, handler)
}

///|
/// Subscribe to `NSWindowDidMoveNotification` for `self`.
pub fn NSWindow::on_did_move(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let name = ns_window_did_move_notification().unwrap_or(
    "NSWindowDidMoveNotification",
  )
  window_notification_sub(self, name, handler)
}

///|
/// Subscribe to `NSWindowDidChangeScreenNotification` for `self`.
pub fn NSWindow::on_did_change_screen(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let name = ns_window_did_change_screen_notification().unwrap_or(
    "NSWindowDidChangeScreenNotification",
  )
  window_notification_sub(self, name, handler)
}

///|
/// Subscribe to `NSWindowDidChangeBackingPropertiesNotification` for `self`,
/// firing when the window moves between displays with different backing scale
/// factors (e.g. 1x ↔ 2x Retina) or color spaces.
pub fn NSWindow::on_did_change_backing_properties(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let name = ns_window_did_change_backing_properties_notification().unwrap_or(
    "NSWindowDidChangeBackingPropertiesNotification",
  )
  window_notification_sub(self, name, handler)
}

///|
/// Return all windows currently managed by `NSApplication`.
pub fn NSApplication::all_windows(self : NSApplication) -> Array[NSWindow] {
  let arr = self.windows()
  let n = arr.len()
  let out : Array[NSWindow] = Array(capacity=n)
  for i in 0..<n {
    match arr.get_as(i) {
      Some(w) => out.push(w)
      None => ()
    }
  }
  out
}

///|
/// Controls whether a borderless overlay `NSPanel` created by
/// `NSPanel::create_overlay` can become the key window.
#derive(Eq, @debug.Debug)
pub(all) enum OverlayKeyBehavior {
  /// Never becomes key (`canBecomeKeyWindow == false`), ideal for HUDs & pills.
  NeverKey
  /// Becomes key only while accepting mouse events (`!ignoresMouseEvents`),
  /// ideal for click-through screen overlays with interactive draw modes.
  KeyWhenInteractive
  /// Always accepts key focus (`canBecomeKeyWindow == true`), ideal for
  /// borderless floating palettes and launchers.
  AlwaysKey
}

///|
pub extend OverlayKeyBehavior with Eq::{equal, not_equal}

///|
pub impl Show for OverlayKeyBehavior with fn output(self, logger) {
  let name = match self {
    NeverKey => "NeverKey"
    KeyWhenInteractive => "KeyWhenInteractive"
    AlwaysKey => "AlwaysKey"
  }
  logger.write_string(name)
}

///|
pub extend OverlayKeyBehavior with Show::{output, to_string}

///|
fn overlay_panel_decl(behavior : OverlayKeyBehavior) -> @Objc2Runtime.ClassDecl {
  let base = @Objc2Runtime.ClassDecl::deriving_anonymous(
      NSPanel::static_class(),
    )
    |> NSWindow::on_can_become_main_window(fn(_me) { false })
  match behavior {
    NeverKey => base |> NSWindow::on_can_become_key_window(fn(_me) { false })
    KeyWhenInteractive =>
      base
      |> NSWindow::on_can_become_key_window(fn(me) {
        !me.ignores_mouse_events()
      })
    AlwaysKey => base |> NSWindow::on_can_become_key_window(fn(_me) { true })
  }
}

///|
/// Create a transparent, borderless, non-activating overlay `NSPanel` with
/// GC-safe lifecycle (`releasedWhenClosed = false`, `hidesOnDeactivate = false`,
/// `animationBehavior = None`), suitable for click-through overlays, HUD pills,
/// and floating palettes across all Spaces and full-screen apps.
pub fn NSPanel::create_overlay(
  frame : @CoreFoundation.CGRect,
  level~ : Int64 = NS_WINDOW_LEVEL_FLOATING,
  key_behavior~ : OverlayKeyBehavior = KeyWhenInteractive,
  ignores_mouse_events~ : Bool = false,
  movable_by_background~ : Bool = false,
  all_spaces~ : Bool = true,
  has_shadow~ : Bool = false,
) -> NSPanel {
  let style_mask = NSWindowStyleMask::borderless() |
    NSWindowStyleMask::nonactivating_panel()
  let decl = overlay_panel_decl(key_behavior)
  let panel = match
    decl.instance_with(fn(o) {
      Some(
        NSPanel::from_object(o)
        .init_with_content_rect_style_mask_backing_defer(
          frame,
          style_mask,
          NSBackingStoreType::buffered(),
          false,
        )
        .as_object(),
      )
    }) {
    Some(obj) => NSPanel::from_object(obj)
    None =>
      NSPanel::alloc().init_with_content_rect_style_mask_backing_defer(
        frame,
        style_mask,
        NSBackingStoreType::buffered(),
        false,
      )
  }
  let win = panel.as_nswindow()
  win.set_level(level)
  if all_spaces {
    win.set_collection_behavior(
      NSWindowCollectionBehavior::can_join_all_spaces() |
      NSWindowCollectionBehavior::full_screen_auxiliary(),
    )
  }
  win.set_opaque(false)
  win.set_background_color(NSColor::clear_color())
  win.set_has_shadow(has_shadow)
  win.set_hides_on_deactivate(false)
  win.set_released_when_closed(false)
  win.set_animation_behavior(NSWindowAnimationBehavior::none())
  win.set_ignores_mouse_events(ignores_mouse_events)
  win.set_movable_by_window_background(movable_by_background)
  panel
}

///|
/// Execute `f()` with `ctx` installed as the current `NSGraphicsContext`
/// (for offscreen `NSString`/`NSBezierPath` drawing into a `CGBitmapContext`),
/// always restoring the previous graphics state via `defer`.
pub fn[R] NSGraphicsContext::with_cg_context(
  ctx : @CoreGraphics.CGContext,
  flipped~ : Bool = false,
  f : () -> R raise?,
) -> R raise? {
  let ns_ctx = NSGraphicsContext::graphics_context_with_cg_context(
    ctx,
    flipped~,
  )
  NSGraphicsContext::save_graphics_state_cls()
  defer NSGraphicsContext::restore_graphics_state_cls()
  NSGraphicsContext::set_current_context(Some(ns_ctx))
  f()
}
