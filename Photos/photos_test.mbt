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
  let opts = @Photos.PHFetchOptions::new()
  assert_true(
    @Photos.PHAsset::is_subclass_of_class(@Foundation.NSObject::class_cls()),
  )
  let pred = @Foundation.NSPredicate::predicate_with_format(
    @Foundation.NSString::of("mediaType == 1"),
  )
  opts.set_predicate(Some(pred))
  assert_eq(
    need(opts.predicate(), "predicate").predicate_format(),
    "mediaType == 1",
  )
  let sort = @Foundation.NSSortDescriptor::sort_descriptor_with_key(
    Some(@Foundation.NSString::of("creationDate")),
    ascending=false,
  )
  opts.set_sort_descriptors(Some(@Foundation.NSArrayOf::from_array([sort])))
  let sorts = need(opts.sort_descriptors(), "sortDescriptors")
  assert_eq(sorts.len(), 1)
  let back = @Foundation.NSSortDescriptor::from_object(
    need(sorts.get(0), "s0").as_object(),
  )
  assert_eq(need(back.key(), "key"), "creationDate")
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
  let o = @Photos.PHImageRequestOptions::new()
  o.set_delivery_mode(
    @Photos.PHImageRequestOptionsDeliveryModeHighQualityFormat,
  )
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
  let v = @Photos.PHVideoRequestOptions::new()
  v.set_delivery_mode(2L)
  assert_eq(v.delivery_mode(), 2L)
  v.set_network_access_allowed(true)
  assert_true(v.is_network_access_allowed())
  let l = @Photos.PHLivePhotoRequestOptions::new()
  l.set_delivery_mode(@Photos.PHImageRequestOptionsDeliveryModeFastFormat)
  assert_eq(l.delivery_mode(), 2L)
  let r = @Photos.PHAssetResourceRequestOptions::new()
  r.set_network_access_allowed(true)
  assert_true(r.is_network_access_allowed())
  let e = @Photos.PHContentEditingInputRequestOptions::new()
  e.set_skips_display_size_image(true)
  assert_true(e.skips_display_size_image())
}

///|
test "PHAssetResourceCreationOptions filename and UTType" {
  let c = @Photos.PHAssetResourceCreationOptions::new()
  c.set_original_filename(Some(@Foundation.NSString::of("IMG_0001.HEIC")))
  assert_eq(need(c.original_filename(), "originalFilename"), "IMG_0001.HEIC")
  c.set_uniform_type_identifier(Some(@Foundation.NSString::of("public.jpeg")))
  assert_eq(need(c.uniform_type_identifier(), "uti"), "public.jpeg")
  let heic = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier("public.heic"),
    "UTType heic",
  )
  c.set_content_type(Some(heic))
  assert_eq(need(c.content_type(), "contentType").identifier(), "public.heic")
  c.set_should_move_file(true)
  assert_true(c.should_move_file())
}

///|
test "PHAdjustmentData round-trip" {
  let adj = @Photos.PHAdjustmentData::alloc().init_with_format_identifier(
    @Foundation.NSString::of("com.example.filter"),
    format_version=@Foundation.NSString::of("1.2"),
    data=@Foundation.NSData::from_bytes(b"{\"exposure\":0.5}"),
  )
  assert_eq(adj.format_identifier(), "com.example.filter")
  assert_eq(adj.format_version(), "1.2")
  assert_eq(adj.data().to_bytes(), b"{\"exposure\":0.5}")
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
