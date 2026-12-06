///|
/// - **Overlay**: builder-values
///
/// Ergonomic `NSView` frame/bounds/size/layer geometry helpers (`AppKit`).

///|
/// Return `self.frame()` as `(x, y, width, height)`.
pub fn NSView::frame_rect(self : NSView) -> (Double, Double, Double, Double) {
  let f = self.frame()
  (f.origin.x, f.origin.y, f.size.width, f.size.height)
}

///|
/// Set `self.frame` from scalar `(x, y, width, height)`.
pub fn NSView::set_frame_rect(
  self : NSView,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  self.set_frame(@CoreFoundation.CGRect::new(x, y, width, height))
}

///|
/// Return `self.bounds()` as `(x, y, width, height)`.
pub fn NSView::bounds_rect(self : NSView) -> (Double, Double, Double, Double) {
  let b = self.bounds()
  (b.origin.x, b.origin.y, b.size.width, b.size.height)
}

///|
/// Set `self.bounds` from scalar `(x, y, width, height)`.
pub fn NSView::set_bounds_rect(
  self : NSView,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  self.set_bounds(@CoreFoundation.CGRect::new(x, y, width, height))
}

///|
/// Return `self.frame().origin` as `(x, y)`.
pub fn NSView::origin(self : NSView) -> (Double, Double) {
  let f = self.frame()
  (f.origin.x, f.origin.y)
}

///|
/// Return `self.frame().size` as `(width, height)`.
pub fn NSView::size(self : NSView) -> (Double, Double) {
  let f = self.frame()
  (f.size.width, f.size.height)
}

///|
/// Update `self.frame` origin `(x, y)` while preserving size.
pub fn NSView::set_origin(self : NSView, x : Double, y : Double) -> Unit {
  self.set_frame_origin(@CoreFoundation.CGPoint::new(x, y))
}

///|
/// Update `self.frame` size `(width, height)` while preserving origin.
pub fn NSView::set_size(self : NSView, width : Double, height : Double) -> Unit {
  self.set_frame_size(@CoreFoundation.CGSize::new(width, height))
}

///|
/// Enable layer-backing (`wantsLayer = true`) and return the backing `CALayer`,
/// if available.
pub fn NSView::ensure_layer(self : NSView) -> @QuartzCore.CALayer? {
  self.set_wants_layer(true)
  self.layer()
}

///|
/// Return `self.subviews()` as a MoonBit `Array[NSView]`.
pub fn NSView::subview_list(self : NSView) -> Array[NSView] {
  let arr = self.subviews()
  let n = arr.len()
  let out : Array[NSView] = Array(capacity=n)
  for i in 0..<n {
    match arr.get_as(i) {
      Some(v) => out.push(v)
      None => ()
    }
  }
  out
}

///|
/// Detach all subviews from `self`.
pub fn NSView::remove_all_subviews(self : NSView) -> Unit {
  for sub in self.subview_list() {
    sub.remove_from_superview()
  }
}

///|
/// Return the view's window backing scale factor (falling back to
/// `NSScreen::main_screen()` or `1.0`).
pub fn NSView::backing_scale_factor(self : NSView) -> Double {
  match self.window() {
    Some(w) => w.backing_scale_factor()
    None =>
      match NSScreen::main_screen() {
        Some(s) => s.backing_scale_factor()
        None => 1.0
      }
  }
}

///|
/// Set layer-backed background color on `self` from sRGB `(r, g, b, a)`.
pub fn NSView::set_background_rgba(
  self : NSView,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  match self.ensure_layer() {
    Some(layer) =>
      match @CoreGraphics.cg_color_srgb(r, g, b, a) {
        Some(c) => c.with_raw(fn(raw) { layer.set_background_color(Some(raw)) })
        None => ()
      }
    None => ()
  }
}

///|
/// Set layer-backed `cornerRadius` (and `masksToBounds`) on `self`.
pub fn NSView::set_corner_radius(
  self : NSView,
  radius : Double,
  masks_to_bounds~ : Bool = true,
) -> Unit {
  match self.ensure_layer() {
    Some(layer) => {
      layer.set_corner_radius(radius)
      layer.set_masks_to_bounds(masks_to_bounds)
    }
    None => ()
  }
}

///|
/// Set layer-backed border color `(r, g, b, a)` and `width` in points on `self`.
/// When `width <= 0.0` or `a <= 0.0`, clears the border width and color.
pub fn NSView::set_border_rgba(
  self : NSView,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
  width~ : Double = 1.0,
) -> Unit {
  match self.ensure_layer() {
    Some(layer) =>
      if width > 0.0 && a > 0.0 {
        layer.set_border_rgba(r, g, b, a, width~)
      } else {
        layer.set_border_width(0.0)
        layer.set_border_color(None)
      }
    None => ()
  }
}

///|
/// Resize `self` to match `superview.bounds()` and enable width/height
/// autoresizing. No-op when `self` has no superview.
pub fn NSView::fill_superview(self : NSView) -> Unit {
  match self.superview() {
    Some(sup) => {
      self.set_frame(sup.bounds())
      self.set_autoresizing_mask(
        NSAutoresizingMaskOptions::view_width_sizable() |
        NSAutoresizingMaskOptions::view_height_sizable(),
      )
    }
    None => ()
  }
}

///|
/// Add any `&IsNSView` (e.g. `NSTextField`, `NSButton`, `NSView`) as a subview of `self`.
pub fn NSView::add_view(self : NSView, subview : &IsNSView) -> Unit {
  self.add_subview(subview.as_nsview())
}

///|
let flipped_view_decl : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }

///|
let flipped_clip_decl : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }

///|
/// Allocate a top-left-origin (`isFlipped == true`) `NSView` with `frame`,
/// reusing a single shared Objective-C subclass across all calls.
pub fn NSView::flipped_with_frame(frame : @CoreFoundation.CGRect) -> NSView {
  let decl = match flipped_view_decl.val {
    Some(d) => d
    None => {
      let d = @Objc2Runtime.ClassDecl::deriving(
          "Obc2AppKitFlippedView_\{@Objc2Runtime.image_id()}",
          NSView::static_class(),
        )
        |> NSView::on_is_flipped(fn(_) { true })
      flipped_view_decl.val = Some(d)
      d
    }
  }
  let v = match decl.instance() {
    Some(obj) => NSView::from_object(obj)
    None => NSView::with_frame(frame)
  }
  v.set_frame(frame)
  v
}

///|
/// Allocate a top-left-origin (`isFlipped == true`) `NSClipView` suitable for
/// frame-driven `NSScrollView` content, reusing a single shared subclass.
pub fn NSClipView::flipped() -> NSClipView {
  let decl = match flipped_clip_decl.val {
    Some(d) => d
    None => {
      let d = @Objc2Runtime.ClassDecl::deriving(
          "Obc2AppKitFlippedClipView_\{@Objc2Runtime.image_id()}",
          NSClipView::static_class(),
        )
        |> NSView::on_is_flipped(fn(_) { true })
      flipped_clip_decl.val = Some(d)
      d
    }
  }
  match decl.instance() {
    Some(obj) => NSClipView::from_object(obj)
    None => NSClipView::alloc().init()
  }
}
