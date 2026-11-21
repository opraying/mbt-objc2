///|
/// Black-box CoreServices. Upstream `#[test]`: `src/files.rs` `alignment`
/// (HFSUniStr255 is 2-aligned) -> not mapped: the Files module is
/// `skipped = true` in translation-config.toml, so HFSUniStr255 is not
/// emitted anywhere in our API. Otherwise offline round-trips: UTType
/// (LaunchServices), CarbonCore fixed-point math, text encodings, Unicode
/// collation, UTC date conversion, and FSEvents event ids.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// CarbonCore (FixMath, TextEncoding, UCCompareText, UTCDateTime) is macOS
/// only. Its bindings resolve at run time, so the iOS Simulator binary links
/// and returns zero there; those tests return early off macOS.
fn has_carbon_core() -> Bool {
  @Objc2Runtime.symbol_available(b"FixRatio")
}

///|
fn ascii(s : String) -> Bytes {
  Bytes::from_array(s.to_array().map(c => c.to_int().to_byte()))
}

///|
fn cfstr(s : String) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFType] {
  need(@CoreFoundation.cf_string_from_utf8(ascii(s)), s)
}

///|
fn utf16(s : String) -> Bytes {
  let out : Array[Byte] = []
  for c in s {
    out.push((c.to_int() & 0xFF).to_byte())
    out.push((c.to_int() >> 8).to_byte())
  }
  Bytes::from_array(out)
}

///|
fn le32(b : Bytes) -> Int {
  b[0].to_int() | (b[1].to_int() << 8) | (b[2].to_int() << 16) |
  (b[3].to_int() << 24)
}

///|
test "UTType png from filename extension" {
  let tag_class = cfstr("public.filename-extension")
  let tag = cfstr("png")
  let uti = need(
    @CoreServices.ut_type_create_preferred_identifier_for_tag(
        tag_class.raw(),
        tag.raw(),
        None,
      ),
    "UTTypeCreatePreferredIdentifierForTag",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(uti.raw()), "public.png")
  assert_true(@CoreServices.ut_type_is_declared(uti.raw()))
  assert_false(@CoreServices.ut_type_is_dynamic(uti.raw()))
  let desc = need(
    @CoreServices.ut_type_copy_description(uti.raw()),
    "UTTypeCopyDescription",
  )
  assert_true(@CoreFoundation.cfstring_length(desc.raw()) > 0L)
}

///|
test "UTType conformance, equality, and preferred tags" {
  let png = need(@CoreServices.k_ut_type_png(), "kUTTypePNG")
  let image = need(@CoreServices.k_ut_type_image(), "kUTTypeImage")
  let jpeg = need(@CoreServices.k_ut_type_jpeg(), "kUTTypeJPEG")
  assert_eq(@CoreFoundation.cfstring_to_string(png), "public.png")
  assert_true(@CoreServices.ut_type_conforms_to(png, image))
  assert_false(@CoreServices.ut_type_conforms_to(image, png))
  assert_false(@CoreServices.ut_type_equal(png, jpeg))
  let png2 = cfstr("public.png")
  assert_true(@CoreServices.ut_type_equal(png, png2.raw()))
  let mime = need(
    @CoreServices.ut_type_copy_preferred_tag_with_class(
        jpeg,
        need(@CoreServices.k_ut_tag_class_mime_type(), "kUTTagClassMIMEType"),
      ),
    "UTTypeCopyPreferredTagWithClass",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(mime.raw()), "image/jpeg")
  let ext = need(
    @CoreServices.ut_type_copy_preferred_tag_with_class(
        png,
        need(@CoreServices.k_ut_tag_class_filename_extension(), "ext class"),
      ),
    "preferred extension",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(ext.raw()), "png")
  // Unknown extension -> dynamic type.
  let dyn_uti = need(
    @CoreServices.ut_type_create_preferred_identifier_for_tag(
        need(@CoreServices.k_ut_tag_class_filename_extension(), "ext class"),
        cfstr("objc2-no-such-ext").raw(),
        None,
      ),
    "dynamic UTI",
  )
  assert_true(@CoreServices.ut_type_is_dynamic(dyn_uti.raw()))
  assert_true(@CoreFoundation.cfstring_to_string(dyn_uti.raw()).has_prefix("dyn."))
}

///|
test "FixMul 16.16" {
  guard has_carbon_core() else { return }
  // 1.0 * 2.0 == 2.0 in 16.16 fixed.
  assert_eq(@CoreServices.fix_mul(65536, 131072), 131072)
}

///|
test "FixMath: ratios, division, Frac, and double conversion" {
  guard has_carbon_core() else { return }
  assert_eq(@CoreServices.fix_ratio(1, 2), 0x8000)
  assert_eq(@CoreServices.fix_div(0x30000, 0x20000), 0x18000) // 3 / 2 = 1.5
  assert_eq(@CoreServices.fix_round(0x18000), 2)
  assert_eq(@CoreServices.fix2_long(0x28000), 3)
  assert_eq(@CoreServices.x2_fix(2.25), 0x24000)
  assert_eq(@CoreServices.fix2_x(0x24000), 2.25)
  // Fract is 2.30: 1.0 == 0x40000000; sqrt(0.25) == 0.5.
  assert_eq(@CoreServices.fix2_frac(0x10000), 0x40000000)
  assert_eq(@CoreServices.frac2_fix(0x40000000), 0x10000)
  assert_eq(@CoreServices.frac_sqrt(0x10000000), 0x20000000)
  assert_eq(@CoreServices.frac2_x(@CoreServices.x2_frac(0.75)), 0.75)
  assert_eq(@CoreServices.frac_mul(0x20000000, 0x20000000), 0x10000000)
}

///|
test "TextEncoding create / decompose and internet names" {
  guard has_carbon_core() else { return }
  let utf8 = @CoreServices.create_text_encoding(
    @CoreServices.kTextEncodingUnicodeDefault,
    @CoreServices.kTextEncodingDefaultVariant,
    @CoreServices.kUnicodeUTF8Format,
  )
  assert_eq(@CoreServices.get_text_encoding_base(utf8), @CoreServices.kTextEncodingUnicodeDefault)
  assert_eq(@CoreServices.get_text_encoding_format(utf8), @CoreServices.kUnicodeUTF8Format)
  // Str255 (Pascal) output buffer.
  let name = Bytes::make(256, b'\x00')
  assert_eq(
    @CoreServices.tec_get_text_encoding_internet_name(
      @CoreServices.TextEncoding(@CoreServices.kTextEncodingISOLatin1),
      name,
    ),
    0,
  )
  let len = name[0].to_int()
  let got = StringBuilder()
  for i = 1; i <= len; i = i + 1 {
    got.write_char(name[i].to_int().unsafe_to_char())
  }
  assert_eq(got.to_string().to_lower(), "iso-8859-1")
  // And back: Pascal "UTF-8" -> TextEncoding.
  let pname = b"\x05UTF-8"
  let out = Ref(@CoreServices.TextEncoding(0U))
  assert_eq(@CoreServices.tec_get_text_encoding_from_internet_name(out, pname), 0)
  assert_eq(@CoreServices.get_text_encoding_base(out.val), @CoreServices.kTextEncodingUnicodeDefault)
}

///|
test "UCCompareTextDefault orders UTF-16 text" {
  guard has_carbon_core() else { return }
  let eq = Ref(false)
  let order = Ref(0)
  let a = utf16("apple")
  let b = utf16("banana")
  let opts = @CoreServices.kUCCollateStandardOptions
  assert_eq(@CoreServices.uc_compare_text_default(opts, a, 5UL, b, 6UL, eq, order), 0)
  assert_false(eq.val)
  assert_true(order.val < 0)
  assert_eq(@CoreServices.uc_compare_text_default(opts, b, 6UL, a, 5UL, eq, order), 0)
  assert_true(order.val > 0)
  // Case differs under standard options, equal with the case-insensitive mask.
  let a2 = utf16("Apple")
  assert_eq(@CoreServices.uc_compare_text_default(opts, a, 5UL, a2, 5UL, eq, order), 0)
  assert_false(eq.val)
  let ci = opts | @CoreServices.kUCCollateCaseInsensitiveMask
  assert_eq(@CoreServices.uc_compare_text_default(ci, a, 5UL, a2, 5UL, eq, order), 0)
  assert_true(eq.val)
}

///|
test "UTCDateTime: CFAbsoluteTime <-> local_secs seconds since 1904 round-trip" {
  guard has_carbon_core() else { return }
  // Seconds are local time since 1904-01-01; 2001-01-01 UTC is 3061152000 s
  // after 1904-01-01 UTC, so the result is that plus the zone offset (<= 14 h).
  let secs = Bytes::make(4, b'\x00')
  assert_eq(@CoreServices.uc_convert_cf_absolute_time_to_seconds(0.0, secs), 0)
  let local_secs = le32(secs).reinterpret_as_uint().to_int64()
  assert_true((local_secs - 3061152000L).abs() <= 14L * 3600L)
  let cf = Ref(0.0)
  assert_eq(
    @CoreServices.uc_convert_seconds_to_cf_absolute_time(
      le32(secs).reinterpret_as_uint() + 86400U,
      cf,
    ),
    0,
  )
  assert_eq(cf.val, 86400.0)
}

///|
test "FSEvents current event id is monotonic" {
  let a = @CoreServices.fs_events_get_current_event_id()
  let b = @CoreServices.fs_events_get_current_event_id()
  assert_true(a > 0UL)
  assert_true(b >= a)
}