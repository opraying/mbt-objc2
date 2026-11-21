///|
/// Black-box MediaExtension. No objc2 `src/tests`; offline value objects:
/// `MEFileInfo` (CMTime duration flatten, fragments status, sidecar and
/// constituent names), `METrackInfo` precondition (empty format
/// descriptions -> None), `MEHEVCDependencyInfo`,
/// `MEDecodeFrameOptions`, RAW processing parameters, error / enum values
/// vs headers. The extension-point protocols need a host process.
/// No `/* skip */` in generated. `BOOL *` out params
/// (`hasNeutralValue:`) are typed `Bytes`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn s(x : String) -> @Foundation.NSString {
  @Foundation.NSString::of(x)
}

///|
test "MEFileInfo duration, fragments, sidecar, constituents" {
  let info = need(@MediaExtension.MEFileInfo::new(), "MEFileInfo")
  info.set_duration(@CoreMedia.CMTime::new(600L, 30)) // 20 s, kCMTimeFlags_Valid
  assert_eq(info.duration(), @CoreMedia.CMTime::new(600L, 30))
  assert_eq(info.duration().timescale, 30)
  assert_eq(info.duration().seconds(), 20.0)
  info.set_fragments_status(@MediaExtension.MEFileInfoContainsFragments)
  assert_eq(info.fragments_status(), 1L)
  info.set_sidecar_file_name(Some(s("clip.xmp")))
  assert_eq(need(info.sidecar_file_name(), "sidecar").to_str(), "clip.xmp")
  info.set_sidecar_file_name(None)
  assert_true(info.sidecar_file_name() is None)
  info.set_constituent_file_names(@Foundation.NSArrayOf::from_array([s("a.mov"), s("b.wav")]))
  let names = need(info.constituent_file_names(), "constituentFileNames")
  assert_eq(names.len(), 2)
  assert_eq(
    @Foundation.NSString::from_object(need(names.get(1), "names[1]").as_object()).to_str(),
    "b.wav",
  )
}

///|
test "METrackInfo requires format descriptions" {
  // `-initWithMediaType:trackID:formatDescriptions:` asserts
  // `[formatDescriptions count] > 0`; OBJC2_TRY turns the NSException into
  // None. Building a populated track needs a CMFormatDescription inside an
  // NSArray, which the CF-opaque -> object upcast does not offer yet.
  let vide = 0x76696465U // 'vide'
  let track = need(@MediaExtension.METrackInfo::alloc(), "alloc").init_with_media_type(
    vide,
    track_id=7,
    format_descriptions=@Foundation.NSArray::of(([] : Array[@Foundation.NSObject])),
  )
  assert_true(track is None)
}

///|
test "MEHEVCDependencyInfo and MEDecodeFrameOptions" {
  let dep = need(@MediaExtension.MEHEVCDependencyInfo::new(), "MEHEVCDependencyInfo")
  dep.set_temporal_sub_layer_access(true)
  assert_true(dep.has_temporal_sub_layer_access())
  dep.set_temporal_level(3)
  assert_eq(dep.temporal_level(), 3)
  dep.set_sync_sample_nal_unit_type(19)
  assert_eq(dep.sync_sample_nal_unit_type(), 19)
  dep.set_profile_index(2)
  assert_eq(dep.profile_index(), 2)
  dep.set_level_index(153)
  assert_eq(dep.level_index(), 153)
  // -setConstraintIndicatorFlags: asserts `length != 6` inside a
  // dispatch_sync block (exception escapes libdispatch -> terminate), so the
  // NSData flag setters are not exercised.
  assert_true(dep.constraint_indicator_flags() is None)

  let opts = need(@MediaExtension.MEDecodeFrameOptions::new(), "MEDecodeFrameOptions")
  opts.set_do_not_output_frame(true)
  opts.set_real_time_playback(false)
  assert_true(opts.do_not_output_frame())
  assert_false(opts.real_time_playback())
}

///|
test "MERAWProcessing boolean, integer, and list parameters" {
  let b = need(
    need(@MediaExtension.MERAWProcessingBooleanParameter::alloc(), "alloc").init_with_name_key_description_initial_value_neutral_value(
      s("Denoise"),
      s("denoise"),
      s("Reduce noise"),
      true,
      false,
    ),
    "MERAWProcessingBooleanParameter",
  )
  assert_true(b.initial_value())
  b.set_current_value(false)
  assert_false(b.current_value())
  let (has_neutral, neutral) = b.has_neutral_value()
  assert_true(has_neutral)
  assert_false(neutral)
  let (has_cam, _cam) = b.has_camera_value()
  assert_false(has_cam)
  let base = b.as_merawprocessingparameter()
  assert_eq(need(base.name(), "name").to_str(), "Denoise")
  assert_eq(need(base.key(), "key").to_str(), "denoise")

  let i = need(
    need(@MediaExtension.MERAWProcessingIntegerParameter::alloc(), "alloc").init_with_name(
      s("Sharpness"),
      key=s("sharp"),
      description=s("Edge sharpness"),
      initial_value=5L,
      maximum=10L,
      minimum=0L,
    ),
    "MERAWProcessingIntegerParameter",
  )
  assert_eq(i.maximum_value(), 10L)
  assert_eq(i.minimum_value(), 0L)
  assert_eq(i.initial_value(), 5L)
  i.set_current_value(8L)
  assert_eq(i.current_value(), 8L)

  let el = need(
    need(@MediaExtension.MERAWProcessingListElementParameter::alloc(), "alloc").init_with_name(
      s("Daylight"),
      description=s("5500K"),
      element_id=42L,
    ),
    "MERAWProcessingListElementParameter",
  )
  assert_eq(el.list_element_id(), 42L)
}

///|
test "MediaExtension error and enum values" {
  assert_eq(@MediaExtension.MEErrorUnsupportedFeature, -19320L)
  assert_eq(@MediaExtension.MEErrorEndOfStream, -19329L)
  assert_eq(@MediaExtension.MEErrorReferenceMissing, -19331L)
  assert_eq(@MediaExtension.MEFileInfoCouldContainButDoesNotContainFragments, 2L)
  assert_eq(@MediaExtension.MEFormatReaderParseAdditionalFragmentsStatus::fragments_complete().bits(), 4L)
  assert_eq(@MediaExtension.MEDecodeFrameStatus::frame_dropped().bits(), 1L)
}