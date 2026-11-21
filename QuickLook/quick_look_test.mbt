///|
/// Black-box QuickLook. No objc2 `src/tests`. macOS: QLThumbnail C API
/// (create / size / options / URL / image) and the QLPreviewReply value
/// objects. The QLThumbnail C functions are macOS-only; their bindings
/// resolve at run time, so the iOS Simulator binary links and those tests
/// return early there (`has_qlthumbnail`).
/// Skip: QLPreviewControllerDelegate
/// previewController:frameForPreviewItem:inSourceView: (CGRect return plus a
/// `UIView **` out-param) = Not yet (struct return with id out-param).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn has_qlthumbnail() -> Bool {
  @Objc2Runtime.symbol_available(b"QLThumbnailCreate")
}

///|
test "QLThumbnail create from system plist" {
  guard has_qlthumbnail() else {
    // Unavailable platform: the typed fallback returns 0, not a crash.
    assert_eq(@QuickLook.ql_thumbnail_get_type_id(), 0UL)
    return
  }
  assert_true(@QuickLook.ql_thumbnail_get_type_id() > 0UL)
  let url = need(
    @CoreFoundation.cf_url_from_file_path(
      b"/System/Library/CoreServices/SystemVersion.plist", is_directory=false),
    "plist url",
  )
  let thumb = need(
    @QuickLook.adopt_qlthumbnail_retained(
      @QuickLook.ql_thumbnail_create(
        @CoreFoundation.cf_null(),
        url.raw(),
        @CoreFoundation.CGSize::new(32.0, 32.0),
        @CoreFoundation.cf_null(),
      ),
    ),
    "QLThumbnailCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(@QuickLook.qlthumbnail_as_cftype(thumb.raw())),
    @QuickLook.ql_thumbnail_get_type_id(),
  )
  assert_true(@QuickLook.ql_thumbnail_get_maximum_size(thumb.raw()).width > 0.0)
  assert_eq(
    @QuickLook.ql_thumbnail_get_maximum_size(thumb.raw()),
    @CoreFoundation.CGSize::new(32.0, 32.0),
  )
  assert_false(@QuickLook.ql_thumbnail_is_cancelled(thumb.raw()))
  let copied = need(
    @QuickLook.ql_thumbnail_copy_document_url(thumb.raw()),
    "QLThumbnailCopyDocumentURL",
  )
  let s = @CoreFoundation.cfurl_get_string(copied.raw())
  assert_true(@CoreFoundation.cfstring_length(s) > 0L)
  assert_true(@CoreFoundation.cfstring_to_string(s).has_suffix("SystemVersion.plist"))
}
///|
test "QLThumbnailImageCreate renders a PNG thumbnail" {
  guard has_qlthumbnail() else { return }
  let url = need(
    @CoreFoundation.cf_url_from_file_path(
      b"/System/Library/CoreServices/Dock.app/Contents/Resources/url@2x.png", is_directory=false),
    "png url",
  )
  let img = @CoreGraphics.adopt_cgimage_retained(
    @QuickLook.ql_thumbnail_image_create(
      @CoreFoundation.cf_null(),
      url.raw(),
      @CoreFoundation.CGSize::new(64.0, 64.0),
      @CoreFoundation.cf_null(),
    ),
  )
  assert_true(img is Some(_))
  // A missing file yields no thumbnail.
  let missing = need(
    @CoreFoundation.cf_url_from_file_path(b"/nonexistent/objc2-missing.png", is_directory=false),
    "missing url",
  )
  assert_true(
    @CoreGraphics.adopt_cgimage(
      @QuickLook.ql_thumbnail_image_create(
        @CoreFoundation.cf_null(),
        missing.raw(),
        @CoreFoundation.CGSize::new(64.0, 64.0),
        @CoreFoundation.cf_null(),
      ),
    )
    is None,
  )
}

///|
test "QLPreviewReply and QLPreviewReplyAttachment value objects" {
  let url = need(
    @Foundation.NSURL::from_file_path(@Foundation.NSString::of("/System/Library/CoreServices/SystemVersion.plist")),
    "url",
  )
  let reply = need(
    need(@QuickLook.QLPreviewReply::alloc(), "alloc").init_with_file_url(url),
    "QLPreviewReply",
  )
  reply.set_title(@Foundation.NSString::of("System Version"))
  assert_eq(need(reply.title(), "title").to_str(), "System Version")
  reply.set_string_encoding(4UL) // NSUTF8StringEncoding
  assert_eq(reply.string_encoding(), 4UL)

  let png = need(@UniformTypeIdentifiers.ut_type_png(), "UTTypePNG")
  let att = need(
    need(@QuickLook.QLPreviewReplyAttachment::alloc(), "alloc").init_with_data_content_type(
      need(@Foundation.NSData::from_bytes(b"\x89PNG"), "data"),
      png,
    ),
    "QLPreviewReplyAttachment",
  )
  assert_eq(need(att.data(), "data").to_bytes(), b"\x89PNG")
  assert_eq(
    need(need(att.content_type(), "contentType").identifier(), "identifier").to_str(),
    "public.png",
  )
  reply.set_attachments(
    @Foundation.NSDictionaryOf::from_pairs([(@Foundation.NSString::of("img"), att)]),
  )
  assert_eq(need(reply.attachments(), "attachments").len(), 1)
}