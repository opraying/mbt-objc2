///|
/// Native unit tests for Wave 2 AppKit overlay primitives:
/// - Retained CALayer transform across displayIfNeeded / layoutIfNeeded /
///   updateLayer / setFrame: (both non-drawRect views and static_text views)
/// - CALayer-space hitTest: & convert_layer_point_from_view + scale:0 guard
/// - 4-mode PointerEvents (Auto / None_ / BoxNone / BoxOnly)
/// - Per-view cursor via resetCursorRects + invalidateCursorRectsForView:
/// - acceptsFirstMouse: superview chain propagation
/// - Immediate NSTextField / NSSecureTextField / custom view becomeFirstResponder,
///   field-editor-safe is_first_responder_or_field_editor / resign_if_focused,
///   acceptsFirstResponder / needsPanelToBecomeKey / rounded focusRingMaskBounds
/// - NSWindow::on_did_change_backing_properties & NSView::on_mouse_tracking
///   selective flags + occlusion_guard

///|
fn vo_same_view(a : @AppKit.NSView?, b : @AppKit.NSView) -> Bool {
  match a {
    Some(v) => @Objc2Runtime.object_is_equal(v.as_object(), b.as_object())
    None => false
  }
}

///|
fn vo_affine_approx_eq(
  a : @CoreFoundation.CGAffineTransform,
  b : @CoreFoundation.CGAffineTransform,
) -> Bool {
  (a.a - b.a).abs() < 1.0e-4 &&
  (a.b - b.b).abs() < 1.0e-4 &&
  (a.c - b.c).abs() < 1.0e-4 &&
  (a.d - b.d).abs() < 1.0e-4 &&
  (a.tx - b.tx).abs() < 1.0e-3 &&
  (a.ty - b.ty).abs() < 1.0e-3
}

///|
fn vo_center_scale_translate(
  w : Double,
  h : Double,
  tx : Double,
  ty : Double,
  sx : Double,
  sy : Double,
) -> @CoreFoundation.CGAffineTransform {
  let cx = w * 0.5
  let cy = h * 0.5
  {
    a: sx,
    b: 0.0,
    c: 0.0,
    d: sy,
    tx: cx + tx - cx * sx,
    ty: cy + ty - cy * sy,
  }
}

///|
fn vo_make_window(w : Double, h : Double) -> @AppKit.NSWindow {
  ignore(@AppKit.ns_app())
  let mask = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, w, h),
    mask,
  )
  match win.content_view() {
    Some(cv) => cv.set_wants_layer(true)
    None => ()
  }
  win
}

///|
test "NSView retained CALayer transform survives displayIfNeeded, layoutIfNeeded, updateLayer, and setFrame:" {
  let win = vo_make_window(500.0, 360.0)
  defer win.close()
  let content = win.content_view().unwrap()
  let container = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
  )
  container.set_wants_layer(true)
  content.add_subview(container)

  // (a) Non-drawRect custom view (ClassDecl interactive-style subclass)
  let custom_decl = @Objc2Runtime.ClassDecl::deriving(
      "Obc2TestRetainedTransformView_\{@Objc2Runtime.image_id()}",
      @AppKit.NSView::static_class(),
    )
    .with_const_bool("isFlipped", true)
    .with_const_bool("mouseDownCanMoveWindow", false)
  let btn_obj = custom_decl.instance().unwrap()
  let btn = @AppKit.NSView::from_object(btn_obj)
  btn.set_frame(@CoreFoundation.CGRect::new(20.0, 20.0, 80.0, 40.0))
  container.add_subview(btn)

  // translate-x-10 (+40) + scale-150 (1.5x) around center (40, 20)
  let mat = vo_center_scale_translate(80.0, 40.0, 40.0, 0.0, 1.5, 1.5)
  assert_true(btn.set_layer_affine_transform(mat))
  assert_true(btn.has_retained_layer_transform())
  assert_true(btn.wants_update_layer())
  assert_true(vo_affine_approx_eq(btn.layer_affine_transform(), mat))

  let btn_layer = btn.layer().unwrap()
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  btn.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  btn.set_needs_layout(true)
  win.layout_if_needed()
  btn.display_if_needed()
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  btn.update_layer()
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  // Real geometry change via setFrame:, setFrameOrigin:, setFrameSize:
  btn.set_frame(@CoreFoundation.CGRect::new(22.0, 21.0, 84.0, 42.0))
  win.layout_if_needed()
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  btn.set_frame_origin(@CoreFoundation.CGPoint::new(24.0, 22.0))
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))
  btn.set_frame_size(@CoreFoundation.CGSize::new(86.0, 44.0))
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  // (b) drawRect: view (NSView::static_text) keeps wantsUpdateLayer == false
  //     (so drawRect: still draws text) AND retains transform across display/setFrame!
  let lbl = @AppKit.NSView::static_text()
  lbl.set_frame(@CoreFoundation.CGRect::new(20.0, 100.0, 80.0, 40.0))
  let text = @Foundation.NSMutableAttributedString::new_with_string("TxLabel").as_nsattributedstring()
  lbl.set_static_text(
    Some(text),
    @CoreFoundation.CGRect::new(0.0, 0.0, 80.0, 40.0),
  )
  container.add_subview(lbl)
  assert_true(lbl.set_layer_affine_transform(mat))
  assert_false(lbl.wants_update_layer())
  let lbl_layer = lbl.layer().unwrap()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  lbl.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  lbl.set_frame(@CoreFoundation.CGRect::new(22.0, 100.0, 84.0, 40.0))
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  // Non-finite transforms (NaN / Inf) are safely rejected without corrupting state
  let nan_val = 0.0 / 0.0
  assert_false(
    btn.set_layer_affine_transform({
      a: nan_val,
      b: 0.0,
      c: 0.0,
      d: 1.0,
      tx: 0.0,
      ty: 0.0,
    }),
  )
  assert_true(vo_affine_approx_eq(btn_layer.affine_transform(), mat))

  // Full 3D CATransform3D retention across setFrame: and displayIfNeeded
  let t3d : @QuartzCore.CATransform3D = {
    ..@QuartzCore.CATransform3D::identity(),
    m11: 1.25,
    m22: 1.25,
    m41: 12.0,
    m42: -6.0,
  }
  assert_true(btn.set_layer_transform_3d(t3d))
  assert_eq(btn.layer_transform_3d(), t3d)
  btn.set_frame(@CoreFoundation.CGRect::new(26.0, 24.0, 88.0, 44.0))
  win.display_if_needed()
  assert_eq(btn_layer.transform(), t3d)

  // Clear transform restores identity cleanly
  btn.clear_layer_transform()
  assert_false(btn.has_retained_layer_transform())
  assert_true(
    vo_affine_approx_eq(
      btn_layer.affine_transform(),
      @CoreFoundation.CGAffineTransform::identity(),
    ),
  )
}

///|
test "NSView::static_text and overlay retained transform survive pre-attach displayIfNeeded and drawLayer:inContext:" {
  let win = vo_make_window(500.0, 360.0)
  defer win.close()
  let content = win.content_view().unwrap()
  let container = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
  )
  container.set_wants_layer(true)
  content.add_subview(container)
  // Prime the window's layer tree first so subsequent subviews with pre-existing
  // backing layers trigger NSViewUpdateSubviewForAncestorLayerChange ->
  // -[NSView _updateLayerGeometryFromView] during -[NSWindow displayIfNeeded].
  win.layout_if_needed()
  win.display_if_needed()

  let mat = vo_center_scale_translate(80.0, 40.0, 40.0, 0.0, 1.5, 1.5)

  // (a) NSView::static_text (Obc2AppKitStaticTextView, wantsUpdateLayer == false):
  //     transform set BEFORE add_subview (matching HostAppKit batch attach order),
  //     then setFrame:, then set_needs_display(true) + win.display_if_needed().
  let lbl = @AppKit.NSView::static_text()
  assert_true(lbl.set_layer_affine_transform(mat))
  let text = @Foundation.NSMutableAttributedString::new_with_string("TxLabel").as_nsattributedstring()
  lbl.set_static_text(
    Some(text),
    @CoreFoundation.CGRect::new(0.0, 0.0, 80.0, 40.0),
  )
  container.add_subview(lbl)
  lbl.set_frame(@CoreFoundation.CGRect::new(20.0, 60.0, 80.0, 40.0))
  assert_true(lbl.set_layer_affine_transform(mat))
  assert_false(lbl.wants_update_layer())

  let lbl_layer = lbl.layer().unwrap()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  lbl.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  // Also force real drawLayer:inContext: / drawRect: via display_if_needed and
  // bitmap display caching.
  lbl.set_needs_display(true)
  lbl.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))
  let bounds = content.bounds()
  match content.bitmap_image_rep_for_caching_display_in_rect(bounds) {
    Some(rep) => {
      lbl.set_needs_display(true)
      content.cache_display_in_rect(bounds, to_bitmap_image_rep=rep)
      assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))
    }
    None => ()
  }

  // Detach + re-attach + setFrame: + win.display_if_needed() preserves transform
  lbl.remove_from_superview()
  container.add_subview(lbl)
  lbl.set_frame(@CoreFoundation.CGRect::new(22.0, 60.0, 84.0, 40.0))
  lbl.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat))

  // Updating and clearing transform on guarded layer works cleanly
  let mat2 = vo_center_scale_translate(84.0, 40.0, 12.0, -4.0, 1.25, 1.25)
  assert_true(lbl.set_layer_affine_transform(mat2))
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat2))
  lbl.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(lbl_layer.affine_transform(), mat2))

  lbl.clear_layer_transform()
  assert_false(lbl.has_retained_layer_transform())
  assert_true(
    vo_affine_approx_eq(
      lbl_layer.affine_transform(),
      @CoreFoundation.CGAffineTransform::identity(),
    ),
  )

  // (b) Dynamic overlay view (wantsUpdateLayer == true) with pre-attach transform
  //     also survives NSWindowUpdateLayerTree during win.display_if_needed().
  let box_v = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0),
  )
  assert_true(box_v.set_layer_affine_transform(mat))
  container.add_subview(box_v)
  box_v.set_frame(@CoreFoundation.CGRect::new(20.0, 120.0, 80.0, 40.0))
  assert_true(box_v.set_layer_affine_transform(mat))
  let box_layer = box_v.layer().unwrap()
  box_v.set_needs_display(true)
  win.display_if_needed()
  assert_true(vo_affine_approx_eq(box_layer.affine_transform(), mat))
  box_v.clear_layer_transform()
  assert_true(
    vo_affine_approx_eq(
      box_layer.affine_transform(),
      @CoreFoundation.CGAffineTransform::identity(),
    ),
  )
}

///|
test "NSView transformed CALayer hitTest:, convert_layer_point_from_view, and scale:0 guard" {
  let win = vo_make_window(500.0, 360.0)
  defer win.close()
  let content = win.content_view().unwrap()
  let container = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
  )
  container.set_wants_layer(true)
  content.add_subview(container)

  let btn = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(20.0, 20.0, 80.0, 40.0),
  )
  container.add_subview(btn)
  let mat = vo_center_scale_translate(80.0, 40.0, 40.0, 0.0, 1.5, 1.5)
  assert_true(btn.set_layer_affine_transform(mat))
  win.layout_if_needed()

  // Untransformed frame: (20, 20, 80, 40) => x in [20, 100], y in [20, 60]
  // Visual layer frame:  (40, 10, 120, 60) => x in [40, 160], y in [10, 70]
  let vf = btn.layer().unwrap().frame()
  assert_true((vf.origin.x - 40.0).abs() < 1.0)
  assert_true((vf.size.width - 120.0).abs() < 1.0)

  let p_visual_only = @CoreFoundation.CGPoint::new(150.0, 40.0)
  let p_untransformed_only = @CoreFoundation.CGPoint::new(25.0, 40.0)

  // Direct hitTest:
  assert_true(vo_same_view(btn.hit_test(p_visual_only), btn))
  assert_true(btn.hit_test(p_untransformed_only) is None)

  // Full window contentView hitTest:
  let win_pt_visual = container.convert_point_to_view(p_visual_only)
  let win_pt_old = container.convert_point_to_view(p_untransformed_only)
  let q_visual = match content.superview() {
    Some(sv) => sv.convert_point_from_view(win_pt_visual)
    None => win_pt_visual
  }
  let q_old = match content.superview() {
    Some(sv) => sv.convert_point_from_view(win_pt_old)
    None => win_pt_old
  }
  assert_true(vo_same_view(content.hit_test(q_visual), btn))
  assert_false(vo_same_view(content.hit_test(q_old), btn))

  // convert_layer_point_from_view honors CALayer.transform both from superview and window
  let local_from_sup = btn.convert_layer_point_from_view(
    p_visual_only,
    view=container,
  )
  assert_true(local_from_sup.x > 70.0 && local_from_sup.x < 76.0)
  assert_true((local_from_sup.y - 20.0).abs() < 1.0)

  let local_from_win = btn.convert_layer_point_from_view(win_pt_visual)
  assert_true((local_from_win.x - local_from_sup.x).abs() < 1.0)
  assert_true((local_from_win.y - local_from_sup.y).abs() < 1.0)

  // Transformed parent with child static_text label hits descendant at visual location
  let btn_label = @AppKit.NSView::static_text()
  btn_label.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 80.0, 40.0))
  btn.add_subview(btn_label)
  assert_true(vo_same_view(btn.hit_test(p_visual_only), btn_label))
  assert_true(btn.hit_test(p_untransformed_only) is None)
  btn_label.remove_from_superview()

  // Transformed static_text view hitTest:
  let lbl = @AppKit.NSView::static_text()
  lbl.set_frame(@CoreFoundation.CGRect::new(20.0, 120.0, 80.0, 40.0))
  container.add_subview(lbl)
  assert_true(lbl.set_layer_affine_transform(mat))
  assert_true(
    vo_same_view(lbl.hit_test(@CoreFoundation.CGPoint::new(150.0, 140.0)), lbl),
  )
  assert_true(lbl.hit_test(@CoreFoundation.CGPoint::new(25.0, 140.0)) is None)

  // Singular / collapsed-axis transform (scaleX == 0 or scaleY == 0):
  // accepted as finite transform, but hitTest: MUST safely return None everywhere.
  let zero_x = vo_center_scale_translate(80.0, 40.0, 0.0, 0.0, 0.0, 1.0)
  assert_true(btn.set_layer_affine_transform(zero_x))
  assert_true(btn.hit_test(@CoreFoundation.CGPoint::new(60.0, 40.0)) is None)
  assert_true(btn.hit_test(@CoreFoundation.CGPoint::new(0.0, 0.0)) is None)

  // Standalone (superview without layer) fallback hitTest:
  let plain_parent = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 200.0),
  )
  let plain_child = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(20.0, 20.0, 80.0, 40.0),
  )
  plain_parent.add_subview(plain_child)
  assert_true(plain_child.set_layer_affine_transform(mat))
  assert_true(vo_same_view(plain_child.hit_test(p_visual_only), plain_child))
  assert_true(plain_child.hit_test(p_untransformed_only) is None)
}

///|
test "NSView 4-mode PointerEvents (Auto, None_, BoxNone, BoxOnly) and passthrough compatibility" {
  ignore(@AppKit.ns_app())
  assert_eq(@AppKit.PointerEvents::Auto.to_code(), 0)
  assert_eq(@AppKit.PointerEvents::None_.to_code(), 1)
  assert_eq(@AppKit.PointerEvents::BoxNone.to_code(), 2)
  assert_eq(@AppKit.PointerEvents::BoxOnly.to_code(), 3)
  assert_eq(@AppKit.PointerEvents::from_code(2), @AppKit.PointerEvents::BoxNone)
  assert_eq(@AppKit.PointerEvents::BoxOnly.to_string(), "BoxOnly")

  let stage = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
  )
  let root = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
  )
  let below = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
  )
  let box_view = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 120.0),
  )
  let child = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(10.0, 10.0, 40.0, 40.0),
  )
  stage.add_subview(root)
  root.add_subview(below)
  root.add_subview(box_view)
  box_view.add_subview(child)

  let p_child = @CoreFoundation.CGPoint::new(25.0, 25.0)
  let p_box_only = @CoreFoundation.CGPoint::new(90.0, 90.0)

  // Auto: child hits child, box area hits box
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::Auto)
  assert_true(vo_same_view(root.hit_test(p_child), child))
  assert_true(vo_same_view(root.hit_test(p_box_only), box_view))

  // None_: neither box nor child can be hit (falls through to below)
  assert_true(box_view.set_pointer_events(@AppKit.PointerEvents::None_))
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::None_)
  assert_true(vo_same_view(root.hit_test(p_child), below))
  assert_true(vo_same_view(root.hit_test(p_box_only), below))

  // BoxNone: child IS hit, box's own empty area passes through to below
  assert_true(box_view.set_pointer_events(@AppKit.PointerEvents::BoxNone))
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::BoxNone)
  assert_true(vo_same_view(root.hit_test(p_child), child))
  assert_true(vo_same_view(root.hit_test(p_box_only), below))

  // BoxOnly: box captures both areas and skips child
  assert_true(box_view.set_pointer_events(@AppKit.PointerEvents::BoxOnly))
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::BoxOnly)
  assert_true(vo_same_view(root.hit_test(p_child), box_view))
  assert_true(vo_same_view(root.hit_test(p_box_only), box_view))

  // Backwards-compatible set_hit_test_passthrough maps to None_ / Auto
  assert_true(box_view.set_hit_test_passthrough(true))
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::None_)
  assert_true(vo_same_view(root.hit_test(p_child), below))
  assert_true(box_view.set_hit_test_passthrough(false))
  assert_eq(box_view.pointer_events(), @AppKit.PointerEvents::Auto)
  assert_true(vo_same_view(root.hit_test(p_child), child))

  // Composes cleanly with retained layer transform on the same view
  let tx : @CoreFoundation.CGAffineTransform = {
    a: 1.0,
    b: 0.0,
    c: 0.0,
    d: 1.0,
    tx: 50.0,
    ty: 0.0,
  }
  assert_true(box_view.set_layer_affine_transform(tx))
  assert_true(box_view.set_pointer_events(@AppKit.PointerEvents::BoxNone))
  // Child at local (10..50, 10..50) shifted by +50 => visual (60..100, 10..50)
  assert_true(
    vo_same_view(root.hit_test(@CoreFoundation.CGPoint::new(75.0, 25.0)), child),
  )
  // Box empty area shifted to (140, 90) => BoxNone passes through to below
  assert_true(
    vo_same_view(
      root.hit_test(@CoreFoundation.CGPoint::new(140.0, 90.0)),
      below,
    ),
  )
}

///|
test "NSView::set_cursor registers cursor via resetCursorRects and survives window cursor reset" {
  let win = vo_make_window(320.0, 200.0)
  defer win.close()
  let content = win.content_view().unwrap()

  // Spy subclass records addCursorRect:cursor: and discardCursorRects calls
  // to verify set_cursor registers exclusively inside -resetCursorRects.
  let added : Array[(@CoreFoundation.CGRect, @AppKit.NSCursor)] = []
  let discards = Ref(0)
  let spy_decl = @Objc2Runtime.ClassDecl::deriving(
      "Obc2TestCursorSpyView_\{@Objc2Runtime.image_id()}",
      @AppKit.NSView::static_class(),
    ).with_const_bool("isFlipped", true)
    |> @AppKit.NSView::on_add_cursor_rect(fn(_me, rect, cur) {
      added.push((rect, cur))
    })
    |> @AppKit.NSView::on_discard_cursor_rects(fn(_me) { discards.val += 1 })
  let view = @AppKit.NSView::from_object(spy_decl.instance().unwrap())
  view.set_frame(@CoreFoundation.CGRect::new(10.0, 10.0, 120.0, 40.0))
  content.add_subview(view)
  assert_true(view.cursor() is None)

  // set_cursor stores the cursor and invalidates; it must NOT add a cursor rect
  // outside -resetCursorRects.
  view.set_cursor(@AppKit.NSCursor::pointing_hand())
  assert_eq(added.length(), 0)
  match view.cursor() {
    Some(c) => assert_true(c == @AppKit.NSCursor::pointing_hand())
    None => fail("expected stored cursor")
  }

  // AppKit's window resetCursorRects pass triggers our overlay -resetCursorRects.
  win.reset_cursor_rects()
  assert_true(discards.val >= 1)
  assert_eq(added.length(), 1)
  assert_eq(added[0].0, view.bounds())
  assert_true(added[0].1 == @AppKit.NSCursor::pointing_hand())

  // Updating style + resizing + resetting cursor rects registers updated rect & cursor.
  view.set_cursor_style(@AppKit.CursorStyle::IBeam)
  match view.cursor() {
    Some(c) => assert_true(c == @AppKit.NSCursor::ibeam())
    None => fail("expected updated ibeam cursor")
  }
  view.set_frame(@CoreFoundation.CGRect::new(10.0, 10.0, 180.0, 50.0))
  win.reset_cursor_rects()
  assert_eq(added.length(), 2)
  assert_eq(added[1].0, view.bounds())
  assert_true(added[1].1 == @AppKit.NSCursor::ibeam())

  // Static text view also stores & clears cursor cleanly across resetCursorRects.
  let lbl = @AppKit.NSView::static_text()
  lbl.set_frame(@CoreFoundation.CGRect::new(10.0, 60.0, 120.0, 30.0))
  content.add_subview(lbl)
  lbl.set_cursor_style(@AppKit.CursorStyle::PointingHand)
  match lbl.cursor() {
    Some(c) => assert_true(c == @AppKit.NSCursor::pointing_hand())
    None => fail("expected static_text cursor")
  }
  win.reset_cursor_rects()
  // Window resetCursorRects also re-invokes view's resetCursorRects while cursor is set.
  assert_eq(added.length(), 3)
  lbl.clear_cursor()
  assert_true(lbl.cursor() is None)

  // Clearing cursor stops adding cursor rects on subsequent window resets.
  view.clear_cursor()
  assert_true(view.cursor() is None)
  win.reset_cursor_rects()
  assert_eq(added.length(), 3)
}

///|
test "NSView acceptsFirstMouse: propagates up superview chain from static_text and containers" {
  ignore(@AppKit.ns_app())
  assert_eq(@AppKit.FirstMouseBehavior::PropagateToSuperview.to_code(), 3)
  assert_eq(
    @AppKit.FirstMouseBehavior::from_code(1),
    @AppKit.FirstMouseBehavior::Accept,
  )
  assert_eq(
    @AppKit.FirstMouseBehavior::PropagateToSuperview.to_string(),
    "PropagateToSuperview",
  )

  let outer = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 60.0),
  )
  let middle = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 60.0),
  )
  let label = @AppKit.NSView::static_text()
  label.set_frame(@CoreFoundation.CGRect::new(8.0, 8.0, 100.0, 24.0))

  // Detached static_text defaults to PropagateToSuperview -> false when detached
  assert_eq(
    label.first_mouse_behavior(),
    @AppKit.FirstMouseBehavior::PropagateToSuperview,
  )
  assert_false(label.accepts_first_mouse())

  assert_true(
    middle.set_first_mouse_behavior(
      @AppKit.FirstMouseBehavior::PropagateToSuperview,
    ),
  )
  outer.add_subview(middle)
  middle.add_subview(label)

  // Outer inherits default NSView (false) -> propagation answers false
  assert_false(label.accepts_first_mouse())
  assert_false(middle.accepts_first_mouse())

  // Interactive outer accepts first mouse -> child container and label both answer true
  assert_true(
    outer.set_first_mouse_behavior(@AppKit.FirstMouseBehavior::Accept),
  )
  assert_true(outer.accepts_first_mouse())
  assert_true(middle.accepts_first_mouse())
  assert_true(label.accepts_first_mouse())

  // Disabled outer rejects -> child container and label answer false
  assert_true(
    outer.set_first_mouse_behavior(@AppKit.FirstMouseBehavior::Reject),
  )
  assert_false(outer.accepts_first_mouse())
  assert_false(middle.accepts_first_mouse())
  assert_false(label.accepts_first_mouse())

  // Explicit child override wins over ancestor
  assert_true(
    label.set_first_mouse_behavior(@AppKit.FirstMouseBehavior::Accept),
  )
  assert_true(label.accepts_first_mouse())
}

///|
test "NSTextField immediate on_become_first_responder, field-editor blur, focus ring mask, and KVO safety" {
  let win = vo_make_window(420.0, 260.0)
  defer win.close()
  let content = win.content_view().unwrap()

  let tf1 = @AppKit.NSTextField::text_field_with_string("initial")
  tf1
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(10.0, 10.0, 180.0, 28.0))
  let tf2 = @AppKit.NSSecureTextField::new().as_nstextfield()
  tf2
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(10.0, 50.0, 180.0, 28.0))
  content.add_subview(tf1.as_nsview())
  content.add_subview(tf2.as_nsview())

  let tf1_focus_hits = Ref(0)
  let tf2_focus_hits = Ref(0)
  let sub1 = tf1.on_become_first_responder(fn(_) { tf1_focus_hits.val += 1 })
  let sub2 = tf2.on_become_first_responder(fn(_) { tf2_focus_hits.val += 1 })
  assert_true(sub1.is_active())
  assert_true(sub2.is_active())

  // Focusing tf1 fires immediately BEFORE any editing notification or keystroke
  assert_true(win.make_first_responder(Some(tf1.as_nsresponder())))
  assert_eq(tf1_focus_hits.val, 1)
  assert_true(tf1.is_first_responder_or_field_editor())
  assert_false(tf2.is_first_responder_or_field_editor())
  // Blurring unrelated tf2 does not disturb tf1
  assert_false(tf2.resign_if_focused())
  assert_true(tf1.is_first_responder_or_field_editor())
  // Field-editor-safe blur resigns tf1 cleanly
  assert_true(tf1.resign_if_focused())
  assert_false(tf1.is_first_responder_or_field_editor())

  // Works identically on NSSecureTextField and NSSearchField
  assert_true(win.make_first_responder(Some(tf2.as_nsresponder())))
  assert_eq(tf2_focus_hits.val, 1)
  assert_true(tf2.is_first_responder_or_field_editor())
  assert_true(tf2.resign_if_focused())
  assert_false(tf2.is_first_responder_or_field_editor())

  let sf = @AppKit.NSSearchField::new_with_overlay().as_nstextfield()
  sf
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(200.0, 10.0, 180.0, 28.0))
  content.add_subview(sf.as_nsview())
  let sf_focus_hits = Ref(0)
  let sub_sf = sf.on_become_first_responder(fn(_) { sf_focus_hits.val += 1 })
  assert_true(win.make_first_responder(Some(sf.as_nsresponder())))
  assert_eq(sf_focus_hits.val, 1)
  assert_true(sf.is_first_responder_or_field_editor())
  assert_true(sf.resign_if_focused())
  assert_false(sf.is_first_responder_or_field_editor())
  sub_sf.cancel()

  // Cancel stops future callbacks
  sub1.cancel()
  assert_false(sub1.is_active())
  assert_true(win.make_first_responder(Some(tf1.as_nsresponder())))
  assert_eq(tf1_focus_hits.val, 1)
  ignore(tf1.resign_if_focused())
  sub2.cancel()

  // Custom interactive view: acceptsFirstResponder, needsPanelToBecomeKey,
  // rounded focusRingMaskBounds, become/resign callbacks, and KVO coexistence
  let interactive = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(10.0, 100.0, 140.0, 36.0),
  )
  content.add_subview(interactive)
  assert_false(interactive.as_nsresponder().accepts_first_responder())
  assert_true(interactive.set_accepts_first_responder(Some(true)))
  assert_true(interactive.as_nsresponder().accepts_first_responder())
  assert_true(interactive.set_needs_panel_to_become_key(Some(false)))
  assert_false(interactive.needs_panel_to_become_key())
  assert_true(interactive.set_focus_ring_corner_radius(Some(8.0)))
  assert_eq(interactive.focus_ring_mask_bounds(), interactive.bounds())
  match @CoreGraphics.cg_bitmap_context_rgba8(160, 48) {
    Some(cg_ctx) =>
      cg_ctx.with_raw(fn(raw) {
        @AppKit.NSGraphicsContext::with_cg_context(raw, flipped=true, fn() {
          interactive.draw_focus_ring_mask()
        })
      })
    None => ()
  }

  let got_become = Ref(0)
  let got_resign = Ref(0)
  let b_sub = interactive.on_become_first_responder(fn(_) {
    got_become.val += 1
  })
  let r_sub = interactive.on_resign_first_responder(fn(_) {
    got_resign.val += 1
  })
  assert_true(win.make_first_responder(Some(interactive.as_nsresponder())))
  assert_eq(got_become.val, 1)
  assert_true(interactive.is_first_responder_or_field_editor())
  assert_true(interactive.resign_if_focused())
  assert_eq(got_resign.val, 1)
  assert_false(interactive.is_first_responder_or_field_editor())

  // Attach KVO AFTER overlay installation and exercise super-dispatching methods
  // to guarantee zero infinite recursion under NSKVONotifying_*.
  let kvo_sub = interactive.on_effective_appearance_change(fn(_, _) { () })
  interactive.set_frame(@CoreFoundation.CGRect::new(12.0, 102.0, 144.0, 38.0))
  ignore(interactive.hit_test(@CoreFoundation.CGPoint::new(20.0, 110.0)))
  assert_true(interactive.as_nsresponder().accepts_first_responder())
  assert_eq(interactive.focus_ring_mask_bounds(), interactive.bounds())
  win.reset_cursor_rects()
  kvo_sub.cancel()
  b_sub.cancel()
  r_sub.cancel()

  // Restoring None reverts to superclass defaults
  assert_true(interactive.set_accepts_first_responder(None))
  assert_false(interactive.as_nsresponder().accepts_first_responder())
  assert_true(interactive.set_focus_ring_corner_radius(None))
}

///|
test "NSWindow::on_did_change_backing_properties and NSView::on_mouse_tracking selective flags & occlusion" {
  let win = vo_make_window(320.0, 200.0)
  defer win.close()
  let content = win.content_view().unwrap()

  // (a) Backing properties notification helper
  let bp_hits = Ref(0)
  let bp_sub = win.on_did_change_backing_properties(fn(_) { bp_hits.val += 1 })
  assert_true(bp_sub.is_active())
  let note_name = @AppKit.ns_window_did_change_backing_properties_notification().unwrap_or(
    "NSWindowDidChangeBackingPropertiesNotification",
  )
  @Foundation.NSNotificationCenter::default_center().post_notification_name(
    note_name,
    object=win.as_nsobject(),
  )
  assert_eq(bp_hits.val, 1)
  bp_sub.cancel()
  @Foundation.NSNotificationCenter::default_center().post_notification_name(
    note_name,
    object=win.as_nsobject(),
  )
  assert_eq(bp_hits.val, 1)

  // (b) on_mouse_tracking omits NSTrackingMouseMoved when on_moved is None
  let hover_only = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0),
  )
  content.add_subview(hover_only)
  let h_sub = hover_only.on_mouse_tracking(
    on_entered=fn(_) { () },
    on_exited=fn(_) { () },
    occlusion_guard=true,
  )
  let h_area = hover_only.tracking_areas().object_at_index(0UL).unwrap()
  let h_opts = h_area.options()
  assert_true(
    (h_opts & @AppKit.NSTrackingAreaOptions::mouse_entered_and_exited()) !=
    @Objc2Runtime.Bitflags::empty(),
  )
  assert_eq(
    h_opts & @AppKit.NSTrackingAreaOptions::mouse_moved(),
    @Objc2Runtime.Bitflags::empty(),
  )
  assert_eq(
    h_opts & @AppKit.NSTrackingAreaOptions::cursor_update(),
    @Objc2Runtime.Bitflags::empty(),
  )
  h_sub.cancel()

  let move_only = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0),
  )
  content.add_subview(move_only)
  let m_sub = move_only.on_mouse_tracking(on_moved=fn(_) { () })
  let m_area = move_only.tracking_areas().object_at_index(0UL).unwrap()
  let m_opts = m_area.options()
  assert_true(
    (m_opts & @AppKit.NSTrackingAreaOptions::mouse_moved()) !=
    @Objc2Runtime.Bitflags::empty(),
  )
  assert_eq(
    m_opts & @AppKit.NSTrackingAreaOptions::mouse_entered_and_exited(),
    @Objc2Runtime.Bitflags::empty(),
  )
  m_sub.cancel()

  // (c) Window-level hitTest: occlusion guard (is_hit_at_window_point)
  let bottom = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0),
  )
  let top = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 50.0, 100.0),
  )
  content.add_subview(bottom)
  content.add_subview(top)

  let pt_occluded = content.convert_point_to_view(
    @CoreFoundation.CGPoint::new(25.0, 50.0),
  )
  let pt_exposed = content.convert_point_to_view(
    @CoreFoundation.CGPoint::new(75.0, 50.0),
  )
  assert_false(bottom.is_hit_at_window_point(pt_occluded))
  assert_true(bottom.is_hit_at_window_point(pt_exposed))
  assert_true(top.is_hit_at_window_point(pt_occluded))

  // Making top pointer-events: none exposes bottom at pt_occluded
  assert_true(top.set_pointer_events(@AppKit.PointerEvents::None_))
  assert_true(bottom.is_hit_at_window_point(pt_occluded))

  // End-to-end occlusion_guard=true suppresses mouseEntered: when occluded and
  // delivers it when unoccluded.
  assert_true(top.set_pointer_events(@AppKit.PointerEvents::Auto))
  let guarded_enters = Ref(0)
  let g_sub = bottom.on_mouse_tracking(
    on_entered=fn(_) { guarded_enters.val += 1 },
    occlusion_guard=true,
  )
  let g_area = bottom.tracking_areas().object_at_index(0UL).unwrap()
  let g_owner = g_area.owner().unwrap()
  let ev_occ = @AppKit.NSEvent::mouse_event_with_type(
    @AppKit.NSEventType::mouse_moved(),
    location=pt_occluded,
    modifier_flags=@Objc2Runtime.Bitflags::empty(),
    timestamp=0.0,
    window_number=win.window_number(),
    context=None,
    event_number=0L,
    click_count=0L,
    pressure=0.0,
  ).unwrap()
  let ev_exp = @AppKit.NSEvent::mouse_event_with_type(
    @AppKit.NSEventType::mouse_moved(),
    location=pt_exposed,
    modifier_flags=@Objc2Runtime.Bitflags::empty(),
    timestamp=0.0,
    window_number=win.window_number(),
    context=None,
    event_number=0L,
    click_count=0L,
    pressure=0.0,
  ).unwrap()
  let sel_entered = @Objc2Runtime.sel_register(b"mouseEntered:")
  @Objc2Runtime.msg_send_void_id(
    g_owner.as_object(),
    sel_entered,
    ev_occ.as_object(),
  )
  assert_eq(guarded_enters.val, 0)
  @Objc2Runtime.msg_send_void_id(
    g_owner.as_object(),
    sel_entered,
    ev_exp.as_object(),
  )
  assert_eq(guarded_enters.val, 1)
  g_sub.cancel()
}

///|
test "NSView::set_can_become_key_view overrides canBecomeKeyView and NSWindow key-view loop" {
  let win = vo_make_window(420.0, 260.0)
  defer win.close()
  let content = win.content_view().unwrap()

  let tf1 = @AppKit.NSTextField::text_field_with_string("one")
  tf1
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(10.0, 10.0, 140.0, 24.0))
  let custom = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(10.0, 44.0, 140.0, 32.0),
  )
  let tf2 = @AppKit.NSTextField::text_field_with_string("two")
  tf2
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(10.0, 86.0, 140.0, 24.0))
  let tf3 = @AppKit.NSTextField::text_field_with_string("three")
  tf3
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(10.0, 120.0, 140.0, 24.0))
  let label = @AppKit.NSView::static_text()
  label.set_frame(@CoreFoundation.CGRect::new(10.0, 154.0, 140.0, 20.0))

  content.add_subview(tf1.as_nsview())
  content.add_subview(custom)
  content.add_subview(tf2.as_nsview())
  content.add_subview(tf3.as_nsview())
  content.add_subview(label)

  // Explicit key-view loop: tf1 -> custom -> tf2 -> tf3 -> tf1
  tf1.as_nsview().set_next_key_view(Some(custom))
  custom.set_next_key_view(Some(tf2.as_nsview()))
  tf2.as_nsview().set_next_key_view(Some(tf3.as_nsview()))
  tf3.as_nsview().set_next_key_view(Some(tf1.as_nsview()))

  // Defaults: custom NSView cannot become key view, NSTextField can.
  assert_false(custom.can_become_key_view())
  assert_true(tf1.as_nsview().can_become_key_view())
  assert_true(tf2.as_nsview().can_become_key_view())
  assert_true(tf3.as_nsview().can_become_key_view())
  assert_true(
    vo_same_view(tf1.as_nsview().next_valid_key_view(), tf2.as_nsview()),
  )

  // (a) Some(true) makes custom NSView join NSWindow's key-view loop.
  assert_true(custom.set_accepts_first_responder(Some(true)))
  assert_true(custom.set_can_become_key_view(Some(true)))
  assert_true(custom.can_become_key_view())
  assert_true(vo_same_view(tf1.as_nsview().next_valid_key_view(), custom))
  assert_true(vo_same_view(custom.next_valid_key_view(), tf2.as_nsview()))

  // Hidden view / hidden ancestor must still be excluded from canBecomeKeyView.
  custom.set_hidden(true)
  assert_false(custom.can_become_key_view())
  assert_true(
    vo_same_view(tf1.as_nsview().next_valid_key_view(), tf2.as_nsview()),
  )
  custom.set_hidden(false)
  assert_true(custom.can_become_key_view())
  assert_true(vo_same_view(tf1.as_nsview().next_valid_key_view(), custom))

  let hidden_box = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(200.0, 10.0, 140.0, 40.0),
  )
  let nested = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 32.0),
  )
  hidden_box.add_subview(nested)
  content.add_subview(hidden_box)
  assert_true(nested.set_can_become_key_view(Some(true)))
  assert_true(nested.can_become_key_view())
  hidden_box.set_hidden(true)
  assert_false(nested.can_become_key_view())
  hidden_box.set_hidden(false)
  assert_true(nested.can_become_key_view())

  // (b) Some(false) excludes a native control from next_valid_key_view().
  assert_true(tf2.as_nsview().set_can_become_key_view(Some(false)))
  assert_false(tf2.as_nsview().can_become_key_view())
  assert_true(vo_same_view(custom.next_valid_key_view(), tf3.as_nsview()))

  // (c) None restores default superclass inheritance cleanly.
  assert_true(tf2.as_nsview().set_can_become_key_view(None))
  assert_true(tf2.as_nsview().can_become_key_view())
  assert_true(vo_same_view(custom.next_valid_key_view(), tf2.as_nsview()))

  // KVO coexistence on overlaid view exercising canBecomeKeyView super dispatch.
  let kvo_sub = custom.on_effective_appearance_change(fn(_, _) { () })
  assert_true(custom.can_become_key_view())
  assert_true(custom.set_accepts_first_responder(None))
  assert_true(custom.set_can_become_key_view(None))
  assert_false(custom.can_become_key_view())
  assert_true(
    vo_same_view(tf1.as_nsview().next_valid_key_view(), tf2.as_nsview()),
  )
  kvo_sub.cancel()

  // Static text view also honors set_can_become_key_view overrides.
  assert_false(label.can_become_key_view())
  assert_true(label.set_can_become_key_view(Some(true)))
  assert_true(label.can_become_key_view())
  assert_true(label.set_can_become_key_view(Some(false)))
  assert_false(label.can_become_key_view())
  assert_true(label.set_can_become_key_view(None))
  assert_false(label.can_become_key_view())
}

///|
test "NSView::on_mouse_tracking shares one ObjC owner class and cleans up on cancel and dealloc" {
  let win = vo_make_window(320.0, 200.0)
  defer win.close()
  let content = win.content_view().unwrap()

  let v1 = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0),
  )
  let v2 = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(100.0, 0.0, 100.0, 100.0),
  )
  let v3 = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(200.0, 0.0, 100.0, 100.0),
  )
  content.add_subview(v1)
  content.add_subview(v2)
  content.add_subview(v3)

  let v1_moved = Ref(0)
  let v1_entered = Ref(0)
  let v2_exited = Ref(0)
  let v2_cursor = Ref(0)
  let v3_entered = Ref(0)

  let s1 = v1.on_mouse_tracking(on_moved=fn(_) { v1_moved.val += 1 }, on_entered=fn(
    _,
  ) {
    v1_entered.val += 1
  })
  let s2 = v2.on_mouse_tracking(on_exited=fn(_) { v2_exited.val += 1 }, on_cursor_update=fn(
    _,
  ) {
    v2_cursor.val += 1
  })
  let s3 = v3.on_mouse_tracking(on_entered=fn(_) { v3_entered.val += 1 })

  let owner1 = v1
    .tracking_areas()
    .object_at_index(0UL)
    .unwrap()
    .owner()
    .unwrap()
  let owner2 = v2
    .tracking_areas()
    .object_at_index(0UL)
    .unwrap()
    .owner()
    .unwrap()
  let owner3 = v3
    .tracking_areas()
    .object_at_index(0UL)
    .unwrap()
    .owner()
    .unwrap()

  // All tracking owners share the exact same ObjC class (zero per-view class bloat).
  let cls1 = @Objc2Runtime.object_class(owner1.as_object()).unwrap()
  let cls2 = @Objc2Runtime.object_class(owner2.as_object()).unwrap()
  let cls3 = @Objc2Runtime.object_class(owner3.as_object()).unwrap()
  assert_true(cls1 == cls2)
  assert_true(cls2 == cls3)
  assert_eq(cls1.name_str(), cls2.name_str())
  assert_eq(cls2.name_str(), cls3.name_str())
  assert_true(cls1.name_str().has_prefix("Obc2TrackingOwner_"))

  // Per-instance respondsToSelector: still reflects each owner's exact callback subset.
  let sel_moved = @Objc2Runtime.sel_register(b"mouseMoved:")
  let sel_entered = @Objc2Runtime.sel_register(b"mouseEntered:")
  let sel_exited = @Objc2Runtime.sel_register(b"mouseExited:")
  let sel_cursor = @Objc2Runtime.sel_register(b"cursorUpdate:")
  let sel_desc = @Objc2Runtime.sel_register(b"description")
  let sel_unknown = @Objc2Runtime.sel_register(b"obc2NonExistentTrackingSel:")

  assert_true(owner1.as_nsobject().responds_to_selector(sel_moved))
  assert_true(
    @Objc2Runtime.object_responds_to_selector(owner1.as_object(), sel_entered),
  )
  assert_false(owner1.as_nsobject().responds_to_selector(sel_exited))
  assert_false(owner1.as_nsobject().responds_to_selector(sel_cursor))
  assert_true(owner1.as_nsobject().responds_to_selector(sel_desc))
  assert_false(owner1.as_nsobject().responds_to_selector(sel_unknown))

  assert_false(owner2.as_nsobject().responds_to_selector(sel_moved))
  assert_false(owner2.as_nsobject().responds_to_selector(sel_entered))
  assert_true(owner2.as_nsobject().responds_to_selector(sel_exited))
  assert_true(owner2.as_nsobject().responds_to_selector(sel_cursor))

  assert_true(owner3.as_nsobject().responds_to_selector(sel_entered))
  assert_false(owner3.as_nsobject().responds_to_selector(sel_moved))

  // Synthetic event dispatch routes independently to each owner's callbacks.
  let ev = @AppKit.NSEvent::mouse_event_with_type(
    @AppKit.NSEventType::mouse_moved(),
    location=@CoreFoundation.CGPoint::new(10.0, 10.0),
    modifier_flags=@Objc2Runtime.Bitflags::empty(),
    timestamp=0.0,
    window_number=win.window_number(),
    context=None,
    event_number=0L,
    click_count=0L,
    pressure=0.0,
  ).unwrap()
  @Objc2Runtime.msg_send_void_id(owner1.as_object(), sel_moved, ev.as_object())
  @Objc2Runtime.msg_send_void_id(
    owner1.as_object(),
    sel_entered,
    ev.as_object(),
  )
  @Objc2Runtime.msg_send_void_id(owner2.as_object(), sel_exited, ev.as_object())
  @Objc2Runtime.msg_send_void_id(owner2.as_object(), sel_cursor, ev.as_object())
  @Objc2Runtime.msg_send_void_id(
    owner3.as_object(),
    sel_entered,
    ev.as_object(),
  )
  assert_eq(v1_moved.val, 1)
  assert_eq(v1_entered.val, 1)
  assert_eq(v2_exited.val, 1)
  assert_eq(v2_cursor.val, 1)
  assert_eq(v3_entered.val, 1)

  // Canceling s1 deactivates owner1 without disturbing owner2 / owner3.
  s1.cancel()
  assert_false(s1.is_active())
  assert_eq(v1.tracking_areas().count(), 0UL)
  assert_false(owner1.as_nsobject().responds_to_selector(sel_moved))
  @Objc2Runtime.msg_send_void_id(owner1.as_object(), sel_moved, ev.as_object())
  assert_eq(v1_moved.val, 1)
  s1.cancel()

  @Objc2Runtime.msg_send_void_id(owner2.as_object(), sel_exited, ev.as_object())
  assert_eq(v2_exited.val, 2)
  s2.cancel()
  s3.cancel()

  // Explicit cancel() immediately releases owner + captured closure state.
  let cancel_owner_weak : Ref[@Objc2Runtime.WeakRef[@Objc2Runtime.Object]?] = {
    val: None,
  }
  let cancel_sentinel_weak : Ref[@Objc2Runtime.WeakRef[@Foundation.NSObject]?] = {
    val: None,
  }
  let v_cancel = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 50.0, 50.0),
  )
  let kept_cancelled_sub : Ref[@Objc2Runtime.Subscription?] = { val: None, }
  @Objc2Runtime.autoreleasepool(() => {
    let sentinel = @Foundation.NSObject::new()
    cancel_sentinel_weak.val = Some(@Objc2Runtime.WeakRef::new(sentinel))
    let sub = v_cancel.on_mouse_tracking(on_entered=fn(_) {
      @Objc2Runtime.keep_alive(sentinel)
    })
    let ow = v_cancel
      .tracking_areas()
      .object_at_index(0UL)
      .unwrap()
      .owner()
      .unwrap()
    cancel_owner_weak.val = Some(@Objc2Runtime.WeakRef::new(ow.as_object()))
    sub.cancel()
    kept_cancelled_sub.val = Some(sub)
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_true(cancel_owner_weak.val.unwrap().get() is None)
  assert_true(cancel_sentinel_weak.val.unwrap().get() is None)
  assert_eq(v_cancel.tracking_areas().count(), 0UL)
  kept_cancelled_sub.val = None

  // Dropped Subscription (without cancel()) cleans up via on_dealloc without UAF or leak.
  let drop_owner_weak : Ref[@Objc2Runtime.WeakRef[@Objc2Runtime.Object]?] = {
    val: None,
  }
  let drop_sentinel_weak : Ref[@Objc2Runtime.WeakRef[@Foundation.NSObject]?] = {
    val: None,
  }
  let v_drop = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 50.0, 50.0),
  )
  @Objc2Runtime.autoreleasepool(() => {
    let sentinel = @Foundation.NSObject::new()
    drop_sentinel_weak.val = Some(@Objc2Runtime.WeakRef::new(sentinel))
    let sub = v_drop.on_mouse_tracking(on_entered=fn(_) {
      @Objc2Runtime.keep_alive(sentinel)
    })
    assert_eq(v_drop.tracking_areas().count(), 1UL)
    let ow = v_drop
      .tracking_areas()
      .object_at_index(0UL)
      .unwrap()
      .owner()
      .unwrap()
    drop_owner_weak.val = Some(@Objc2Runtime.WeakRef::new(ow.as_object()))
    // Keep `sub` alive through the assertions above, then intentionally drop
    // it without calling `sub.cancel()`.
    assert_true(sub.is_active())
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_true(drop_owner_weak.val.unwrap().get() is None)
  assert_true(drop_sentinel_weak.val.unwrap().get() is None)
  assert_eq(v_drop.tracking_areas().count(), 0UL)

  // High-churn mount/cancel/drop loop reuses the same class cleanly under ASan+TSan.
  let v_churn = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  let churn_hits = Ref(0)
  for i in 0..<128 {
    @Objc2Runtime.autoreleasepool(() => {
      let sub = if i % 2 == 0 {
        v_churn.on_mouse_tracking(on_entered=fn(_) { churn_hits.val += 1 })
      } else {
        v_churn.on_mouse_tracking(on_moved=fn(_) { churn_hits.val += 1 })
      }
      let ow = v_churn
        .tracking_areas()
        .object_at_index(0UL)
        .unwrap()
        .owner()
        .unwrap()
      let c = @Objc2Runtime.object_class(ow.as_object()).unwrap()
      assert_true(c == cls1)
      assert_true(sub.is_active())
      if i % 3 != 0 {
        sub.cancel()
      }
    })
    if i % 16 == 15 {
      @Objc2Runtime.drain_deferred_releases()
    }
  }
  @Objc2Runtime.drain_deferred_releases()
  assert_eq(v_churn.tracking_areas().count(), 0UL)
}

///|
test "Wave3E P1-3: Obc2AppKitContainerView::hitTest respects CALayer.zPosition order" {
  let win = vo_make_window(240.0, 200.0)
  defer win.close()
  let content = win.content_view().unwrap()
  let parent = @AppKit.NSView::flipped_container()
  parent.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 160.0))
  content.add_subview(parent)

  let first = @AppKit.NSView::flipped_container()
  first.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0))
  ignore(first.ensure_layer())
  let second = @AppKit.NSView::flipped_container()
  second.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0))
  ignore(second.ensure_layer())
  parent.add_subview(first)
  parent.add_subview(second)

  let pt = parent.convert_point_to_view(
    @CoreFoundation.CGPoint::new(50.0, 50.0),
  )
  // Default zPosition == 0.0: later subview (`second`) is in front.
  assert_true(second.is_hit_at_window_point(pt))
  assert_false(first.is_hit_at_window_point(pt))

  // Raising `first.layer.zPosition` above `second` puts `first` in front.
  first.layer().unwrap().set_z_position(10.0)
  assert_true(first.is_hit_at_window_point(pt))
  assert_false(second.is_hit_at_window_point(pt))

  // Equal non-zero zPosition falls back stably to subview order (`second`).
  second.layer().unwrap().set_z_position(10.0)
  assert_true(second.is_hit_at_window_point(pt))
  assert_false(first.is_hit_at_window_point(pt))
}

///|
test "Wave4B: apply_frames_batch updates origin-only and full frames across AppKit NSViews" {
  let c = @AppKit.NSView::flipped_container()
  defer @Objc2Runtime.keep_alive(c)
  c.set_frame(@CoreFoundation.CGRect::new(1.0, 2.0, 40.0, 20.0))
  let st = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(st)
  st.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 24.0))
  let plain = @AppKit.NSView::new()
  defer @Objc2Runtime.keep_alive(plain)
  plain.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 10.0))

  let ptrs : FixedArray[UInt64] = [
    c.as_object().raw_ptr().addr().reinterpret_as_uint64(),
    st.as_object().raw_ptr().addr().reinterpret_as_uint64(),
    plain.as_object().raw_ptr().addr().reinterpret_as_uint64(),
  ]
  let rects : FixedArray[Double] = [
    15.0, 25.0, 999.0, 999.0, // origin-only: must preserve (100, 24) on st, wait c is idx 0
     10.0, 20.0, 140.0, 32.0, // full frame on st
     5.0, 8.0, 64.0, 48.0, // full frame on plain
  ]
  let flags : FixedArray[Int32] = [0, 1, 1]
  @AppKit.apply_frames_batch(3, ptrs, rects, flags)

  let cf = c.frame()
  assert_eq(cf.origin.x, 15.0)
  assert_eq(cf.origin.y, 25.0)
  assert_eq(cf.size.width, 40.0)
  assert_eq(cf.size.height, 20.0)

  let sf = st.frame()
  assert_eq(sf.origin.x, 10.0)
  assert_eq(sf.origin.y, 20.0)
  assert_eq(sf.size.width, 140.0)
  assert_eq(sf.size.height, 32.0)

  let pf = plain.frame()
  assert_eq(pf.origin.x, 5.0)
  assert_eq(pf.origin.y, 8.0)
  assert_eq(pf.size.width, 64.0)
  assert_eq(pf.size.height, 48.0)

  // Origin-only on st & plain as well.
  let rects2 : FixedArray[Double] = [
    3.0, 4.0, 0.0, 0.0, 30.0, 40.0, 0.0, 0.0, 12.0, 14.0, 0.0, 0.0,
  ]
  let flags2 : FixedArray[Int32] = [0, 0, 0]
  @AppKit.apply_frames_batch(3, ptrs, rects2, flags2)
  assert_eq(st.frame().origin.x, 30.0)
  assert_eq(st.frame().origin.y, 40.0)
  assert_eq(st.frame().size.width, 140.0)
  assert_eq(plain.frame().origin.x, 12.0)
  assert_eq(plain.frame().size.width, 64.0)
}

///|
test "a field edited where a transform brought it draws its text" {
  let win = vo_make_window(300.0, 200.0)
  defer win.close()
  let clip = @AppKit.NSView::new()
  clip.set_wants_layer(true)
  clip.set_clips_to_bounds(true)
  clip.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 40.0))
  let strip = @AppKit.NSView::new()
  strip.set_wants_layer(true)
  strip.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 600.0, 40.0))
  let field = @AppKit.NSTextField::text_field_with_string("55")
  field
  .as_nsview()
  .set_frame(@CoreFoundation.CGRect::new(400.0, 5.0, 100.0, 28.0))
  win.content_view().unwrap().add_subview(clip)
  clip.add_subview(strip)
  strip.add_subview(field.as_nsview())
  assert_true(
    strip.set_layer_affine_transform({
      a: 1.0,
      b: 0.0,
      c: 0.0,
      d: 1.0,
      tx: -350.0,
      ty: 0.0,
    }),
  )
  let sub = field.on_become_first_responder(fn(_) {  })
  assert_true(win.make_first_responder(Some(field.as_nsresponder())))
  let editor = field.as_nscontrol().current_editor().unwrap()
  assert_true(editor.as_nsview().visible_rect().size.width > 0.0)
  sub.cancel()
}
