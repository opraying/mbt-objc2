///|
/// Black-box ApplicationServices. No objc2 `src/tests` (thin `lib.rs`).
/// HIShape create/copy, PMPrintSettings / PMPageFormat set-get and
/// data-representation round-trip, AXTextMarker / AXTextMarkerRange bytes,
/// and HIServices string / enum constants.
/// Skips: none in generate (SpeechSynthesis, ICFileSpec, ppdFile are
/// objc2 toml skips). Not covered: `HIShapeCreateWithRect` / `AXValueCreate`
/// take `const CGRect *` / `const void *` typed as `CFType` (struct
/// pointer argument hole), so no non-empty HIShape or AXValue here.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn le_u32(b : Bytes) -> Int32 {
  b[0].to_int() |
  (b[1].to_int() << 8) |
  (b[2].to_int() << 16) |
  (b[3].to_int() << 24)
}

///|
test "HIShape empty create copy" {
  let empty = need(
    @ApplicationServices.hi_shape_create_empty(),
    "HIShapeCreateEmpty",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(empty.raw()))
  assert_eq(
    @CoreFoundation.cf_get_type_id(
      @ApplicationServices.hishape_as_cftype(empty.raw()),
    ),
    @ApplicationServices.hi_shape_get_type_id(),
  )
  let copy = need(
    @ApplicationServices.hi_shape_create_copy(empty.raw()),
    "HIShapeCreateCopy",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(copy.raw()))
  let union = need(
    @ApplicationServices.hi_shape_create_union(empty.raw(), copy.raw()),
    "HIShapeCreateUnion",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(union.raw()))
}

///|
test "PMPrintSettings copies, page range, collate, job name" {
  let settings = need(
    @ApplicationServices.adopt_pmprintsettings(
      @ApplicationServices.pm_create_print_settings(),
    ),
    "PMCreatePrintSettings",
  )
  @ApplicationServices.pm_set_copies(settings, 3, false)
  let copies = Bytes::make(4, 0)
  @ApplicationServices.pm_get_copies(settings, copies)
  assert_eq(le_u32(copies), 3)

  @ApplicationServices.pm_set_page_range(settings, 2, 9)
  // `UInt32 *first, UInt32 *last`: a trailing run of outs, returned.
  let (lo, hi) = @ApplicationServices.pm_get_page_range(settings)
  assert_eq((lo, hi), (2, 9))

  @ApplicationServices.pm_set_collate(settings, true)
  let collate = @ApplicationServices.pm_get_collate(settings)
  assert_true(collate)

  let name = need(@CoreFoundation.cf_string_from_utf8(b"objc2 job"), "name")
  @ApplicationServices.pm_print_settings_set_job_name(settings, name.raw())
  let got = @ApplicationServices.pm_print_settings_get_job_name(settings)
  assert_eq(@CoreFoundation.cfstring_to_string(got), "objc2 job")
  @ApplicationServices.pm_release(settings.as_ptr())
}

///|
test "PMPrintSettings data representation round-trip" {
  let settings = need(
    @ApplicationServices.adopt_pmprintsettings(
      @ApplicationServices.pm_create_print_settings(),
    ),
    "PMCreatePrintSettings",
  )
  @ApplicationServices.pm_set_copies(settings, 7, false)
  @ApplicationServices.pm_set_duplex(
    settings, @ApplicationServices.kPMDuplexNoTumble,
  )
  let data = need(
    @ApplicationServices.pm_print_settings_create_data_representation(
      settings,
      @ApplicationServices.PMDataFormat::xml_default(),
    ),
    "PMPrintSettingsCreateDataRepresentation",
  )
  assert_true(@CoreFoundation.cf_data_length(data.raw()) > 0L)
  let back = need(
    @ApplicationServices.adopt_pmprintsettings(
      @ApplicationServices.pm_print_settings_create_with_data_representation(
        data.raw(),
      ),
    ),
    "PMPrintSettingsCreateWithDataRepresentation",
  )
  let copies = Bytes::make(4, 0)
  @ApplicationServices.pm_get_copies(back, copies)
  assert_eq(le_u32(copies), 7)
  let duplex = Ref(0U)
  @ApplicationServices.pm_get_duplex(back, duplex)
  assert_eq(duplex.val, @ApplicationServices.kPMDuplexNoTumble)
  @ApplicationServices.pm_release(back.as_ptr())
  @ApplicationServices.pm_release(settings.as_ptr())
}

///|
test "PMPageFormat scale and orientation" {
  let format = need(
    @ApplicationServices.adopt_pmpageformat(
      @ApplicationServices.pm_create_page_format(),
    ),
    "PMCreatePageFormat",
  )
  @ApplicationServices.pm_set_scale(format, 150.0)
  let scale = Ref(0.0)
  @ApplicationServices.pm_get_scale(format, scale)
  assert_eq(scale.val, 150.0)
  @ApplicationServices.pm_set_orientation(
    format,
    @ApplicationServices.kPMLandscape.reinterpret_as_int().to_uint16(),
    false,
  )
  let orient : Ref[UInt16] = Ref(0)
  @ApplicationServices.pm_get_orientation(format, orient)
  assert_eq(
    orient.val.to_int(),
    @ApplicationServices.kPMLandscape.reinterpret_as_int(),
  )
  @ApplicationServices.pm_release(format.as_ptr())
}

///|
test "AXTextMarker and AXTextMarkerRange from bytes" {
  let start = need(
    @ApplicationServices.ax_text_marker_create(b"hello", 5L),
    "AXTextMarkerCreate",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(start.raw()), 5L)
  let end_ = need(
    @ApplicationServices.ax_text_marker_create(b"world!!", 7L),
    "AXTextMarkerCreate end",
  )
  let range = need(
    @ApplicationServices.ax_text_marker_range_create(start.raw(), end_.raw()),
    "AXTextMarkerRangeCreate",
  )
  let s2 = need(
    @ApplicationServices.ax_text_marker_range_copy_start_marker(range.raw()),
    "copy start",
  )
  let e2 = need(
    @ApplicationServices.ax_text_marker_range_copy_end_marker(range.raw()),
    "copy end",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(s2.raw()), 5L)
  assert_eq(@ApplicationServices.ax_text_marker_get_length(e2.raw()), 7L)
  let range2 = need(
    @ApplicationServices.ax_text_marker_range_create_with_bytes(
      b"ab", 2L, b"abc", 3L,
    ),
    "AXTextMarkerRangeCreateWithBytes",
  )
  let e3 = need(
    @ApplicationServices.ax_text_marker_range_copy_end_marker(range2.raw()),
    "copy end 2",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(e3.raw()), 3L)
  assert_true(
    @ApplicationServices.ax_text_marker_get_type_id() !=
    @ApplicationServices.ax_text_marker_range_get_type_id(),
  )
}

///|
test "HIServices constants" {
  let prompt = need(
    @ApplicationServices.k_ax_trusted_check_option_prompt(),
    "kAXTrustedCheckOptionPrompt",
  )
  assert_eq(
    @CoreFoundation.cfstring_to_string(prompt),
    "AXTrustedCheckOptionPrompt",
  )
  let font = need(
    @ApplicationServices.k_ax_font_text_attribute(),
    "kAXFontTextAttribute",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(font), "AXFont")
  assert_eq(@ApplicationServices.kAXValueTypeCGRect, 3U)
  assert_eq(@ApplicationServices.kAXValueTypeCFRange, 4U)
  assert_eq(@ApplicationServices.kPMLandscape, 2U)
}

///|
test "Accessibility trust, selected text, and editable focus helpers" {
  // Never prompt in automated tests; just verify GIL-safe calls do not crash.
  let _ = @ApplicationServices.ax_check_process_trusted(prompt=false)
  let _ = @ApplicationServices.ax_focused_selected_text(timeout_sec=0.05)
  let _ = @ApplicationServices.ax_focused_selection_or_empty(timeout_sec=0.05)
  let _ = @ApplicationServices.ax_focused_element_is_editable(timeout_sec=0.05)
  let rects = @ApplicationServices.ax_focused_selection_line_rects(
    max_rects=16,
    timeout_sec=0.05,
  )
  assert_true(rects.length() <= 16)
  // P2-2: oversized max_rects must clamp cleanly without 32-bit `max_rects * 4` overflow.
  let clamped_rects = @ApplicationServices.ax_focused_selection_line_rects(
    max_rects=0x4000_0000,
    timeout_sec=0.01,
  )
  assert_true(clamped_rects.length() <= 4096)
}
