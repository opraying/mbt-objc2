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
fn le_u32(b : Bytes) -> Int {
  b[0].to_int() | (b[1].to_int() << 8) | (b[2].to_int() << 16) |
  (b[3].to_int() << 24)
}

///|
test "HIShape empty create copy" {
  let empty = need(
    @ApplicationServices.adopt_hishape_retained(@ApplicationServices.hi_shape_create_empty()),
    "HIShapeCreateEmpty",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(empty.raw()))
  assert_eq(
    @CoreFoundation.cf_get_type_id(@ApplicationServices.hishape_as_cftype(empty.raw())),
    @ApplicationServices.hi_shape_get_type_id(),
  )
  let copy = need(
    @ApplicationServices.adopt_hishape_retained(@ApplicationServices.hi_shape_create_copy(empty.raw())),
    "HIShapeCreateCopy",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(copy.raw()))
  let union = need(
    @ApplicationServices.adopt_hishape_retained(
      @ApplicationServices.hi_shape_create_union(empty.raw(), copy.raw()),
    ),
    "HIShapeCreateUnion",
  )
  assert_true(@ApplicationServices.hi_shape_is_empty(union.raw()))
}

///|
test "PMPrintSettings copies, page range, collate, job name" {
  let settings = need(
    @ApplicationServices.adopt_pmprintsettings(@ApplicationServices.pm_create_print_settings()),
    "PMCreatePrintSettings",
  )
  let ok = @ApplicationServices.kPMNoError
  assert_eq(@ApplicationServices.pm_set_copies(settings, 3, false), ok)
  let copies = Bytes::make(4, 0)
  assert_eq(@ApplicationServices.pm_get_copies(settings, copies), ok)
  assert_eq(le_u32(copies), 3)

  assert_eq(@ApplicationServices.pm_set_page_range(settings, 2, 9), ok)
  // `UInt32 *first, UInt32 *last`: a trailing run of outs, returned.
  let (st, lo, hi) = @ApplicationServices.pm_get_page_range(settings)
  assert_eq(st, ok)
  assert_eq((lo, hi), (2, 9))

  assert_eq(@ApplicationServices.pm_set_collate(settings, true), ok)
  let (st, collate) = @ApplicationServices.pm_get_collate(settings)
  assert_eq(st, ok)
  assert_true(collate)

  let name = need(@CoreFoundation.cf_string_from_utf8(b"objc2 job"), "name")
  assert_eq(@ApplicationServices.pm_print_settings_set_job_name(settings, name.raw()), ok)
  let got = @ApplicationServices.pm_print_settings_get_job_name(settings)
  assert_eq(@CoreFoundation.cfstring_to_string(got), "objc2 job")
  assert_eq(@ApplicationServices.pm_release(@Objc2Runtime.CFType::from_ptr(settings.as_ptr())), ok)
}

///|
test "PMPrintSettings data representation round-trip" {
  let settings = need(
    @ApplicationServices.adopt_pmprintsettings(@ApplicationServices.pm_create_print_settings()),
    "PMCreatePrintSettings",
  )
  let ok = @ApplicationServices.kPMNoError
  assert_eq(@ApplicationServices.pm_set_copies(settings, 7, false), ok)
  assert_eq(
    @ApplicationServices.pm_set_duplex(
      settings,
      @ApplicationServices.kPMDuplexNoTumble,
    ),
    ok,
  )
  let data = need(
    @Objc2Runtime.CFRetained::adopt(
      @ApplicationServices.pm_print_settings_create_data_representation(
        settings,
        @ApplicationServices.PMDataFormat::xml_default(),
      ),
    ),
    "PMPrintSettingsCreateDataRepresentation",
  )
  assert_true(@CoreFoundation.cf_data_length(data.raw()) > 0L)
  let back = need(
    @ApplicationServices.adopt_pmprintsettings(
      @ApplicationServices.pm_print_settings_create_with_data_representation(data.raw()),
    ),
    "PMPrintSettingsCreateWithDataRepresentation",
  )
  let copies = Bytes::make(4, 0)
  assert_eq(@ApplicationServices.pm_get_copies(back, copies), ok)
  assert_eq(le_u32(copies), 7)
  let duplex = Ref(0U)
  assert_eq(@ApplicationServices.pm_get_duplex(back, duplex), ok)
  assert_eq(duplex.val, @ApplicationServices.kPMDuplexNoTumble)
  assert_eq(@ApplicationServices.pm_release(@Objc2Runtime.CFType::from_ptr(back.as_ptr())), ok)
  assert_eq(@ApplicationServices.pm_release(@Objc2Runtime.CFType::from_ptr(settings.as_ptr())), ok)
}

///|
test "PMPageFormat scale and orientation" {
  let format = need(
    @ApplicationServices.adopt_pmpageformat(@ApplicationServices.pm_create_page_format()),
    "PMCreatePageFormat",
  )
  let ok = @ApplicationServices.kPMNoError
  assert_eq(@ApplicationServices.pm_set_scale(format, 150.0), ok)
  let scale = Ref(0.0)
  assert_eq(@ApplicationServices.pm_get_scale(format, scale), ok)
  assert_eq(scale.val, 150.0)
  assert_eq(
    @ApplicationServices.pm_set_orientation(
      format,
      @ApplicationServices.kPMLandscape.reinterpret_as_int().to_uint16(),
      false,
    ),
    ok,
  )
  let orient : Ref[UInt16] = Ref(0)
  assert_eq(@ApplicationServices.pm_get_orientation(format, orient), ok)
  assert_eq(
    orient.val.to_int(),
    @ApplicationServices.kPMLandscape.reinterpret_as_int(),
  )
  assert_eq(@ApplicationServices.pm_release(@Objc2Runtime.CFType::from_ptr(format.as_ptr())), ok)
}

///|
test "AXTextMarker and AXTextMarkerRange from bytes" {
  let start = need(
    @ApplicationServices.adopt_axtextmarker(
      @ApplicationServices.ax_text_marker_create(
        @CoreFoundation.cf_null(),
        b"hello",
        5L,
      ),
    ),
    "AXTextMarkerCreate",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(start), 5L)
  let end_ = need(
    @ApplicationServices.adopt_axtextmarker(
      @ApplicationServices.ax_text_marker_create(
        @CoreFoundation.cf_null(),
        b"world!!",
        7L,
      ),
    ),
    "AXTextMarkerCreate end",
  )
  let range = need(
    @ApplicationServices.adopt_axtextmarkerrange(
      @ApplicationServices.ax_text_marker_range_create(
        @CoreFoundation.cf_null(),
        start,
        end_,
      ),
    ),
    "AXTextMarkerRangeCreate",
  )
  let s2 = need(
    @ApplicationServices.adopt_axtextmarker(
      @ApplicationServices.ax_text_marker_range_copy_start_marker(range),
    ),
    "copy start",
  )
  let e2 = need(
    @ApplicationServices.adopt_axtextmarker(
      @ApplicationServices.ax_text_marker_range_copy_end_marker(range),
    ),
    "copy end",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(s2), 5L)
  assert_eq(@ApplicationServices.ax_text_marker_get_length(e2), 7L)
  let range2 = need(
    @ApplicationServices.adopt_axtextmarkerrange(
      @ApplicationServices.ax_text_marker_range_create_with_bytes(
        @CoreFoundation.cf_null(),
        b"ab",
        2L,
        b"abc",
        3L,
      ),
    ),
    "AXTextMarkerRangeCreateWithBytes",
  )
  let e3 = need(
    @ApplicationServices.adopt_axtextmarker(
      @ApplicationServices.ax_text_marker_range_copy_end_marker(range2),
    ),
    "copy end 2",
  )
  assert_eq(@ApplicationServices.ax_text_marker_get_length(e3), 3L)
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