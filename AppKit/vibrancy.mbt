///|
/// - **Overlay**: builder-values
///
/// Ergonomic vibrancy (`NSVisualEffectView`), Liquid Glass (`NSGlassEffectView`
/// on macOS 26+ with `NSVisualEffectView` fallback), hit-test passthrough host,
/// and `NSWindow` titlebar / safe-area helpers.

///|
let passthrough_view_decl : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }

///|
fn get_passthrough_view_decl() -> @Objc2Runtime.ClassDecl {
  match passthrough_view_decl.val {
    Some(d) => d
    None => {
      let d = NSView::subclass(
          "Obc2AppKitPassthroughView_\{@Objc2Runtime.image_id()}",
        )
        |> NSView::on_hit_test(fn(_me, _pt) { None })
      passthrough_view_decl.val = Some(d)
      d
    }
  }
}

///|
/// Create an `NSView` subclass whose `hitTest:` returns `None` so mouse events
/// pass through to views behind or owning it.
pub fn NSView::new_passthrough(frame : @CoreFoundation.CGRect) -> NSView {
  let decl = get_passthrough_view_decl()
  match
    decl.instance_with(fn(o) {
      Some(NSView::from_object(o).init_with_frame(frame).as_object())
    }) {
    Some(obj) => NSView::from_object(obj)
    None => NSView::with_frame(frame)
  }
}

///|
/// Toggle pointer passthrough on an existing view (CSS `pointer-events: none`):
/// while on, `hitTest:` answers `None` for the view and its subtree, so mouse
/// events reach whatever is behind it. Delegates to `NSView::set_pointer_events`
/// (`true` -> `PointerEvents::None_`, `false` -> `PointerEvents::Auto`) so it
/// composes with retained layer transforms, cursors, and responder overlays.
/// Returns `false` when the view cannot be switched.
pub fn NSView::set_hit_test_passthrough(self : NSView, on : Bool) -> Bool {
  self.set_pointer_events(if on { None_ } else { Auto })
}

///|
let passthrough_visual_effect_decl : Ref[@Objc2Runtime.ClassDecl?] = {
  val: None,
}

///|
fn get_passthrough_visual_effect_decl() -> @Objc2Runtime.ClassDecl {
  match passthrough_visual_effect_decl.val {
    Some(d) => d
    None => {
      let d = @Objc2Runtime.ClassDecl::deriving(
          "Obc2AppKitPassthroughVisualEffectView_\{@Objc2Runtime.image_id()}",
          NSVisualEffectView::static_class(),
        )
        |> NSView::on_hit_test(fn(_me, _pt) { None })
      passthrough_visual_effect_decl.val = Some(d)
      d
    }
  }
}

///|
/// Create and configure an `NSVisualEffectView` (optionally hit-test
/// transparent via `passthrough_hit_test`).
pub fn make_visual_effect_view(
  frame : @CoreFoundation.CGRect,
  material~ : NSVisualEffectMaterial = NSVisualEffectMaterial::popover(),
  blending_mode~ : NSVisualEffectBlendingMode = NSVisualEffectBlendingMode::within_window(),
  state~ : NSVisualEffectState = NSVisualEffectState::active(),
  passthrough_hit_test~ : Bool = false,
) -> NSView {
  let vev = if passthrough_hit_test {
    let decl = get_passthrough_visual_effect_decl()
    match
      decl.instance_with(fn(o) {
        Some(
          NSVisualEffectView::from_object(o).init_with_frame(frame).as_object(),
        )
      }) {
      Some(obj) => NSVisualEffectView::from_object(obj)
      None => NSVisualEffectView::new_with_frame(frame)
    }
  } else {
    NSVisualEffectView::new_with_frame(frame)
  }
  vev.set_blending_mode(blending_mode)
  vev.set_state(state)
  vev.set_material(material)
  let view = vev.as_nsview()
  view.set_wants_layer(true)
  view
}

///|
/// Create an `NSGlassEffectView` on macOS 26+ when available, falling back to
/// `make_visual_effect_view` on older macOS releases.
///
/// Returns `(view, used_glass)`. When `passthrough_hit_test` is `true`, mouse
/// hit-testing returns `None`.
pub fn make_glass_or_visual_effect_view(
  frame : @CoreFoundation.CGRect,
  clear_glass~ : Bool = false,
  corner_radius~ : Double = 0.0,
  fallback_material~ : NSVisualEffectMaterial = NSVisualEffectMaterial::popover(),
  passthrough_hit_test~ : Bool = false,
) -> (NSView, Bool) {
  if NSGlassEffectView::alloc_available() &&
    NSGlassEffectView::init_with_frame_available() &&
    NSGlassEffectView::set_style_available() {
    let local_rect = @CoreFoundation.CGRect::new(
      0.0,
      0.0,
      frame.size.width,
      frame.size.height,
    )
    let glass_opt : NSGlassEffectView? = Some(
      {
        let g = NSGlassEffectView::alloc()
        let g = g.init_with_frame(
          if passthrough_hit_test {
            local_rect
          } else {
            frame
          },
        )
        let style = if clear_glass {
          NSGlassEffectViewStyle::clear()
        } else {
          NSGlassEffectViewStyle::regular()
        }
        g.set_style(style)
        if corner_radius > 0.0 &&
          NSGlassEffectView::set_corner_radius_available() {
          g.set_corner_radius(corner_radius)
        }
        g
      },
    ) catch {
      _ => None
    }
    match glass_opt {
      Some(glass) => {
        let g_view = glass.as_nsview()
        g_view.set_wants_layer(true)
        if passthrough_hit_test {
          let host = NSView::new_passthrough(frame)
          host.set_wants_layer(true)
          g_view.set_autoresizing_mask(
            NSAutoresizingMaskOptions::view_width_sizable() |
            NSAutoresizingMaskOptions::view_height_sizable(),
          )
          host.add_subview(g_view)
          return (host, true)
        }
        return (g_view, true)
      }
      None => ()
    }
  }
  (
    make_visual_effect_view(
      frame,
      material=fallback_material,
      passthrough_hit_test~,
    ),
    false,
  )
}

///|
/// Configure `self`'s titlebar transparency, `NSWindowStyleMaskFullSizeContentView`,
/// and `titleVisibility`.
pub fn NSWindow::set_titlebar_style(
  self : NSWindow,
  transparent~ : Bool,
  hide_title~ : Bool = true,
) -> Unit {
  let full_size = NSWindowStyleMask::full_size_content_view()
  let mask = self.style_mask()
  let next_mask = if transparent {
    mask | full_size
  } else {
    mask.remove(full_size)
  }
  self.set_style_mask(next_mask)
  self.set_titlebar_appears_transparent(transparent)
  self.set_title_visibility(
    if transparent && hide_title {
      NSWindowTitleVisibility::hidden()
    } else {
      NSWindowTitleVisibility::visible()
    },
  )
}

///|
/// Compute `self`'s effective content safe-area insets in points, accounting
/// for full-screen display notch/housing overlap and transparent full-size
/// titlebar traffic-light clearance.
pub fn NSWindow::effective_safe_area_insets(
  self : NSWindow,
) -> @Foundation.NSEdgeInsets {
  let content = match self.content_view() {
    Some(v) => v
    None => return @Foundation.NSEdgeInsets::default()
  }
  let v = content.safe_area_insets()
  let mut top = if v.top > 0.0 { v.top } else { 0.0 }
  let mut right = if v.right > 0.0 { v.right } else { 0.0 }
  let mut bottom = if v.bottom > 0.0 { v.bottom } else { 0.0 }
  let mut left = if v.left > 0.0 { v.left } else { 0.0 }
  let mask = self.style_mask()
  if (mask & NSWindowStyleMask::full_screen()) !=
    @Objc2Runtime.Bitflags::empty() {
    match self.screen() {
      Some(scr) => {
        let s = scr.safe_area_insets()
        let sf = scr.frame()
        let wf = self.frame()
        let s_top = s.top - (sf.max_y() - wf.max_y())
        let s_bottom = s.bottom - (wf.min_y() - sf.min_y())
        let s_left = s.left - (wf.min_x() - sf.min_x())
        let s_right = s.right - (sf.max_x() - wf.max_x())
        if s_top > top {
          top = s_top
        }
        if s_bottom > bottom {
          bottom = s_bottom
        }
        if s_left > left {
          left = s_left
        }
        if s_right > right {
          right = s_right
        }
      }
      None => ()
    }
  } else if (mask & NSWindowStyleMask::full_size_content_view()) !=
    @Objc2Runtime.Bitflags::empty() &&
    self.titlebar_appears_transparent() &&
    left < 1.0 {
    let mut btn_inset = 76.0
    match self.standard_window_button(NSWindowButton::zoom_button()) {
      Some(zoom) => {
        let zv = zoom.as_nsview()
        if !zv.is_hidden() && zv.superview() is Some(_) {
          let r = content.convert_rect_from_view(zv.bounds(), view=zv)
          if r.max_x() > 0.0 {
            btn_inset = (r.max_x() + 8.0).ceil()
          }
        }
      }
      None => ()
    }
    left = btn_inset
  }
  @Foundation.NSEdgeInsets::new(top, left, bottom, right)
}
