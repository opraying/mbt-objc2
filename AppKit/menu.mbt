///|
/// - **Overlay**: builder-values
///
/// Ergonomic `NSMenu` popup context-menu builder.

///|
/// Construct an `NSMenu` configured for manual item enablement
/// (`autoenablesItems = false`), suitable for popup context menus.
pub fn NSMenu::new_popup(title~ : String = "") -> NSMenu {
  let menu = NSMenu::alloc().init_with_title(title)
  menu.set_autoenables_items(false)
  menu
}

///|
/// Append an action item with `title` and `on_click` handler, returning a
/// `Subscription` whose `cancel()` detaches the action closure.
pub fn NSMenu::add_action_item(
  self : NSMenu,
  title : String,
  on_click : (NSMenuItem) -> Unit,
  enabled~ : Bool = true,
  key_equivalent~ : String = "",
  checked~ : Bool = false,
) -> @Objc2Runtime.Subscription {
  let item = NSMenuItem::alloc().init_with_title(
    title,
    action=None,
    key_equivalent~,
  )
  item.set_enabled(enabled)
  item.set_state(if checked { 1L } else { 0L })
  let sub = item.on_action(on_click)
  self.add_item(item)
  sub
}

///|
/// Append a separator item (`+[NSMenuItem separatorItem]`) to `self`.
pub fn NSMenu::add_separator(self : NSMenu) -> Unit {
  self.add_item(NSMenuItem::separator_item())
}

///|
/// Pop up `self` at `(x, y)` in `view`'s coordinate space
/// (`-[NSMenu popUpMenuPositioningItem:atLocation:inView:]`).
pub fn NSMenu::popup_in_view(
  self : NSMenu,
  view : NSView,
  x : Double,
  y : Double,
) -> Bool {
  self.pop_up_menu_positioning_item(
    None,
    at_location=@CoreFoundation.CGPoint::new(x, y),
    in_view=view,
  )
}
