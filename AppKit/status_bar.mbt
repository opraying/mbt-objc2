///|
/// - **Overlay**: raii-async
///
/// System Tray (`NSStatusBar` / `NSStatusItem`) ergonomic wrapper with title,
/// SF Symbol / RGBA8 / NSImage template icons, `NSMenu` action closures, and
/// show/hide/remove lifecycle.

///|
/// Managed macOS menu-bar status item (`NSStatusItem`) created from
/// `NSStatusBar.systemStatusBar`.
pub struct SystemTrayItem {
  priv status_bar : NSStatusBar
  priv item : NSStatusItem
  priv mut menu : NSMenu?
  priv menu_subs : Array[@Objc2Runtime.Subscription]
  priv mut click_sub : @Objc2Runtime.Subscription?
  priv removed : Ref[Bool]
}

///|
/// Create and insert a new `SystemTrayItem` into `NSStatusBar.systemStatusBar`.
pub fn SystemTrayItem::new(
  title? : String,
  sf_symbol? : String,
  icon? : NSImage,
  template~ : Bool = true,
  tooltip? : String,
  length~ : Double = NSVariableStatusItemLength,
) -> SystemTrayItem {
  let bar = NSStatusBar::system_status_bar()
  let item = bar.status_item_with_length(length)
  let tray : SystemTrayItem = {
    status_bar: bar,
    item,
    menu: None,
    menu_subs: [],
    click_sub: None,
    removed: { val: false, },
  }
  match title {
    Some(t) => tray.set_title(t)
    None => ()
  }
  match sf_symbol {
    Some(sym) => ignore(tray.set_sf_symbol(sym, template~))
    None => ()
  }
  match icon {
    Some(img) => tray.set_icon(Some(img), template~)
    None => ()
  }
  match tooltip {
    Some(tip) => tray.set_tooltip(Some(tip))
    None => ()
  }
  tray
}

///|
/// Underlying `NSStatusItem`.
pub fn SystemTrayItem::status_item(self : SystemTrayItem) -> NSStatusItem {
  self.item
}

///|
/// Underlying `NSStatusBarButton`, if available.
pub fn SystemTrayItem::button(self : SystemTrayItem) -> NSStatusBarButton? {
  self.item.button()
}

///|
/// Currently attached `NSMenu`, if any.
pub fn SystemTrayItem::menu(self : SystemTrayItem) -> NSMenu? {
  self.menu
}

///|
/// Set the status item button's title text.
pub fn SystemTrayItem::set_title(self : SystemTrayItem, title : String) -> Unit {
  if self.removed.val {
    return
  }
  match self.item.button() {
    Some(btn) => btn.as_nsbutton().set_title(title)
    None => self.item.set_title(Some(@Foundation.NSString::of(title)))
  }
}

///|
/// Read the status item button's title text.
pub fn SystemTrayItem::title(self : SystemTrayItem) -> String {
  match self.item.button() {
    Some(btn) => btn.as_nsbutton().title()
    None => self.item.title().unwrap_or("")
  }
}

///|
/// Set or clear the status item's hover tooltip.
pub fn SystemTrayItem::set_tooltip(
  self : SystemTrayItem,
  tooltip : String?,
) -> Unit {
  if self.removed.val {
    return
  }
  match self.item.button() {
    Some(btn) =>
      btn
      .as_nsview()
      .set_tool_tip(tooltip.map(fn(t) { @Foundation.NSString::of(t) }))
    None =>
      self.item.set_tool_tip(tooltip.map(fn(t) { @Foundation.NSString::of(t) }))
  }
}

///|
/// Set the status item's icon to a macOS SF Symbol (`symbol_name`), optionally
/// marking it as a monochrome template image (`template = true`).
///
/// Returns `true` if the SF Symbol was found and applied.
pub fn SystemTrayItem::set_sf_symbol(
  self : SystemTrayItem,
  symbol_name : String,
  accessibility_description? : String,
  template~ : Bool = true,
) -> Bool {
  if self.removed.val {
    return false
  }
  let img_opt = match accessibility_description {
    Some(desc) =>
      NSImage::image_with_system_symbol_name(
        symbol_name,
        accessibility_description=@Foundation.NSString::of(desc),
      )
    None => NSImage::image_with_system_symbol_name(symbol_name)
  }
  match img_opt {
    Some(img) => {
      self.set_icon(Some(img), template~)
      true
    }
    None => false
  }
}

///|
/// Set or clear the status item's `NSImage` icon, configuring `isTemplate`
/// when `image` is `Some`.
pub fn SystemTrayItem::set_icon(
  self : SystemTrayItem,
  image : NSImage?,
  template~ : Bool = true,
) -> Unit {
  if self.removed.val {
    return
  }
  match image {
    Some(img) => {
      img.set_template(template)
      match self.item.button() {
        Some(btn) => btn.as_nsbutton().set_image(Some(img))
        None => self.item.set_image(Some(img))
      }
    }
    None =>
      match self.item.button() {
        Some(btn) => btn.as_nsbutton().set_image(None)
        None => self.item.set_image(None)
      }
  }
}

///|
/// Upload tight-row 8-bpc RGBA (`width x height`) bytes as the tray icon at
/// `point_size` (default `18.0` pt) with optional template rendering.
pub fn SystemTrayItem::set_icon_rgba8(
  self : SystemTrayItem,
  width : Int32,
  height : Int32,
  rgba : Bytes,
  point_size~ : Double = 18.0,
  template~ : Bool = true,
) -> Bool {
  if self.removed.val || point_size <= 0.0 {
    return false
  }
  match @CoreGraphics.CGImage::create_rgba8(width, height, rgba) {
    None => false
    Some(cg) => {
      let img = cg.with_raw(fn(raw_cg) {
        NSImage::alloc().init_with_cg_image(
          raw_cg,
          size=@CoreFoundation.CGSize::new(point_size, point_size),
        )
      })
      self.set_icon(Some(img), template~)
      true
    }
  }
}

///|
/// Return the existing attached `NSMenu`, or create and attach a new
/// `NSMenu::new_popup()` if none is set yet.
pub fn SystemTrayItem::ensure_menu(self : SystemTrayItem) -> NSMenu {
  match self.menu {
    Some(m) => m
    None => {
      let m = NSMenu::new_popup()
      self.menu = Some(m)
      if !self.removed.val {
        self.item.set_menu(Some(m))
      }
      m
    }
  }
}

///|
/// Attach an explicit `NSMenu` (or detach with `None`). Detaching clears any
/// internally tracked `add_menu_item` subscriptions.
pub fn SystemTrayItem::set_menu(self : SystemTrayItem, menu : NSMenu?) -> Unit {
  if menu is None {
    for sub in self.menu_subs {
      sub.cancel()
    }
    self.menu_subs.clear()
  }
  self.menu = menu
  if !self.removed.val {
    self.item.set_menu(menu)
  }
}

///|
/// Remove all items from the tray menu and cancel all `add_menu_item`
/// subscriptions.
pub fn SystemTrayItem::clear_menu(self : SystemTrayItem) -> Unit {
  for sub in self.menu_subs {
    sub.cancel()
  }
  self.menu_subs.clear()
  match self.menu {
    Some(m) => m.remove_all_items()
    None => ()
  }
}

///|
/// Append a menu item wired to MoonBit closure `on_click`, ensuring the tray's
/// `NSMenu` exists and tracking the action `Subscription` until `clear_menu` or
/// `remove`.
pub fn SystemTrayItem::add_menu_item(
  self : SystemTrayItem,
  title : String,
  on_click : (NSMenuItem) -> Unit,
  enabled~ : Bool = true,
  key_equivalent~ : String = "",
  checked~ : Bool = false,
) -> NSMenuItem {
  let menu = self.ensure_menu()
  let item = NSMenuItem::alloc().init_with_title(
    title,
    action=None,
    key_equivalent~,
  )
  item.set_enabled(enabled)
  item.set_state(if checked { 1L } else { 0L })
  let sub = item.on_action(on_click)
  self.menu_subs.push(sub)
  menu.add_item(item)
  item
}

///|
/// Append a separator item to the tray's `NSMenu`.
pub fn SystemTrayItem::add_separator(self : SystemTrayItem) -> Unit {
  self.ensure_menu().add_separator()
}

///|
/// Click details delivered by `SystemTrayItem::on_click_event`.
#derive(Eq, Debug)
pub(all) struct SystemTrayClickEvent {
  is_right_click : Bool
  option_pressed : Bool
  control_pressed : Bool
  shift_pressed : Bool
  command_pressed : Bool
}

///|
/// Set whether the status item button appears dimmed/disabled
/// (`NSStatusBarButton.appearsDisabled`).
pub fn SystemTrayItem::set_appears_disabled(
  self : SystemTrayItem,
  disabled : Bool,
) -> Unit {
  if self.removed.val {
    return
  }
  match self.item.button() {
    Some(btn) => btn.set_appears_disabled(disabled)
    None => ()
  }
}

///|
/// Exact screen-space rectangle of the status bar button, used to anchor a
/// floating popover directly below the menu-bar icon.
pub fn SystemTrayItem::anchor_rect(
  self : SystemTrayItem,
) -> @CoreFoundation.CGRect? {
  if self.removed.val {
    return None
  }
  match self.item.button() {
    Some(btn) => {
      let view = btn.as_nsview()
      match view.window() {
        Some(win) => {
          let win_rect = view.convert_rect_to_view(view.bounds())
          Some(win.convert_rect_to_screen(win_rect))
        }
        None => None
      }
    }
    None => None
  }
}

///|
/// Register a direct click handler on the tray button (used when no `NSMenu`
/// is attached) that receives left-click, right-click / Control-click, and
/// modifier state (`Option`, `Control`, `Shift`, `Command`).
///
/// Automatically configures `sendActionOn(leftMouseUp | rightMouseUp)` so
/// right-clicks reach the handler instead of being swallowed. Replaces any
/// previously registered `on_click` / `on_click_event` handler.
pub fn SystemTrayItem::on_click_event(
  self : SystemTrayItem,
  handler : (SystemTrayClickEvent) -> Unit,
) -> @Objc2Runtime.Subscription {
  match self.click_sub {
    Some(prev) => prev.cancel()
    None => ()
  }
  if self.removed.val {
    return @Objc2Runtime.Subscription::empty()
  }
  match self.item.button() {
    None => @Objc2Runtime.Subscription::empty()
    Some(btn) => {
      let ctrl = btn.as_nscontrol()
      let prev_mask = ctrl.send_action_on(
        NSEventMask::left_mouse_up() | NSEventMask::right_mouse_up(),
      )
      let raw_sub = ctrl.on_action(fn(_c) {
        let ev : SystemTrayClickEvent = match
          NSApplication::shared_application().current_event() {
          Some(cur) => {
            let flags = cur.modifier_flags()
            let control_pressed = flags.contains(
              NSEventModifierFlags::control(),
            )
            let is_right_click = cur.type_() == NSEventType::right_mouse_up() ||
              control_pressed
            {
              is_right_click,
              option_pressed: flags.contains(NSEventModifierFlags::option()),
              control_pressed,
              shift_pressed: flags.contains(NSEventModifierFlags::shift()),
              command_pressed: flags.contains(NSEventModifierFlags::command()),
            }
          }
          None =>
            {
              is_right_click: false,
              option_pressed: false,
              control_pressed: false,
              shift_pressed: false,
              command_pressed: false,
            }
        }
        handler(ev)
      })
      let removed = self.removed
      let weak_ctrl = @Objc2Runtime.WeakRef::new(ctrl)
      let sub = @Objc2Runtime.Subscription::with_active(
        fn() {
          raw_sub.cancel()
          if !removed.val {
            match weak_ctrl.get() {
              Some(c) =>
                ignore(
                  c.send_action_on(@Objc2Runtime.Bitflags::from_bits(prev_mask)),
                )
              None => ()
            }
          }
        },
        fn() { raw_sub.is_active() },
      )
      self.click_sub = Some(sub)
      sub
    }
  }
}

///|
/// Temporarily attach `menu`, pop it up from the status item button, and
/// restore the previous menu attachment (typically `None` for popover-driven
/// tray icons that show a context menu on right-click).
pub fn SystemTrayItem::popup_menu(self : SystemTrayItem, menu : NSMenu) -> Unit {
  if self.removed.val {
    return
  }
  match self.item.button() {
    None => ()
    Some(btn) => {
      self.item.set_menu(Some(menu))
      btn.as_nscontrol().perform_click()
      self.item.set_menu(self.menu)
    }
  }
}

///|
/// Register a direct click handler on the tray button (used when no `NSMenu`
/// is attached). Replaces any previously registered `on_click` handler.
pub fn SystemTrayItem::on_click(
  self : SystemTrayItem,
  handler : () -> Unit,
) -> @Objc2Runtime.Subscription {
  match self.click_sub {
    Some(prev) => prev.cancel()
    None => ()
  }
  if self.removed.val {
    return @Objc2Runtime.Subscription::empty()
  }
  match self.item.button() {
    None => @Objc2Runtime.Subscription::empty()
    Some(btn) => {
      let sub = btn.as_nscontrol().on_action(fn(_ctrl) { handler() })
      self.click_sub = Some(sub)
      sub
    }
  }
}

///|
/// Show the status item in the menu bar (`isVisible = true`).
pub fn SystemTrayItem::show(self : SystemTrayItem) -> Unit {
  if !self.removed.val {
    self.item.set_visible(true)
  }
}

///|
/// Hide the status item from the menu bar without removing it
/// (`isVisible = false`).
pub fn SystemTrayItem::hide(self : SystemTrayItem) -> Unit {
  if !self.removed.val {
    self.item.set_visible(false)
  }
}

///|
/// Whether the status item is currently visible and not removed.
pub fn SystemTrayItem::is_visible(self : SystemTrayItem) -> Bool {
  !self.removed.val && self.item.is_visible()
}

///|
/// Whether `remove()` has already been called.
pub fn SystemTrayItem::is_removed(self : SystemTrayItem) -> Bool {
  self.removed.val
}

///|
/// Remove the status item from `NSStatusBar` and cancel all attached action
/// subscriptions. Idempotent.
pub fn SystemTrayItem::remove(self : SystemTrayItem) -> Unit {
  if self.removed.val {
    return
  }
  self.removed.val = true
  match self.click_sub {
    Some(sub) => {
      sub.cancel()
      self.click_sub = None
    }
    None => ()
  }
  for sub in self.menu_subs {
    sub.cancel()
  }
  self.menu_subs.clear()
  self.item.set_menu(None)
  self.menu = None
  self.status_bar.remove_status_item(self.item)
}
