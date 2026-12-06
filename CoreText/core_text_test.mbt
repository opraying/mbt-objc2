///|
/// Black-box CoreText. Spec: `tests/bounds_checked.rs` plus a Helvetica
/// create/size/glyph round-trip. `thread_safety.rs` is Send/Sync only.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CTFont Helvetica size and glyphs" {
  let font = need(@CoreText.ct_font_with_name("Helvetica", 12.0), "Helvetica")
  assert_true(@CoreText.ct_font_get_size(font.raw()) == 12.0)
  assert_true(@CoreText.ct_font_get_glyph_count(font.raw()) > 0L)
  assert_true(@CoreText.ct_font_get_ascent(font.raw()) > 0.0)
  let family = need(@CoreText.ct_font_copy_family_name(font.raw()), "family")
  assert_true(@CoreFoundation.cfstring_length(family.raw()) > 0L)
}

///|
test "CTTypesetter invalid indices" {
  let attr = need(@CoreFoundation.cf_attributed_string_from_str(b"foo"), "attr")
  assert_eq(@CoreFoundation.cf_attributed_string_get_length(attr.raw()), 3L)
  let ts = need(
    @CoreText.ct_typesetter_create_with_attributed_string(attr.raw()),
    "typesetter",
  )
  ignore(
    @CoreText.ct_typesetter_create_line_with_offset(
      ts.raw(),
      @CoreFoundation.CFRange::new(10L, 10L),
      0.0,
    ),
  )
  let idx = @CoreText.ct_typesetter_suggest_line_break_with_offset(
    ts.raw(),
    10L,
    0.0,
    0.0,
  )
  assert_eq(idx, 0L)
}

///|
test "CTLine from attributed string" {
  let attr = need(@CoreFoundation.cf_attributed_string_from_str(b"A"), "attr")
  let line = need(
    @CoreText.ct_line_create_with_attributed_string(attr.raw()),
    "line",
  )
  assert_true(@CoreText.ct_line_get_glyph_count(line.raw()) > 0L)
}

///|
test "CFRetained ct_font_with_name, family_name_str, and CGRect bounding box" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 18.0),
    "Helvetica 18",
  )
  assert_eq(@CoreText.ct_font_get_size(font.raw()), 18.0)
  assert_eq(@CoreText.ct_font_family_name_str(font.raw()), "Helvetica")
  let bbox = @CoreText.ct_font_get_bounding_box(font.raw())
  assert_true(bbox.size.width > 0.0)
  assert_true(bbox.size.height > 0.0)
}

///|
test "CTFont Helvetica advanced typographic metrics" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 24.0),
    "Helvetica 24",
  )
  let ascent = @CoreText.ct_font_get_ascent(font.raw())
  let descent = @CoreText.ct_font_get_descent(font.raw())
  let leading = @CoreText.ct_font_get_leading(font.raw())
  let x_height = @CoreText.ct_font_get_x_height(font.raw())
  let cap_height = @CoreText.ct_font_get_cap_height(font.raw())
  let underline_pos = @CoreText.ct_font_get_underline_position(font.raw())
  let underline_thick = @CoreText.ct_font_get_underline_thickness(font.raw())
  let units_per_em = @CoreText.ct_font_get_units_per_em(font.raw())

  assert_true(ascent > 12.0 && ascent < 30.0)
  assert_true(descent > 2.0 && descent < 15.0)
  assert_true(leading >= 0.0 && leading < 12.0)
  assert_true(x_height > 6.0 && x_height < cap_height)
  assert_true(cap_height > x_height && cap_height <= ascent + 1.0)
  assert_true(underline_pos < 0.0)
  assert_true(underline_thick > 0.0)
  assert_true(units_per_em > 0)
}

///|
test "CTLine string range, typographic bounds, carets, and CTRun inspection" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 16.0),
    "Helvetica 16",
  )
  let font_key = need(
    @CoreText.k_ct_font_attribute_name(),
    "kCTFontAttributeName",
  )
  let attrs = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (font_key, font.raw().as_cftype()),
    ]),
    "attrs",
  )
  let text = need(
    @CoreFoundation.cfstring_from_string("Hello CoreText"),
    "text",
  )
  let attr_str : @Objc2Runtime.CFRetained[@CoreFoundation.CFAttributedString] = need(
    @CoreFoundation.cf_attributed_string_create(text.raw(), attrs.raw()),
    "attr_str",
  )
  let line : @Objc2Runtime.CFRetained[@CoreText.CTLine] = need(
    @CoreText.ct_line_create_with_attributed_string(attr_str.raw()),
    "CTLine",
  )

  assert_eq(
    @CoreText.ct_line_get_string_range(line.raw()),
    @CoreFoundation.CFRange::new(0L, 14L),
  )

  // `CGFloat *ascent, *descent, *leading` outs come back with the width.
  let (typo_width, ascent, descent, _leading) = @CoreText.ct_line_get_typographic_bounds(
    line.raw(),
  )
  assert_true(typo_width > 40.0)
  assert_true(ascent > 0.0)
  assert_true(descent >= 0.0)

  let bounds = @CoreText.ct_line_get_bounds_with_options(
    line.raw(),
    @Objc2Runtime.Bitflags::new(0L),
  )
  assert_true(bounds.origin.y < 0.0)
  assert_true(bounds.size.width > 40.0)
  assert_true(bounds.size.height > 10.0)

  let off0 = @CoreText.ct_line_get_offset_for_string_index(line.raw(), 0L, None)
  let secondary = Ref(-1.0)
  let off5 = @CoreText.ct_line_get_offset_for_string_index(
    line.raw(),
    5L,
    Some(secondary),
  )
  assert_true(secondary.val >= 0.0)
  let off_end = @CoreText.ct_line_get_offset_for_string_index(
    line.raw(),
    14L,
    None,
  )
  assert_eq(off0, 0.0)
  assert_true(off5 > 0.0 && off5 < off_end)
  assert_true(off_end > 40.0)

  let runs = @CoreText.ct_line_get_glyph_runs(line.raw())
  assert_true(@CoreFoundation.cf_array_count(runs) >= 1L)
  let first_run_cf = need(
    @CoreFoundation.cf_array_get_value(runs, 0L),
    "first run",
  )
  let run = @CoreText.CTRun::from_cftype(first_run_cf)
  assert_eq(@CoreText.ct_run_get_glyph_count(run), 14L)
  assert_eq(
    @CoreText.ct_run_get_string_range(run),
    @CoreFoundation.CFRange::new(0L, 14L),
  )
}

///|
test "CTFont multiple families (Courier, Times, Menlo) sizes and traits" {
  let courier12 = need(
    @CoreText.ct_font_with_name("Courier", 12.0),
    "Courier 12",
  )
  let courier24 = need(
    @CoreText.ct_font_with_name("Courier", 24.0),
    "Courier 24",
  )
  let times16 = need(@CoreText.ct_font_with_name("Times", 16.0), "Times 16")
  let menlo16 = need(@CoreText.ct_font_with_name("Menlo", 16.0), "Menlo 16")

  assert_eq(@CoreText.ct_font_get_size(courier12.raw()), 12.0)
  assert_eq(@CoreText.ct_font_get_size(courier24.raw()), 24.0)
  assert_eq(@CoreText.ct_font_get_size(times16.raw()), 16.0)
  assert_eq(@CoreText.ct_font_get_size(menlo16.raw()), 16.0)

  assert_eq(@CoreText.ct_font_family_name_str(courier12.raw()), "Courier")
  assert_true(@CoreText.ct_font_family_name_str(times16.raw()).length() > 0)
  // watchOS ships no Menlo; the lookup falls back to the system family.
  let has_menlo = @CoreText.ct_font_family_name_str(menlo16.raw()) == "Menlo"
  if @Objc2Runtime.target_os() is WatchOS && !has_menlo {
    println("skip: Menlo not installed on watchOS")
  } else {
    assert_eq(@CoreText.ct_font_family_name_str(menlo16.raw()), "Menlo")
  }

  assert_true(
    @CoreText.ct_font_get_ascent(courier24.raw()) >
    @CoreText.ct_font_get_ascent(courier12.raw()),
  )
  assert_true(
    @CoreText.ct_font_get_cap_height(courier24.raw()) >
    @CoreText.ct_font_get_cap_height(courier12.raw()),
  )
  assert_true(
    @CoreText.ct_font_get_x_height(courier24.raw()) >
    @CoreText.ct_font_get_x_height(courier12.raw()),
  )

  let courier_traits = @CoreText.ct_font_get_symbolic_traits(courier12.raw())
  let menlo_traits = @CoreText.ct_font_get_symbolic_traits(menlo16.raw())
  let times_traits = @CoreText.ct_font_get_symbolic_traits(times16.raw())
  let mono = @CoreText.CTFontSymbolicTraits::trait_mono_space().bits()
  assert_true((courier_traits.to_int64() & mono) != 0L)
  if has_menlo || !(@Objc2Runtime.target_os() is WatchOS) {
    assert_true((menlo_traits.to_int64() & mono) != 0L)
  }
  assert_eq(times_traits.to_int64() & mono, 0L)
}

///|
test "CoreText out-buffer functions accept @Objc2Runtime.Ptr without IsCFType" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 16.0),
    "Helvetica 16",
  )
  let font_key = need(
    @CoreText.k_ct_font_attribute_name(),
    "kCTFontAttributeName",
  )
  let attrs = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (font_key, font.raw().as_cftype()),
    ]),
    "attrs",
  )
  let text = need(@CoreFoundation.cfstring_from_string("Hello"), "text")
  let attr_str = need(
    @CoreFoundation.cf_attributed_string_create(text.raw(), attrs.raw()),
    "attr_str",
  )
  let fs = need(
    @CoreText.ct_framesetter_create_with_attributed_string(attr_str.raw()),
    "framesetter",
  )
  let box_path = need(
    @CoreGraphics.cg_path_with_rect(
      @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
    ),
    "cg_path",
  )
  let frame = need(
    @CoreText.ct_framesetter_create_frame(
      fs.raw(),
      @CoreFoundation.CFRange::new(0L, 5L),
      box_path.raw(),
      None,
    ),
    "CTFrame",
  )
  let lines = @CoreText.ct_frame_get_lines(frame.raw())
  assert_true(@CoreFoundation.cf_array_count(lines) >= 1L)
  let line = @CoreText.CTLine::from_cftype(
    need(@CoreFoundation.cf_array_get_value(lines, 0L), "line 0"),
  )

  // ct_frame_get_line_origins writes CGPoint (16 bytes) via Ptr
  let origins_buf = need(
    @CoreFoundation.cf_data_create_mutable(0L),
    "origins_buf",
  )
  @CoreFoundation.cf_data_set_length(origins_buf.raw(), 16L)
  let origins_ptr = @CoreFoundation.cf_data_get_mutable_byte_ptr(
    origins_buf.raw(),
  )
  @CoreText.ct_frame_get_line_origins(
    frame.raw(),
    @CoreFoundation.CFRange::new(0L, 1L),
    origins_ptr,
  )
  assert_true(origins_ptr.read_f64(offset=8L) > 0.0)

  // ct_run_get_positions writes CGPoint array (5 * 16 = 80 bytes) via Ptr
  let runs = @CoreText.ct_line_get_glyph_runs(line)
  let run = @CoreText.CTRun::from_cftype(
    need(@CoreFoundation.cf_array_get_value(runs, 0L), "run 0"),
  )
  let pos_buf = need(@CoreFoundation.cf_data_create_mutable(0L), "pos_buf")
  @CoreFoundation.cf_data_set_length(pos_buf.raw(), 80L)
  let pos_ptr = @CoreFoundation.cf_data_get_mutable_byte_ptr(pos_buf.raw())
  @CoreText.ct_run_get_positions(
    run,
    @CoreFoundation.CFRange::new(0L, 5L),
    pos_ptr,
  )
  // Second glyph x-position (offset 16 bytes) must be strictly positive.
  assert_true(pos_ptr.read_f64(offset=16L) > 0.0)

  // ct_font_get_bounding_rects_for_glyphs writes CGRect (32 bytes) via Ptr
  let glyphs = Bytes::make(2, b'\x00')
  @CoreText.ct_run_get_glyphs(run, @CoreFoundation.CFRange::new(0L, 1L), glyphs)
  let rect_buf = need(@CoreFoundation.cf_data_create_mutable(0L), "rect_buf")
  @CoreFoundation.cf_data_set_length(rect_buf.raw(), 32L)
  let rect_ptr = @CoreFoundation.cf_data_get_mutable_byte_ptr(rect_buf.raw())
  let total_rect = @CoreText.ct_font_get_bounding_rects_for_glyphs(
    font.raw(),
    @CoreText.CTFontOrientation::default(),
    glyphs,
    rect_ptr,
    1L,
  )
  assert_true(total_rect.size.width > 0.0)
  assert_eq(rect_ptr.read_f64(offset=16L), total_rect.size.width)
}

///|
test "OC-08: CTRunDelegate fixed metrics and closure-driven callbacks" {
  let obj_replacement = "\u{FFFC}"
  let del_fixed = need(
    @CoreText.ct_run_delegate_new(ascent=12.0, descent=4.0, width=20.0),
    "ct_run_delegate_new",
  )
  let key = need(
    @CoreText.k_ct_run_delegate_attribute_name(),
    "kCTRunDelegateAttributeName",
  )
  let attrs1 = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (key, del_fixed.raw().as_cftype()),
    ]),
    "attrs1",
  )
  let s1 = need(@CoreFoundation.cfstring_from_string(obj_replacement), "s1")
  let attr1 = need(
    @CoreFoundation.cf_attributed_string_create(s1.raw(), attrs1.raw()),
    "attr1",
  )
  let line1 = need(
    @CoreText.ct_line_create_with_attributed_string(attr1.raw()),
    "line1",
  )
  let (w1, a1, d1, _l1) = @CoreText.ct_line_get_typographic_bounds(line1.raw())
  assert_true((w1 - 20.0).abs() < 1.0e-6)
  assert_true((a1 - 12.0).abs() < 1.0e-6)
  assert_true((d1 - 4.0).abs() < 1.0e-6)
  line1.release()
  attr1.release()
  attrs1.release()
  del_fixed.release()

  // Closure-driven CTRunDelegate callbacks with GIL + Perceus RC.
  let calls = Ref(0)
  let del_cb = need(
    @CoreText.ct_run_delegate_with_callbacks(
      get_ascent=fn() {
        calls.val = calls.val + 1
        14.0
      },
      get_descent=fn() {
        calls.val = calls.val + 1
        5.0
      },
      get_width=fn() {
        calls.val = calls.val + 1
        33.0
      },
    ),
    "ct_run_delegate_with_callbacks",
  )
  let attrs2 = need(
    @CoreFoundation.cf_dictionary_from_pairs([(key, del_cb.raw().as_cftype())]),
    "attrs2",
  )
  let s2 = need(@CoreFoundation.cfstring_from_string(obj_replacement), "s2")
  let attr2 = need(
    @CoreFoundation.cf_attributed_string_create(s2.raw(), attrs2.raw()),
    "attr2",
  )
  let line2 = need(
    @CoreText.ct_line_create_with_attributed_string(attr2.raw()),
    "line2",
  )
  let (w2, a2, d2, _l2) = @CoreText.ct_line_get_typographic_bounds(line2.raw())
  assert_true(calls.val >= 3)
  assert_true((w2 - 33.0).abs() < 1.0e-6)
  assert_true((a2 - 14.0).abs() < 1.0e-6)
  assert_true((d2 - 5.0).abs() < 1.0e-6)
  line2.release()
  attr2.release()
  attrs2.release()
  del_cb.release()
}

///|
test "CoreText: ct_attributed_string_create and CTFramesetter safe constructors" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 18.0),
    "Helvetica 18",
  )
  let attr = need(
    @CoreText.ct_attributed_string_create("Hello Holt!", font.raw()),
    "ct_attributed_string_create",
  )
  let fs1 = need(
    @CoreText.CTFramesetter::create_with_attributed_string_safe(attr.raw()),
    "CTFramesetter::create_with_attributed_string_safe",
  )
  let fs2 = need(
    @CoreText.ct_framesetter_with_attributed_string(attr.raw()),
    "ct_framesetter_with_attributed_string",
  )
  let path = need(
    @CoreGraphics.cg_path_with_rect(
      @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
    ),
    "path",
  )
  let frame = need(
    fs1
    .raw()
    .create_frame(@CoreFoundation.CFRange::new(0L, 11L), path.raw(), None),
    "frame",
  )
  assert_true(
    @CoreFoundation.cf_array_count(@CoreText.ct_frame_get_lines(frame.raw())) >=
    1L,
  )
  frame.release()
  path.release()
  fs2.release()
  fs1.release()
  attr.release()
  font.release()
}

///|
test "CoreText: ct_measure_line and ct_measure_lines_batch match CTLine bounds" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 16.0),
    "Helvetica 16",
  )
  let sample = "Hello CoreText! "
  let attr = need(
    @CoreText.ct_attributed_string_create(sample, font.raw()),
    "attr",
  )
  let line = need(
    @CoreText.ct_line_create_with_attributed_string(attr.raw()),
    "line",
  )
  let (expected_w, expected_a, expected_d, expected_l) = @CoreText.ct_line_get_typographic_bounds(
    line.raw(),
  )
  let expected_tw = @CoreText.ct_line_get_trailing_whitespace_width(line.raw())

  let single = @CoreText.ct_measure_line(font.raw(), sample)
  assert_true((single.width - expected_w).abs() < 1.0e-6)
  assert_true((single.ascent - expected_a).abs() < 1.0e-6)
  assert_true((single.descent - expected_d).abs() < 1.0e-6)
  assert_true((single.leading - expected_l).abs() < 1.0e-6)
  assert_true((single.trailing_whitespace - expected_tw).abs() < 1.0e-6)
  assert_true(single.line_height() > 14.0)
  assert_true(single.trailing_whitespace > 0.0)

  let texts = ["", "A", "Hello", "Hello CoreText!", "中文排版测试"]
  let batch = @CoreText.ct_measure_lines_batch(font.raw(), texts)
  assert_eq(batch.length(), 5)
  assert_eq(batch[0].width, 0.0)
  assert_true(batch[1].width > 0.0)
  assert_true(batch[2].width > batch[1].width)
  assert_true(batch[3].width > batch[2].width)
  assert_true(batch[4].width > 0.0)

  // Zero-alloc batch_into
  let fixed_texts = FixedArray::from_array(texts)
  let raw_out = FixedArray::make(5 * 5, 0.0)
  let count = @CoreText.ct_measure_lines_batch_into(
    font.raw(),
    fixed_texts,
    raw_out,
  )
  assert_eq(count, 5)
  assert_eq(raw_out[2 * 5], batch[2].width)
  assert_eq(raw_out[4 * 5], batch[4].width)

  line.release()
  attr.release()
  font.release()
}

///|
test "CoreText: ct_measure_frame and ct_measure_frames_batch wrap and clamp lines" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 14.0),
    "Helvetica 14",
  )
  let para = "The quick brown fox jumps over the lazy dog repeatedly across lines."
  let single = @CoreText.ct_measure_line(font.raw(), para)
  let wrapped = @CoreText.ct_measure_frame(font.raw(), para, 100.0)
  assert_true(wrapped.line_count >= 2)
  assert_true(wrapped.width <= 102.0)
  assert_true(wrapped.height > single.line_height() * 1.5)
  assert_eq(wrapped.fit_utf16_len, para.length())

  let one_line = @CoreText.ct_measure_frame(
    font.raw(),
    para,
    100.0,
    max_lines=1,
  )
  assert_eq(one_line.line_count, 1)
  assert_true(
    one_line.fit_utf16_len > 0 && one_line.fit_utf16_len < para.length(),
  )

  let batch = @CoreText.ct_measure_frames_batch(font.raw(), ["Short", para], [
    200.0, 90.0,
  ])
  assert_eq(batch.length(), 2)
  assert_eq(batch[0].line_count, 1)
  assert_true(batch[1].line_count >= 3)

  font.release()
}

///|
test "CoreText: Scoped-GIL parallel line and frame shaping match serial batch" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 15.0),
    "Helvetica 15",
  )
  let n = 128
  let texts : Array[String] = Array(capacity=n)
  let widths : Array[Double] = Array(capacity=n)
  for i in 0..<n {
    let s = if i % 7 == 0 {
      ""
    } else if i % 5 == 0 {
      "并行 CoreText 排版测试 #\{i} — multi-word text line"
    } else {
      "The quick brown fox jumps over lazy dog #\{i} with extra spacing "
    }
    texts.push(s)
    widths.push(if i % 3 == 0 { 110.0 } else { 180.0 })
  }

  let serial_lines = @CoreText.ct_measure_lines_batch(font.raw(), texts)
  let par_lines_auto = @CoreText.ct_measure_lines_parallel(font.raw(), texts)
  let par_lines_1 = @CoreText.ct_measure_lines_parallel(
    font.raw(),
    texts,
    max_threads=1,
  )
  let par_lines_4 = @CoreText.ct_measure_lines_parallel(
    font.raw(),
    texts,
    max_threads=4,
  )
  assert_eq(par_lines_auto.length(), n)
  assert_eq(par_lines_1.length(), n)
  assert_eq(par_lines_4.length(), n)
  for i in 0..<n {
    assert_true(
      (par_lines_auto[i].width - serial_lines[i].width).abs() < 1.0e-9,
    )
    assert_true(
      (par_lines_auto[i].ascent - serial_lines[i].ascent).abs() < 1.0e-9,
    )
    assert_true((par_lines_1[i].width - serial_lines[i].width).abs() < 1.0e-9)
    assert_true((par_lines_4[i].width - serial_lines[i].width).abs() < 1.0e-9)
    assert_true(
      (par_lines_4[i].trailing_whitespace - serial_lines[i].trailing_whitespace).abs() <
      1.0e-9,
    )
  }

  let fixed_texts = FixedArray::from_array(texts)
  let out_into = FixedArray::make(n * 5, 0.0)
  assert_eq(
    @CoreText.ct_measure_lines_parallel_into(
      font.raw(),
      fixed_texts,
      out_into,
      max_threads=4,
    ),
    n,
  )
  assert_true((out_into[5] - serial_lines[1].width).abs() < 1.0e-9)

  let serial_frames = @CoreText.ct_measure_frames_batch(
    font.raw(),
    texts,
    widths,
    max_lines=3,
  )
  let par_frames = @CoreText.ct_measure_frames_parallel(
    font.raw(),
    texts,
    widths,
    max_lines=3,
    max_threads=4,
  )
  assert_eq(par_frames.length(), n)
  for i in 0..<n {
    assert_eq(par_frames[i].line_count, serial_frames[i].line_count)
    assert_eq(par_frames[i].fit_utf16_len, serial_frames[i].fit_utf16_len)
    assert_true((par_frames[i].width - serial_frames[i].width).abs() < 1.0e-9)
    assert_true((par_frames[i].height - serial_frames[i].height).abs() < 1.0e-9)
  }

  let fixed_widths = FixedArray::from_array(widths)
  let out_frames_into = FixedArray::make(n * 7, 0.0)
  assert_eq(
    @CoreText.ct_measure_frames_parallel_into(
      font.raw(),
      fixed_texts,
      fixed_widths,
      1.0e7,
      0,
      out_frames_into,
      max_threads=2,
    ),
    n,
  )
  assert_true(out_frames_into[7 + 5] >= 1.0)
  font.release()
}

///|
test "CTFontManager file and directory registration helpers" {
  assert_false(@CoreText.ct_register_font_file("/nonexistent/path/font.ttf"))
  assert_eq(@CoreText.ct_register_fonts_in_dir("/nonexistent/fonts/dir"), 0)
}

///|
test "P2-10: ct_measure_frames_batch and parallel tolerate NaN and +Inf constraints" {
  let font = need(
    @CoreText.ct_font_with_name("Helvetica", 14.0),
    "Helvetica 14",
  )
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let texts = ["Hello world", "Second line", "Third"]
  let widths = [nan, pos_inf, neg_inf]

  let serial = @CoreText.ct_measure_frames_batch(
    font.raw(),
    texts,
    widths,
    max_height=nan,
  )
  assert_eq(serial.length(), 3)
  for m in serial {
    assert_true(m.width > 0.0 && !m.width.is_nan() && !m.width.is_inf())
    assert_true(m.height > 0.0 && !m.height.is_nan() && !m.height.is_inf())
    assert_true(m.line_count >= 1)
  }

  let par = @CoreText.ct_measure_frames_parallel(
    font.raw(),
    texts,
    widths,
    max_height=pos_inf,
    max_threads=2,
  )
  assert_eq(par.length(), 3)
  for i in 0..<3 {
    assert_eq(par[i].line_count, serial[i].line_count)
    assert_true((par[i].width - serial[i].width).abs() < 1.0e-6)
    assert_true((par[i].height - serial[i].height).abs() < 1.0e-6)
  }
  font.release()
}
