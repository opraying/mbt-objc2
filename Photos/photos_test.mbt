///|
/// Black-box Photos. No objc2 `src/tests`; offline option / value objects
/// only: `PHFetchOptions` (predicate, sort descriptors, limits, flags),
/// `PHImageRequestOptions` (CGRect crop flatten, modes), video / live
/// photo / resource request options, `PHAssetResourceCreationOptions`
/// with `UTType`, `PHAdjustmentData`, read-only authorization status,
/// enum values vs headers. Never fetches the library or requests access
/// (TCC). No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "PHFetchOptions predicate, sort, limits, flags" {
  let opts = need(@Photos.PHFetchOptions::new(), "PHFetchOptions")
  assert_true(
    @Photos.PHAsset::is_subclass_of_class(@Foundation.NSObject::class_cls()),
  )
  let pred = need(
    @Foundation.NSPredicate::predicate_with_format_argument_array(
      @Foundation.NSString::of("mediaType == 1"),
      None,
    ),
    "NSPredicate",
  )
  opts.set_predicate(Some(pred))
  assert_eq(
    need(need(opts.predicate(), "predicate").predicate_format(), "format").to_str(),
    "mediaType == 1",
  )
  let sort = need(
    @Foundation.NSSortDescriptor::sort_descriptor_with_key_ascending(
      Some(@Foundation.NSString::of("creationDate")),
      false,
    ),
    "NSSortDescriptor",
  )
  opts.set_sort_descriptors(Some(@Foundation.NSArrayOf::from_array([sort])))
  let sorts = need(opts.sort_descriptors(), "sortDescriptors")
  assert_eq(sorts.len(), 1)
  let back = @Foundation.NSSortDescriptor::from_object(need(sorts.get(0), "s0").as_object())
  assert_eq(need(back.key(), "key").to_str(), "creationDate")
  assert_false(back.ascending())

  opts.set_fetch_limit(25UL)
  assert_eq(opts.fetch_limit(), 25UL)
  opts.set_include_hidden_assets(true)
  assert_true(opts.include_hidden_assets())
  opts.set_include_all_burst_assets(true)
  assert_true(opts.include_all_burst_assets())
  opts.set_wants_incremental_change_details(false)
  assert_false(opts.wants_incremental_change_details())
  opts.set_predicate(None)
  assert_true(opts.predicate() is None)
}

///|
test "PHImageRequestOptions modes and normalized crop rect" {
  let o = need(@Photos.PHImageRequestOptions::new(), "PHImageRequestOptions")
  o.set_delivery_mode(@Photos.PHImageRequestOptionsDeliveryModeHighQualityFormat)
  assert_eq(o.delivery_mode(), 1L)
  o.set_resize_mode(2L) // PHImageRequestOptionsResizeModeExact
  assert_eq(o.resize_mode(), 2L)
  let crop = @CoreFoundation.CGRect::new(0.25, 0.25, 0.5, 0.5)
  o.set_normalized_crop_rect(crop)
  assert_eq(o.normalized_crop_rect(), crop)
  assert_eq(o.normalized_crop_rect().size.width, 0.5)
  o.set_network_access_allowed(true)
  assert_true(o.is_network_access_allowed())
  o.set_synchronous(true)
  assert_true(o.is_synchronous())
}

///|
test "video, live photo, resource request options" {
  let v = need(@Photos.PHVideoRequestOptions::new(), "PHVideoRequestOptions")
  v.set_delivery_mode(2L)
  assert_eq(v.delivery_mode(), 2L)
  v.set_network_access_allowed(true)
  assert_true(v.is_network_access_allowed())
  let l = need(@Photos.PHLivePhotoRequestOptions::new(), "PHLivePhotoRequestOptions")
  l.set_delivery_mode(@Photos.PHImageRequestOptionsDeliveryModeFastFormat)
  assert_eq(l.delivery_mode(), 2L)
  let r = need(@Photos.PHAssetResourceRequestOptions::new(), "PHAssetResourceRequestOptions")
  r.set_network_access_allowed(true)
  assert_true(r.is_network_access_allowed())
  let e = need(
    @Photos.PHContentEditingInputRequestOptions::new(),
    "PHContentEditingInputRequestOptions",
  )
  e.set_skips_display_size_image(true)
  assert_true(e.skips_display_size_image())
}

///|
test "PHAssetResourceCreationOptions filename and UTType" {
  let c = need(
    @Photos.PHAssetResourceCreationOptions::new(),
    "PHAssetResourceCreationOptions",
  )
  c.set_original_filename(Some(@Foundation.NSString::of("IMG_0001.HEIC")))
  assert_eq(need(c.original_filename(), "originalFilename").to_str(), "IMG_0001.HEIC")
  c.set_uniform_type_identifier(Some(@Foundation.NSString::of("public.jpeg")))
  assert_eq(need(c.uniform_type_identifier(), "uti").to_str(), "public.jpeg")
  let heic = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(@Foundation.NSString::of("public.heic")),
    "UTType heic",
  )
  c.set_content_type(Some(heic))
  assert_eq(need(need(c.content_type(), "contentType").identifier(), "id").to_str(), "public.heic")
  c.set_should_move_file(true)
  assert_true(c.should_move_file())
}

///|
test "PHAdjustmentData round-trip" {
  let adj = need(
    need(@Photos.PHAdjustmentData::alloc(), "alloc").init_with_format_identifier_format_version_data(
      @Foundation.NSString::of("com.example.filter"),
      @Foundation.NSString::of("1.2"),
      need(@Foundation.NSData::from_bytes(b"{\"exposure\":0.5}"), "data"),
    ),
    "PHAdjustmentData",
  )
  assert_eq(need(adj.format_identifier(), "formatIdentifier").to_str(), "com.example.filter")
  assert_eq(need(adj.format_version(), "formatVersion").to_str(), "1.2")
  assert_eq(need(adj.data(), "data").to_bytes(), b"{\"exposure\":0.5}")
}

///|
test "authorization status read and enum values" {
  let st = @Photos.PHPhotoLibrary::authorization_status_for_access_level(
    @Photos.PHAccessLevelReadWrite,
  )
  assert_true(
    st.0 >= @Photos.PHAuthorizationStatusNotDetermined &&
    st.0 <= @Photos.PHAuthorizationStatusLimited,
  )
  assert_eq(@Photos.PHAuthorizationStatusLimited, 4L)
  assert_eq(@Photos.PHAccessLevelAddOnly, 1L)
  assert_eq(@Photos.PHAssetMediaTypeVideo, 2L)
  assert_eq(@Photos.PHImageContentModeAspectFill, 1L)
  assert_eq(@Photos.PHPhotosErrorUserCancelled, 3072L)
  assert_eq(@Photos.PHPhotosErrorAccessUserDenied, 3311L)
}