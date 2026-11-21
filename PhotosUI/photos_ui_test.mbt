///|
/// Black-box PhotosUI. No objc2 `src/tests` (lib.rs only). The picker
/// runs out of process and needs no photo-library permission, so its
/// configuration objects are fully testable offline: `PHPickerConfiguration`
/// property and `NSCopying` round-trips, `PHPickerFilter` composition,
/// `PHPickerViewController` keeping its configuration (never presented),
/// and `PHLivePhotoView` mute / content-mode properties.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}


///|
/// The out-of-process picker is not offered on tvOS (the classes answer
/// nil there).
fn picker_available() -> Bool {
  if @Objc2Runtime.target_os() is TvOS {
    println("skip: PHPicker unavailable on tvOS")
    return false
  }
  true
}
///|
/// macOS and iOS ship every class these tests use; tvOS, watchOS and
/// visionOS lack some. There a missing class skips the test.
fn platform_has(names : Array[String]) -> Bool {
  if @Objc2Runtime.target_os() is (MacOS | IOS | MacCatalyst) {
    return true
  }
  for n in names {
    if @Objc2Runtime.Class::lookup_str(n) is None {
      println("skip: \{n} unavailable on this platform")
      return false
    }
  }
  true
}

///|
test "PHPickerFilter images" {
  guard picker_available() else { return }
  let filter = need(@PhotosUI.PHPickerFilter::images_filter(), "imagesFilter")
  let cfg = need(@PhotosUI.PHPickerConfiguration::new(), "configuration")
  match @PhotosUI.PHPickerFilter::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  cfg.set_filter(Some(filter))
  assert_true(need(cfg.filter(), "filter").as_nsobject().is_equal(filter.as_nsobject()))
}

///|
test "PHPickerFilter composition and equality" {
  guard picker_available() else { return }
  let images = need(@PhotosUI.PHPickerFilter::images_filter(), "images")
  let videos = need(@PhotosUI.PHPickerFilter::videos_filter(), "videos")
  let live = need(@PhotosUI.PHPickerFilter::live_photos_filter(), "live")
  assert_true(
    images.as_nsobject().is_equal(
      need(@PhotosUI.PHPickerFilter::images_filter(), "images 2").as_nsobject(),
    ),
  )
  assert_false(images.as_nsobject().is_equal(videos.as_nsobject()))
  let any = need(
    @PhotosUI.PHPickerFilter::any_filter_matching_subfilters(
      @Foundation.NSArrayOf::from_array([images, videos]),
    ),
    "any",
  )
  let any2 = need(
    @PhotosUI.PHPickerFilter::any_filter_matching_subfilters(
      @Foundation.NSArrayOf::from_array([images, videos]),
    ),
    "any 2",
  )
  assert_true(any.as_nsobject().is_equal(any2.as_nsobject()))
  let not_live = need(@PhotosUI.PHPickerFilter::not_filter_of_subfilter(live), "not")
  let all = need(
    @PhotosUI.PHPickerFilter::all_filter_matching_subfilters(
      @Foundation.NSArrayOf::from_array([images, not_live]),
    ),
    "all",
  )
  assert_false(all.as_nsobject().is_equal(any.as_nsobject()))
  assert_false(not_live.as_nsobject().is_equal(live.as_nsobject()))
}

///|
test "PHPickerConfiguration property and copy round-trip" {
  guard picker_available() else { return }
  let cfg = need(@PhotosUI.PHPickerConfiguration::new(), "configuration")
  assert_eq(cfg.selection_limit(), 1L)
  cfg.set_selection_limit(0L)
  assert_eq(cfg.selection_limit(), 0L)
  cfg.set_selection_limit(7L)
  cfg.set_selection(@PhotosUI.PHPickerConfigurationSelectionOrdered)
  cfg.set_preferred_asset_representation_mode(
    @PhotosUI.PHPickerConfigurationAssetRepresentationModeCurrent,
  )
  cfg.set_filter(Some(need(@PhotosUI.PHPickerFilter::videos_filter(), "videos")))
  cfg.set_preselected_asset_identifiers(
    @Foundation.NSArrayOf::from_array([@Foundation.NSString::of("asset-1")]),
  )
  assert_eq(cfg.selection(), @PhotosUI.PHPickerConfigurationSelectionOrdered)
  assert_eq(
    cfg.preferred_asset_representation_mode(),
    @PhotosUI.PHPickerConfigurationAssetRepresentationModeCurrent,
  )
  let copied : @PhotosUI.PHPickerConfiguration = need(
    @Objc2Runtime.cast(need(cfg.as_nsobject().copy(), "copy")),
    "cast PHPickerConfiguration",
  )
  assert_eq(copied.selection_limit(), 7L)
  assert_eq(copied.selection(), @PhotosUI.PHPickerConfigurationSelectionOrdered)
  assert_eq(need(copied.preselected_asset_identifiers(), "preselected").len(), 1)
  assert_true(
    need(copied.filter(), "filter").as_nsobject().is_equal(
      need(@PhotosUI.PHPickerFilter::videos_filter(), "videos").as_nsobject(),
    ),
  )
}

///|
test "PHPickerConfiguration mode, capabilities, and metadata options" {
  guard picker_available() else { return }
  let cfg = need(@PhotosUI.PHPickerConfiguration::new(), "configuration")
  let sel = @Objc2Runtime.sel_register(b"setDisabledCapabilities:")
  if !cfg.as_nsobject().responds_to_selector(sel) {
    return
  }
  cfg.set_mode(@PhotosUI.PHPickerModeCompact)
  assert_eq(cfg.mode(), @PhotosUI.PHPickerModeCompact)
  let caps = @PhotosUI.PHPickerCapabilities::search() |
    @PhotosUI.PHPickerCapabilities::staging_area()
  cfg.set_disabled_capabilities(caps)
  assert_eq(cfg.disabled_capabilities().bits(), 3L)
  if cfg.as_nsobject().responds_to_selector(
      @Objc2Runtime.sel_register(b"setMetadataOptions:"),
    ) {
    cfg.set_metadata_options(@PhotosUI.PHPickerMetadataOptions::remove_location())
    assert_eq(cfg.metadata_options(), @PhotosUI.PHPickerMetadataOptions::remove_location())
  }
}

///|
test "PHPickerViewController keeps its configuration (not presented)" {
  guard picker_available() else { return }
  let cfg = need(@PhotosUI.PHPickerConfiguration::new(), "configuration")
  cfg.set_selection_limit(4L)
  cfg.set_filter(Some(need(@PhotosUI.PHPickerFilter::images_filter(), "images")))
  let picker = need(
    need(@PhotosUI.PHPickerViewController::alloc(), "alloc").init_with_configuration(
      cfg,
    ),
    "PHPickerViewController",
  )
  let back = need(picker.configuration(), "configuration")
  assert_eq(back.selection_limit(), 4L)
  assert_true(picker.delegate() is None)
}

///|
test "PHLivePhotoView muted and content mode round-trip" {
  guard platform_has(["PHLivePhotoView"]) else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let view = need(@PhotosUI.PHLivePhotoView::new_on_main(mtm), "PHLivePhotoView")
  assert_true(view.live_photo() is None)
  view.set_muted(true)
  assert_true(view.is_muted())
  view.set_muted(false)
  assert_false(view.is_muted())
  view.set_content_mode(@PhotosUI.PHLivePhotoViewContentModeAspectFill)
  assert_eq(view.content_mode(), @PhotosUI.PHLivePhotoViewContentModeAspectFill)
}

///|
test "PhotosUI constants match headers" {
  assert_eq(@PhotosUI.PHPickerConfigurationSelectionContinuousAndOrdered, 3L)
  assert_eq(@PhotosUI.PHPickerCapabilities::sensitivity_analysis_intervention().bits(), 16L)
  assert_eq(@PhotosUI.PHPickerMetadataOptions::remove_captions().bits(), 2L)
  assert_eq(@PhotosUI.PHLivePhotoViewPlaybackStyleHint, 2L)
  assert_eq(@PhotosUI.PHProjectCreationSourceProjectExtension, 26L)
}