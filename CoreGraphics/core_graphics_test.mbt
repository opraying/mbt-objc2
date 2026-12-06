///|
/// Black-box CoreGraphics. Spec: `src/{error,image}.rs` plus generated
/// CGColor / CGPath / DeviceRGB that leak into CA as named runtime
/// types. Geometry is CF. Skip: PDF opaque types, Send/Sync, bitmap
/// context out-params.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CGError constants" {
  assert_eq(@CoreGraphics.CG_ERROR_SUCCESS, 0)
  assert_eq(@CoreGraphics.CG_ERROR_FAILURE, 1000)
  assert_eq(@CoreGraphics.CG_ERROR_NONE_AVAILABLE, 1011)
}

///|
test "CGBitmapInfo host and make" {
  assert_eq(@CoreGraphics.CG_BITMAP_BYTE_ORDER_32_HOST, 8192)
  let info = @CoreGraphics.cg_bitmap_info_new(
    @CoreGraphics.CG_IMAGE_ALPHA_NONE_SKIP_FIRST,
    0,
    @CoreGraphics.CG_BITMAP_BYTE_ORDER_32_LITTLE,
    0,
  )
  assert_eq(info, 6 | 8192)
}

///|
test "CGColorSpace DeviceRGB" {
  let space = need(@CoreGraphics.cg_color_space_device_rgb(), "DeviceRGB")
  assert_eq(
    @CoreGraphics.cg_color_space_get_number_of_components(Some(space.raw())),
    3UL,
  )
}

///|
test "CGColor generic RGB" {
  let c = need(@CoreGraphics.cg_color_generic_rgb(1.0, 0.0, 0.0, 0.5), "color")
  assert_true(@CoreGraphics.cg_color_get_alpha(Some(c.raw())) == 0.5)
}

///|
test "CGPath mutable and rect" {
  let empty = need(@CoreGraphics.cg_path_mutable(), "mutable")
  assert_true(@CoreGraphics.cg_path_is_empty(Some(empty.raw().as_cgpath())))
  let r = @CoreGraphics.CGRect::new(0.0, 0.0, 10.0, 20.0)
  let rect = need(@CoreGraphics.cg_path_with_rect(r), "rect")
  assert_false(@CoreGraphics.cg_path_is_empty(Some(rect.raw())))
  assert_true(@CoreGraphics.cg_rect_get_width(r) == 10.0)
  assert_true(@CoreGraphics.cg_rect_get_height(r) == 20.0)
}

///|
test "single-call cg_rect_intersection and CGMutablePath triangle bounding box" {
  let inter = @CoreGraphics.cg_rect_intersection(
    @CoreGraphics.CGRect::new(0.0, 0.0, 20.0, 20.0),
    @CoreGraphics.CGRect::new(5.0, 10.0, 30.0, 40.0),
  )
  assert_eq(inter, @CoreGraphics.CGRect::new(5.0, 10.0, 15.0, 10.0))

  let mpath = need(@CoreGraphics.cg_path_mutable(), "mpath")
  @CoreGraphics.cg_path_move_to_point(Some(mpath.raw()), None, 2.0, 4.0)
  @CoreGraphics.cg_path_add_line_to_point(Some(mpath.raw()), None, 12.0, 4.0)
  @CoreGraphics.cg_path_add_line_to_point(Some(mpath.raw()), None, 7.0, 19.0)
  @CoreGraphics.cg_path_close_subpath(Some(mpath.raw()))
  let bbox = @CoreGraphics.cg_path_get_bounding_box(
    Some(mpath.raw().as_cgpath()),
  )
  assert_eq(bbox, @CoreGraphics.CGRect::new(2.0, 4.0, 10.0, 15.0))
}

///|
test "CFRetained CGBitmapContext offscreen draw and CGImage snapshot" {
  let srgb_name = need(
    @CoreGraphics.k_cg_color_space_srgb(),
    "kCGColorSpaceSRGB",
  )
  assert_true(@CoreFoundation.cfstring_to_string(srgb_name).length() > 0)

  let ctx = need(@CoreGraphics.cg_bitmap_context_rgba8(32, 16), "bitmap ctx")
  let fill = need(@CoreGraphics.cg_color_srgb(0.2, 0.4, 0.8, 1.0), "srgb")
  @CoreGraphics.cg_context_set_fill_color_with_color(
    Some(ctx.raw()),
    Some(fill.raw()),
  )
  @CoreGraphics.cg_context_fill_rect(
    Some(ctx.raw()),
    @CoreGraphics.CGRect::new(0.0, 0.0, 32.0, 16.0),
  )
  let img = need(@CoreGraphics.cg_bitmap_to_image(ctx.raw()), "snapshot")
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 32UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 16UL)
}

///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  let d = if a >= b { a - b } else { b - a }
  d <= eps
}

///|
test "CGAffineTransform identity, translation, rotation, and point/invert round-trip" {
  let ident = @CoreGraphics.cg_affine_transform_make(
    1.0, 0.0, 0.0, 1.0, 0.0, 0.0,
  )
  assert_eq(ident, @CoreGraphics.CGAffineTransform::identity())
  assert_true(@CoreGraphics.cg_affine_transform_is_identity(ident))

  let moved = @CoreGraphics.cg_affine_transform_translate(ident, 15.0, -25.0)
  assert_false(@CoreGraphics.cg_affine_transform_is_identity(moved))
  assert_eq(moved, { a: 1.0, b: 0.0, c: 0.0, d: 1.0, tx: 15.0, ty: -25.0, })

  let made = @CoreGraphics.cg_affine_transform_make_translation(15.0, -25.0)
  assert_true(@CoreGraphics.cg_affine_transform_equal_to_transform(moved, made))

  let half_pi = 1.5707963267948966
  let rot = @CoreGraphics.cg_affine_transform_rotate(ident, half_pi)
  assert_true(approx_eq(rot.a, 0.0, 1.0e-9))
  assert_true(approx_eq(rot.b, 1.0, 1.0e-9))
  assert_true(approx_eq(rot.c, -1.0, 1.0e-9))
  assert_true(approx_eq(rot.d, 0.0, 1.0e-9))
  assert_eq(rot.tx, 0.0)
  assert_eq(rot.ty, 0.0)

  let p = @CoreGraphics.cg_point_apply_affine_transform(
    @CoreGraphics.CGPoint::new(10.0, 0.0),
    rot,
  )
  assert_true(approx_eq(p.x, 0.0, 1.0e-9))
  assert_true(approx_eq(p.y, 10.0, 1.0e-9))

  let inv = @CoreGraphics.cg_affine_transform_invert(moved)
  let round_trip = @CoreGraphics.cg_affine_transform_concat(moved, inv)
  assert_true(@CoreGraphics.cg_affine_transform_is_identity(round_trip))
}

///|
test "CGContext save/restore GState, stroke line drawing, and image output" {
  let ctx = need(@CoreGraphics.cg_bitmap_context_rgba8(64, 48), "bitmap ctx")

  @CoreGraphics.cg_context_save_g_state(Some(ctx.raw()))
  @CoreGraphics.cg_context_translate_ctm(Some(ctx.raw()), 10.0, 12.0)
  @CoreGraphics.cg_context_clip_to_rect(
    Some(ctx.raw()),
    @CoreGraphics.CGRect::new(0.0, 0.0, 20.0, 15.0),
  )
  let ctm_in = @CoreGraphics.cg_context_get_ctm(Some(ctx.raw()))
  assert_eq(ctm_in.tx, 10.0)
  assert_eq(ctm_in.ty, 12.0)
  let clip = @CoreGraphics.cg_context_get_clip_bounding_box(Some(ctx.raw()))
  assert_eq(clip.size, @CoreGraphics.CGSize::new(20.0, 15.0))

  @CoreGraphics.cg_context_restore_g_state(Some(ctx.raw()))
  let ctm_out = @CoreGraphics.cg_context_get_ctm(Some(ctx.raw()))
  assert_eq(ctm_out.tx, 0.0)
  assert_eq(ctm_out.ty, 0.0)
  let full = @CoreGraphics.cg_context_get_clip_bounding_box(Some(ctx.raw()))
  assert_eq(full.size, @CoreGraphics.CGSize::new(64.0, 48.0))

  let stroke = need(@CoreGraphics.cg_color_srgb(0.9, 0.2, 0.1, 1.0), "stroke")
  @CoreGraphics.cg_context_set_stroke_color_with_color(
    Some(ctx.raw()),
    Some(stroke.raw()),
  )
  @CoreGraphics.cg_context_set_line_width(Some(ctx.raw()), 2.5)
  @CoreGraphics.cg_context_begin_path(Some(ctx.raw()))
  assert_true(@CoreGraphics.cg_context_is_path_empty(Some(ctx.raw())))
  @CoreGraphics.cg_context_move_to_point(Some(ctx.raw()), 4.0, 6.0)
  @CoreGraphics.cg_context_add_line_to_point(Some(ctx.raw()), 60.0, 42.0)
  assert_false(@CoreGraphics.cg_context_is_path_empty(Some(ctx.raw())))
  let cur = @CoreGraphics.cg_context_get_path_current_point(Some(ctx.raw()))
  assert_eq(cur, @CoreGraphics.CGPoint::new(60.0, 42.0))
  @CoreGraphics.cg_context_stroke_path(Some(ctx.raw()))
  assert_true(@CoreGraphics.cg_context_is_path_empty(Some(ctx.raw())))

  let img = need(@CoreGraphics.cg_bitmap_to_image(ctx.raw()), "stroked image")
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 64UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 48UL)
  assert_eq(@CoreGraphics.cg_image_get_bits_per_component(Some(img.raw())), 8UL)
  assert_eq(@CoreGraphics.cg_image_get_bits_per_pixel(Some(img.raw())), 32UL)
}

///|
test "CGPath arcs, curves, rounded rect, contains_point, and copy equality" {
  let mpath = need(@CoreGraphics.cg_path_mutable(), "mpath")
  let two_pi = 6.283185307179586
  @CoreGraphics.cg_path_add_arc(
    Some(mpath.raw()),
    None,
    50.0,
    50.0,
    25.0,
    0.0,
    two_pi,
    false,
  )
  @CoreGraphics.cg_path_close_subpath(Some(mpath.raw()))

  let circle = mpath.raw().as_cgpath()
  assert_true(
    @CoreGraphics.cg_path_contains_point(
      Some(circle),
      None,
      @CoreGraphics.CGPoint::new(50.0, 50.0),
      false,
    ),
  )
  assert_true(
    @CoreGraphics.cg_path_contains_point(
      Some(circle),
      None,
      @CoreGraphics.CGPoint::new(65.0, 50.0),
      false,
    ),
  )
  assert_false(
    @CoreGraphics.cg_path_contains_point(
      Some(circle),
      None,
      @CoreGraphics.CGPoint::new(10.0, 10.0),
      false,
    ),
  )

  let curve_path = need(@CoreGraphics.cg_path_mutable(), "curve_path")
  @CoreGraphics.cg_path_move_to_point(Some(curve_path.raw()), None, 0.0, 0.0)
  @CoreGraphics.cg_path_add_curve_to_point(
    Some(curve_path.raw()),
    None,
    0.0,
    40.0,
    40.0,
    40.0,
    40.0,
    0.0,
  )
  @CoreGraphics.cg_path_add_quad_curve_to_point(
    Some(curve_path.raw()),
    None,
    20.0,
    -20.0,
    0.0,
    0.0,
  )
  @CoreGraphics.cg_path_close_subpath(Some(curve_path.raw()))
  let closed_curve = curve_path.raw().as_cgpath()
  assert_true(
    @CoreGraphics.cg_path_contains_point(
      Some(closed_curve),
      None,
      @CoreGraphics.CGPoint::new(20.0, 15.0),
      false,
    ),
  )
  assert_false(
    @CoreGraphics.cg_path_contains_point(
      Some(closed_curve),
      None,
      @CoreGraphics.CGPoint::new(100.0, 100.0),
      false,
    ),
  )

  let copy : @Objc2Runtime.CFRetained[@CoreGraphics.CGPath] = need(
    @CoreGraphics.cg_path_create_copy(Some(closed_curve)),
    "path copy",
  )
  assert_true(
    @CoreGraphics.cg_path_equal_to_path(Some(closed_curve), Some(copy.raw())),
  )

  let rrect : @Objc2Runtime.CFRetained[@CoreGraphics.CGPath] = need(
    @CoreGraphics.cg_path_create_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, 100.0, 100.0),
      20.0,
      20.0,
      None,
    ),
    "rounded rect",
  )
  assert_true(
    @CoreGraphics.cg_path_contains_point(
      Some(rrect.raw()),
      None,
      @CoreGraphics.CGPoint::new(50.0, 50.0),
      false,
    ),
  )
  assert_false(
    @CoreGraphics.cg_path_contains_point(
      Some(rrect.raw()),
      None,
      @CoreGraphics.CGPoint::new(0.5, 0.5),
      false,
    ),
  )
}

///|
test "CGGradient linear gradient creation and bitmap rendering" {
  assert_true(@CoreGraphics.cg_gradient_get_type_id() > 0UL)
  let space = need(@CoreGraphics.cg_color_space_device_rgb(), "rgb space")
  let c1 = need(@CoreGraphics.cg_color_srgb(1.0, 0.0, 0.0, 1.0), "red")
  let c2 = need(@CoreGraphics.cg_color_srgb(0.0, 0.0, 1.0, 1.0), "blue")
  let colors = need(
    @CoreFoundation.cf_array_from_values([
      c1.raw().as_cftype(),
      c2.raw().as_cftype(),
    ]),
    "colors array",
  )
  let grad : @Objc2Runtime.CFRetained[@CoreGraphics.CGGradient] = need(
    @CoreGraphics.cg_gradient_create_with_colors(
      Some(space.raw()),
      Some(colors.raw()),
      None, // NULL locations: evenly spaced
    ),
    "linear gradient",
  )
  let ctx = need(@CoreGraphics.cg_bitmap_context_rgba8(32, 32), "gradient ctx")
  @CoreGraphics.cg_context_draw_linear_gradient(
    Some(ctx.raw()),
    Some(grad.raw()),
    @CoreGraphics.CGPoint::new(0.0, 0.0),
    @CoreGraphics.CGPoint::new(32.0, 32.0),
    @Objc2Runtime.Bitflags::new(0L),
  )
  let img = need(
    @CoreGraphics.cg_bitmap_to_image(ctx.raw()),
    "gradient snapshot",
  )
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 32UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 32UL)
}

///|
test "struct pointer args: CGPathAddRect transform vs NULL, CGRectDivide outs" {
  // `const CGAffineTransform *m`: Some(transform) packs a real transform, None is NULL.
  let plain = need(@CoreGraphics.cg_path_mutable(), "plain")
  let unit = @CoreGraphics.CGRect::new(1.0, 2.0, 10.0, 20.0)
  @CoreGraphics.cg_path_add_rect(Some(plain.raw()), None, unit)
  assert_eq(
    @CoreGraphics.cg_path_get_bounding_box(Some(plain.raw().as_cgpath())),
    unit,
  )
  let moved = need(@CoreGraphics.cg_path_mutable(), "moved")
  let scale_translate : @CoreGraphics.CGAffineTransform = {
    a: 2.0,
    b: 0.0,
    c: 0.0,
    d: 3.0,
    tx: 100.0,
    ty: 200.0,
  }
  @CoreGraphics.cg_path_add_rect(Some(moved.raw()), Some(scale_translate), unit)
  assert_eq(
    @CoreGraphics.cg_path_get_bounding_box(Some(moved.raw().as_cgpath())),
    @CoreGraphics.CGRect::new(102.0, 206.0, 20.0, 60.0),
  )
  // Same transform through CGPathCreateCopyByTransformingPath.
  let copy = need(
    @CoreGraphics.cg_path_create_copy_by_transforming_path(
      Some(plain.raw().as_cgpath()),
      Some(scale_translate),
    ),
    "transformed copy",
  )
  assert_eq(
    @CoreGraphics.cg_path_get_bounding_box(Some(copy.raw())),
    @CoreGraphics.CGRect::new(102.0, 206.0, 20.0, 60.0),
  )
  copy.release()
  // `CGRect *slice, CGRect *remainder` outs come back as a tuple of CGRects.
  let (slice, remainder) = @CoreGraphics.cg_rect_divide(
    @CoreGraphics.CGRect::new(0.0, 0.0, 100.0, 50.0),
    30.0,
    0, // CGRectMinXEdge
  )
  assert_eq(slice, @CoreGraphics.CGRect::new(0.0, 0.0, 30.0, 50.0))
  assert_eq(remainder, @CoreGraphics.CGRect::new(30.0, 0.0, 70.0, 50.0))
}

///|
test "struct array args: CGPathAddLines / CGPathAddRects take Arrays, count from length" {
  let p = need(@CoreGraphics.cg_path_mutable(), "lines")
  @CoreGraphics.cg_path_add_lines(Some(p.raw()), None, [
    @CoreGraphics.CGPoint::new(1.0, 2.0),
    @CoreGraphics.CGPoint::new(11.0, 2.0),
    @CoreGraphics.CGPoint::new(11.0, 22.0),
  ])
  assert_eq(
    @CoreGraphics.cg_path_get_bounding_box(Some(p.raw().as_cgpath())),
    @CoreGraphics.CGRect::new(1.0, 2.0, 10.0, 20.0),
  )
  let r = need(@CoreGraphics.cg_path_mutable(), "rects")
  let shift = @CoreGraphics.cg_affine_transform_make_translation(5.0, 5.0)
  @CoreGraphics.cg_path_add_rects(Some(r.raw()), Some(shift), [
    @CoreGraphics.CGRect::new(0.0, 0.0, 10.0, 10.0),
    @CoreGraphics.CGRect::new(20.0, 30.0, 5.0, 5.0),
  ])
  assert_eq(
    @CoreGraphics.cg_path_get_bounding_box(Some(r.raw().as_cgpath())),
    @CoreGraphics.CGRect::new(5.0, 5.0, 25.0, 35.0),
  )
  // Empty array: count 0, path unchanged.
  let e = need(@CoreGraphics.cg_path_mutable(), "empty")
  @CoreGraphics.cg_path_add_rects(Some(e.raw()), None, [])
  assert_true(@CoreGraphics.cg_path_is_empty(Some(e.raw().as_cgpath())))
}

///|
test "checked CF downcasts: try_from_cftype compares CFGetTypeID" {
  let p = need(@CoreGraphics.cg_path_mutable(), "path")
  let cf = p.raw().as_cftype()
  assert_true(@CoreGraphics.CGPath::try_from_cftype(cf) is Some(_))
  assert_true(@CoreGraphics.CGMutablePath::try_from_cftype(cf) is Some(_))
  assert_true(@CoreGraphics.CGColor::try_from_cftype(cf) is None)
  assert_true(@CoreGraphics.CGImage::try_from_cftype(cf) is None)
}

///|
test "scalar array args: CGColorCreate components, gradient component lists" {
  let space = need(@CoreGraphics.cg_color_space_device_rgb(), "rgb")
  let c = need(
    @CoreGraphics.cg_color_create(
      Some(space.raw()),
      Some([0.25, 0.5, 0.75, 1.0]),
    ),
    "CGColorCreate",
  )
  assert_eq(@CoreGraphics.cg_color_get_number_of_components(Some(c.raw())), 4UL)
  assert_eq(@CoreGraphics.cg_color_get_alpha(Some(c.raw())), 1.0)
  c.release()
  // Two arrays sharing `count`: components (4 per stop) and locations.
  let g = need(
    @CoreGraphics.cg_gradient_create_with_color_components(
      Some(space.raw()),
      Some([1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0]),
      Some([0.0, 1.0]),
      2UL,
    ),
    "CGGradientCreateWithColorComponents",
  )
  g.release()
}

///|
test "CoreGraphics defines its opaques (CGColor, CGContext) with their helpers" {
  let c : @CoreGraphics.CGColor = @CoreGraphics.null_cgcolor()
  inspect(@CoreGraphics.adopt_cgcolor(c) is None, content="true")
  let ctx : @CoreGraphics.CGContext = @CoreGraphics.null_cgcontext()
  inspect(@CoreGraphics.adopt_cgcontext(ctx) is None, content="true")
}

///|
test "CF receiver methods: CGContext / CGImage / CGColor method forms" {
  let ctx = need(@CoreGraphics.cg_bitmap_context_rgba8(40, 30), "bitmap ctx").raw()
  ctx.save_g_state()
  ctx.translate_ctm(5.0, 7.0)
  assert_eq(ctx.ctm().tx, 5.0)
  ctx.clip_to_rect(@CoreGraphics.CGRect::new(0.0, 0.0, 10.0, 8.0))
  assert_eq(ctx.clip_bounding_box().size, @CoreGraphics.CGSize::new(10.0, 8.0))
  ctx.restore_g_state()
  assert_eq(ctx.ctm().tx, 0.0)

  let color = need(@CoreGraphics.cg_color_srgb(0.1, 0.2, 0.3, 0.5), "srgb").raw()
  assert_eq(color.alpha(), 0.5)
  assert_eq(color.number_of_components(), 4UL)
  ctx.set_fill_color_with_color(Some(color))
  ctx.fill_rect(@CoreGraphics.CGRect::new(0.0, 0.0, 40.0, 30.0))
  ctx.set_stroke_color_with_color(Some(color))
  ctx.set_line_width(1.5)
  ctx.begin_path()
  assert_true(ctx.is_path_empty())
  ctx.move_to_point(1.0, 2.0)
  ctx.add_line_to_point(30.0, 20.0)
  assert_eq(ctx.path_current_point(), @CoreGraphics.CGPoint::new(30.0, 20.0))
  ctx.stroke_path()
  assert_true(ctx.is_path_empty())

  let img = need(@CoreGraphics.cg_bitmap_to_image(ctx), "image").raw()
  assert_eq(img.width(), 40UL)
  assert_eq(img.height(), 30UL)
  assert_eq(img.bits_per_pixel(), 32UL)
}

///|
test "A1 Ptr getters: cg_bitmap_context_get_data pixel reads & cg_color_get_components" {
  let ctx_owned = need(@CoreGraphics.cg_bitmap_context_rgba8(4, 4), "rgba8 ctx")
  let ctx = ctx_owned.raw()
  let fill = need(@CoreGraphics.cg_color_srgb(1.0, 0.0, 0.5, 1.0), "srgb")
  @CoreGraphics.cg_context_set_fill_color_with_color(
    Some(ctx),
    Some(fill.raw()),
  )
  @CoreGraphics.cg_context_fill_rect(
    Some(ctx),
    @CoreGraphics.CGRect::new(0.0, 0.0, 4.0, 4.0),
  )

  let data = @CoreGraphics.cg_bitmap_context_get_data(Some(ctx))
  assert_false(@Objc2Runtime.ptr_is_null(data))
  // `cg_bitmap_context_rgba8` uses `PREMULTIPLIED_LAST | BYTE_ORDER_32_HOST`
  // (little-endian `0xRRGGBBAA` u32, so bytes are `[A, B, G, R]`).
  let word = data.read_u32(offset=0L)
  let r = ((word >> 24) & 0xFFU).reinterpret_as_int()
  let g = ((word >> 16) & 0xFFU).reinterpret_as_int()
  let b = ((word >> 8) & 0xFFU).reinterpret_as_int()
  let a = (word & 0xFFU).reinterpret_as_int()
  // sRGB->DeviceRGB conversions can round slightly; red ~255, green ~0, blue ~128, alpha 255
  assert_true(r >= 240 && g <= 10 && b >= 110 && b <= 165 && a == 255)

  let comps = @CoreGraphics.cg_color_get_components(Some(fill.raw()))
  assert_false(@Objc2Runtime.ptr_is_null(comps))
  assert_true((comps.read_f64(offset=0L) - 1.0).abs() < 1.0e-6)
  assert_true((comps.read_f64(offset=8L) - 0.0).abs() < 1.0e-6)
  assert_true((comps.read_f64(offset=16L) - 0.5).abs() < 1.0e-6)
  assert_true((comps.read_f64(offset=24L) - 1.0).abs() < 1.0e-6)
}

///|
test "OC-08: cg_data_provider_from_bytes, cg_data_provider_sequential, cg_main_display_id, cg_event_tap_create_with_handler" {
  // UAF-safe CFData-backed CGDataProvider.
  let payload = b"0123456789ABCDEF"
  let dp = need(@CoreGraphics.cg_data_provider_from_bytes(payload), "dp")
  let copied = need(
    @CoreGraphics.cg_data_provider_copy_data(Some(dp.raw())),
    "copy_data",
  )
  assert_eq(@CoreFoundation.cf_data_to_bytes(copied.raw()), payload)
  dp.release()

  // Sequential CGDataProvider with MoonBit closures & C releaseInfo cleanup.
  let src = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ"
  let cursor = Ref(0)
  let rewinds = Ref(0)
  let seq_dp = need(
    @CoreGraphics.cg_data_provider_sequential(
      get_bytes=fn(buf) {
        let avail = src.length() - cursor.val
        if avail <= 0 {
          return 0
        }
        let n = if buf.length() < avail { buf.length() } else { avail }
        for i in 0..<n {
          buf[i] = src[cursor.val + i]
        }
        cursor.val = cursor.val + n
        n
      },
      skip_forward=fn(count) {
        let remain = (src.length() - cursor.val).to_int64()
        let step = if count < 0L {
          0L
        } else if count > remain {
          remain
        } else {
          count
        }
        cursor.val = cursor.val + step.to_int()
        step
      },
      rewind=fn() {
        cursor.val = 0
        rewinds.val = rewinds.val + 1
      },
    ),
    "seq_dp",
  )
  let seq_bytes = need(
    @CoreGraphics.cg_data_provider_copy_data(Some(seq_dp.raw())),
    "seq copy_data",
  )
  assert_eq(@CoreFoundation.cf_data_to_bytes(seq_bytes.raw()), src)
  seq_dp.release()

  // cg_main_display_id compiles across all slices and returns display ID on macOS.
  if @Objc2Runtime.target_os() is @Objc2Runtime.MacOS {
    let did = @CoreGraphics.cg_main_display_id()
    ignore(did)
  }

  // Event tap bridge: may return None without Accessibility permission, or Some + Subscription.
  let tap_res = @CoreGraphics.cg_event_tap_create_with_handler(
    @CoreGraphics.CGEventTapLocation::session_event_tap(),
    @CoreGraphics.CGEventTapPlacement::head_insert_event_tap(),
    @CoreGraphics.CGEventTapOptions::listen_only(),
    1UL << 1,
    fn(_proxy, _ty, ev) { Some(ev) },
  )
  match tap_res {
    None => ()
    Some((port, sub)) => {
      sub.cancel()
      sub.cancel()
      assert_false(sub.is_active())
      ignore(port)
    }
  }
}

///|
test "CGDataProvider::with_bytes and CGImage::create_rgba8" {
  let payload = b"\x00\x11\x22\x33\x44\x55\x66\x77"
  let dp = need(
    @CoreGraphics.CGDataProvider::with_bytes(payload),
    "dp with_bytes",
  )
  let copied = need(
    @CoreGraphics.cg_data_provider_copy_data(Some(dp.raw())),
    "dp copy",
  )
  assert_eq(@CoreFoundation.cf_data_to_bytes(copied.raw()), payload)
  dp.release()

  let rgba = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\x80"
  let img = need(@CoreGraphics.CGImage::create_rgba8(2, 2, rgba), "rgba8 2x2")
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 2UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 2UL)
  assert_eq(@CoreGraphics.cg_image_get_bits_per_pixel(Some(img.raw())), 32UL)
  assert_eq(
    @CoreGraphics.cg_image_get_alpha_info(Some(img.raw())),
    @CoreGraphics.CGImageAlphaInfo::premultiplied_last(),
  )
  img.release()

  let non_premul = need(
    @CoreGraphics.CGImage::create_rgba8(
      2,
      2,
      rgba,
      bytes_per_row=8,
      premultiplied=false,
    ),
    "rgba8 non-premul",
  )
  assert_eq(
    @CoreGraphics.cg_image_get_alpha_info(Some(non_premul.raw())),
    @CoreGraphics.CGImageAlphaInfo::last(),
  )
  non_premul.release()

  // Invalid dimensions / stride / truncated buffer safely return None.
  assert_true(@CoreGraphics.CGImage::create_rgba8(0, 2, rgba) is None)
  assert_true(@CoreGraphics.CGImage::create_rgba8(2, 2, b"\x00\x01") is None)
  assert_true(
    @CoreGraphics.CGImage::create_rgba8(2, 2, rgba, bytes_per_row=4) is None,
  )
}

///|
test "CGImage::to_rgba_bytes straight, premultiplied, and sized extraction" {
  // 2x1 straight RGBA8: solid red + semi-transparent green (a=128)
  let straight = b"\xFF\x00\x00\xFF\x00\xFE\x00\x80"
  let img_straight = need(
    @CoreGraphics.CGImage::create_rgba8(2, 1, straight, premultiplied=false),
    "create straight rgba8",
  )
  let (w1, h1, out_straight) = need(
    img_straight.raw().to_rgba_bytes(premultiplied=false, srgb=false),
    "to_rgba_bytes straight",
  )
  assert_eq(w1, 2)
  assert_eq(h1, 1)
  assert_eq(out_straight, straight)

  // Premultiplied output from straight input: G should be ~128 (0x80)
  let (_, _, out_premul) = need(
    img_straight.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "to_rgba_bytes premultiplied",
  )
  assert_eq(out_premul[0].to_int(), 255)
  assert_eq(out_premul[3].to_int(), 255)
  assert_true(out_premul[5].to_int() >= 126 && out_premul[5].to_int() <= 130)
  assert_eq(out_premul[7].to_int(), 128)

  // Resized extraction
  let scaled = need(
    img_straight
    .raw()
    .to_rgba_bytes_sized(4, 2, premultiplied=false, srgb=false),
    "to_rgba_bytes_sized",
  )
  assert_eq(scaled.length(), 4 * 2 * 4)
  assert_true(img_straight.raw().to_rgba_bytes_sized(0, 2) is None)
  img_straight.release()
}

///|
test "CGImage::create_rgba8_zero_copy and CGBitmapContext upload_rgba8/read_rgba8" {
  // 2x2 premultiplied RGBA8 with an offset prefix
  let padded = b"\xAA\xBB\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\x80"
  let img = need(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(
      2,
      2,
      padded,
      offset=2,
      premultiplied=true,
      srgb=false,
    ),
    "create_rgba8_zero_copy",
  )
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 2UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(img.raw())), 2UL)
  let (_, _, extracted) = need(
    img.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "zero copy to_rgba_bytes",
  )
  assert_eq(extracted, padded[2:18].to_owned())
  img.release()

  // Invalid dimensions / offset / truncated buffer return None
  assert_true(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(0, 2, padded) is None,
  )
  assert_true(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(2, 2, padded, offset=-1)
    is None,
  )
  assert_true(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(2, 2, padded, offset=4)
    is None,
  )
  assert_true(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(2, 2, padded, bytes_per_row=4)
    is None,
  )

  // sRGB bitmap context upload_rgba8 (full + sub-rect) & read_rgba8
  let ctx = need(
    @CoreGraphics.cg_bitmap_context_rgba8_srgb(4, 4, premultiplied=true),
    "srgb bitmap ctx",
  )
  let full_px = Bytes::makei(4 * 4 * 4, fn(i) {
    match i % 4 {
      0 => b'\x10'
      1 => b'\x20'
      2 => b'\x30'
      _ => b'\xFF'
    }
  })
  assert_true(ctx.raw().upload_rgba8(4, 4, full_px))
  let patch = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF"
  assert_true(ctx.raw().upload_rgba8(2, 1, patch, dst_x=1, dst_y=2))
  assert_false(ctx.raw().upload_rgba8(2, 1, patch, dst_x=3, dst_y=0))
  let (rw, rh, read_back) = need(ctx.raw().read_rgba8(), "read_rgba8")
  assert_eq(rw, 4)
  assert_eq(rh, 4)
  assert_eq(read_back.length(), 64)
  // Row 0 col 0 untouched
  assert_eq(read_back[0].to_int(), 0x10)
  assert_eq(read_back[1].to_int(), 0x20)
  assert_eq(read_back[2].to_int(), 0x30)
  assert_eq(read_back[3].to_int(), 0xFF)
  // Row 2 col 1..2 patched
  let p1 = (2 * 4 + 1) * 4
  assert_eq(read_back[p1].to_int(), 0xFF)
  assert_eq(read_back[p1 + 1].to_int(), 0x00)
  assert_eq(read_back[p1 + 4].to_int(), 0x00)
  assert_eq(read_back[p1 + 5].to_int(), 0xFF)
  ctx.release()
}

///|
test "CGDrawBatch replays 2D draw commands and rasterizes pixels accurately" {
  let w = 32
  let h = 32
  let ctx = need(
    @CoreGraphics.cg_bitmap_context_rgba8_srgb(w, h, premultiplied=true),
    "batch ctx",
  )
  let batch = @CoreGraphics.CGDrawBatch::new()

  // Clear and fill background red (0..32, 0..32)
  batch.clear_rect(0.0, 0.0, 32.0, 32.0)
  batch.fill_rect(0.0, 0.0, 32.0, 32.0, 1.0, 0.0, 0.0, 1.0)

  // Clipped blue rect inside [8..16, 8..16] while fill requests [0..32, 0..32]
  batch.save()
  batch.clip_rect(8.0, 8.0, 8.0, 8.0)
  batch.fill_rect(0.0, 0.0, 32.0, 32.0, 0.0, 0.0, 1.0, 1.0)
  batch.restore()

  // Rounded rect, stroke rect, line, circle, ellipse, alpha
  batch.save()
  batch.set_alpha(0.5)
  batch.fill_rounded_rect(0.0, 20.0, 10.0, 10.0, 2.0, 2.0, 0.0, 1.0, 0.0, 1.0)
  batch.restore()

  batch.stroke_rect(2.0, 2.0, 4.0, 4.0, 1.0, 1.0, 1.0, 1.0, 1.0)
  batch.stroke_rounded_rect(
    18.0, 2.0, 10.0, 10.0, 3.0, 3.0, 1.0, 1.0, 1.0, 0.0, 1.0,
  )
  batch.draw_line(0.0, 18.0, 32.0, 18.0, 1.0, 1.0, 1.0, 1.0, 1.0)
  batch.fill_circle(24.0, 24.0, 4.0, 0.0, 1.0, 0.0, 1.0)
  batch.stroke_circle(24.0, 24.0, 5.0, 1.0, 1.0, 1.0, 1.0, 1.0)

  // Horizontal linear gradient in [0..16, 0..4]: black -> white
  batch.fill_linear_gradient(0.0, 0.0, 16.0, 4.0, 0.0, 0.0, 16.0, 0.0, [
    (0.0, 0.0, 0.0, 0.0, 1.0),
    (1.0, 1.0, 1.0, 1.0, 1.0),
  ])

  // Inline blit 2x2 pure green RGBA8 at (18, 18, 2, 2)
  let green_2x2 = b"\x00\xFF\x00\xFF\x00\xFF\x00\xFF\x00\xFF\x00\xFF\x00\xFF\x00\xFF"
  batch.blit_rgba8(18.0, 18.0, 2.0, 2.0, 2, 2, green_2x2)

  assert_true(batch.len() > 10)
  assert_true(batch.byte_len() > 100)
  let executed = batch.replay(ctx.raw())
  assert_eq(executed, batch.len())

  // Note: CGBitmapContext origin (0,0) is bottom-left, so pixel row `y_img` = h - 1 - y_cg.
  let (_, _, px) = need(ctx.raw().read_rgba8(), "batch read_rgba8")
  let px_at = fn(x : Int32, y_cg : Int32) -> (Int32, Int32, Int32, Int32) {
    let row = h - 1 - y_cg
    let i = (row * w + x) * 4
    (px[i].to_int(), px[i + 1].to_int(), px[i + 2].to_int(), px[i + 3].to_int())
  }

  // Background at (28, 14) is pure red
  assert_eq(px_at(28, 14), (255, 0, 0, 255))
  // Clipped blue box at (12, 12) is pure blue
  assert_eq(px_at(12, 12), (0, 0, 255, 255))
  // Circle center at (24, 24) is green
  assert_eq(px_at(24, 24), (0, 255, 0, 255))
  // Linear gradient left vs right
  let (gl_r, _, _, _) = px_at(0, 1)
  let (gr_r, _, _, _) = px_at(15, 1)
  assert_true(gl_r < 30 && gr_r > 220)
  // Blitted green pixel at (18, 18)
  assert_eq(px_at(18, 18), (0, 255, 0, 255))

  // Pre-uploaded CGImage draw_image test
  let img_batch = @CoreGraphics.CGDrawBatch::new()
  let uploaded = need(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(2, 2, green_2x2),
    "uploaded img",
  )
  img_batch.draw_image(uploaded.raw(), 2.0, 26.0, 2.0, 2.0)
  assert_eq(img_batch.replay(ctx.raw()), 1)
  let (_, _, px2) = need(ctx.raw().read_rgba8(), "batch read_rgba8 2")
  let row2 = h - 1 - 26
  let idx2 = (row2 * w + 2) * 4
  assert_eq(px2[idx2 + 1].to_int(), 255)
  uploaded.release()

  // Truncated / unknown opcode returns negative status cleanly
  assert_eq(ctx.raw().replay_batch(b"\x01\x09\x00"), -1)
  assert_eq(ctx.raw().replay_batch(b"\xFF"), -2)
  ctx.release()
}

///|
test "Wave 22: CGContext::copy_to_iosurface and CGImage::from_iosurface round-trip" {
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    return
  }
  let ctx = need(
    @CoreGraphics.cg_bitmap_context_rgba8_srgb(4, 2, premultiplied=true),
    "ctx",
  )
  let px = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\x00\xFF" +
    b"\x10\x20\x30\xFF\x40\x50\x60\xFF\x70\x80\x90\xFF\xAA\xBB\xCC\xFF"
  assert_true(ctx.raw().upload_rgba8(4, 2, px))
  let surf = need(@IOSurface.IOSurface::create_bgra8(4, 2), "iosurface")
  assert_true(ctx.raw().copy_to_iosurface(surf.raw()))
  let img = need(
    @CoreGraphics.CGImage::from_iosurface(
      surf.raw(),
      premultiplied=true,
      srgb=false,
    ),
    "from_iosurface",
  )
  let (w, h, roundtrip) = need(
    img.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "to_rgba_bytes",
  )
  assert_eq(w, 4)
  assert_eq(h, 2)
  assert_eq(roundtrip, px)
  img.release()
  surf.release()
  ctx.release()
}

///|
suberror GStateBoom {
  GStateBoom
}

///|
test "CGContext::with_gstate restores CTM on return and error; CG::make builders" {
  let ctx = need(@CoreGraphics.cg_bitmap_context_rgba8(64, 48), "bitmap ctx")
  let pt = @CoreGraphics.CGPoint::make(x=2.0, y=3.0)
  let sz = @CoreGraphics.CGSize::make(width=16.0, height=12.0)
  let rect = @CoreGraphics.CGRect::make(width=sz.width, height=sz.height)
  assert_eq(pt.x, 2.0)
  assert_eq(rect.origin, @CoreGraphics.CGPoint::zero())
  let ctm_inner = ctx
    .raw()
    .with_gstate(fn() {
      @CoreGraphics.cg_context_translate_ctm(Some(ctx.raw()), 14.0, 9.0)
      @CoreGraphics.cg_context_get_ctm(Some(ctx.raw())).tx
    })
  assert_eq(ctm_inner, 14.0)
  assert_eq(@CoreGraphics.cg_context_get_ctm(Some(ctx.raw())).tx, 0.0)
  let err : Result[Unit, GStateBoom] = Ok(
    ctx
    .raw()
    .with_gstate(fn() -> Unit raise GStateBoom {
      @CoreGraphics.cg_context_translate_ctm(Some(ctx.raw()), 25.0, 30.0)
      raise GStateBoom
    }),
  ) catch {
    e => Err(e)
  }
  assert_true(err is Err(GStateBoom))
  assert_eq(@CoreGraphics.cg_context_get_ctm(Some(ctx.raw())).tx, 0.0)
  assert_eq(@CoreGraphics.cg_context_get_ctm(Some(ctx.raw())).ty, 0.0)
  ctx.release()
}

///|
test "CGImage::create_rgba8_zero_copy does not raise objc2_gil_sources and handles rodata + dynamic Bytes" {
  let gil_before = @Objc2Runtime.gil_source_count()
  let rodata_px = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF"
  let dyn_px = Bytes::makei(16, fn(i) { rodata_px[i] })

  let img_ro = need(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(
      2,
      2,
      rodata_px,
      premultiplied=true,
      srgb=false,
    ),
    "rodata zero copy",
  )
  let img_dyn = need(
    @CoreGraphics.CGImage::create_rgba8_zero_copy(
      2,
      2,
      dyn_px,
      premultiplied=true,
      srgb=false,
    ),
    "dynamic zero copy",
  )
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)

  let (_, _, got_ro) = need(
    img_ro.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "read rodata",
  )
  let (_, _, got_dyn) = need(
    img_dyn.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "read dynamic",
  )
  assert_eq(got_ro, rodata_px)
  assert_eq(got_dyn, rodata_px)

  img_ro.release()
  img_dyn.release()
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)
}

///|
test "cg_held_modifiers and CGImage::scaled_to_max_width" {
  let _ = @CoreGraphics.cg_held_modifiers()
  let px = Bytes::make(8 * 4 * 4, b'\xFF')
  let img = need(
    @CoreGraphics.CGImage::create_rgba8(8, 4, px),
    "create 8x4 image",
  )
  let scaled = need(img.raw().scaled_to_max_width(4), "scaled_to_max_width(4)")
  assert_eq(@CoreGraphics.cg_image_get_width(Some(scaled.raw())), 4UL)
  assert_eq(@CoreGraphics.cg_image_get_height(Some(scaled.raw())), 2UL)
  assert_eq(img.raw().size(), (8, 4))
  assert_eq(scaled.raw().size(), (4, 2))
  scaled.release()
  img.release()

  let pill = need(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, 100.0, 40.0),
      20.0,
      20.0,
    ),
    "rounded rect path",
  )
  assert_false(@CoreGraphics.cg_path_is_empty(Some(pill.raw())))
  let bbox = @CoreGraphics.cg_path_get_bounding_box(Some(pill.raw()))
  assert_eq(bbox.size.width, 100.0)
  assert_eq(bbox.size.height, 40.0)
  pill.release()

  // Oversized radii must clamp cleanly rather than aborting inside CoreGraphics.
  let clamped = need(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, 20.0, 10.0),
      999.0,
      999.0,
    ),
    "clamped rounded rect",
  )
  assert_false(@CoreGraphics.cg_path_is_empty(Some(clamped.raw())))
  clamped.release()

  assert_true(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, -5.0, 10.0),
      2.0,
      2.0,
    )
    is None,
  )
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  assert_true(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, nan, 10.0),
      2.0,
      2.0,
    )
    is None,
  )
  assert_true(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, inf, 10.0),
      2.0,
      2.0,
    )
    is None,
  )
  let nan_radius = need(
    @CoreGraphics.cg_path_with_rounded_rect(
      @CoreGraphics.CGRect::new(0.0, 0.0, 20.0, 10.0),
      nan,
      inf,
    ),
    "nan/inf radii clamp safely",
  )
  assert_false(@CoreGraphics.cg_path_is_empty(Some(nan_radius.raw())))
  nan_radius.release()
}

///|
test "P0-2/P1-2/P2-3: CG tight strided upload, Default/Little copy_to_iosurface swizzle, BLIT_RGBA8 wrap guard" {
  // 1. P0-2: Tight strided upload matching CGBitmapContext bytes_per_row without last-row padding.
  let ctx = need(
    @CoreGraphics.cg_bitmap_context_rgba8_srgb(3, 2, premultiplied=true),
    "3x2 bitmap ctx",
  )
  let ctx_bpr = @CoreGraphics.cg_bitmap_context_get_bytes_per_row(
    Some(ctx.raw()),
  ).to_int()
  assert_true(ctx_bpr >= 12)
  let exact_len = ctx_bpr + 12
  let src = FixedArray::make(exact_len, b'\x00')
  for i in 0..<12 {
    src[i] = (0x20 + i).to_byte()
    src[ctx_bpr + i] = (0xA0 + i).to_byte()
  }
  let tight = src.unsafe_reinterpret_as_bytes()
  assert_true(ctx.raw().upload_rgba8(3, 2, tight, bytes_per_row=ctx_bpr))
  let (_, _, read_ctx) = need(ctx.raw().read_rgba8(), "read 3x2 ctx")
  assert_eq(read_ctx[0:12].to_owned(), tight[0:12].to_owned())
  assert_eq(read_ctx[12:24].to_owned(), tight[ctx_bpr:ctx_bpr + 12].to_owned())

  // 2. P2-3: BLIT_RGBA8 (opcode 17) with img_w = 0x4000_0001 wraps in 32-bit `img_w * 4u`; must fail with -1.
  let bad_blit = FixedArray::make(37, b'\x00')
  bad_blit[0] = b'\x11' // OBJC2_CG_OP_BLIT_RGBA8 = 17
  // img_w at byte offset 1 + 16 = 17: little-endian 0x4000_0001
  bad_blit[17] = b'\x01'
  bad_blit[20] = b'\x40'
  // img_h = 1 at offset 21
  bad_blit[21] = b'\x01'
  // bpr = 4 at offset 25
  bad_blit[25] = b'\x04'
  // byte_len = 0 at offset 33
  assert_eq(ctx.raw().replay_batch(bad_blit.unsafe_reinterpret_as_bytes()), -1)
  ctx.release()

  // 3. P1-2: copy_to_iosurface swizzle for kCGBitmapByteOrderDefault RGBA -> 'BGRA'
  //    AND kCGBitmapByteOrder32Little BGRA -> 'RGBA'.
  if !(@Objc2Runtime.target_os() is @Objc2Runtime.WatchOS) {
    let space = need(@CoreGraphics.cg_color_space_device_rgb(), "rgb")
    // Default byte order (0) + kCGImageAlphaPremultipliedLast (1) => RGBA in memory.
    let buf_default = Bytes::make(32, b'\x00')
    let ctx_default = need(
      @CoreGraphics.cg_bitmap_context_create(
        buf_default,
        2UL,
        2UL,
        8UL,
        16UL,
        Some(space.raw()),
        @Objc2Runtime.Bitflags::new(1L),
      ),
      "default byte order RGBA ctx",
    )
    // Pure red pixel (R=0xFF, G=0x00, B=0x00, A=0xFF)
    let red_rgba = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF" +
      b"\x00\x00\xFF\xFF\x11\x22\x33\xFF"
    assert_true(ctx_default.raw().upload_rgba8(2, 2, red_rgba))
    let bgra_surf = need(@IOSurface.IOSurface::create_bgra8(2, 2), "bgra surf")
    assert_true(ctx_default.raw().copy_to_iosurface(bgra_surf.raw()))
    let (_, _, back_rgba) = need(
      bgra_surf.raw().read_pixels(swizzle_rb=true),
      "read bgra surf",
    )
    assert_eq(back_rgba, red_rgba)
    bgra_surf.release()
    ctx_default.release()
    @Objc2Runtime.keep_alive_bytes(buf_default)

    // 32Little (0x2000) + kCGImageAlphaPremultipliedFirst (2) => BGRA in memory.
    let buf_little = Bytes::make(32, b'\x00')
    let ctx_bgra = need(
      @CoreGraphics.cg_bitmap_context_create(
        buf_little,
        2UL,
        2UL,
        8UL,
        16UL,
        Some(space.raw()),
        @Objc2Runtime.Bitflags::new(0x2002L),
      ),
      "32Little BGRA ctx",
    )
    // Put BGRA bytes for (R=0xFF, G=0x10, B=0x20, A=0xFF) => [0x20, 0x10, 0xFF, 0xFF]
    let raw_bgra = b"\x20\x10\xFF\xFF\x40\x30\xEE\xFF" +
      b"\x60\x50\xDD\xFF\x80\x70\xCC\xFF"
    assert_true(ctx_bgra.raw().upload_rgba8(2, 2, raw_bgra))
    let rgba_surf = need(@IOSurface.IOSurface::create_rgba8(2, 2), "rgba surf")
    assert_true(ctx_bgra.raw().copy_to_iosurface(rgba_surf.raw()))
    let (_, _, rgba_out) = need(
      rgba_surf.raw().read_pixels(swizzle_rb=false),
      "read rgba surf",
    )
    assert_eq(
      rgba_out, b"\xFF\x10\x20\xFF\xEE\x30\x40\xFF\xDD\x50\x60\xFF\xCC\x70\x80\xFF",
    )
    rgba_surf.release()
    ctx_bgra.release()
    @Objc2Runtime.keep_alive_bytes(buf_little)
  }
}

///|
test "P0-11/P1-16: CGImage::to_rgba_bytes clamps out-of-gamut unpremultiply channels to 255" {
  // Pixel 0: premultiplied with R/G/B > A (200, 180, 150, 100) — would wrap modulo 256 without clamp.
  // Pixel 1: zero alpha with non-zero RGB (255, 128, 64, 0) -> (0, 0, 0, 0).
  // Pixel 2: valid premultiplied (64, 32, 16, 128) -> (128, 64, 32, 128).
  // Pixel 3: opaque (10, 20, 30, 255) -> (10, 20, 30, 255).
  let raw = b"\xC8\xB4\x96\x64\xFF\x80\x40\x00\x40\x20\x10\x80\x0A\x14\x1E\xFF"
  let img = need(
    @CoreGraphics.CGImage::create_rgba8(4, 1, raw, premultiplied=true),
    "create out-of-gamut premul image",
  )
  let (w, h, straight) = need(
    img.raw().to_rgba_bytes(premultiplied=false, srgb=false),
    "to_rgba_bytes unpremultiply",
  )
  assert_eq((w, h), (4, 1))
  // Pixel 0 clamped to 255 (no 8-bit wraparound)
  assert_eq(straight[0].to_int(), 255)
  assert_eq(straight[1].to_int(), 255)
  assert_eq(straight[2].to_int(), 255)
  assert_eq(straight[3].to_int(), 100)
  // Pixel 1 zero alpha cleared
  assert_eq(straight[4].to_int(), 0)
  assert_eq(straight[5].to_int(), 0)
  assert_eq(straight[6].to_int(), 0)
  assert_eq(straight[7].to_int(), 0)
  // Pixel 2 normal unpremultiply
  assert_eq(straight[8].to_int(), 128)
  assert_eq(straight[9].to_int(), 64)
  assert_eq(straight[10].to_int(), 32)
  assert_eq(straight[11].to_int(), 128)
  // Pixel 3 opaque pass-through
  assert_eq(straight[12].to_int(), 10)
  assert_eq(straight[13].to_int(), 20)
  assert_eq(straight[14].to_int(), 30)
  assert_eq(straight[15].to_int(), 255)
  img.release()
}
