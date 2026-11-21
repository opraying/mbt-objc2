///|
/// Black-box ColorSync. No objc2 `src/tests` (lib.rs only). Offline
/// profile work: named sRGB / Display P3 profiles (description, verify,
/// gamut / matrix predicates, header, MD5, gamma), `CopyData` ->
/// `ColorSyncProfileCreate` round-trip, mutable-profile tag set / copy /
/// remove, and a `ColorSyncTransformCreate` profile sequence.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn named(name : @CoreFoundation.CFType?) -> @Objc2Runtime.CFRetained[
  @ColorSync.ColorSyncProfile,
] {
  need(
    @ColorSync.adopt_colorsyncprofile_retained(
      @ColorSync.color_sync_profile_create_with_name(need(name, "profile name")),
    ),
    "ColorSyncProfileCreateWithName",
  )
}

///|
test "ColorSync sRGB profile" {
  let prof = need(@ColorSync.color_sync_srgb_profile(), "sRGB")
  let desc = need(
    @ColorSync.color_sync_profile_copy_description_string(prof.raw()),
    "description",
  )
  assert_true(@CoreFoundation.cfstring_length(desc.raw()) > 0L)
}

///|
test "ColorSync mutable profile" {
  let prof = need(
    @ColorSync.adopt_colorsyncmutableprofile_retained(
      @ColorSync.color_sync_profile_create_mutable(),
    ),
    "mutable",
  )
  assert_true(@ColorSync.color_sync_profile_get_type_id() > 0UL)
  assert_false(prof.is_released())
}

///|
test "named sRGB and Display P3 profiles: description, predicates, header, MD5" {
  let srgb = named(@ColorSync.k_color_sync_srgb_profile())
  let p3 = named(@ColorSync.k_color_sync_display_p3_profile())
  let s = srgb.raw()
  assert_eq(@CoreFoundation.cf_get_type_id(s.as_cftype()), @ColorSync.color_sync_profile_get_type_id())
  let desc = need(@ColorSync.color_sync_profile_copy_description_string(s), "desc")
  assert_true(@CoreFoundation.cfstring_to_string(desc.raw()).contains("sRGB"))
  let p3_desc = need(@ColorSync.color_sync_profile_copy_description_string(p3.raw()), "p3 desc")
  assert_true(@CoreFoundation.cfstring_to_string(p3_desc.raw()).contains("P3"))
  assert_true(@ColorSync.color_sync_profile_verify(s))
  assert_true(@ColorSync.color_sync_profile_is_matrix_based(s))
  assert_false(@ColorSync.color_sync_profile_is_wide_gamut(s))
  assert_true(@ColorSync.color_sync_profile_is_wide_gamut(p3.raw()))
  assert_false(@ColorSync.color_sync_profile_is_pq_based(s))
  assert_false(@ColorSync.color_sync_profile_is_hlg_based(s))
  // ICC header is 128 bytes.
  let header = need(@ColorSync.color_sync_profile_copy_header(s), "header")
  assert_eq(@CoreFoundation.cf_data_length(header.raw()), 128L)
  let gamma = @ColorSync.color_sync_profile_estimate_gamma(s)
  assert_true(gamma > 2.0 && gamma < 2.5)
  let md5 = @ColorSync.color_sync_profile_get_md5(s)
  let p3_md5 = @ColorSync.color_sync_profile_get_md5(p3.raw())
  assert_eq(md5, @ColorSync.color_sync_profile_get_md5(s))
  assert_true(md5 != p3_md5)
}

///|
test "ColorSyncProfileCopyData -> ColorSyncProfileCreate round-trip" {
  let srgb = named(@ColorSync.k_color_sync_srgb_profile())
  let data = need(@ColorSync.color_sync_profile_copy_data(srgb.raw()), "data")
  assert_true(@CoreFoundation.cf_data_length(data.raw()) > 128L)
  let back = need(
    @ColorSync.adopt_colorsyncprofile_retained(
      @ColorSync.color_sync_profile_create(data.raw()),
    ),
    "ColorSyncProfileCreate",
  )
  assert_eq(
    @ColorSync.color_sync_profile_get_md5(back.raw()),
    @ColorSync.color_sync_profile_get_md5(srgb.raw()),
  )
  let a = need(@ColorSync.color_sync_profile_copy_description_string(srgb.raw()), "a")
  let b = need(@ColorSync.color_sync_profile_copy_description_string(back.raw()), "b")
  assert_true(@CoreFoundation.cf_equal(a.raw(), b.raw()))
  // Garbage bytes are not a profile.
  let junk = need(@CoreFoundation.cf_data_from_bytes(b"not an icc profile"), "junk")
  assert_true(
    @ColorSync.adopt_colorsyncprofile(@ColorSync.color_sync_profile_create(junk.raw()))
    is None,
  )
}

///|
test "mutable profile copy: set, copy, contains, and remove a tag" {
  let srgb = named(@ColorSync.k_color_sync_srgb_profile())
  let m = need(
    @ColorSync.adopt_colorsyncmutableprofile_retained(
      @ColorSync.color_sync_profile_create_mutable_copy(srgb.raw()),
    ),
    "mutable copy",
  )
  let as_profile = @ColorSync.ColorSyncProfile::from_cftype(m.raw().as_cftype())
  let sig = need(@CoreFoundation.cfstring_from_string("mbt0"), "sig")
  let payload = need(@CoreFoundation.cf_data_from_bytes(b"\x00\x01\x02\x03moonbit"), "payload")
  assert_false(@ColorSync.color_sync_profile_contains_tag(as_profile, sig.raw()))
  @ColorSync.color_sync_profile_set_tag(m.raw(), sig.raw(), payload.raw())
  assert_true(@ColorSync.color_sync_profile_contains_tag(as_profile, sig.raw()))
  let got = need(@ColorSync.color_sync_profile_copy_tag(as_profile, sig.raw()), "tag")
  assert_eq(@CoreFoundation.cf_data_to_bytes(got.raw()), b"\x00\x01\x02\x03moonbit")
  let sigs = need(@ColorSync.color_sync_profile_copy_tag_signatures(as_profile), "sigs")
  let mut found = false
  for i in 0L..<@CoreFoundation.cf_array_count(sigs.raw()) {
    let s = need(@CoreFoundation.cf_array_get_value(sigs.raw(), i), "sig[i]")
    if @CoreFoundation.cfstring_to_string(s) == "mbt0" {
      found = true
    }
  }
  assert_true(found)
  @ColorSync.color_sync_profile_remove_tag(m.raw(), sig.raw())
  assert_false(@ColorSync.color_sync_profile_contains_tag(as_profile, sig.raw()))
  // The source profile is untouched.
  assert_false(@ColorSync.color_sync_profile_contains_tag(srgb.raw(), sig.raw()))
  let desc_sig = need(@ColorSync.k_color_sync_sig_profile_description_tag(), "desc tag")
  assert_true(@ColorSync.color_sync_profile_contains_tag(srgb.raw(), desc_sig))
}

///|
test "ColorSyncTransformCreate keeps its profile sequence" {
  let srgb = named(@ColorSync.k_color_sync_srgb_profile())
  let p3 = named(@ColorSync.k_color_sync_display_p3_profile())
  let key_profile = need(@ColorSync.k_color_sync_profile(), "kColorSyncProfile")
  let key_intent = need(@ColorSync.k_color_sync_rendering_intent(), "intent")
  let key_tag = need(@ColorSync.k_color_sync_transform_tag(), "tag")
  let src = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (key_profile, srgb.raw().as_cftype()),
      (key_intent, need(@ColorSync.k_color_sync_rendering_intent_perceptual(), "perc")),
      (key_tag, need(@ColorSync.k_color_sync_transform_device_to_pcs(), "d2p")),
    ]),
    "src dict",
  )
  let dst = need(
    @CoreFoundation.cf_dictionary_from_pairs([
      (key_profile, p3.raw().as_cftype()),
      (key_intent, need(@ColorSync.k_color_sync_rendering_intent_perceptual(), "perc")),
      (key_tag, need(@ColorSync.k_color_sync_transform_pcs_to_device(), "p2d")),
    ]),
    "dst dict",
  )
  let seq = need(@CoreFoundation.cf_array_from_values([src.raw(), dst.raw()]), "seq")
  let xf = need(
    @ColorSync.adopt_colorsynctransform_retained(
      @ColorSync.color_sync_transform_create(Some(seq.raw()), None),
    ),
    "ColorSyncTransformCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(xf.raw().as_cftype()),
    @ColorSync.color_sync_transform_get_type_id(),
  )
  let got = @ColorSync.color_sync_transform_get_profile_sequence(xf.raw()).unwrap()
  assert_eq(@CoreFoundation.cf_array_count(got), 2L)
}

///|
test "ColorSync constants" {
  assert_eq(@ColorSync.COLORSYNC_MD5_LENGTH, 16L)
  assert_eq(@ColorSync.kColorSync32BitFloat, 7U)
  assert_eq(@ColorSync.kColorSyncAlphaNoneSkipFirst, 6U)
  assert_eq(@ColorSync.kColorSyncByteOrder32Big, 16384U)
  assert_eq(
    @CoreFoundation.cfstring_to_string(need(@ColorSync.k_color_sync_srgb_profile(), "sRGB")),
    "com.apple.ColorSync.sRGB",
  )
  assert_true(@ColorSync.color_sync_api_version() > 0)
}