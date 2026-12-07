///|
/// - **Overlay**: higher-order
///
/// Minimal non-breaking `NSSplitViewController` / `NSSplitViewItem` helpers for
/// macOS HIG sidebar splits (`SidebarMode::NativeSplit`).

///|
/// Wrap `view` in an `NSViewController` and create an HIG sidebar
/// `NSSplitViewItem` (`sidebarWithViewController:`) configured with width
/// bounds, collapse capability, and optional full-height titlebar layout.
pub fn NSSplitViewItem::sidebar(
  view : NSView,
  min_width~ : Double = 180.0,
  max_width~ : Double = 360.0,
  can_collapse~ : Bool = true,
  full_height~ : Bool = true,
) -> NSSplitViewItem {
  let vc = NSViewController::new()
  vc.set_view(view)
  let item = NSSplitViewItem::sidebar_with_view_controller(vc)
  if min_width > 0.0 {
    item.set_minimum_thickness(min_width)
  }
  if max_width > 0.0 {
    item.set_maximum_thickness(max_width)
  }
  item.set_can_collapse(can_collapse)
  item.set_allows_full_height_layout(full_height)
  item
}

///|
/// Wrap `view` in an `NSViewController` and create a content pane
/// `NSSplitViewItem` (`splitViewItemWithViewController:`) with an optional
/// minimum thickness.
pub fn NSSplitViewItem::content_pane(
  view : NSView,
  min_width~ : Double = 240.0,
) -> NSSplitViewItem {
  let vc = NSViewController::new()
  vc.set_view(view)
  let item = NSSplitViewItem::split_view_item_with_view_controller(vc)
  if min_width > 0.0 {
    item.set_minimum_thickness(min_width)
  }
  item
}

///|
/// Construct a two-column `NSSplitViewController` containing `sidebar` and
/// `detail` items (ready to attach as `window.contentViewController`).
pub fn NSSplitViewController::two_column(
  sidebar : NSSplitViewItem,
  detail : NSSplitViewItem,
) -> NSSplitViewController {
  let svc = NSSplitViewController::new()
  svc.add_split_view_item(sidebar)
  svc.add_split_view_item(detail)
  svc
}

///|
/// Observe `self.isCollapsed` (`"collapsed"`) via safe KVO
/// (`@Foundation.NSObject::observe_key_path` with `WeakRef` + `on_dealloc`
/// auto-cleanup), avoiding any reassignment of `NSSplitViewController`'s own
/// internal `NSSplitView.delegate`.
pub fn NSSplitViewItem::on_collapsed_change(
  self : NSSplitViewItem,
  handler : (Bool) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_item = @Objc2Runtime.WeakRef::new(self)
  self
  .as_nsobject()
  .observe_key_path("collapsed", fn(_new_val) {
    guard weak_item.get() is Some(item) else { return }
    handler(item.is_collapsed())
  })
}
