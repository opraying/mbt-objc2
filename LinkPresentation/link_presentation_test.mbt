///|
/// Black-box LinkPresentation. No objc2 `src/tests` (lib.rs only).
/// Offline: `LPLinkMetadata` properties, `NSCopying` and `NSSecureCoding`
/// round-trips, `LPLinkView` carrying metadata, `LPMetadataProvider`
/// settings (no fetch: that needs the network), and the error constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "LPLinkMetadata title and url" {
  let meta = need(@LinkPresentation.LPLinkMetadata::new(), "LPLinkMetadata")
  let title = need(@Foundation.NSString::from_str(b"objc2"), "title")
  meta.set_title(Some(title))
  match meta.title() {
    None => abort("title")
    Some(t) => assert_true(t.is_equal(title))
  }
  let url_s = need(
    @Foundation.NSString::from_str(b"https://example.com/"),
    "url str",
  )
  let url = need(@Foundation.NSURL::url_with_string(url_s), "url")
  meta.set_url(Some(url))
  match meta.url() {
    None => abort("url")
    Some(u) =>
      match u.absolute_string() {
        None => abort("absoluteString")
        Some(a) => assert_true(a.length() > 0UL)
      }
  }
}

///|
test "LPMetadataProvider timeout" {
  let p = need(@LinkPresentation.LPMetadataProvider::new(), "provider")
  p.set_timeout(5.0)
  assert_eq(p.timeout(), 5.0)
}
///|
fn sample_metadata() -> @LinkPresentation.LPLinkMetadata {
  let meta = need(@LinkPresentation.LPLinkMetadata::new(), "LPLinkMetadata")
  meta.set_title(Some(@Foundation.NSString::of("MoonBit objc2")))
  meta.set_url(Some(need(@Foundation.NSURL::parse("https://example.com/page"), "url")))
  meta.set_original_url(
    Some(need(@Foundation.NSURL::parse("https://example.com/p?ref=1"), "orig")),
  )
  meta.set_remote_video_url(
    Some(need(@Foundation.NSURL::parse("https://example.com/v.mp4"), "video")),
  )
  meta
}

///|
fn check_sample(meta : @LinkPresentation.LPLinkMetadata) -> Unit raise {
  assert_eq(need(meta.title(), "title").to_str(), "MoonBit objc2")
  assert_eq(need(meta.url(), "url").absolute_str(), Some("https://example.com/page"))
  assert_eq(
    need(meta.original_url(), "originalURL").absolute_str(),
    Some("https://example.com/p?ref=1"),
  )
  assert_eq(
    need(meta.remote_video_url(), "remoteVideoURL").absolute_str(),
    Some("https://example.com/v.mp4"),
  )
}

///|
test "LPLinkMetadata copy keeps every field" {
  let meta = sample_metadata()
  check_sample(meta)
  let copied : @LinkPresentation.LPLinkMetadata = need(
    @Objc2Runtime.cast(need(meta.as_nsobject().copy(), "copy")),
    "cast LPLinkMetadata",
  )
  check_sample(copied)
}

///|
test "LPLinkMetadata NSSecureCoding round-trip" {
  let meta = sample_metadata()
  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      meta.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive returned nil")
  }
  let obj = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      @LinkPresentation.LPLinkMetadata::class(),
      data,
    ) {
    Some(o) => o
    None => abort("unarchive returned nil")
  }
  let back : @LinkPresentation.LPLinkMetadata = need(
    @Objc2Runtime.cast(obj),
    "cast LPLinkMetadata",
  )
  check_sample(back)
}

///|
test "LPLinkView initWithMetadata: exposes the same metadata" {
  let meta = sample_metadata()
  let view = need(
    need(@LinkPresentation.LPLinkView::alloc(), "alloc").init_with_metadata(meta),
    "LPLinkView",
  )
  check_sample(need(view.metadata(), "view.metadata"))
  let other = need(@LinkPresentation.LPLinkMetadata::new(), "other")
  other.set_title(Some(@Foundation.NSString::of("replaced")))
  view.set_metadata(other)
  assert_eq(need(need(view.metadata(), "metadata").title(), "title").to_str(), "replaced")
}

///|
test "LPMetadataProvider shouldFetchSubresources round-trip" {
  let p = need(@LinkPresentation.LPMetadataProvider::new(), "provider")
  p.set_should_fetch_subresources(false)
  assert_false(p.should_fetch_subresources())
  p.set_should_fetch_subresources(true)
  assert_true(p.should_fetch_subresources())
  p.set_timeout(0.5)
  assert_eq(p.timeout(), 0.5)
}

///|
test "LinkPresentation error constants match LPError.h" {
  assert_eq(need(@LinkPresentation.lp_error_domain(), "LPErrorDomain").to_str(), "LPErrorDomain")
  assert_eq(@LinkPresentation.LPErrorUnknown, 1L)
  assert_eq(@LinkPresentation.LPErrorMetadataFetchFailed, 2L)
  assert_eq(@LinkPresentation.LPErrorMetadataFetchCancelled, 3L)
  assert_eq(@LinkPresentation.LPErrorMetadataFetchTimedOut, 4L)
  assert_eq(@LinkPresentation.LPErrorMetadataFetchNotAllowed, 5L)
}