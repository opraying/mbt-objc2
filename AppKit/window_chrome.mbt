///|
/// - **Overlay**: builder-values
///
/// Ergonomic `NSWindow` chromeless titlebar, window-drag, and vibrancy helpers.

///|
/// Configure `self`'s titlebar chrome:
/// - `hidden_titlebar`: hides or shows the window title text (`titleVisibility`).
/// - `transparent`: makes the titlebar background transparent (`titlebarAppearsTransparent`).
/// - `full_size_content`: toggles `NSWindowStyleMask::full_size_content_view()`.
pub fn NSWindow::configure_chromeless_titlebar(
  self : NSWindow,
  hidden_titlebar~ : Bool,
  transparent~ : Bool,
  full_size_content~ : Bool,
) -> Unit {
  let full_size = NSWindowStyleMask::full_size_content_view()
  let mask = self.style_mask()
  let next_mask = if full_size_content {
    mask | full_size
  } else {
    mask.remove(full_size)
  }
  self.set_style_mask(next_mask)
  self.set_titlebar_appears_transparent(transparent)
  self.set_title_visibility(
    if hidden_titlebar {
      NSWindowTitleVisibility::hidden()
    } else {
      NSWindowTitleVisibility::visible()
    },
  )
}

///|
/// Safely forward `[NSApp currentEvent]` (if non-nil and a mouse-down/dragged
/// event) to `-[NSWindow performWindowDragWithEvent:]`.
///
/// Returns `true` if a drag was initiated, or `false` when no suitable current
/// event exists or AppKit raised an exception.
pub fn NSWindow::perform_drag_with_current_event(self : NSWindow) -> Bool {
  match ns_app().current_event() {
    Some(ev) => {
      let ty = ev.type_()
      if ty == NSEventType::left_mouse_down() ||
        ty == NSEventType::left_mouse_dragged() ||
        ty == NSEventType::right_mouse_down() ||
        ty == NSEventType::right_mouse_dragged() ||
        ty == NSEventType::other_mouse_down() ||
        ty == NSEventType::other_mouse_dragged() {
        self.perform_window_drag_with_event(ev)
        match @Objc2Runtime.take_exception() {
          Some(_) => false
          None => true
        }
      } else {
        false
      }
    }
    None => false
  }
}

///|
/// Install a full-bleed autoresizing `NSVisualEffectView` at the back of
/// `window`'s `content_view`.
///
/// `material` defaults to `NSVisualEffectMaterialUnderWindowBackground` (21)
/// and `blending_mode` defaults to `NSVisualEffectBlendingModeBehindWindow` (0).
/// When `blending_mode` is `BehindWindow`, `window` is configured non-opaque
/// with a clear background color. Returns `None` if `window` has no `content_view`.
pub fn install_vibrancy_view(
  window : NSWindow,
  material~ : Int32 = NSVisualEffectMaterialUnderWindowBackground.to_int(),
  blending_mode~ : Int32 = NSVisualEffectBlendingModeBehindWindow.to_int(),
) -> NSVisualEffectView? {
  let content = match window.content_view() {
    Some(v) => v
    None => return None
  }
  let vev = NSVisualEffectView::new_with_frame(content.bounds())
  vev.set_material(NSVisualEffectMaterial::from_raw(material.to_int64()))
  vev.set_blending_mode(
    NSVisualEffectBlendingMode::from_raw(blending_mode.to_int64()),
  )
  vev.set_state(NSVisualEffectState::active())
  let view = vev.as_nsview()
  view.set_wants_layer(true)
  view.set_autoresizing_mask(
    NSAutoresizingMaskOptions::view_width_sizable() |
    NSAutoresizingMaskOptions::view_height_sizable(),
  )
  let existing = content.subviews()
  match existing.get_as(0) {
    Some(first) =>
      content.add_subview_positioned(
        view,
        NSWindowOrderingMode::below(),
        relative_to=first,
      )
    None => content.add_subview(view)
  }
  if blending_mode.to_int64() == NSVisualEffectBlendingModeBehindWindow {
    window.set_opaque(false)
    window.set_background_color(NSColor::clear_color())
  }
  Some(vev)
}
