///|
/// Black-box MediaAccessibility. No objc2 `src/tests` (lib.rs only).
/// Read-only caption appearance queries (display type, colors, opacities,
/// font descriptor, profiles, the `MACaptionAppearanceBehavior *` out
/// slot), image caption write / read on a temporary PNG, and the
/// characteristic / notification constants. No user caption preference is
/// changed.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn cf_str(cf : @Objc2Runtime.CFType?, what : String) -> String {
  @CoreFoundation.cfstring_to_string(need(cf, what))
}

///|
test "caption metadata tag path" {
  let path = need(
    @MediaAccessibility.ma_image_captioning_copy_metadata_tag_path(),
    "MAImageCaptioningCopyMetadataTagPath",
  )
  assert_true(@CoreFoundation.cfstring_length(path.raw()) > 0L)
}

///|
test "MACaptionAppearance read-only queries and behavior out-param" {
  let user = @MediaAccessibility.kMACaptionAppearanceDomainUser
  let display = @MediaAccessibility.ma_caption_appearance_get_display_type(user)
  assert_true(display.0 >= 0L && display.0 <= 2L)
  // The behavior slot starts as garbage; the call must overwrite it with
  // UseValue (0) or UseContentIfAvailable (1).
  let behavior = Ref(@MediaAccessibility.MACaptionAppearanceBehavior(-1L))
  let opacity = @MediaAccessibility.ma_caption_appearance_get_foreground_opacity(
    user,
    Some(behavior),
  )
  assert_true(opacity >= 0.0 && opacity <= 1.0)
  let b = behavior.val
  assert_true(
    b == @MediaAccessibility.MACaptionAppearanceBehavior::use_value() ||
    b == @MediaAccessibility.MACaptionAppearanceBehavior::use_content_if_available(),
  )
  let bg = @MediaAccessibility.ma_caption_appearance_get_background_opacity(
    user,
    None,
  )
  assert_true(bg >= 0.0 && bg <= 1.0)
  let size = @MediaAccessibility.ma_caption_appearance_get_relative_character_size(
    user,
    None,
  )
  assert_true(size > 0.0)
  let edge = @MediaAccessibility.ma_caption_appearance_get_text_edge_style(
    user,
    None,
  )
  assert_true(edge.0 >= 0L && edge.0 <= 5L)
  let color = @CoreGraphics.adopt_cgcolor(
    @MediaAccessibility.ma_caption_appearance_copy_foreground_color(
      user,
      None,
    ),
  )
  assert_true(color is Some(_))
  let font = @CoreText.adopt_ctfontdescriptor(
    @MediaAccessibility.ma_caption_appearance_copy_font_descriptor_for_style(
      user,
      None,
      @MediaAccessibility.kMACaptionAppearanceFontStyleDefault,
    ),
  )
  assert_true(font is Some(_))
}

///|
test "MACaptionAppearance languages and profiles" {
  let langs = need(
    @MediaAccessibility.ma_caption_appearance_copy_selected_languages(
        @MediaAccessibility.kMACaptionAppearanceDomainUser,
      ),
    "MACaptionAppearanceCopySelectedLanguages",
  )
  assert_true(@CoreFoundation.cf_array_count(langs.raw()) >= 0L)
  let ids = need(
    @MediaAccessibility.ma_caption_appearance_copy_profile_ids(),
    "MACaptionAppearanceCopyProfileIDs",
  )
  let n = @CoreFoundation.cf_array_count(ids.raw())
  assert_true(n > 0L)
  let active = need(
    @MediaAccessibility.ma_caption_appearance_copy_active_profile_id(),
    "MACaptionAppearanceCopyActiveProfileID",
  )
  assert_true(@CoreFoundation.cfstring_length(active.raw()) > 0L)
  let first = need(@CoreFoundation.cf_array_get_value(ids.raw(), 0L), "profile 0")
  let name = need(
    @MediaAccessibility.ma_caption_appearance_copy_profile_name(first),
    "MACaptionAppearanceCopyProfileName",
  )
  assert_true(@CoreFoundation.cfstring_length(name.raw()) > 0L)
}

///|
test "MAImageCaptioning set / copy caption on a PNG file" {
  let path = "/tmp/objc2-media-accessibility-caption.png"
  let png = need(
    @Foundation.NSData::from_bytes(
      b"\x89\x50\x4e\x47\x0d\x0a\x1a\x0a\x00\x00\x00\x0d\x49\x48\x44\x52\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00\x90\x77\x53\xde\x00\x00\x00\x0c\x49\x44\x41\x54\x78\x9c\x63\xf8\xcf\xc0\x00\x00\x03\x01\x01\x00\xc9\xfe\x92\xef\x00\x00\x00\x00\x49\x45\x4e\x44\xae\x42\x60\x82",
    ),
    "png",
  )
  assert_true(png.write_to_file_atomically(@Foundation.NSString::of(path), true))
  let url = need(
    @CoreFoundation.cf_url_from_file_path(@Foundation.NSString::of(path).to_bytes(), is_directory=false),
    "CFURL",
  )
  let caption = need(@CoreFoundation.cf_string_from_utf8(b"A single red pixel"), "caption")
  assert_true(@MediaAccessibility.ma_image_captioning_set_caption(url.raw(), Some(caption.raw())))
  let got = need(
    @MediaAccessibility.ma_image_captioning_copy_caption(url.raw()),
    "MAImageCaptioningCopyCaption",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(got.raw()), "A single red pixel")
  let fm = need(@Foundation.NSFileManager::default_manager(), "file manager")
  ignore(fm.remove_item_at_path_error(@Foundation.NSString::of(path)))
}

///|
test "MediaAccessibility constants match the headers" {
  assert_eq(
    cf_str(
      @MediaAccessibility.ma_media_characteristic_describes_music_and_sound_for_accessibility(),
      "describes music",
    ),
    "public.accessibility.describes-music-and-sound",
  )
  assert_eq(
    cf_str(
      @MediaAccessibility.ma_media_characteristic_transcribes_spoken_dialog_for_accessibility(),
      "transcribes",
    ),
    "public.accessibility.transcribes-spoken-dialog",
  )
  assert_eq(
    cf_str(
      @MediaAccessibility.ma_media_characteristic_describes_video_for_accessibility(),
      "describes video",
    ),
    "public.accessibility.describes-video",
  )
  assert_true(
    cf_str(
      @MediaAccessibility.k_ma_caption_appearance_settings_changed_notification(),
      "settings changed",
    ).length() >
    0,
  )
  assert_eq(@MediaAccessibility.kMACaptionAppearanceDomainVideoConferencing, 2L)
  assert_eq(@MediaAccessibility.kMACaptionAppearanceDisplayTypeAlwaysOn, 2L)
  assert_eq(@MediaAccessibility.kMACaptionAppearanceFontStyleSmallCapital, 7L)
  assert_eq(@MediaAccessibility.kMACaptionAppearanceTextEdgeStyleDropShadow, 5L)
  ignore(@MediaAccessibility.ma_dim_flashing_lights_enabled())
}