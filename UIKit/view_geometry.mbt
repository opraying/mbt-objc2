///|
/// - **Overlay**: builder-values
///
/// Ergonomic `UIView` frame/bounds/center/layer geometry helpers (`UIKit`).
/// All methods guard `is_uikit_available()` so plain macOS stub runs stay safe.

///|
/// Set `self.bounds` from scalar `(x, y, width, height)`.
pub fn UIView::set_bounds_rect(
  self : UIView,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.set_bounds(@CoreFoundation.CGRect::new(x, y, width, height))
}

///|
/// Return `self.frame()` origin as `(x, y)`.
pub fn UIView::origin(self : UIView) -> (Double, Double) {
  guard is_uikit_available() else { return (0.0, 0.0) }
  let (x, y, _, _) = self.frame_rect()
  (x, y)
}

///|
/// Return `self.frame()` size as `(width, height)`.
pub fn UIView::size(self : UIView) -> (Double, Double) {
  guard is_uikit_available() else { return (0.0, 0.0) }
  let (_, _, w, h) = self.frame_rect()
  (w, h)
}

///|
/// Update `self.frame` origin `(x, y)` while preserving size.
pub fn UIView::set_origin(self : UIView, x : Double, y : Double) -> Unit {
  guard is_uikit_available() else { return () }
  let (_, _, w, h) = self.frame_rect()
  self.set_frame_rect(x, y, w, h)
}

///|
/// Update `self.frame` size `(width, height)` while preserving origin.
pub fn UIView::set_size(self : UIView, width : Double, height : Double) -> Unit {
  guard is_uikit_available() else { return () }
  let (x, y, _, _) = self.frame_rect()
  self.set_frame_rect(x, y, width, height)
}

///|
/// Return `self.center()` as `(x, y)`.
pub fn UIView::center_xy(self : UIView) -> (Double, Double) {
  guard is_uikit_available() else { return (0.0, 0.0) }
  let c = self.center()
  (c.x, c.y)
}

///|
/// Set `self.center` from `(x, y)`.
pub fn UIView::set_center_xy(self : UIView, x : Double, y : Double) -> Unit {
  guard is_uikit_available() else { return () }
  self.set_center(@CoreFoundation.CGPoint::new(x, y))
}

///|
/// Return `self.subviews()` as a MoonBit `Array[UIView]`.
pub fn UIView::subview_list(self : UIView) -> Array[UIView] {
  guard is_uikit_available() else { return [] }
  let arr = self.subviews()
  let n = arr.len()
  let out : Array[UIView] = Array(capacity=n)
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
pub fn UIView::remove_all_subviews(self : UIView) -> Unit {
  guard is_uikit_available() else { return () }
  for sub in self.subview_list() {
    sub.remove_from_superview()
  }
}

///|
/// Set `self.layer.cornerRadius` (and `clipsToBounds`) on `self`.
pub fn UIView::set_corner_radius(
  self : UIView,
  radius : Double,
  clips_to_bounds~ : Bool = true,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.layer().set_corner_radius(radius)
  self.set_clips_to_bounds(clips_to_bounds)
}

///|
/// Set `self.backgroundColor` from sRGB `(r, g, b, a)`.
pub fn UIView::set_background_rgba(
  self : UIView,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.set_background_color(UIColor::rgba(r, g, b, a))
}

///|
/// Set `self.layer` border color from sRGB `(r, g, b, a)` without modifying
/// `borderWidth`.
pub fn UIView::set_border_color_rgba(
  self : UIView,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.layer().set_border_color_rgba(r, g, b, a)
}

///|
/// Set `self.layer` border color from a `UIColor?` safely (Perceus-safe even on
/// temporary `UIColor` values) without modifying `borderWidth`.
pub fn UIView::set_border_uicolor(self : UIView, color : UIColor?) -> Unit {
  guard is_uikit_available() else { return () }
  let layer = self.layer()
  match color {
    Some(c) => c.with_cg_color(fn(cg) { layer.set_border_color(Some(cg)) })
    None => layer.set_border_color(None)
  }
}

///|
/// Set `self.layer` border color `(r, g, b, a)` and `width` in points.
pub fn UIView::set_border_rgba(
  self : UIView,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
  width~ : Double = 1.0,
) -> Unit {
  guard is_uikit_available() else { return () }
  let layer = self.layer()
  layer.set_border_color_rgba(r, g, b, a)
  layer.set_border_width(width)
}

///|
/// Return `self.contentScaleFactor` (or `1.0` when UIKit is unavailable).
pub fn UIView::backing_scale_factor(self : UIView) -> Double {
  guard is_uikit_available() else { return 1.0 }
  let s = self.content_scale_factor()
  if s > 0.0 {
    s
  } else {
    1.0
  }
}

///|
/// Resize `self` to match `superview.bounds()` and enable flexible width/height
/// autoresizing. No-op when `self` has no superview or UIKit is unavailable.
pub fn UIView::fill_superview(self : UIView) -> Unit {
  guard is_uikit_available() else { return () }
  match self.superview() {
    Some(sup) => {
      self.set_frame(sup.bounds())
      self.set_autoresizing_mask(
        UIViewAutoresizing::flexible_width() |
        UIViewAutoresizing::flexible_height(),
      )
    }
    None => ()
  }
}

///|
/// Add any `&IsUIView` (e.g. `UILabel`, `UITextField`, `UIView`) as a subview
/// of `self`. No-op when UIKit is unavailable.
pub fn UIView::add_view(self : UIView, subview : &IsUIView) -> Unit {
  guard is_uikit_available() else { return () }
  self.add_subview(subview.as_uiview())
}

///|
/// Return `self.safe_area_insets()` safely across all platforms (zero insets on
/// macOS without UIKit).
pub fn UIView::safe_area_insets_or_zero(self : UIView) -> UIEdgeInsets {
  guard is_uikit_available() else {
    return UIEdgeInsets::new(0.0, 0.0, 0.0, 0.0)
  }
  self.safe_area_insets()
}

///|
/// Return `self.safeAreaInsets` as scalar `(top, left, bottom, right)` in
/// points (all `0.0` when UIKit is unavailable).
pub fn UIView::safe_area_insets_tuple(
  self : UIView,
) -> (Double, Double, Double, Double) {
  let insets = self.safe_area_insets_or_zero()
  (insets.top, insets.left, insets.bottom, insets.right)
}
