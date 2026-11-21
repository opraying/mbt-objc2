///|
/// Black-box QuickLookThumbnailing. No objc2 `src/tests` (lib.rs only).
/// Request / reply value objects, a live thumbnail for a PNG written to
/// /tmp (`generateBestRepresentationForRequest:` via the async cover,
/// then saved to a file), and the error / representation enums.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// 1x1 red RGB PNG.
let red_png : Bytes = b"\x89\x50\x4e\x47\x0d\x0a\x1a\x0a\x00\x00\x00\x0d\x49\x48\x44\x52\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00\x90\x77\x53\xde\x00\x00\x00\x0c\x49\x44\x41\x54\x78\x9c\x63\xf8\xcf\xc0\x00\x00\x03\x01\x01\x00\xc9\xfe\x92\xef\x00\x00\x00\x00\x49\x45\x4e\x44\xae\x42\x60\x82"

///|
fn write_png(path : String) -> @Foundation.NSURL {
  let data = need(@Foundation.NSData::from_bytes(red_png), "png")
  if !data.write_to_file_atomically(@Foundation.NSString::of(path), true) {
    abort("write png")
  }
  need(@Foundation.NSURL::file_path(path), "file url")
}

///|
test "QLThumbnailGenerator shared" {
  let gen = need(
    @QuickLookThumbnailing.QLThumbnailGenerator::shared_generator(),
    "sharedGenerator",
  )
  let again = need(
    @QuickLookThumbnailing.QLThumbnailGenerator::shared_generator(),
    "sharedGenerator again",
  )
  assert_true(gen.as_object() == again.as_object())
  match @QuickLookThumbnailing.QLThumbnailGenerator::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
}

///|
test "QLThumbnailGenerationRequest properties round-trip" {
  let url = write_png("/tmp/objc2-qlthumb-props.png")
  let req = need(
    need(@QuickLookThumbnailing.QLThumbnailGenerationRequest::alloc(), "alloc").init_with_file_at_url_size_scale_representation_types(
      url,
      @CoreFoundation.CGSize::new(64.0, 48.0),
      2.0,
      @QuickLookThumbnailing.QLThumbnailGenerationRequestRepresentationTypes::thumbnail(),
    ),
    "initWithFileAtURL:size:scale:representationTypes:",
  )
  assert_eq(req.size(), @CoreFoundation.CGSize::new(64.0, 48.0))
  assert_eq(req.scale(), 2.0)
  assert_eq(req.representation_types().bits(), 4L)
  req.set_minimum_dimension(16.0)
  assert_eq(req.minimum_dimension(), 16.0)
  assert_false(req.icon_mode())
  req.set_icon_mode(true)
  assert_true(req.icon_mode())
  let reply = need(
    @QuickLookThumbnailing.QLThumbnailReply::reply_with_image_file_url(url),
    "replyWithImageFileURL:",
  )
  reply.set_extension_badge(@Foundation.NSString::of("PNG"))
  assert_eq(need(reply.extension_badge(), "extensionBadge").to_str(), "PNG")
}

///|
test "QLThumbnailGenerator renders and saves a thumbnail for a PNG" {
  let url = write_png("/tmp/objc2-qlthumb-src.png")
  let uuid = need(@Foundation.NSUUID::random(), "uuid").to_str()
  let out_path = "/tmp/objc2-qlthumb-out-\{uuid}.png"
  let fm = need(@Foundation.NSFileManager::default_manager(), "file manager")
  @Objc2Runtime.run_async(() => {
    let gen = need(
      @QuickLookThumbnailing.QLThumbnailGenerator::shared_generator(),
      "sharedGenerator",
    )
    let request = () => need(
      need(@QuickLookThumbnailing.QLThumbnailGenerationRequest::alloc(), "alloc").init_with_file_at_url_size_scale_representation_types(
        url,
        @CoreFoundation.CGSize::new(32.0, 32.0),
        1.0,
        @QuickLookThumbnailing.QLThumbnailGenerationRequestRepresentationTypes::all(),
      ),
      "request",
    )
    let rep = need(
      gen.generate_best_representation_for_request_async(request()),
      "no representation",
    )
    // A PNG has a real thumbnail, so the best one is not just an icon.
    assert_eq(
      rep.type_(),
      @QuickLookThumbnailing.QLThumbnailRepresentationTypeThumbnail,
    )
    ignore(rep.content_rect())
    assert_true(@CoreGraphics.adopt_cgimage(rep.cg_image()) is Some(_))
    let png_type = need(
      @UniformTypeIdentifiers.UTType::type_with_identifier(@Foundation.NSString::of("public.png")),
      "UTType public.png",
    )
    // A request is single-use: reusing the one above never completes
    // (same from plain Objective-C).
    gen.save_best_representation_for_request_to_file_at_url_as_content_type_async(
      request(),
      need(@Foundation.NSURL::file_path(out_path), "out url"),
      png_type,
    )
  })
  assert_true(fm.file_exists_at_path(@Foundation.NSString::of(out_path)))
  try ignore(fm.remove_item_at_path_error(@Foundation.NSString::of(out_path))) catch {
    _ => ()
  }
}

///|
test "QLThumbnailErrorDomain and enum values match the headers" {
  assert_eq(
    need(@QuickLookThumbnailing.ql_thumbnail_error_domain(), "domain").to_str(),
    "QLThumbnailErrorDomain",
  )
  assert_eq(@QuickLookThumbnailing.QLThumbnailErrorRequestCancelled, 5L)
  assert_eq(@QuickLookThumbnailing.QLThumbnailErrorNoCachedThumbnail, 2L)
  assert_eq(@QuickLookThumbnailing.QLThumbnailRepresentationTypeThumbnail, 2L)
  assert_eq(@QuickLookThumbnailing.QLThumbnailGenerationRequestRepresentationTypes::all().bits(), -1L)
}
