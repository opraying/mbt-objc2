///|
/// - **Overlay**: higher-order
///
/// Ergonomic `CATransaction` and `CALayer` geometry, styling, and image
/// contents helpers (`QuartzCore`).

///|
/// Execute `f()` inside a `CATransaction` with implicit CoreAnimation actions
/// disabled (`[CATransaction setDisableActions:YES]`). Guarantees
/// `CATransaction::commit()` via `defer` even if `f` raises.
pub fn[T] CATransaction::without_actions(f : () -> T raise?) -> T raise? {
  CATransaction::begin()
  defer CATransaction::commit()
  CATransaction::set_disable_actions(true)
  f()
}

///|
/// Execute `f()` inside a `CATransaction` configured with `duration` seconds.
/// Guarantees `CATransaction::commit()` via `defer` even if `f` raises.
pub fn[T] CATransaction::with_duration(
  duration : Double,
  f : () -> T raise?,
) -> T raise? {
  CATransaction::begin()
  defer CATransaction::commit()
  CATransaction::set_animation_duration(duration)
  f()
}

///|
/// Return `self.frame()` as `(x, y, width, height)`.
pub fn CALayer::frame_rect(self : CALayer) -> (Double, Double, Double, Double) {
  let f = self.frame()
  (f.origin.x, f.origin.y, f.size.width, f.size.height)
}

///|
/// Set `self.frame` from scalar `(x, y, width, height)`.
pub fn CALayer::set_frame_rect(
  self : CALayer,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  self.set_frame(@CoreFoundation.CGRect::new(x, y, width, height))
}

///|
/// Return `self.bounds()` as `(x, y, width, height)`.
pub fn CALayer::bounds_rect(self : CALayer) -> (Double, Double, Double, Double) {
  let b = self.bounds()
  (b.origin.x, b.origin.y, b.size.width, b.size.height)
}

///|
/// Set `self.bounds` from scalar `(x, y, width, height)`.
pub fn CALayer::set_bounds_rect(
  self : CALayer,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  self.set_bounds(@CoreFoundation.CGRect::new(x, y, width, height))
}

///|
/// Return `self.bounds().size` as `(width, height)`.
pub fn CALayer::size(self : CALayer) -> (Double, Double) {
  let b = self.bounds()
  (b.size.width, b.size.height)
}

///|
/// Update `self.bounds` size while preserving its current origin.
pub fn CALayer::set_size(
  self : CALayer,
  width : Double,
  height : Double,
) -> Unit {
  let b = self.bounds()
  self.set_bounds(
    @CoreFoundation.CGRect::new(b.origin.x, b.origin.y, width, height),
  )
}

///|
/// Update `self.frame` origin `(x, y)` while preserving its current size.
pub fn CALayer::set_origin(self : CALayer, x : Double, y : Double) -> Unit {
  let f = self.frame()
  self.set_frame(@CoreFoundation.CGRect::new(x, y, f.size.width, f.size.height))
}

///|
/// Set `self.position` from scalar `(x, y)`.
pub fn CALayer::set_position_xy(self : CALayer, x : Double, y : Double) -> Unit {
  self.set_position(@CoreFoundation.CGPoint::new(x, y))
}

///|
/// Set `self.anchorPoint` from scalar `(ax, ay)`.
pub fn CALayer::set_anchor_xy(self : CALayer, ax : Double, ay : Double) -> Unit {
  self.set_anchor_point(@CoreFoundation.CGPoint::new(ax, ay))
}

///|
/// Configure `anchor_point = (0, 0)`, `position = (x, y)`, and
/// `bounds = (0, 0, width, height)` in one helper, matching top-left/origin
/// layout coordinates cleanly.
pub fn CALayer::set_geometry(
  self : CALayer,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
  anchor_x~ : Double = 0.0,
  anchor_y~ : Double = 0.0,
) -> Unit {
  self.set_anchor_point(@CoreFoundation.CGPoint::new(anchor_x, anchor_y))
  self.set_position(
    @CoreFoundation.CGPoint::new(x + width * anchor_x, y + height * anchor_y),
  )
  self.set_bounds(@CoreFoundation.CGRect::new(0.0, 0.0, width, height))
}

///|
/// Set `backgroundColor` from sRGB `(r, g, b, a)` components in `[0.0, 1.0]`.
pub fn CALayer::set_background_rgba(
  self : CALayer,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  match @CoreGraphics.cg_color_srgb(r, g, b, a) {
    Some(c) => c.with_raw(fn(raw) { self.set_background_color(Some(raw)) })
    None => ()
  }
}

///|
/// Set `borderColor` from sRGB `(r, g, b, a)` and `borderWidth` in points.
pub fn CALayer::set_border_rgba(
  self : CALayer,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
  width~ : Double = 1.0,
) -> Unit {
  match @CoreGraphics.cg_color_srgb(r, g, b, a) {
    Some(c) => c.with_raw(fn(raw) { self.set_border_color(Some(raw)) })
    None => ()
  }
  self.set_border_width(width)
}

///|
/// Configure drop-shadow color, opacity, offset, and blur radius on `self`.
pub fn CALayer::set_shadow(
  self : CALayer,
  r~ : Double = 0.0,
  g~ : Double = 0.0,
  b~ : Double = 0.0,
  a~ : Double = 1.0,
  opacity~ : Double = 0.5,
  offset_x~ : Double = 0.0,
  offset_y~ : Double = -2.0,
  radius~ : Double = 4.0,
) -> Unit {
  match @CoreGraphics.cg_color_srgb(r, g, b, a) {
    Some(c) => c.with_raw(fn(raw) { self.set_shadow_color(Some(raw)) })
    None => ()
  }
  self.set_shadow_opacity(opacity)
  self.set_shadow_offset(@CoreFoundation.CGSize::new(offset_x, offset_y))
  self.set_shadow_radius(radius)
}

///|
/// Set `CALayer.contents` directly to a toll-free bridged `CGImage` (or `None`
/// to clear).
pub fn CALayer::set_contents_cgimage(
  self : CALayer,
  img : @CoreGraphics.CGImage?,
) -> Unit {
  match img {
    Some(cg) => {
      let obj : @Foundation.NSObject? = @Objc2Runtime.bridge_from_cf(cg)
      self.set_contents(obj)
    }
    None => self.set_contents(None)
  }
}

///|
/// Set `CALayer.contents` directly to a toll-free bridged `IOSurface` (or
/// `None` to clear), skipping any `CGImage` wrapper or pixel copy so the
/// WindowServer / Render Server samples the backing surface directly.
pub fn CALayer::set_contents_iosurface(
  self : CALayer,
  surface : @IOSurface.IOSurface?,
) -> Unit {
  match surface {
    Some(surf) => {
      let obj : @Foundation.NSObject? = @Objc2Runtime.bridge_from_cf(surf)
      self.set_contents(obj)
    }
    None => self.set_contents(None)
  }
}

///|
/// Upload tight-row 8-bpc RGBA pixels as `self.contents` using zero-copy
/// `CGImage::create_rgba8_zero_copy`. Returns `true` on success.
pub fn CALayer::set_contents_rgba8(
  self : CALayer,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  premultiplied~ : Bool = true,
  srgb~ : Bool = true,
) -> Bool {
  match
    @CoreGraphics.CGImage::create_rgba8_zero_copy(
      width,
      height,
      bytes,
      premultiplied~,
      srgb~,
    ) {
    Some(cg) => {
      cg.with_raw(fn(raw) { self.set_contents_cgimage(Some(raw)) })
      true
    }
    None => false
  }
}

///|
/// Return `self.sublayers()` as a MoonBit `Array[CALayer]`.
pub fn CALayer::sublayer_list(self : CALayer) -> Array[CALayer] {
  match self.sublayers() {
    None => []
    Some(arr) => {
      let n = arr.len()
      let out : Array[CALayer] = Array(capacity=n)
      for i in 0..<n {
        match arr.get_as(i) {
          Some(l) => out.push(l)
          None => ()
        }
      }
      out
    }
  }
}

///|
/// Detach all sublayers from `self`.
pub fn CALayer::remove_all_sublayers(self : CALayer) -> Unit {
  for sub in self.sublayer_list() {
    sub.remove_from_superlayer()
  }
}

///|
/// Return the deepest sublayer (or `self`) containing `(x, y)` in superlayer
/// coordinates (`-[CALayer hitTest:]`).
pub fn CALayer::hit_test_xy(self : CALayer, x : Double, y : Double) -> CALayer? {
  self.hit_test(@CoreFoundation.CGPoint::new(x, y))
}

///|
/// Set `self.colors` from sRGB `(r, g, b, a)` stops in `[0.0, 1.0]`, bridging
/// each `CGColor` safely into an `NSArray`.
pub fn CAGradientLayer::set_colors_rgba(
  self : CAGradientLayer,
  stops : ArrayView[(Double, Double, Double, Double)],
) -> Unit {
  let objs : Array[@Foundation.NSObject] = Array(capacity=stops.length())
  for stop in stops {
    let (r, g, b, a) = stop
    match @CoreGraphics.cg_color_srgb(r, g, b, a) {
      Some(c) =>
        match c.with_raw(fn(raw) { @Objc2Runtime.bridge_from_cf(raw) }) {
          Some(obj) => objs.push(obj)
          None => ()
        }
      None => ()
    }
  }
  let arr = @Foundation.NSArrayOf::from_array(objs[:])
  self.set_colors(Some(arr.as_nsarray()))
}

///|
/// Set `self.locations` from floating-point stop positions (`ArrayView[Double]`).
pub fn CAGradientLayer::set_location_stops(
  self : CAGradientLayer,
  locations : ArrayView[Double],
) -> Unit {
  let nums : Array[@Foundation.NSNumber] = Array(capacity=locations.length())
  for loc in locations {
    nums.push(@Foundation.NSNumber::number_with_double(loc))
  }
  self.set_locations(Some(@Foundation.NSArrayOf::from_array(nums[:])))
}
