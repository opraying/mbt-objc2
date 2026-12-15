///|
/// ClassDecl + generated `on_*` hooks: MoonBit subclasses of AppKit classes
/// and protocol implementations, called back through the generated callers.

///|
fn[T] want(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NSView::subclass overrides isFlipped / drawRect: / acceptsFirstResponder" {
  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 80.0)
  let drawn : Array[Double] = []
  let decl = @AppKit.NSView::subclass("Obc2TestFlippedView")
    |> @AppKit.NSView::on_is_flipped(fn(_me) { true })
    |> @AppKit.NSView::on_draw_rect(fn(me, dirty) {
      drawn.push(dirty.size.width)
      drawn.push(me.frame().size.height)
    })
    |> @AppKit.NSResponder::on_accepts_first_responder(fn(_me) { true })
  let view = @AppKit.NSView::from_object(
    want(
      decl.instance_with(fn(o) {
        Some(@AppKit.NSView::from_object(o).init_with_frame(frame).as_object())
      }),
      "instance_with",
    ),
  )
  assert_true(view.is_flipped())
  assert_true(view.as_nsresponder().accepts_first_responder())
  assert_eq(view.frame().size.width, 120.0)
  view.draw_rect(@CoreFoundation.CGRect::new(1.0, 2.0, 30.0, 40.0))
  assert_eq(drawn, [30.0, 80.0])
  assert_true(view.as_nsobject().is_kind_of_class(@AppKit.NSView::class()))
  // A plain NSView keeps the inherited behaviour.
  let plain = @AppKit.NSView::with_frame(frame)
  assert_false(plain.is_flipped())
}

///|
test "NSWindowDelegate / NSTableViewDataSource protocol hooks via generated callers" {
  let closed : Array[String] = []
  let delegate = @Objc2Runtime.ClassDecl::new("Obc2TestDelegate")
    |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) {
      false
    })
    |> @AppKit.NSWindowDelegate::on_window_will_close(fn(_me, note) {
      closed.push(note.name())
    })
    |> @AppKit.NSTableViewDataSource::on_number_of_rows_in_table_view(fn(
      _me,
      _table,
    ) {
      7L
    })
  let obj = want(delegate.instance(), "instance")
  let cls = want(delegate.register(), "class")
  assert_true(
    @Objc2Runtime.class_conforms_to_protocol(
      cls,
      want(@Objc2Runtime.protocol_get_str("NSWindowDelegate"), "proto"),
    ),
  )
  let win_delegate = @AppKit.NSWindowDelegate::from_object(obj)
  let table = @AppKit.NSTableView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 10.0),
  )
  assert_eq(
    @AppKit.NSTableViewDataSource::from_object(obj).number_of_rows_in_table_view(
      table,
    ),
    7L,
  )
  // The data source drives a real NSTableView.
  table.set_data_source(Some(@AppKit.NSTableViewDataSource::from_object(obj)))
  table.reload_data()
  assert_eq(table.number_of_rows(), 7L)
  let note = @Foundation.NSNotification::notification_with_name("Obc2WillClose")
  win_delegate.window_will_close(note)
  assert_eq(closed, ["Obc2WillClose"])
}

///|
test "ClassDecl::with_const_bool answers -isFlipped from a C IMP, per class shape" {
  let flipped = @AppKit.NSView::subclass_anonymous().with_const_bool(
    "isFlipped", true,
  )
  let plain = @AppKit.NSView::subclass_anonymous().with_const_bool(
    "isFlipped", false,
  )
  guard flipped.instance() is Some(a) else { fail("no flipped instance") }
  guard plain.instance() is Some(b) else { fail("no plain instance") }
  assert_true(@AppKit.NSView::from_object(a).is_flipped())
  assert_false(@AppKit.NSView::from_object(b).is_flipped())
  // The two shapes must not share one anonymous class.
  assert_true(flipped.register() != plain.register())
  // A constant wins over a closure for the same selector, in either order.
  let both = @AppKit.NSView::subclass_anonymous()
    |> @AppKit.NSView::on_is_flipped(fn(_me) { false })
  guard both.with_const_bool("isFlipped", true).instance() is Some(c) else {
    fail("no instance")
  }
  assert_true(@AppKit.NSView::from_object(c).is_flipped())
  // Shared flipped containers stay flipped and keep allocating.
  for _ in 0..<64 {
    assert_true(
      @AppKit.NSView::flipped_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 10.0, 10.0),
      ).is_flipped(),
    )
  }
  assert_true(@AppKit.NSClipView::flipped().as_nsview().is_flipped())
}

///|
test "static text view: measures like it draws, wraps at the given width" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let text = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "The quick brown fox jumps over the lazy dog",
    attrs~,
  ).as_nsattributedstring()
  let one = @AppKit.static_text_size(text)
  assert_true(one.width > 100.0)
  assert_true(one.height > 10.0 && one.height < 30.0)
  let wrapped = @AppKit.static_text_size(text, width=one.width / 3.0)
  assert_true(wrapped.width <= one.width / 3.0 + 0.5)
  assert_true(wrapped.height >= one.height * 2.5)
  let v = @AppKit.NSView::static_text()
  assert_true(v.is_static_text())
  assert_true(v.is_flipped())
  assert_false(@AppKit.NSView::new().is_static_text())
  v.set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 40.0))
  v.set_static_text(
    Some(text),
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 40.0),
    truncates_last_line=true,
  )
  v.set_static_text(None, @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0))
}

///|
test "Wave3E P1-2: static text Emoji + CJK falls back to TextKit height cleanly" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let text = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "🔥 立即构建",
    attrs~,
  ).as_nsattributedstring()
  let measured = @AppKit.static_text_size(text)
  let br = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    text,
    @CoreFoundation.CGSize::new(1.0e7, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true(measured.width > 20.0)
  assert_true((measured.height - br.size.height).abs() < 1.0e-3)
  assert_true((measured.width - br.size.width).abs() < 1.0e-3)
}

///|
test "Wave4C: NSView::static_text_measure caches typesetter and matches single/multi-line" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let text = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "The quick brown fox jumps over the lazy dog",
    attrs~,
  ).as_nsattributedstring()
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)
  defer @Objc2Runtime.keep_alive(text)
  let u1 = v.static_text_measure(text)
  let u_ref = @AppKit.static_text_size(text)
  assert_eq(u1.width, u_ref.width)
  assert_eq(u1.height, u_ref.height)
  // Second unconstrained call & wider constrained call hit O(1) cache.
  let u2 = v.static_text_measure(text)
  assert_eq(u2.width, u1.width)
  assert_eq(u2.height, u1.height)
  let fit = v.static_text_measure(text, width=u1.width + 20.0)
  assert_eq(fit.width, u1.width)
  assert_eq(fit.height, u1.height)
  // Multi-line wrapping via cached CTTypesetter.
  let wrapped = v.static_text_measure(text, width=u1.width / 3.0)
  assert_true(wrapped.width > 0.0 && wrapped.width <= u1.width / 3.0 + 0.5)
  assert_true(wrapped.height >= u1.height * 2.5)
  // Swapping attributed string invalidates cache cleanly.
  let text2 = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "Short",
    attrs~,
  ).as_nsattributedstring()
  defer @Objc2Runtime.keep_alive(text2)
  let s2 = v.static_text_measure(text2)
  let s2_ref = @AppKit.static_text_size(text2)
  assert_eq(s2.width, s2_ref.width)
  assert_eq(s2.height, s2_ref.height)
}

///|
test "Wave4E: static_text_measure invalidates cache on in-place NSMutableAttributedString mutation" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let ms = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "Hi",
    attrs~,
  )
  let suffix = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    " — extended mutable text",
    attrs~,
  ).as_nsattributedstring()
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)
  defer @Objc2Runtime.keep_alive(ms)
  defer @Objc2Runtime.keep_alive(suffix)
  let w1 = v.static_text_measure(ms.as_nsattributedstring())
  ms.append_attributed_string(suffix)
  let w2 = v.static_text_measure(ms.as_nsattributedstring())
  let ref2 = @AppKit.static_text_size(ms.as_nsattributedstring())
  assert_true(w2.width > w1.width + 20.0)
  assert_true((w2.width - ref2.width).abs() < 1.0e-3)
  assert_true((w2.height - ref2.height).abs() < 1.0e-3)
}

///|
test "Wave4E: static_text_measure and static_text_size match trailing whitespace parity" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let plain = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "Hello",
    attrs~,
  ).as_nsattributedstring()
  let spaced = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "Hello   ",
    attrs~,
  ).as_nsattributedstring()
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)
  defer @Objc2Runtime.keep_alive(plain)
  defer @Objc2Runtime.keep_alive(spaced)
  let s_plain = @AppKit.static_text_size(plain)
  let s_spaced = @AppKit.static_text_size(spaced)
  let m_spaced = v.static_text_measure(spaced)
  let m_constrained = v.static_text_measure(spaced, width=35.0)
  let br_plain = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    plain,
    @CoreFoundation.CGSize::new(1.0e7, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  let br_spaced = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    spaced,
    @CoreFoundation.CGSize::new(1.0e7, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  let br_constrained = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    spaced,
    @CoreFoundation.CGSize::new(35.0, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true((s_plain.width - br_plain.size.width).abs() < 1.0e-3)
  assert_true((s_spaced.width - br_spaced.size.width).abs() < 1.0e-3)
  assert_true((m_spaced.width - br_spaced.size.width).abs() < 1.0e-3)
  assert_true((m_spaced.height - br_spaced.size.height).abs() < 1.0e-3)
  assert_true((m_constrained.width - br_constrained.size.width).abs() < 1.0e-3)
  assert_true(
    (m_constrained.height - br_constrained.size.height).abs() < 1.0e-3,
  )
}

///|
test "Wave4E: apply_frames_batch guards NaN/Inf, negative sizes, and count bounds" {
  let v = @AppKit.NSView::flipped_container()
  defer @Objc2Runtime.keep_alive(v)
  v.set_frame(@CoreFoundation.CGRect::new(10.0, 20.0, 50.0, 40.0))
  let ptr = v.as_object().raw_ptr().addr().reinterpret_as_uint64()
  let ptrs : FixedArray[UInt64] = [ptr]
  let flags_origin : FixedArray[Int32] = [0]
  let flags_frame : FixedArray[Int32] = [1]
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  // Non-finite origins & frames are skipped cleanly.
  @AppKit.apply_frames_batch(1, ptrs, [nan, 5.0, 0.0, 0.0], flags_origin)
  @AppKit.apply_frames_batch(1, ptrs, [5.0, inf, 50.0, 40.0], flags_frame)
  @AppKit.apply_frames_batch(1, ptrs, [5.0, 6.0, nan, 40.0], flags_frame)
  let f1 = v.frame()
  assert_eq(f1.origin.x, 10.0)
  assert_eq(f1.origin.y, 20.0)
  assert_eq(f1.size.width, 50.0)
  assert_eq(f1.size.height, 40.0)
  // Overflow count is rejected safely.
  @AppKit.apply_frames_batch(
    0x7fffffff,
    ptrs,
    [1.0, 2.0, 3.0, 4.0],
    flags_frame,
  )
  let f2 = v.frame()
  assert_eq(f2.origin.x, 10.0)
  assert_eq(f2.size.width, 50.0)
  // Negative sizes clamp to 0.0 without NSInvalidArgumentException.
  @AppKit.apply_frames_batch(1, ptrs, [3.0, 4.0, -5.0, -10.0], flags_frame)
  let f3 = v.frame()
  assert_eq(f3.origin.x, 3.0)
  assert_eq(f3.origin.y, 4.0)
  assert_eq(f3.size.width, 0.0)
  assert_eq(f3.size.height, 0.0)
}

///|
test "Wave5A: multi-line CTTypesetter matches boundingRectWithSize across widths and line heights" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let ps = @AppKit.NSMutableParagraphStyle::alloc().init()
  ps.set_line_break_mode(@AppKit.NSLineBreakMode::by_word_wrapping())
  ps.set_minimum_line_height(20.0)
  ps.set_maximum_line_height(20.0)
  let attrs_default = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let attrs_lh = @Foundation.NSDictionary::from_objects(
    [
      @Foundation.NSString::of("NSFont").as_nsobject(),
      @Foundation.NSString::of("NSParagraphStyle").as_nsobject(),
    ],
    [font.as_nsobject(), ps.as_nsobject()],
  )
  let sample = "OKLCH perceptual color space ensures uniform lightness steps across all chroma levels and hue angles."
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)
  for attrs in [attrs_default, attrs_lh] {
    let text = @Foundation.NSMutableAttributedString::new_with_string_attributes(
      sample,
      attrs~,
    ).as_nsattributedstring()
    defer @Objc2Runtime.keep_alive(text)
    for w in [80.0, 120.0, 180.0, 240.0] {
      let m = v.static_text_measure(text, width=w)
      let br = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
        text,
        @CoreFoundation.CGSize::new(w, 1.0e7),
        @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
      )
      assert_true((m.width - br.size.width).abs() < 1.0e-3)
      assert_true((m.height - br.size.height).abs() < 1.0e-3)
    }
  }
}

///|
test "Wave5A: static_text_measure_bracket returns sound two-sided [w, upper) invariant" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let text = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "The quick brown fox jumps over the lazy dog in a crisp layout.",
    attrs~,
  ).as_nsattributedstring()
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)
  defer @Objc2Runtime.keep_alive(text)
  let (w, h, upper) = v.static_text_measure_bracket(text, width=180.0)
  assert_true(upper > 180.0)
  // Every width inside [w, upper - 0.5] keeps exact same wrapped box.
  for probe in [w, (w + 180.0) * 0.5, 180.0, upper - 0.5] {
    if probe >= w {
      let br = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
        text,
        @CoreFoundation.CGSize::new(probe, 1.0e7),
        @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
      )
      assert_true((w - br.size.width).abs() < 1.0e-3)
      assert_true((h - br.size.height).abs() < 1.0e-3)
    }
  }
  // Above `upper + 1.0`, the next word merges and changes width or line count.
  let br_above = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    text,
    @CoreFoundation.CGSize::new(upper + 1.0, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true(
    (br_above.size.width - w).abs() > 0.5 ||
    (br_above.size.height - h).abs() > 0.5,
  )
}

///|
test "Wave5C [P0-1/P1-1]: static_text_measure_bracket guards UAX #14 break chars, 1pt overflow, and trailing spaces" {
  let font = @AppKit.NSFont::system_font_of_size(13.0)
  let attrs = @Foundation.NSDictionary::from_objects(
    [@Foundation.NSString::of("NSFont").as_nsobject()],
    [font.as_nsobject()],
  )
  let v = @AppKit.NSView::static_text()
  defer @Objc2Runtime.keep_alive(v)

  // [P0-1] Slash break opportunity inside next token ("See read/write docs")
  let slash_str = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "See read/write docs",
    attrs~,
  ).as_nsattributedstring()
  defer @Objc2Runtime.keep_alive(slash_str)
  let (w50, h50, u50) = v.static_text_measure_bracket(slash_str, width=50.0)
  assert_true(u50 <= 50.0)
  let br50 = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    slash_str,
    @CoreFoundation.CGSize::new(50.0, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true((w50 - br50.size.width).abs() < 1.0e-3)
  assert_true((h50 - br50.size.height).abs() < 1.0e-3)
  let (w58, h58, u58) = v.static_text_measure_bracket(slash_str, width=58.0)
  assert_true(u58 <= 58.0)
  let br58 = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    slash_str,
    @CoreFoundation.CGSize::new(58.0, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true((w58 - br58.size.width).abs() < 1.0e-3)
  assert_true((h58 - br58.size.height).abs() < 1.0e-3)

  // [P0-1] Em-dash inside next token must invalidate upper bracket safely
  let dash_str = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "alpha word\u{2014}word more",
    attrs~,
  ).as_nsattributedstring()
  defer @Objc2Runtime.keep_alive(dash_str)
  let (wd, hd, ud) = v.static_text_measure_bracket(dash_str, width=55.0)
  assert_true(ud <= 55.0)
  let br_dash = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
    dash_str,
    @CoreFoundation.CGSize::new(55.0, 1.0e7),
    @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
  )
  assert_true((wd - br_dash.size.width).abs() < 1.0e-3)
  assert_true((hd - br_dash.size.height).abs() < 1.0e-3)

  // [P1-1] Single-glyph overflow ("MMMM" at 1pt / 5pt) matches boundingRectWithSize and keeps upper <= width
  let glyph_str = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "MMMM",
    attrs~,
  ).as_nsattributedstring()
  defer @Objc2Runtime.keep_alive(glyph_str)
  for pw in [1.0, 5.0] {
    let (wg, hg, ug) = v.static_text_measure_bracket(glyph_str, width=pw)
    assert_true(ug <= pw)
    let brg = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
      glyph_str,
      @CoreFoundation.CGSize::new(pw, 1.0e7),
      @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
    )
    assert_true((wg - brg.size.width).abs() < 1.0e-3)
    assert_true((hg - brg.size.height).abs() < 1.0e-3)
  }

  // [P1-1] Trailing whitespace overhanging narrow width matches boundingRectWithSize
  let trail_str = @Foundation.NSMutableAttributedString::new_with_string_attributes(
    "Hello   world",
    attrs~,
  ).as_nsattributedstring()
  defer @Objc2Runtime.keep_alive(trail_str)
  for pw in [38.0, 40.0, 45.0] {
    let (wt, ht, ut) = v.static_text_measure_bracket(trail_str, width=pw)
    if pw < 41.69 {
      assert_true(ut <= pw)
    } else {
      assert_true(ut > pw)
    }
    let brt = @AppKit.ns_attributed_string_bounding_rect_with_size_options(
      trail_str,
      @CoreFoundation.CGSize::new(pw, 1.0e7),
      @AppKit.NSStringDrawingOptions::uses_line_fragment_origin(),
    )
    assert_true((wt - brt.size.width).abs() < 1.0e-3)
    assert_true((ht - brt.size.height).abs() < 1.0e-3)
  }
}
