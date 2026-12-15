///|
/// Black-box QuartzCore. No objc2 `src/tests`; one live round-trip per
/// public area: CAMetalLayer drawable size, CALayer geometry / tree /
/// scalar properties (float `f` such as opacity and shadowOpacity now
/// emit), CATransform3D C functions (`CATransform3D` struct), CATransaction,
/// CABasicAnimation, CAMediaTimingFunction, CAShapeLayer, and the
/// CAFrameRateRange `{fff}` pack. Skipped: CGContext, NSZone, IMP.
/// CGColor/CGPath are `@Objc2Runtime` named types; hello covers
/// `set_background_color`. Gaps are listed at the end of this file.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CAMetalLayer drawable size round-trip" {
  let layer = @QuartzCore.CAMetalLayer::new()
  layer.set_drawable_size(@CoreFoundation.CGSize::new(128.0, 64.0))
  assert_eq(layer.drawable_size(), @CoreFoundation.CGSize::new(128.0, 64.0))
  // Object-typed wrappers in ca.mbt.
  @QuartzCore.cametallayer_set_drawable_size(
    layer.as_object(),
    @CoreFoundation.CGSize::new(32.0, 16.0),
  )
  assert_eq(
    @QuartzCore.cametallayer_drawable_size(layer.as_object()),
    @CoreFoundation.CGSize::new(32.0, 16.0),
  )
}

///|
test "CALayer new and bounds" {
  let layer = @QuartzCore.CALayer::new()
  layer.set_bounds(@CoreFoundation.CGRect::new(1.0, 2.0, 120.0, 80.0))
  assert_eq(layer.bounds(), @CoreFoundation.CGRect::new(1.0, 2.0, 120.0, 80.0))
  assert_eq(layer.bounds().size.height, 80.0)
  assert_true(@QuartzCore.ca_current_media_time() > 0.0)
}

///|
test "CAFrameRateRange make and equal" {
  // CAFrameRateRange is an unnamed-in-values struct: still a `{fff}` tuple.
  let range = @QuartzCore.ca_frame_rate_range_make(24.0, 60.0, 30.0)
  assert_eq(range, (24.0, 60.0, 30.0))
  assert_true(
    @QuartzCore.ca_frame_rate_range_is_equal_to_range(range, (24.0, 60.0, 30.0)),
  )
  assert_false(
    @QuartzCore.ca_frame_rate_range_is_equal_to_range(range, (30.0, 60.0, 30.0)),
  )
}

///|
test "CAAnimation preferredFrameRateRange round-trip" {
  let anim = @QuartzCore.CAAnimation::new()
  anim.set_preferred_frame_rate_range((24.0, 60.0, 30.0))
  assert_eq(anim.preferred_frame_rate_range(), (24.0, 60.0, 30.0))
  assert_true(anim.preferred_frame_rate_range().0 == 24.0)
  assert_true(anim.preferred_frame_rate_range().1 == 60.0)
  assert_true(anim.preferred_frame_rate_range().2 == 30.0)
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn near(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-9
}

///|
fn layer_at(
  arr : @Foundation.NSArrayOf[@QuartzCore.CALayer],
  i : UInt64,
) -> @QuartzCore.CALayer {
  need(arr.object_at_index(i), "sublayer")
}

///|
test "CALayer tree add / insert / remove" {
  let parent = @QuartzCore.CALayer::new()
  let a = @QuartzCore.CALayer::new()
  let b = @QuartzCore.CALayer::new()
  let c = @QuartzCore.CALayer::new()
  let d = @QuartzCore.CALayer::new()
  assert_true(parent.sublayers() is None)
  assert_true(a.superlayer() is None)
  parent.add_sublayer(a)
  parent.add_sublayer(b)
  let subs = need(parent.sublayers(), "sublayers")
  assert_eq(subs.count(), 2UL)
  assert_true(layer_at(subs, 0UL) == a)
  assert_true(layer_at(subs, 1UL) == b)
  assert_true(need(a.superlayer(), "superlayer") == parent)
  // insertSublayer:atIndex: 0 goes first; insertSublayer:above: a.
  parent.insert_sublayer_at_index(c, 0)
  parent.insert_sublayer_above(d, sibling=a)
  let subs = need(parent.sublayers(), "sublayers")
  assert_eq(subs.count(), 4UL)
  assert_true(layer_at(subs, 0UL) == c)
  assert_true(layer_at(subs, 1UL) == a)
  assert_true(layer_at(subs, 2UL) == d)
  assert_true(layer_at(subs, 3UL) == b)
  b.remove_from_superlayer()
  assert_true(b.superlayer() is None)
  let subs = need(parent.sublayers(), "sublayers")
  assert_eq(subs.count(), 3UL)
  assert_false(subs.contains_object(b))
  // replaceSublayer:with: keeps the slot.
  parent.replace_sublayer(d, with_=b)
  let subs = need(parent.sublayers(), "sublayers")
  assert_true(layer_at(subs, 2UL) == b)
  assert_true(d.superlayer() is None)
  parent.set_name(Some(ns("root")))
  assert_eq(need(parent.name(), "name"), "root")
}

///|
test "CALayer scalar properties incl. float opacity" {
  let layer = @QuartzCore.CALayer::new()
  assert_eq(layer.opacity(), 1.0)
  layer.set_opacity(0.25)
  assert_eq(layer.opacity(), 0.25)
  layer.set_shadow_opacity(0.75)
  assert_eq(layer.shadow_opacity(), 0.75)
  layer.set_bounds(@CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 50.0))
  layer.set_position(@CoreFoundation.CGPoint::new(10.5, -3.0))
  assert_eq(layer.position(), @CoreFoundation.CGPoint::new(10.5, -3.0))
  assert_eq(layer.position().y, -3.0)
  // Default anchor 0.5,0.5 -> frame origin = position - size/2.
  assert_eq(layer.anchor_point(), @CoreFoundation.CGPoint::new(0.5, 0.5))
  assert_eq(
    layer.frame(),
    @CoreFoundation.CGRect::new(-39.5, -28.0, 100.0, 50.0),
  )
  layer.set_anchor_point(@CoreFoundation.CGPoint::new(0.0, 1.0))
  assert_eq(layer.anchor_point().x, 0.0)
  assert_eq(layer.anchor_point().y, 1.0)
  assert_eq(
    layer.frame(),
    @CoreFoundation.CGRect::new(10.5, -53.0, 100.0, 50.0),
  )
  layer.set_z_position(4.0)
  assert_eq(layer.z_position(), 4.0)
  layer.set_corner_radius(6.0)
  assert_eq(layer.corner_radius(), 6.0)
  layer.set_border_width(2.5)
  assert_eq(layer.border_width(), 2.5)
  layer.set_shadow_offset(@CoreFoundation.CGSize::new(1.0, -2.0))
  assert_eq(layer.shadow_offset(), @CoreFoundation.CGSize::new(1.0, -2.0))
  layer.set_contents_scale(2.0)
  assert_eq(layer.contents_scale(), 2.0)
  assert_false(layer.is_hidden())
  layer.set_hidden(true)
  assert_true(layer.is_hidden())
  layer.set_masks_to_bounds(true)
  assert_true(layer.masks_to_bounds())
  assert_true(layer.contains_point(@CoreFoundation.CGPoint::new(50.0, 25.0)))
  assert_false(layer.contains_point(@CoreFoundation.CGPoint::new(150.0, 25.0)))
}

///|
test "CATransform3D make / concat / invert / equal" {
  let scale = @QuartzCore.ca_transform3_d_make_scale(2.0, 4.0, 8.0)
  assert_eq(scale, {
    ..@QuartzCore.CATransform3D::identity(),
    m11: 2.0,
    m22: 4.0,
    m33: 8.0,
  })
  assert_eq(scale.m22, 4.0)
  let ident = @QuartzCore.ca_transform3_d_make_scale(1.0, 1.0, 1.0)
  assert_eq(ident, @QuartzCore.CATransform3D::identity())
  assert_true(@QuartzCore.ca_transform3_d_is_identity(ident))
  assert_false(@QuartzCore.ca_transform3_d_is_identity(scale))
  let tr = @QuartzCore.ca_transform3_d_make_translation(5.0, 6.0, 7.0)
  assert_eq(tr.m41, 5.0)
  assert_eq(tr.m42, 6.0)
  assert_eq(tr.m43, 7.0)
  // concat(a, b) = a * b (row vectors): scale first, then translate.
  let st = @QuartzCore.ca_transform3_d_concat(scale, tr)
  assert_eq(st.m11, 2.0)
  assert_eq(st.m41, 5.0)
  // translate first, then scale: translation is scaled.
  let ts = @QuartzCore.ca_transform3_d_concat(tr, scale)
  assert_eq(ts.m41, 10.0)
  assert_eq(ts.m42, 24.0)
  assert_eq(ts.m43, 56.0)
  assert_false(@QuartzCore.ca_transform3_d_equal_to_transform(st, ts))
  let inv = @QuartzCore.ca_transform3_d_invert(scale)
  assert_eq(inv.m11, 0.5)
  assert_eq(inv.m22, 0.25)
  assert_eq(inv.m33, 0.125)
  assert_true(
    @QuartzCore.ca_transform3_d_is_identity(
      @QuartzCore.ca_transform3_d_concat(
        tr,
        @QuartzCore.ca_transform3_d_invert(tr),
      ),
    ),
  )
  assert_true(
    @QuartzCore.ca_transform3_d_equal_to_transform(
      @QuartzCore.ca_transform3_d_concat(scale, inv),
      ident,
    ),
  )
  assert_eq(@QuartzCore.ca_transform3_d_invert(tr).m41, -5.0)
  // Rotation pi/2 about z.
  let rot = @QuartzCore.ca_transform3_d_make_rotation(
    3.141592653589793 / 2.0,
    0.0,
    0.0,
    1.0,
  )
  assert_true(near(rot.m11, 0.0))
  assert_true(near(rot.m12, 1.0))
  assert_true(near(rot.m21, -1.0))
  assert_true(near(rot.m22, 0.0))
  assert_eq(rot.m33, 1.0)
  assert_true(
    @QuartzCore.ca_transform3_d_equal_to_transform(
      @QuartzCore.ca_transform3_d_rotate(
        ident,
        3.141592653589793 / 2.0,
        0.0,
        0.0,
        1.0,
      ),
      rot,
    ),
  )
}

///|
test "CATransform3D affine round trip" {
  let affine : @CoreFoundation.CGAffineTransform = {
    a: 1.0,
    b: 2.0,
    c: 3.0,
    d: 4.0,
    tx: 5.0,
    ty: 6.0,
  }
  let m = @QuartzCore.ca_transform3_d_make_affine_transform(affine)
  assert_eq(m.m11, 1.0)
  assert_eq(m.m12, 2.0)
  assert_eq(m.m21, 3.0)
  assert_eq(m.m22, 4.0)
  assert_eq(m.m41, 5.0)
  assert_eq(m.m42, 6.0)
  assert_eq(m.m33, 1.0)
  assert_true(@QuartzCore.ca_transform3_d_is_affine(m))
  assert_eq(@QuartzCore.ca_transform3_d_get_affine_transform(m), affine)
  let s3 = @QuartzCore.ca_transform3_d_make_scale(1.0, 1.0, 3.0)
  assert_false(@QuartzCore.ca_transform3_d_is_affine(s3))
}

///|
test "CALayer transform / affineTransform / sublayerTransform round trip" {
  let layer = @QuartzCore.CALayer::new()
  assert_true(@QuartzCore.ca_transform3_d_is_identity(layer.transform()))
  let ts = @QuartzCore.ca_transform3_d_concat(
    @QuartzCore.ca_transform3_d_make_translation(5.0, 6.0, 7.0),
    @QuartzCore.ca_transform3_d_make_scale(2.0, 4.0, 8.0),
  )
  layer.set_transform(ts)
  assert_eq(layer.transform(), ts)
  assert_eq(layer.transform().m41, 10.0)
  assert_eq(layer.transform().m44, 1.0)
  let shift : @CoreFoundation.CGAffineTransform = {
    ..@CoreFoundation.CGAffineTransform::identity(),
    tx: 3.0,
    ty: 4.0,
  }
  layer.set_affine_transform(shift)
  assert_eq(layer.affine_transform(), shift)
  assert_eq(layer.transform().m41, 3.0)
  assert_eq(layer.transform().m11, 1.0)
  layer.set_sublayer_transform(ts)
  assert_eq(layer.sublayer_transform().m42, 24.0)
}

///|
test "CATransaction begin / disable actions / duration / commit" {
  @QuartzCore.CATransaction::begin()
  @QuartzCore.CATransaction::set_disable_actions(true)
  assert_true(@QuartzCore.CATransaction::disable_actions())
  @QuartzCore.CATransaction::set_animation_duration(0.75)
  assert_eq(@QuartzCore.CATransaction::animation_duration(), 0.75)
  let key = need(@QuartzCore.k_ca_transaction_animation_duration(), "key")
  let v = need(@QuartzCore.CATransaction::value_for_key(key), "value")
  assert_eq(
    @Foundation.NSNumber::from_object(v.as_object()).double_value(),
    0.75,
  )
  let f = @QuartzCore.CAMediaTimingFunction::function_with_name(
    need(@QuartzCore.k_ca_media_timing_function_linear(), "linear"),
  )
  @QuartzCore.CATransaction::set_animation_timing_function(Some(f))
  assert_true(
    need(@QuartzCore.CATransaction::animation_timing_function(), "fn") == f,
  )
  let layer = @QuartzCore.CALayer::new()
  layer.set_opacity(0.5)
  @QuartzCore.CATransaction::commit()
  assert_eq(layer.opacity(), 0.5)
  // Outside our transaction the defaults are back.
  assert_false(@QuartzCore.CATransaction::disable_actions())
  assert_eq(@QuartzCore.CATransaction::animation_duration(), 0.25)
}

///|
test "CABasicAnimation key path, values, duration, add / remove" {
  let anim = @QuartzCore.CABasicAnimation::animation_with_key_path(
    Some(ns("opacity")),
  )
  assert_eq(
    need(anim.as_capropertyanimation().key_path(), "keyPath"),
    "opacity",
  )
  assert_true(anim.from_value() is None)
  anim.set_from_value(
    Some(@Foundation.NSNumber::number_with_double(0.0).as_nsobject()),
  )
  anim.set_to_value(
    Some(@Foundation.NSNumber::number_with_double(1.0).as_nsobject()),
  )
  let to = @Foundation.NSNumber::from_object(
    need(anim.to_value(), "toValue").as_object(),
  )
  assert_eq(to.double_value(), 1.0)
  let from = @Foundation.NSNumber::from_object(
    need(anim.from_value(), "fromValue").as_object(),
  )
  assert_eq(from.double_value(), 0.0)
  let timing = @QuartzCore.CAMediaTiming::from_object(anim.as_object())
  assert_eq(timing.duration(), 0.0)
  timing.set_duration(2.0)
  timing.set_repeat_count(3.0)
  timing.set_autoreverses(true)
  assert_eq(timing.duration(), 2.0)
  assert_eq(timing.repeat_count(), 3.0)
  assert_true(timing.autoreverses())
  let base = anim.as_caanimation()
  assert_true(base.is_removed_on_completion())
  base.set_removed_on_completion(false)
  let layer = @QuartzCore.CALayer::new()
  assert_true(layer.animation_keys() is None)
  layer.add_animation(base, for_key=ns("fade"))
  let keys = need(layer.animation_keys(), "animationKeys")
  assert_eq(keys.count(), 1UL)
  assert_true(
    @Foundation.NSString::from_object(
      need(keys.first_object(), "key").as_object(),
    ).is_equal_to_string(ns("fade")),
  )
  // addAnimation:forKey: copies; the stored one keeps our settings.
  let stored = need(layer.animation_for_key(ns("fade")), "animationForKey")
  assert_false(stored == base)
  assert_eq(
    @QuartzCore.CAMediaTiming::from_object(stored.as_object()).duration(),
    2.0,
  )
  assert_false(stored.is_removed_on_completion())
  let stored_basic = @QuartzCore.CABasicAnimation::from_object(
    stored.as_object(),
  )
  assert_eq(
    @Foundation.NSNumber::from_object(
      need(stored_basic.to_value(), "to").as_object(),
    ).double_value(),
    1.0,
  )
  assert_true(layer.animation_for_key(ns("missing")) is None)
  layer.add_animation(base, for_key=ns("second"))
  assert_eq(need(layer.animation_keys(), "keys").count(), 2UL)
  layer.remove_animation_for_key(ns("second"))
  assert_eq(need(layer.animation_keys(), "keys").count(), 1UL)
  layer.remove_all_animations()
  assert_true(layer.animation_keys() is None)
  assert_true(layer.animation_for_key(ns("fade")) is None)
}

///|
/// Two little-endian float32s, as `getControlPointAtIndex:values:` writes.
fn control_point(f : @QuartzCore.CAMediaTimingFunction, i : UInt64) -> Bytes {
  let buf = Bytes::make(8, b'\xFF')
  f.get_control_point_at_index(i, values=buf)
  buf
}

///|
test "CAMediaTimingFunction name and control points" {
  let ease_in = @QuartzCore.CAMediaTimingFunction::function_with_name(
    need(@QuartzCore.k_ca_media_timing_function_ease_in(), "easeIn"),
  )
  // easeIn is cubic-bezier(0.42, 0, 1, 1); points 0 and 3 are fixed.
  assert_eq(control_point(ease_in, 0UL), b"\x00\x00\x00\x00\x00\x00\x00\x00")
  assert_eq(control_point(ease_in, 2UL), b"\x00\x00\x80\x3F\x00\x00\x80\x3F")
  assert_eq(control_point(ease_in, 3UL), b"\x00\x00\x80\x3F\x00\x00\x80\x3F")
  // 0.42f = 0x3ED70A3D.
  assert_eq(control_point(ease_in, 1UL), b"\x3D\x0A\xD7\x3E\x00\x00\x00\x00")
  let custom = @QuartzCore.CAMediaTimingFunction::function_with_control_points(
    0.42, 0.0, 1.0, 1.0,
  )
  assert_eq(control_point(custom, 1UL), control_point(ease_in, 1UL))
  let linear = @QuartzCore.CAMediaTimingFunction::function_with_name(
    need(@QuartzCore.k_ca_media_timing_function_linear(), "linear"),
  )
  assert_eq(control_point(linear, 1UL), b"\x00\x00\x00\x00\x00\x00\x00\x00")
  let inited = @QuartzCore.CAMediaTimingFunction::alloc().init_with_control_points(
    0.25, 0.5, 0.75, 1.0,
  )
  // 0.25f = 0x3E800000, 0.5f = 0x3F000000.
  assert_eq(control_point(inited, 1UL), b"\x00\x00\x80\x3E\x00\x00\x00\x3F")
  let anim = @QuartzCore.CAAnimation::new()
  anim.set_timing_function(Some(ease_in))
  assert_true(need(anim.timing_function(), "timingFunction") == ease_in)
}

///|
test "CAShapeLayer path, line width, stroke range" {
  let shape = @QuartzCore.CAShapeLayer::new()
  assert_true(@Objc2Runtime.ptr_is_null(shape.path().as_ptr()))
  shape.set_path(None)
  assert_true(@Objc2Runtime.ptr_is_null(shape.path().as_ptr()))
  assert_eq(shape.line_width(), 1.0)
  shape.set_line_width(3.5)
  assert_eq(shape.line_width(), 3.5)
  assert_eq(shape.stroke_start(), 0.0)
  assert_eq(shape.stroke_end(), 1.0)
  shape.set_stroke_start(0.25)
  shape.set_stroke_end(0.75)
  assert_eq(shape.stroke_start(), 0.25)
  assert_eq(shape.stroke_end(), 0.75)
  assert_eq(shape.miter_limit(), 10.0)
  shape.set_miter_limit(4.0)
  assert_eq(shape.miter_limit(), 4.0)
  shape.set_line_dash_phase(1.5)
  assert_eq(shape.line_dash_phase(), 1.5)
  // Upcast keeps CALayer behaviour on the same object.
  let layer = shape.as_calayer()
  layer.set_opacity(0.5)
  assert_eq(layer.opacity(), 0.5)
  let parent = @QuartzCore.CALayer::new()
  parent.add_sublayer(layer)
  assert_true(need(layer.superlayer(), "superlayer") == parent)
}

// gaps
// - Subclass re-emits of inherited *instance* properties lose `Self` and
//   send to the class object, e.g. `CABasicAnimation::timing_function()`,
//   `CABasicAnimation::set_timing_function(f)`, `CABasicAnimation::delegate()`,
//   `CAPropertyAnimation::set_timing_function`, `CAShapeLayer::mask()` /
//   `set_mask(CALayer)`, `CAShapeLayer::contents()`, `layout_manager()`.
//   Calling them would hit `+timingFunction` etc. Tests go through
//   `as_caanimation()` / `as_calayer()` instead. Translator inheritance bug.
// - `CAMediaTimingFunction::get_control_point_at_index_values` takes the
//   `float *` (2 floats) out buffer as immutable `Bytes`; C writes into it.
//   No typed `FixedArray[Float]` / `(Double, Double)` return shape yet.
// - `CAMediaTiming` (duration, repeatCount, …) is only reachable through
//   `CAMediaTiming::from_object`; CAAnimation/CALayer have no
//   `as_camediatiming` upcast or direct `duration` accessors.
// - CAShapeLayer `path` can only round-trip NULL here: QuartzCore does
//   not import CoreGraphics, and `@Objc2Runtime` has no CGPath
//   constructor, so a real `CGPathCreateWithRect` path cannot be built
//   from this package's tests. (CoreGraphics' `cg_path_create_with_rect`
//   also types its `const CGAffineTransform *` arg as `CFType`.)
// - `CAMediaTimingFunction::function_with_name` / `set_fill_mode` etc. take
//   `@Foundation.NSObject` for NSString typedefs (`CAMediaTimingFunctionName`)
//   while the `k_ca_*` constants return `NSString`; callers must upcast.

///|
test "CALayer upcasts to its adopted CAMediaTiming protocol" {
  let layer = @QuartzCore.CALayer::new()
  let timing = layer.as_camediatiming()
  timing.set_speed(2.5)
  assert_eq(timing.speed(), 2.5)
  // Same object: reading back through a fresh upcast sees the write.
  assert_eq(layer.as_camediatiming().speed(), 2.5)
}

///|
test "CALayerDelegate::on_draw_layer receives CALayer and CGContextRef" {
  let drew_dims : Array[(Double, Double)] = []
  let del_decl = @Objc2Runtime.ClassDecl::new("Obc2TestLayerDelegate")
    |> @QuartzCore.CALayerDelegate::on_draw_layer(fn(_me, lyr, ctx) {
      let b = lyr.bounds()
      drew_dims.push((b.size.width, b.size.height))
      let color = need(@CoreGraphics.cg_color_srgb(0.0, 1.0, 0.0, 1.0), "green")
      @CoreGraphics.cg_context_set_fill_color_with_color(
        Some(ctx),
        Some(color.raw()),
      )
      @CoreGraphics.cg_context_fill_rect(Some(ctx), b)
    })
  let del = @QuartzCore.CALayerDelegate::from_object(
    need(del_decl.instance(), "delegate"),
  )
  let layer = @QuartzCore.CALayer::new()
  layer.set_bounds(@CoreFoundation.CGRect::new(0.0, 0.0, 8.0, 8.0))
  layer.set_delegate(Some(del))
  let bm = need(@CoreGraphics.cg_bitmap_context_rgba8(8, 8), "bitmap ctx")
  layer.draw_in_context(bm.raw())
  assert_eq(drew_dims, [(8.0, 8.0)])
  let px = @CoreGraphics.cg_bitmap_context_get_data(Some(bm.raw()))
  assert_false(@Objc2Runtime.ptr_is_null(px))
  // Green channel (byte 2 = G, byte 0 = A in little-endian 0xRRGGBBAA)
  let word = px.read_u32(offset=0L)
  let g = ((word >> 16) & 0xFFU).reinterpret_as_int()
  let a = (word & 0xFFU).reinterpret_as_int()
  assert_true(g >= 240 && a == 255)
  ignore(del)
}

///|
test "Wave 22: CATransaction::without_actions/with_duration and CALayer geometry/styling/contents helpers" {
  let root = @QuartzCore.CALayer::new()
  let child = @QuartzCore.CALayer::new()
  root.set_frame_rect(0.0, 0.0, 200.0, 100.0)
  assert_eq(root.frame_rect(), (0.0, 0.0, 200.0, 100.0))
  assert_eq(root.bounds_rect(), (0.0, 0.0, 200.0, 100.0))
  assert_eq(root.size(), (200.0, 100.0))

  @QuartzCore.CATransaction::without_actions(fn() {
    child.set_geometry(10.0, 20.0, 80.0, 40.0)
    child.set_background_rgba(0.2, 0.4, 0.8, 1.0)
    child.set_border_rgba(1.0, 1.0, 1.0, 0.5, width=2.0)
    child.set_shadow(opacity=0.6, offset_x=1.0, offset_y=-3.0, radius=5.0)
    root.add_sublayer(child)
  })
  assert_eq(child.frame_rect(), (10.0, 20.0, 80.0, 40.0))
  assert_eq(child.border_width(), 2.0)
  assert_true((child.shadow_opacity() - 0.6).abs() < 1.0e-6)
  assert_eq(child.shadow_radius(), 5.0)
  assert_eq(root.sublayer_list().length(), 1)
  assert_true(root.hit_test_xy(25.0, 30.0) is Some(_))

  @QuartzCore.CATransaction::with_duration(0.25, fn() {
    child.set_size(90.0, 50.0)
    child.set_origin(5.0, 6.0)
  })
  assert_eq(child.size(), (90.0, 50.0))
  assert_eq(child.frame_rect(), (5.0, 6.0, 90.0, 50.0))

  let rgba = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF"
  assert_true(child.set_contents_rgba8(2, 2, rgba))
  assert_true(child.contents() is Some(_))
  child.set_contents_cgimage(None)
  assert_true(child.contents() is None)

  root.remove_all_sublayers()
  assert_eq(root.sublayer_list().length(), 0)
}

///|
test "CAGradientLayer::set_colors_rgba and set_location_stops" {
  let grad = @QuartzCore.CAGradientLayer::layer()
  grad.set_colors_rgba([
    (1.0, 0.4, 0.2, 1.0),
    (0.2, 0.8, 0.6, 1.0),
    (0.1, 0.5, 0.9, 1.0),
  ])
  grad.set_location_stops([0.0, 0.5, 1.0])
  let colors = need(grad.colors(), "gradient colors")
  assert_eq(colors.count(), 3UL)
  let locs = need(grad.locations(), "gradient locations")
  assert_eq(locs.count(), 3UL)
  let mid : @Foundation.NSNumber = need(locs.get_as(1), "mid loc")
  assert_true((mid.double_value() - 0.5).abs() < 1.0e-6)
}

///|
suberror TestTxAbort {
  AbortTx
}

///|
test "CATransaction::without_actions and with_duration defer commit on raise" {
  assert_false(@QuartzCore.CATransaction::disable_actions())
  let mut inside_disabled = false
  let mut caught_without = false
  try {
    let _ : Int32 = @QuartzCore.CATransaction::without_actions(fn() raise TestTxAbort {
      inside_disabled = @QuartzCore.CATransaction::disable_actions()
      raise AbortTx
    })
    ()
  } catch {
    AbortTx => caught_without = true
  }
  assert_true(inside_disabled)
  assert_true(caught_without)
  assert_false(@QuartzCore.CATransaction::disable_actions())

  let mut inside_duration = 0.0
  let mut caught_duration = false
  try {
    let _ : Int32 = @QuartzCore.CATransaction::with_duration(0.85, fn() raise TestTxAbort {
      inside_duration = @QuartzCore.CATransaction::animation_duration()
      raise AbortTx
    })
    ()
  } catch {
    AbortTx => caught_duration = true
  }
  assert_eq(inside_duration, 0.85)
  assert_true(caught_duration)
  assert_eq(@QuartzCore.CATransaction::animation_duration(), 0.25)
}

///|
test "CALayer::set_contents_iosurface binds IOSurfaceRef zero-copy and balances retain count" {
  // watchOS has no IOSurface.
  guard @Objc2Runtime.current_platform() != WatchOS else { return }
  let surf = need(@IOSurface.IOSurface::create_bgra8(16, 8), "create_bgra8")
  let layer = @QuartzCore.CALayer::new()
  let rc0 = surf.with_raw(fn(raw) { @Objc2Runtime.cf_retain_count(raw) })
  @Objc2Runtime.autoreleasepool(() => {
    surf.with_raw(fn(raw) { layer.set_contents_iosurface(Some(raw)) })
    let obj = need(layer.contents(), "layer contents IOSurface")
    let bridged = @Objc2Runtime.bridge_to_cf(obj)
    bridged.with_raw(got_cf => {
      surf.with_raw(orig => {
        assert_true(got_cf.as_ptr() == orig.as_ptr())
        assert_eq(@IOSurface.IOSurface::from_cftype(got_cf).id(), orig.id())
      })
    })
    bridged.release()
    let rc_bound = surf.with_raw(fn(raw) { @Objc2Runtime.cf_retain_count(raw) })
    assert_true(rc_bound > rc0)
    layer.set_contents_iosurface(None)
    assert_true(layer.contents() is None)
    // NULL IOSurface handle clears contents safely.
    layer.set_contents_iosurface(
      Some(@IOSurface.IOSurface::from_ptr(@Objc2Runtime.Ptr::null())),
    )
    assert_true(layer.contents() is None)
  })
  let rc_after = surf.with_raw(fn(raw) { @Objc2Runtime.cf_retain_count(raw) })
  assert_eq(rc_after, rc0)
  surf.release()
}

///|
fn drop_metal_display_link_subscription_without_cancel(
  layer_dealloced : Ref[Bool],
) -> Unit {
  let layer = @QuartzCore.CAMetalLayer::new()
  let dealloc_obs = @Objc2Runtime.on_dealloc(layer.as_object(), fn() {
    layer_dealloced.val = true
  })
  let sub = layer.on_metal_display_link(
    fn(_link, _update) { () },
    preferred_frame_rate_range=@QuartzCore.CAFrameRateRange::new(
      60.0, 120.0, 120.0,
    ),
    preferred_frame_latency=2.0,
  )
  ignore(dealloc_obs)
  ignore(sub)
}

///|
test "RENDER-3: CAMetalLayer update_drawable_size_if_changed, with_live_resize_transaction, and on_metal_display_link" {
  let layer = @QuartzCore.CAMetalLayer::new()
  let cache = @QuartzCore.DrawableSizeCache::new()

  // Zero / negative dimensions are skipped safely
  assert_false(layer.update_drawable_size_if_changed(0.0, 100.0, 2.0, cache))
  assert_false(layer.update_drawable_size_if_changed(100.0, -1.0, 2.0, cache))
  assert_false(layer.update_drawable_size_if_changed(100.0, 100.0, 0.0, cache))

  // First valid update applies size and scale
  assert_true(layer.update_drawable_size_if_changed(320.0, 240.0, 2.0, cache))
  assert_eq(layer.drawable_size(), @CoreFoundation.CGSize::new(640.0, 480.0))
  assert_eq(layer.as_calayer().contents_scale(), 2.0)

  // Identical size/scale short-circuits
  assert_false(layer.update_drawable_size_if_changed(320.0, 240.0, 2.0, cache))

  // Scale change triggers update
  assert_true(layer.update_drawable_size_if_changed(320.0, 240.0, 3.0, cache))
  assert_eq(layer.drawable_size(), @CoreFoundation.CGSize::new(960.0, 720.0))
  assert_eq(layer.as_calayer().contents_scale(), 3.0)

  // with_live_resize_transaction enables presentsWithTransaction and restores even on raise
  layer.set_presents_with_transaction(false)
  let mut inside_presents = false
  let mut inside_disabled = false
  let res = layer.with_live_resize_transaction(fn() {
    inside_presents = layer.presents_with_transaction()
    inside_disabled = @QuartzCore.CATransaction::disable_actions()
    42
  })
  assert_eq(res, 42)
  assert_true(inside_presents)
  assert_true(inside_disabled)
  assert_false(layer.presents_with_transaction())

  let mut raised = false
  let mut inside_raised_presents = false
  try {
    let _ : Int32 = layer.with_live_resize_transaction(fn() raise TestTxAbort {
      inside_raised_presents = layer.presents_with_transaction()
      raise AbortTx
    })
    ()
  } catch {
    AbortTx => raised = true
  }
  assert_true(inside_raised_presents)
  assert_true(raised)
  assert_false(layer.presents_with_transaction())

  // on_metal_display_link explicit cancel + automatic guard_obj teardown when
  // Subscription is dropped without cancel (breaking CAMetalDisplayLink -> CAMetalLayer cycle).
  let sub = layer.on_metal_display_link(
    fn(_link, _update) { () },
    preferred_frame_rate_range=@QuartzCore.CAFrameRateRange::new(
      60.0, 120.0, 120.0,
    ),
  )
  if @QuartzCore.CAMetalDisplayLink::static_class() is Some(_) {
    assert_true(sub.is_active())
    sub.cancel()
    assert_false(sub.is_active())

    let layer_dealloced : Ref[Bool] = { val: false, }
    @Objc2Runtime.autoreleasepool(fn() {
      drop_metal_display_link_subscription_without_cancel(layer_dealloced)
    })
    @Objc2Runtime.drain_deferred_releases()
    @Objc2Runtime.pump_main_run_loop_ms(10)
    @Objc2Runtime.drain_deferred_releases()
    assert_true(layer_dealloced.val)
  } else {
    assert_false(sub.is_active())
  }
}

///|
test "CALayer::set_border_color_rgba preserves border_width and scoped/retained CF getters" {
  let layer = @QuartzCore.CALayer::new()
  layer.set_border_width(3.5)
  layer.set_border_color_rgba(0.2, 0.4, 0.8, 0.75)
  assert_eq(layer.border_width(), 3.5)

  let got_alpha = layer.with_border_color(fn(cg_opt) {
    match cg_opt {
      Some(cg) => @CoreGraphics.cg_color_get_alpha(Some(cg))
      None => -1.0
    }
  })
  assert_true((got_alpha - 0.75).abs() < 1.0e-3)

  // Retained CGColor/CGPath must remain valid after ephemeral layers drop.
  let retained_bg : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  let retained_border : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  let retained_shadow : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  let retained_shadow_path : Ref[
    @Objc2Runtime.CFRetained[@CoreGraphics.CGPath]?,
  ] = { val: None, }
  let retained_shape_path : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGPath]?] = {
    val: None,
  }
  let retained_fill : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  let retained_stroke : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  @Objc2Runtime.autoreleasepool(() => {
    let tmp = @QuartzCore.CALayer::new()
    tmp.set_background_rgba(0.1, 0.2, 0.3, 0.5)
    tmp.set_border_color_rgba(0.4, 0.5, 0.6, 0.75)
    tmp.set_shadow(r=0.9, g=0.1, b=0.2, a=0.6)
    let p = need(
      @CoreGraphics.cg_path_with_rect(
        @CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 20.0),
      ),
      "cg_path_with_rect",
    )
    p.with_raw(fn(raw_p) { tmp.set_shadow_path(Some(raw_p)) })
    retained_bg.val = tmp.retained_background_color()
    retained_border.val = tmp.retained_border_color()
    retained_shadow.val = tmp.retained_shadow_color()
    retained_shadow_path.val = tmp.retained_shadow_path()
    assert_true(tmp.with_background_color(fn(c) { c is Some(_) }))
    assert_true(tmp.with_shadow_color(fn(c) { c is Some(_) }))
    assert_true(tmp.with_shadow_path(fn(sp) { sp is Some(_) }))

    let shape = @QuartzCore.CAShapeLayer::new()
    p.with_raw(fn(raw_p) { shape.set_path(Some(raw_p)) })
    let fc = need(@CoreGraphics.cg_color_srgb(0.2, 0.8, 0.2, 0.4), "fill")
    let sc = need(@CoreGraphics.cg_color_srgb(0.8, 0.2, 0.2, 0.9), "stroke")
    fc.with_raw(fn(raw_c) { shape.set_fill_color(Some(raw_c)) })
    sc.with_raw(fn(raw_c) { shape.set_stroke_color(Some(raw_c)) })
    retained_shape_path.val = shape.retained_path()
    retained_fill.val = shape.retained_fill_color()
    retained_stroke.val = shape.retained_stroke_color()
    assert_true(shape.with_path(fn(sp) { sp is Some(_) }))
    assert_true(shape.with_fill_color(fn(c) { c is Some(_) }))
    assert_true(shape.with_stroke_color(fn(c) { c is Some(_) }))
  })
  @Objc2Runtime.drain_deferred_releases()

  let bg = need(retained_bg.val, "retained bg")
  assert_true(
    (bg.with_raw(fn(c) { @CoreGraphics.cg_color_get_alpha(Some(c)) }) - 0.5).abs() <
    1.0e-3,
  )
  let bd = need(retained_border.val, "retained border")
  assert_true(
    (bd.with_raw(fn(c) { @CoreGraphics.cg_color_get_alpha(Some(c)) }) - 0.75).abs() <
    1.0e-3,
  )
  let sh = need(retained_shadow.val, "retained shadow")
  assert_true(
    (sh.with_raw(fn(c) { @CoreGraphics.cg_color_get_alpha(Some(c)) }) - 0.6).abs() <
    1.0e-3,
  )
  let sp = need(retained_shadow_path.val, "retained shadow path")
  assert_false(sp.with_raw(fn(p) { @CoreGraphics.cg_path_is_empty(Some(p)) }))
  let shp = need(retained_shape_path.val, "retained shape path")
  assert_false(shp.with_raw(fn(p) { @CoreGraphics.cg_path_is_empty(Some(p)) }))
  let fl = need(retained_fill.val, "retained fill")
  assert_true(
    (fl.with_raw(fn(c) { @CoreGraphics.cg_color_get_alpha(Some(c)) }) - 0.4).abs() <
    1.0e-3,
  )
  let st = need(retained_stroke.val, "retained stroke")
  assert_true(
    (st.with_raw(fn(c) { @CoreGraphics.cg_color_get_alpha(Some(c)) }) - 0.9).abs() <
    1.0e-3,
  )
}

///|
test "CALayer::disable_implicit_actions attaches shared NSNull actions dict" {
  let l1 = @QuartzCore.CALayer::new()
  let l2 = @QuartzCore.CALayer::new()
  let shape = @QuartzCore.CAShapeLayer::new()
  l1.disable_implicit_actions()
  l2.disable_implicit_actions()
  shape.as_calayer().disable_implicit_actions()

  let a1 = need(l1.actions(), "l1.actions")
  let a2 = need(l2.actions(), "l2.actions")
  let a3 = need(shape.as_calayer().actions(), "shape.actions")
  assert_true(@Objc2Runtime.object_is_equal(a1.as_object(), a2.as_object()))
  assert_true(@Objc2Runtime.object_is_equal(a1.as_object(), a3.as_object()))

  let dict = a1.as_nsdictionary()
  let ns_null = @Foundation.NSNull::null().as_object()
  let required_keys = [
    "bounds", "position", "sublayers", "hidden", "opacity", "path", "shadowPath",
    "backgroundColor", "borderColor", "borderWidth", "cornerRadius", "transform",
    "onOrderIn", "onOrderOut",
  ]
  for k in required_keys {
    let val : @Foundation.NSObject = need(dict.get_str(k), "actions[\{k}]")
    assert_true(@Objc2Runtime.object_is_equal(val.as_object(), ns_null))
    // CoreAnimation translates NSNull entries in `actions` to `nil` (no animation).
    assert_true(l1.action_for_key(k) is None)
  }
}

///|
test "Wave3E P0-2: CATransaction::with_duration inside without_actions enables actions and restores disable_actions" {
  let inner_disabled = Ref(true)
  let inner_duration = Ref(0.0)
  @QuartzCore.CATransaction::without_actions(() => {
    assert_true(@QuartzCore.CATransaction::disable_actions())
    @QuartzCore.CATransaction::with_duration(0.25, () => {
      inner_disabled.val = @QuartzCore.CATransaction::disable_actions()
      inner_duration.val = @QuartzCore.CATransaction::animation_duration()
    })
    assert_true(@QuartzCore.CATransaction::disable_actions())
  })
  assert_false(inner_disabled.val)
  assert_true((inner_duration.val - 0.25).abs() < 1.0e-6)
}
