///|
/// - **Overlay**: higher-order
///
/// Ergonomic `CATransaction` and `CALayer` geometry, styling, and image
/// contents helpers (`QuartzCore`).

///|
extern "C" fn objc2_ca_get_without_actions_depth() -> Int32 = "objc2_ca_get_without_actions_depth"

///|
extern "C" fn objc2_ca_set_without_actions_depth(depth : Int32) -> Unit = "objc2_ca_set_without_actions_depth"

///|
/// Begin a flush-level implicit-action-disabling `CATransaction` scope.
/// Paired calls may nest; only the outermost scope calls
/// `CATransaction::begin()` and `CATransaction::set_disable_actions(true)`.
pub fn CATransaction::begin_without_actions() -> Unit {
  let d = objc2_ca_get_without_actions_depth()
  if d == 0 {
    CATransaction::begin()
    CATransaction::set_disable_actions(true)
  }
  objc2_ca_set_without_actions_depth(d + 1)
}

///|
/// End a flush-level implicit-action-disabling `CATransaction` scope paired
/// with `CATransaction::begin_without_actions()`.
pub fn CATransaction::end_without_actions() -> Unit {
  let d = objc2_ca_get_without_actions_depth()
  if d > 0 {
    let next = d - 1
    objc2_ca_set_without_actions_depth(next)
    if next == 0 {
      CATransaction::commit()
    }
  }
}

///|
/// Execute `f()` inside a `CATransaction` with implicit CoreAnimation actions
/// disabled (`[CATransaction setDisableActions:YES]`). Guarantees
/// `CATransaction::commit()` via `defer` even if `f` raises. When already
/// nested inside an outer `without_actions` / `begin_without_actions` scope,
/// executes `f()` directly with zero CoreAnimation transaction overhead.
pub fn[T] CATransaction::without_actions(f : () -> T raise?) -> T raise? {
  if objc2_ca_get_without_actions_depth() > 0 {
    return f()
  }
  CATransaction::begin_without_actions()
  defer CATransaction::end_without_actions()
  f()
}

///|
/// Execute `f()` inside a `CATransaction` configured with `duration` seconds.
/// Guarantees `CATransaction::commit()` via `defer` even if `f` raises.
/// Explicitly re-enables actions (`setDisableActions:NO`) so animations run
/// even when invoked inside an outer `without_actions` transaction.
pub fn[T] CATransaction::with_duration(
  duration : Double,
  f : () -> T raise?,
) -> T raise? {
  let saved_depth = objc2_ca_get_without_actions_depth()
  objc2_ca_set_without_actions_depth(0)
  defer objc2_ca_set_without_actions_depth(saved_depth)
  CATransaction::begin()
  defer CATransaction::commit()
  CATransaction::set_disable_actions(false)
  CATransaction::set_animation_duration(duration)
  f()
}

///|
/// Set the current transaction's completion block
/// (`[CATransaction setCompletionBlock:]`): `block` runs on the main thread
/// once every animation added inside this transaction has finished or been
/// removed. Readable alias of the generated `CATransaction::set`.
pub fn CATransaction::set_completion_block(block : () -> Unit) -> Unit {
  CATransaction::set(block)
}

///|
let cached_disabled_layer_actions : Ref[
  @Foundation.NSDictionaryOf[@Foundation.NSString, CAAction]?,
] = { val: None, }

///|
fn disabled_layer_actions_dict() -> @Foundation.NSDictionaryOf[
  @Foundation.NSString,
  CAAction,
] {
  match cached_disabled_layer_actions.val {
    Some(d) => d
    None => {
      let null_action = CAAction::from_object(
        @Foundation.NSNull::null().as_object(),
      )
      let keys = [
        "bounds", "position", "sublayers", "hidden", "opacity", "path", "shadowPath",
        "backgroundColor", "borderColor", "borderWidth", "cornerRadius", "transform",
        "contents", "contentsScale", "masksToBounds", "shadowColor", "shadowOffset",
        "shadowOpacity", "shadowRadius", "fillColor", "strokeColor", "lineWidth",
        "lineDashPattern", "zPosition", "anchorPoint", "onOrderIn", "onOrderOut",
      ]
      let pairs : Array[(@Foundation.NSString, CAAction)] = Array(
        capacity=keys.length(),
      )
      for k in keys {
        pairs.push((@Foundation.NSString::of(k), null_action))
      }
      let dict = @Foundation.NSDictionaryOf::from_pairs(pairs[:])
      cached_disabled_layer_actions.val = Some(dict)
      dict
    }
  }
}

///|
/// Attach a shared process-wide `NSNull` `actions` dictionary to `self`
/// (`-[CALayer setActions:]`) disabling implicit 0.25s CoreAnimation
/// transitions for geometry, visibility, border, shadow, shape, and transform
/// keys (`bounds`, `position`, `sublayers`, `hidden`, `opacity`, `path`,
/// `shadowPath`, `backgroundColor`, `borderColor`, `borderWidth`,
/// `cornerRadius`, `transform`, and related layer/shape properties).
///
/// Explicit animations added via `CALayer::add_animation` are unaffected.
pub fn CALayer::disable_implicit_actions(self : CALayer) -> Unit {
  self.set_actions(Some(disabled_layer_actions_dict()))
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
/// Set `borderColor` from sRGB `(r, g, b, a)` components in `[0.0, 1.0]`
/// without modifying `borderWidth`.
pub fn CALayer::set_border_color_rgba(
  self : CALayer,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  match @CoreGraphics.cg_color_srgb(r, g, b, a) {
    Some(c) => c.with_raw(fn(raw) { self.set_border_color(Some(raw)) })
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
  self.set_border_color_rgba(r, g, b, a)
  self.set_border_width(width)
}

///|
/// Borrow `self.background_color()` (`+0` `CGColor?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CALayer::with_background_color(
  self : CALayer,
  f : (@CoreGraphics.CGColor?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgcolor(self.background_color())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `self.background_color()`, keeping `self` alive across `CFRetain`.
pub fn CALayer::retained_background_color(
  self : CALayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.background_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self.border_color()` (`+0` `CGColor?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CALayer::with_border_color(
  self : CALayer,
  f : (@CoreGraphics.CGColor?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgcolor(self.border_color())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `self.border_color()`, keeping `self` alive across `CFRetain`.
pub fn CALayer::retained_border_color(
  self : CALayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.border_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self.shadow_color()` (`+0` `CGColor?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CALayer::with_shadow_color(
  self : CALayer,
  f : (@CoreGraphics.CGColor?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgcolor(self.shadow_color())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `self.shadow_color()`, keeping `self` alive across `CFRetain`.
pub fn CALayer::retained_shadow_color(
  self : CALayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.shadow_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self.shadow_path()` (`+0` `CGPath?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CALayer::with_shadow_path(
  self : CALayer,
  f : (@CoreGraphics.CGPath?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgpath(self.shadow_path())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGPath]` retained from
/// `self.shadow_path()`, keeping `self` alive across `CFRetain`.
pub fn CALayer::retained_shadow_path(
  self : CALayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGPath]? {
  let raw = self.shadow_path()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgpath(raw)
}

///|
/// Borrow `self.path()` (`+0` `CGPath?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CAShapeLayer::with_path(
  self : CAShapeLayer,
  f : (@CoreGraphics.CGPath?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgpath(self.path())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGPath]` retained from
/// `self.path()`, keeping `self` alive across `CFRetain`.
pub fn CAShapeLayer::retained_path(
  self : CAShapeLayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGPath]? {
  let raw = self.path()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgpath(raw)
}

///|
/// Borrow `self.fill_color()` (`+0` `CGColor?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CAShapeLayer::with_fill_color(
  self : CAShapeLayer,
  f : (@CoreGraphics.CGColor?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgcolor(self.fill_color())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `self.fill_color()`, keeping `self` alive across `CFRetain`.
pub fn CAShapeLayer::retained_fill_color(
  self : CAShapeLayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.fill_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self.stroke_color()` (`+0` `CGColor?`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[R] CAShapeLayer::with_stroke_color(
  self : CAShapeLayer,
  f : (@CoreGraphics.CGColor?) -> R raise?,
) -> R raise? {
  let raw = @CoreGraphics.adopt_cgcolor(self.stroke_color())
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `self.stroke_color()`, keeping `self` alive across `CFRetain`.
pub fn CAShapeLayer::retained_stroke_color(
  self : CAShapeLayer,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.stroke_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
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

///|
/// Cached pixel dimensions and backing scale factor used with
/// `CAMetalLayer::update_drawable_size_if_changed` to avoid redundant
/// swapchain reallocations on frames where window size and DPI did not change.
pub struct DrawableSizeCache {
  mut width_px : Double
  mut height_px : Double
  mut scale : Double
}

///|
/// Create an empty `DrawableSizeCache` (zero dimensions and scale).
pub fn DrawableSizeCache::new() -> DrawableSizeCache {
  { width_px: 0.0, height_px: 0.0, scale: 0.0, }
}

///|
/// Update `self`'s `contentsScale` and `drawableSize` (`width_pt * scale`,
/// `height_pt * scale`) inside a `CATransaction::without_actions` block only
/// when the resolved pixel size or scale differs from `cache`.
///
/// Automatically skips zero or negative dimensions (`width_pt <= 0`,
/// `height_pt <= 0`, `scale <= 0`) to prevent invalid zero-sized Metal drawable
/// allocations during minimize/collapse transitions. Returns `true` when the
/// layer's drawable size or scale was updated.
pub fn CAMetalLayer::update_drawable_size_if_changed(
  self : CAMetalLayer,
  width_pt : Double,
  height_pt : Double,
  scale : Double,
  cache : DrawableSizeCache,
) -> Bool {
  if width_pt <= 0.0 || height_pt <= 0.0 || scale <= 0.0 {
    return false
  }
  let px_w = (width_pt * scale).round()
  let px_h = (height_pt * scale).round()
  if px_w <= 0.0 || px_h <= 0.0 {
    return false
  }
  if (px_w - cache.width_px).abs() < 0.5 &&
    (px_h - cache.height_px).abs() < 0.5 &&
    (scale - cache.scale).abs() < 1.0e-4 {
    return false
  }
  cache.width_px = px_w
  cache.height_px = px_h
  cache.scale = scale
  CATransaction::without_actions(fn() {
    self.as_calayer().set_contents_scale(scale)
    self.set_drawable_size(@CoreFoundation.CGSize::new(px_w, px_h))
  })
  true
}

///|
/// Execute a tear-free live-resize render pass on `self` by enabling
/// `presentsWithTransaction` and wrapping `f` in `CATransaction::without_actions`.
///
/// Restores `self`'s previous `presentsWithTransaction` value via `defer` even
/// if `f` raises. Inside `f`, encode the frame, call `cmd.commit()`,
/// `cmd.wait_until_scheduled()`, and then `drawable.present()` so CoreAnimation
/// commits the resized window frame and Metal drawable atomically without
/// black-border flashes or stretched content.
pub fn[R] CAMetalLayer::with_live_resize_transaction(
  self : CAMetalLayer,
  f : () -> R raise?,
) -> R raise? {
  let prev = self.presents_with_transaction()
  self.set_presents_with_transaction(true)
  defer self.set_presents_with_transaction(prev)
  CATransaction::without_actions(f)
}

///|
/// Attach a `CAMetalDisplayLink` (macOS 14+ / iOS 17+ / tvOS 17+ / visionOS 1+)
/// to `self` on `NSRunLoop.mainRunLoop` in `NSRunLoopCommonModes`, invoking
/// `handler(link, update)` for each scheduled drawable frame.
///
/// Pass `preferred_frame_rate_range` (e.g.
/// `CAFrameRateRange::new(60.0, 120.0, 120.0)`) for ProMotion displays and
/// `preferred_frame_latency` (in frames, e.g. `1.0` or `2.0`) to tune input
/// latency.
///
/// Because `CAMetalDisplayLink` strongly retains `self` while scheduled on the
/// run loop, the returned `Subscription` owns an internal `on_dealloc` guard
/// object: dropping the `Subscription` without calling `cancel()` automatically
/// invalidates the display link and releases both the delegate and `self`. Keep
/// the returned `Subscription` alive for as long as frame callbacks are desired.
/// Returns `Subscription::empty()` if `CAMetalDisplayLink` is unavailable.
pub fn CAMetalLayer::on_metal_display_link(
  self : CAMetalLayer,
  handler : (CAMetalDisplayLink, CAMetalDisplayLinkUpdate) -> Unit,
  preferred_frame_rate_range? : CAFrameRateRange,
  preferred_frame_latency? : Double,
) -> @Objc2Runtime.Subscription {
  guard CAMetalDisplayLink::static_class() is Some(_) else {
    return @Objc2Runtime.Subscription::empty()
  }
  let del = CAMetalDisplayLinkDelegate::implement(fn(decl) {
    decl
    |> CAMetalDisplayLinkDelegate::on_needs_update(fn(_me, link, update) {
      handler(link, update)
    })
  })
  let link = CAMetalDisplayLink::new_with_metal_layer(self)
  link.set_delegate(Some(del))
  match preferred_frame_rate_range {
    Some(r) =>
      link.set_preferred_frame_rate_range((r.minimum, r.maximum, r.preferred))
    None => ()
  }
  match preferred_frame_latency {
    Some(lat) if lat > 0.0 => link.set_preferred_frame_latency(lat)
    _ => ()
  }
  let mode = @Foundation.NSRunLoop::common_modes().unwrap_or(
    @Foundation.NSString::of("kCFRunLoopCommonModes"),
  )
  link.add_to_run_loop(@Foundation.NSRunLoop::main_run_loop(), for_mode=mode)
  let link_slot : Ref[CAMetalDisplayLink?] = { val: Some(link), }
  let del_slot : Ref[CAMetalDisplayLinkDelegate?] = { val: Some(del), }
  let teardown_raw = fn() {
    match link_slot.val {
      Some(l) => {
        link_slot.val = None
        l.set_delegate(None)
        l.invalidate()
      }
      None => ()
    }
    del_slot.val = None
  }
  let guard_obj = @Foundation.NSObject::new().as_object()
  let guard_dealloc_sub = @Objc2Runtime.on_dealloc(guard_obj, fn() {
    teardown_raw()
  })
  @Objc2Runtime.Subscription::with_active(
    fn() {
      @Objc2Runtime.keep_alive(guard_obj)
      guard_dealloc_sub.cancel()
      teardown_raw()
    },
    fn() {
      @Objc2Runtime.keep_alive(guard_obj)
      !(link_slot.val is None)
    },
  )
}
