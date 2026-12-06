///|
/// Black-box UIKit tests (`objc2-ui-kit` port + ergonomic cover).
/// On iOS Simulator / Mac Catalyst (`is_uikit_available() == true`), exercises
/// live Objective-C round-trips for `UIDevice`, `UIColor`, `UIFont`, `UIImage`,
/// `UIView`, and `UILabel`. On plain macOS (`is_uikit_available() == false`),
/// verifies nil-safe stub behavior without linking `UIKit.framework`.
/// Does not call `UIApplicationMain`.
// port-status: accepted

///|
/// Minimal valid 1x1 transparent RGBA PNG (67 bytes).
let png_1x1 : Bytes = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82"

///|
test "UIRectEdge, UIAxis, NSTextAlignment, and UIImageResizingMode constants" {
  inspect(
    @UIKit.UI_RECT_EDGE_TOP |
    @UIKit.UI_RECT_EDGE_LEFT |
    @UIKit.UI_RECT_EDGE_BOTTOM |
    @UIKit.UI_RECT_EDGE_RIGHT,
    content="15",
  )
  inspect(@UIKit.UI_RECT_EDGE_ALL, content="15")
  inspect(@UIKit.UI_RECT_EDGE_NONE, content="0")
  inspect(@UIKit.UI_AXIS_HORIZONTAL | @UIKit.UI_AXIS_VERTICAL, content="3")
  inspect(@UIKit.UI_AXIS_BOTH, content="3")
  inspect(@UIKit.NS_TEXT_ALIGNMENT_CENTER, content="1")
  inspect(@UIKit.NS_TEXT_ALIGNMENT_RIGHT, content="2")
  inspect(@UIKit.UI_IMAGE_RESIZING_MODE_STRETCH, content="0")
  inspect(@UIKit.UI_IMAGE_RESIZING_MODE_TILE, content="1")
}

///|
test "UIDevice currentDevice" {
  if @UIKit.is_uikit_available() {
    let dev = @UIKit.UIDevice::current().unwrap()
    inspect(dev.system_name_string().is_empty(), content="false")
    inspect(dev.model_string().is_empty(), content="false")
  } else {
    inspect(@UIKit.UIDevice::current() == None, content="true")
  }
}

///|
test "UIColor constructors and alpha component" {
  if @UIKit.is_uikit_available() {
    let red = @UIKit.UIColor::red().unwrap()
    let blue = @UIKit.UIColor::blue().unwrap()
    inspect(red == red, content="true")
    inspect(red == blue, content="false")
    let custom = @UIKit.UIColor::rgba(0.25, 0.5, 0.75, 1.0).unwrap()
    let semi = custom.with_alpha(0.4).unwrap()
    inspect(custom == semi, content="false")
    inspect(@UIKit.UIColor::clear() != None, content="true")
  } else {
    inspect(@UIKit.UIColor::red() == None, content="true")
    inspect(@UIKit.UIColor::rgba(0.25, 0.5, 0.75, 1.0) == None, content="true")
  }
}

///|
test "UIFont system and boldSystem pointSize and fontName" {
  if @UIKit.is_uikit_available() {
    let sys = @UIKit.UIFont::system(15.0).unwrap()
    let bold = @UIKit.UIFont::bold_system(20.0).unwrap()
    inspect(sys.point_size_value(), content="15")
    inspect(bold.point_size_value(), content="20")
    inspect(sys.font_name_string().is_empty(), content="false")
    inspect(bold.font_name_string().is_empty(), content="false")
  } else {
    inspect(@UIKit.UIFont::system(15.0) == None, content="true")
  }
}

///|
test "UIImage PNG decode and size" {
  if @UIKit.is_uikit_available() {
    let img = @UIKit.UIImage::from_png_bytes(png_1x1).unwrap()
    let (w, h) = img.pixel_size()
    inspect(w, content="1")
    inspect(h, content="1")
  } else {
    inspect(@UIKit.UIImage::from_png_bytes(png_1x1) == None, content="true")
  }
}

///|
test "UIView frame, bounds, hierarchy, alpha, hidden, tag, and UILabel text" {
  if @UIKit.is_uikit_available() {
    let root = @UIKit.UIView::with_frame(10.0, 20.0, 240.0, 120.0).unwrap()
    let (fx, fy, fw, fh) = root.frame_rect()
    inspect((fx, fy, fw, fh) == (10.0, 20.0, 240.0, 120.0), content="true")
    let (bx, by, bw, bh) = root.bounds_rect()
    inspect((bx, by, bw, bh) == (0.0, 0.0, 240.0, 120.0), content="true")

    root.set_frame_rect(4.0, 8.0, 300.0, 160.0)
    inspect(root.frame_rect() == (4.0, 8.0, 300.0, 160.0), content="true")

    root.set_alpha_value(0.75)
    inspect(root.alpha_value(), content="0.75")
    inspect(root.is_hidden_flag(), content="false")
    root.set_hidden_flag(true)
    inspect(root.is_hidden_flag(), content="true")
    root.set_tag_value(42L)
    inspect(root.tag_value(), content="42")

    let resp : @UIKit.UIResponder? = @Objc2Runtime.cast(root)
    inspect(resp != None, content="true")

    let label = @UIKit.UILabel::with_text("Hello UIKit").unwrap()
    inspect(label.text_string().unwrap(), content="Hello UIKit")
    label.set_text_string("MoonBit iOS Simulator")
    inspect(label.text_string().unwrap(), content="MoonBit iOS Simulator")

    let label_as_view : @UIKit.UIView? = @Objc2Runtime.cast(label)
    let child_view = label_as_view.unwrap()
    inspect(root.subview_count(), content="0")
    root.add_child(child_view)
    inspect(root.subview_count(), content="1")
  } else {
    inspect(
      @UIKit.UIView::with_frame(10.0, 20.0, 240.0, 120.0) == None,
      content="true",
    )
    inspect(@UIKit.UILabel::with_text("Hello UIKit") == None, content="true")
  }
}

///|
test "OC-09: UIView::on_user_interface_style_change Subscription" {
  if @UIKit.is_uikit_available() {
    let view = @UIKit.UIView::with_frame(0.0, 0.0, 50.0, 50.0).unwrap()
    let sub = view.on_user_interface_style_change(fn(_v) { () })
    assert_true(sub.is_active())
    sub.cancel()
    sub.cancel()
    assert_false(sub.is_active())
  } else {
    let stub = @UIKit.UIView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let sub = stub.on_user_interface_style_change(fn(_v) { () })
    assert_false(sub.is_active())
    sub.cancel()
  }
}

///|
test "UIKit convenience wrappers: contentMode, clipsToBounds, accessibilityLabel, secureTextEntry, run_app" {
  // Typecheck reference for @UIKit.run_app without launching UIApplicationMain.
  let _run_app_fn : (Array[String]?, String?, String?) -> Int32 raise @Objc2Runtime.CocoaError = (
    _a,
    _p,
    _d,
  ) => @UIKit.run_app()
  if @UIKit.is_uikit_available() {
    let view = @UIKit.UIView::with_frame(0.0, 0.0, 80.0, 40.0).unwrap()
    view.set_content_mode(@UIKit.UIViewContentMode::scale_aspect_fit())
    assert_eq(view.content_mode(), @UIKit.UIViewContentMode::scale_aspect_fit())
    view.set_clips_to_bounds(true)
    assert_true(view.clips_to_bounds())
    view.set_accessibility_label(Some("HeroBanner"))
    assert_eq(view.accessibility_label_string(), Some("HeroBanner"))

    let tf = @UIKit.UITextField::new()
    tf.set_secure_text_entry(true)
    assert_true(tf.is_secure_text_entry())

    let tv = @UIKit.UITextView::new()
    tv.set_secure_text_entry(true)
    assert_true(tv.is_secure_text_entry())
  } else {
    let stub = @UIKit.UIView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    stub.set_content_mode(@UIKit.UIViewContentMode::scale_aspect_fit())
    stub.set_clips_to_bounds(true)
    stub.set_accessibility_label(Some("Stub"))
    let tf_stub = @UIKit.UITextField::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    tf_stub.set_secure_text_entry(true)
    assert_false(tf_stub.is_secure_text_entry())
    let tv_stub = @UIKit.UITextView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    tv_stub.set_secure_text_entry(true)
    assert_false(tv_stub.is_secure_text_entry())
  }
}

///|
test "UIPasteboard, clipboard helpers, UIButton::on_click, UITextField::on_text_changed" {
  if @UIKit.is_uikit_available() {
    if !(@Objc2Runtime.target_os() is @Objc2Runtime.TvOS) {
      let pb = @UIKit.UIPasteboard::pasteboard_with_unique_name()
      pb.set_text("uikit-clip")
      assert_true(pb.has_text())
      assert_eq(pb.text(), Some("uikit-clip"))
      ignore(@UIKit.has_clipboard_text())
      ignore(@UIKit.clipboard_text())
    }

    let btn = @UIKit.UIButton::new()
    let bsub = btn.on_click(fn(_b) { () })
    assert_true(bsub.is_active())
    bsub.cancel()
    assert_false(bsub.is_active())

    let tf = @UIKit.UITextField::new()
    let tsub = tf.on_text_changed(fn(_f, _s) { () })
    assert_true(tsub.is_active())
    tsub.cancel()
    assert_false(tsub.is_active())
  } else {
    let pb_stub = @UIKit.UIPasteboard::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    assert_false(pb_stub.has_text())
    assert_eq(pb_stub.text(), None)
    pb_stub.set_text("noop")
    assert_eq(@UIKit.clipboard_text(), None)
    assert_false(@UIKit.has_clipboard_text())
    @UIKit.set_clipboard_text("noop")

    let btn_stub = @UIKit.UIButton::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let bsub = btn_stub.on_click(fn(_b) { () })
    assert_false(bsub.is_active())
    bsub.cancel()

    let tf_stub = @UIKit.UITextField::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let tsub = tf_stub.on_text_changed(fn(_f, _s) { () })
    assert_false(tsub.is_active())
    tsub.cancel()
  }

  ignore(@UIKit.is_reduce_motion_enabled())
  let dl_view = @UIKit.UIView::from_object(
    @Foundation.NSObject::new().as_object(),
  )
  let dl_sub = dl_view.on_display_frame(fn(_ts_ms) { () })
  if @UIKit.is_uikit_available() {
    assert_true(dl_sub.is_active())
    dl_sub.cancel()
    assert_false(dl_sub.is_active())
  } else {
    assert_false(dl_sub.is_active())
    dl_sub.cancel()
  }
}

///|
test "Wave 18: UIImage::from_bytes, UITextField::on_submit, UITextView::on_text_changed, selection_range" {
  if @UIKit.is_uikit_available() {
    let img = @UIKit.UIImage::from_bytes(png_1x1).unwrap()
    let (w, h) = img.pixel_size()
    inspect(w, content="1")
    inspect(h, content="1")
    assert_true(@UIKit.UIImage::from_bytes(b"not an image") is None)

    let tf = @UIKit.UITextField::new()
    tf.set_text(Some(@Foundation.NSString::of("hello submit")))
    let submitted : Array[String] = []
    let sub = tf.on_submit(fn(s) { submitted.push(s) })
    assert_true(sub.is_active())
    tf
    .as_uicontrol()
    .send_actions_for_control_events(
      @UIKit.UIControlEvents::editing_did_end_on_exit(),
    )
    assert_eq(submitted, ["hello submit"])
    sub.cancel()
    assert_false(sub.is_active())
    sub.cancel()
    tf
    .as_uicontrol()
    .send_actions_for_control_events(
      @UIKit.UIControlEvents::editing_did_end_on_exit(),
    )
    assert_eq(submitted, ["hello submit"])

    // selection_range / set_selection_range inside a window when editing
    // (headless Mac Catalyst CLI test binaries have no NSApplication yet).
    if !(@Objc2Runtime.target_os() is @Objc2Runtime.MacCatalyst) {
      let win = @UIKit.UIWindow::new_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0),
      )
      win.as_uiview().add_subview(tf.as_uiview())
      tf.as_uiview().set_frame_rect(10.0, 10.0, 200.0, 36.0)
      win.make_key_and_visible()
      ignore(tf.as_uiresponder().become_first_responder())
      tf.set_selection_range(2, 4)
      assert_eq(tf.selection_range(), Some((2, 4)))
      ignore(tf.as_uiresponder().resign_first_responder())
    }

    let tv = @UIKit.UITextView::new()
    let other_tv = @UIKit.UITextView::new()
    tv.set_text("hello tv")
    other_tv.set_text("other tv")
    let tv_changes : Array[String] = []
    let tv_sub = tv.on_text_changed(fn(s) { tv_changes.push(s) })
    assert_true(tv_sub.is_active())
    let note_name = @UIKit.ui_text_view_text_did_change_notification().unwrap_or(
      "UITextViewTextDidChangeNotification",
    )
    let center = @Foundation.NSNotificationCenter::default_center()
    center.post_name(note_name, Some(other_tv.as_nsobject()))
    assert_eq(tv_changes, [])
    center.post_name(note_name, Some(tv.as_nsobject()))
    assert_eq(tv_changes, ["hello tv"])
    tv_sub.cancel()
    assert_false(tv_sub.is_active())
    tv.set_text("after cancel")
    center.post_name(note_name, Some(tv.as_nsobject()))
    assert_eq(tv_changes, ["hello tv"])
  } else {
    assert_true(@UIKit.UIImage::from_bytes(png_1x1) is None)

    let tf_stub = @UIKit.UITextField::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let sub = tf_stub.on_submit(fn(_s) { () })
    assert_false(sub.is_active())
    sub.cancel()
    assert_eq(tf_stub.selection_range(), None)
    tf_stub.set_selection_range(1, 2)

    let tv_stub = @UIKit.UITextView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let tv_sub = tv_stub.on_text_changed(fn(_s) { () })
    assert_false(tv_sub.is_active())
    tv_sub.cancel()
  }
}

///|
test "Wave 19: UITextView::selection_range and set_selection_range" {
  if @UIKit.is_uikit_available() {
    let tv = @UIKit.UITextView::new()
    tv.set_text("hello world")
    tv.set_selection_range(2, 5)
    assert_eq(tv.selection_range(), Some((2, 5)))
    tv.set_selection_range(-3, 99)
    assert_eq(tv.selection_range(), Some((0, 11)))
    tv.set_selection_range(50, 4)
    assert_eq(tv.selection_range(), Some((11, 0)))

    if !(@Objc2Runtime.target_os() is @Objc2Runtime.MacCatalyst) {
      let win = @UIKit.UIWindow::new_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0),
      )
      win.as_uiview().add_subview(tv.as_uiview())
      tv.as_uiview().set_frame_rect(10.0, 10.0, 280.0, 100.0)
      win.make_key_and_visible()
      ignore(tv.as_uiresponder().become_first_responder())
      tv.set_selection_range(6, 5)
      assert_eq(tv.selection_range(), Some((6, 5)))
      ignore(tv.as_uiresponder().resign_first_responder())
    }
  } else {
    let tv_stub = @UIKit.UITextView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    assert_eq(tv_stub.selection_range(), None)
    tv_stub.set_selection_range(1, 2)
  }
}

///|
test "Wave 22: UIView geometry, center, corner_radius, background_rgba, and fill_superview" {
  if @UIKit.is_uikit_available() {
    let root = @UIKit.UIView::with_frame(0.0, 0.0, 320.0, 240.0).unwrap()
    let child = @UIKit.UIView::with_frame(10.0, 20.0, 80.0, 60.0).unwrap()
    root.add_subview(child)
    assert_eq(child.origin(), (10.0, 20.0))
    assert_eq(child.size(), (80.0, 60.0))
    child.set_origin(12.0, 24.0)
    child.set_size(100.0, 50.0)
    assert_eq(child.origin(), (12.0, 24.0))
    assert_eq(child.size(), (100.0, 50.0))
    child.set_center_xy(160.0, 120.0)
    assert_eq(child.center_xy(), (160.0, 120.0))
    child.set_bounds_rect(0.0, 0.0, 100.0, 50.0)
    child.set_background_rgba(0.2, 0.5, 0.8, 1.0)
    child.set_border_rgba(1.0, 1.0, 1.0, 1.0, width=2.0)
    child.set_corner_radius(10.0)
    assert_true(child.backing_scale_factor() > 0.0)
    assert_eq(root.subview_list().length(), 1)
    child.fill_superview()
    assert_eq(child.size(), (320.0, 240.0))
    root.remove_all_subviews()
    assert_eq(root.subview_list().length(), 0)
  } else {
    let stub = @UIKit.UIView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    assert_eq(stub.origin(), (0.0, 0.0))
    assert_eq(stub.size(), (0.0, 0.0))
    assert_eq(stub.backing_scale_factor(), 1.0)
    assert_eq(stub.subview_list().length(), 0)
    stub.set_background_rgba(1.0, 0.0, 0.0, 1.0)
    stub.set_corner_radius(6.0)
    stub.fill_superview()
  }
}

///|
test "IsUIView trait object helper: UIView::add_view" {
  if @UIKit.is_uikit_available() {
    let root = @UIKit.UIView::with_frame(0.0, 0.0, 320.0, 240.0).unwrap()
    let label = @UIKit.UILabel::new()
    root.add_view(label)
    assert_eq(root.subview_list().length(), 1)
    let views : Array[&@UIKit.IsUIView] = [label, root]
    ignore(views[0].as_uiview())
  } else {
    let stub = @UIKit.UIView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let label_stub = @UIKit.UILabel::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    stub.add_view(label_stub)
    let views : Array[&@UIKit.IsUIView] = [label_stub, stub]
    ignore(views[0].as_uiview())
  }
}

///|
test "Wave 3: UIGestureRecognizer::state/on_action, UIImage::system_symbol, UIScrollView::on_did_scroll" {
  if @UIKit.is_uikit_available() {
    // SF Symbol helper with point_size + always_template
    let sym = @UIKit.UIImage::system_symbol(
      "star.fill",
      point_size=16.0,
      always_template=true,
    )
    assert_true(sym is Some(_))
    assert_true(
      @UIKit.UIImage::system_symbol("nonexistent.symbol.objc2.xyz") is None,
    )

    // UIGestureRecognizer::state() + multi-listener on_action + typed wrappers
    let pan = @UIKit.UIPanGestureRecognizer::new()
    assert_eq(
      pan.as_uigesturerecognizer().state(),
      @UIKit.UIGestureRecognizerState::possible(),
    )
    let psub1 = pan.on_pan(fn(_p) { () })
    let psub2 = pan.as_uigesturerecognizer().on_action(fn(_g) { () })
    assert_true(psub1.is_active())
    assert_true(psub2.is_active())
    psub1.cancel()
    psub2.cancel()
    assert_false(psub1.is_active())
    assert_false(psub2.is_active())

    let tap = @UIKit.UITapGestureRecognizer::new()
    let tsub = tap.on_tap(fn(_t) { () })
    assert_true(tsub.is_active())
    tsub.cancel()

    let lp = @UIKit.UILongPressGestureRecognizer::new()
    let lsub = lp.on_long_press(fn(_l) { () })
    assert_true(lsub.is_active())
    lsub.cancel()

    let pinch = @UIKit.UIPinchGestureRecognizer::new()
    let pin_sub = pinch.on_pinch(fn(_p) { () })
    assert_true(pin_sub.is_active())
    pin_sub.cancel()

    // Two UIScrollViews share a single ObjC delegate Class with independent closures
    let sv1 = @UIKit.UIScrollView::new_with_frame(
      @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
    )
    let sv2 = @UIKit.UIScrollView::new_with_frame(
      @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
    )
    let log1 : Array[Double] = []
    let log2 : Array[Double] = []
    let ssub1 = sv1.on_did_scroll(fn(s) { log1.push(s.content_offset().y) })
    let ssub2 = sv2.on_did_scroll(fn(s) { log2.push(s.content_offset().y) })
    let del1 = sv1.delegate().unwrap()
    let del2 = sv2.delegate().unwrap()
    assert_true(
      @Objc2Runtime.object_is_equal(
        @Objc2Runtime.msg_send_id_object(
          del1.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ).unwrap(),
        @Objc2Runtime.msg_send_id_object(
          del2.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ).unwrap(),
      ),
    )
    sv1.set_content_offset(@CoreFoundation.CGPoint::new(0.0, 42.0))
    sv2.set_content_offset(@CoreFoundation.CGPoint::new(0.0, 99.0))
    assert_eq(log1, [42.0])
    assert_eq(log2, [99.0])
    ssub1.cancel()
    sv1.set_content_offset(@CoreFoundation.CGPoint::new(0.0, 120.0))
    assert_eq(log1, [42.0])
    assert_true(sv1.delegate() is None)
    ssub2.cancel()
  } else {
    assert_true(@UIKit.UIImage::system_symbol("star.fill") is None)
    let gr_stub = @UIKit.UIGestureRecognizer::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    assert_eq(gr_stub.state(), @UIKit.UIGestureRecognizerState::possible())
    let gsub = gr_stub.on_action(fn(_g) { () })
    assert_false(gsub.is_active())
    let sv_stub = @UIKit.UIScrollView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    let ssub = sv_stub.on_did_scroll(fn(_s) { () })
    assert_false(ssub.is_active())
  }
}

///|
fn attach_display_frame_on_ephemeral_view() -> @Objc2Runtime.Subscription {
  let v = @UIKit.UIView::new()
  v.on_display_frame(
    fn(_ts) { () },
    preferred_frame_rate_range=@QuartzCore.CAFrameRateRange::new(
      60.0, 120.0, 120.0,
    ),
  )
}

///|
fn attach_trait_change_on_ephemeral_view() -> @Objc2Runtime.Subscription {
  let v = @UIKit.UIView::new()
  v.on_user_interface_style_change(fn(_v) { () })
}

///|
test "UIKIT-P1-4 & UIKIT-P2-3: on_display_frame dealloc cleanup, ProMotion range, safeAreaInsets, keyboard, trait_change" {
  if @UIKit.is_uikit_available() {
    // on_display_frame auto-invalidates when owning UIView deallocates
    let sub = @Objc2Runtime.autoreleasepool(fn() {
      attach_display_frame_on_ephemeral_view()
    })
    assert_false(sub.is_active())
    sub.cancel()

    // trait_change auto-cleans when owning UIView deallocates
    let tsub = @Objc2Runtime.autoreleasepool(fn() {
      attach_trait_change_on_ephemeral_view()
    })
    assert_false(tsub.is_active())
    tsub.cancel()

    // safeAreaInsets helpers
    let v = @UIKit.UIView::new_with_frame(
      @CoreFoundation.CGRect::new(0.0, 0.0, 390.0, 844.0),
    )
    defer @Objc2Runtime.keep_alive(v)
    let win_opt : @UIKit.UIWindow? = if !(@Objc2Runtime.target_os()
      is @Objc2Runtime.MacCatalyst) {
      let w = @UIKit.UIWindow::new_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 390.0, 844.0),
      )
      w.as_uiview().add_subview(v)
      Some(w)
    } else {
      None
    }
    defer ignore(win_opt)
    let (top, left, bottom, right) = v.safe_area_insets_tuple()
    assert_true(top >= 0.0 && left >= 0.0 && bottom >= 0.0 && right >= 0.0)
    let insets = v.safe_area_insets_or_zero()
    assert_eq(insets.top, top)
    assert_eq(insets.bottom, bottom)

    // Keyboard frame change notification decoding & overlap calculation
    let events : Array[@UIKit.KeyboardFrameEvent] = []
    let ksub = v.on_keyboard_frame_change(fn(ev) { events.push(ev) })
    assert_true(ksub.is_active())
    let name = @UIKit.ui_keyboard_will_change_frame_notification().unwrap_or(
      "UIKeyboardWillChangeFrameNotification",
    )
    let end_key = @UIKit.ui_keyboard_frame_end_user_info_key().unwrap_or(
      "UIKeyboardFrameEndUserInfoKey",
    )
    let dur_key = @UIKit.ui_keyboard_animation_duration_user_info_key().unwrap_or(
      "UIKeyboardAnimationDurationUserInfoKey",
    )
    let curve_key = @UIKit.ui_keyboard_animation_curve_user_info_key().unwrap_or(
      "UIKeyboardAnimationCurveUserInfoKey",
    )
    let info = @Foundation.NSMutableDictionary::new()
    let kb_rect = @CoreFoundation.CGRect::new(0.0, 544.0, 390.0, 300.0)
    let rect_val = @UIKit.ns_value_value_with_cg_rect(kb_rect)
    info.set_object_for_key(
      rect_val.as_nsobject(),
      @Foundation.NSString::of(end_key).as_nsobject(),
    )
    info.set_object_for_key(
      @Foundation.NSNumber::number_with_double(0.25).as_nsobject(),
      @Foundation.NSString::of(dur_key).as_nsobject(),
    )
    info.set_object_for_key(
      @Foundation.NSNumber::number_with_integer(7L).as_nsobject(),
      @Foundation.NSString::of(curve_key).as_nsobject(),
    )
    let center = @Foundation.NSNotificationCenter::default_center()
    center.post_notification_name(
      @Foundation.NSString::of(name),
      user_info=info.as_nsdictionary(),
    )
    assert_eq(events.length(), 1)
    assert_eq(events[0].end_frame.size.height, 300.0)
    assert_eq(events[0].duration, 0.25)
    assert_eq(events[0].animation_curve, 7L)
    assert_eq(events[0].height, 300.0)
    ksub.cancel()
    assert_false(ksub.is_active())
  } else {
    let v_stub = @UIKit.UIView::from_object(
      @Foundation.NSObject::new().as_object(),
    )
    assert_eq(v_stub.safe_area_insets_tuple(), (0.0, 0.0, 0.0, 0.0))
    let ksub = v_stub.on_keyboard_frame_change(fn(_ev) { () })
    assert_false(ksub.is_active())
    let gsub = @UIKit.on_keyboard_frame_change(fn(_ev) { () })
    assert_false(gsub.is_active())
  }
}

///|
test "OBJC2-API-2: UIFont::resolve_styled supports system italic, mono, custom family, and macOS nil-safe fallback" {
  if @UIKit.is_uikit_available() {
    let sys_it = @UIKit.UIFont::resolve_styled(
      size=15.0,
      weight=0.0,
      italic=true,
    ).unwrap()
    assert_eq(sys_it.point_size_value(), 15.0)
    assert_true(
      sys_it
      .font_descriptor()
      .symbolic_traits()
      .contains(@UIKit.UIFontDescriptorSymbolicTraits::trait_italic()),
    )

    let mono_bold = @UIKit.UIFont::resolve_styled(
      size=13.0,
      weight=0.40,
      family="mono",
      italic=false,
    ).unwrap()
    assert_eq(mono_bold.point_size_value(), 13.0)
    assert_false(mono_bold.font_name_string().is_empty())

    let mono_it = @UIKit.UIFont::resolve_styled(
      size=13.0,
      weight=0.0,
      family="monospace",
      italic=true,
    ).unwrap()
    assert_eq(mono_it.point_size_value(), 13.0)
    assert_true(
      mono_it
      .font_descriptor()
      .symbolic_traits()
      .contains(@UIKit.UIFontDescriptorSymbolicTraits::trait_italic()),
    )

    let custom_it = @UIKit.UIFont::resolve_styled(
      size=16.0,
      weight=0.0,
      family="Menlo",
      italic=true,
    ).unwrap()
    assert_eq(custom_it.point_size_value(), 16.0)
    assert_true(custom_it.font_name_string().contains("Menlo"))
    assert_true(
      custom_it
      .font_descriptor()
      .symbolic_traits()
      .contains(@UIKit.UIFontDescriptorSymbolicTraits::trait_italic()),
    )

    let fallback = @UIKit.UIFont::resolve_styled(
      size=14.0,
      weight=0.30,
      family="NonExistentFontFamilyXYZ123",
      italic=false,
    ).unwrap()
    assert_eq(fallback.point_size_value(), 14.0)
  } else {
    assert_true(
      @UIKit.UIFont::resolve_styled(size=15.0, weight=0.0, italic=true) is None,
    )
    assert_true(
      @UIKit.UIFont::resolve_styled(
        size=13.0,
        weight=0.40,
        family="mono",
        italic=true,
      )
      is None,
    )
  }
}
