///|
/// Black-box ShazamKit. No objc2 `src/tests`; offline only: signature
/// generation from an `AVAudioPCMBuffer`, signature data round-trip,
/// `SHMediaItem` properties dictionary, `SHCustomCatalog` add reference /
/// data round-trip / write + reload from a temp file, `SHRange`, invalid
/// data error paths, error codes vs `SHError.h`. No matching against the
/// Shazam service (network) and no microphone. No `/* skip */` in
/// generated. `AVAudioPCMBuffer` / `AVAudioTime` args are typed
/// `NSObject` in `appendBuffer:atTime:error:`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// Signature of `seconds` of 48 kHz mono silence.
fn silence_signature(
  seconds : Int,
) -> @ShazamKit.SHSignature raise @Objc2Runtime.CocoaError {
  let format = need(
    need(@AVFAudio.AVAudioFormat::alloc(), "alloc").init_standard_format_with_sample_rate_channels(
      48000.0, 1,
    ),
    "AVAudioFormat",
  )
  let frames = 48000U * seconds.reinterpret_as_uint()
  let buf = need(
    need(@AVFAudio.AVAudioPCMBuffer::alloc(), "alloc").init_with_pcm_format_frame_capacity(
      format, frames,
    ),
    "AVAudioPCMBuffer",
  )
  buf.set_frame_length(frames)
  let gen = need(@ShazamKit.SHSignatureGenerator::new(), "SHSignatureGenerator")
  gen.append_buffer_at_time_error(@AVFAudio.AVAudioPCMBuffer::from_object(buf.as_object()), None)
  need(gen.signature(), "signature")
}

///|
fn media_item(title : String, artist : String) -> @ShazamKit.SHMediaItem {
  need(
    @ShazamKit.SHMediaItem::media_item_with_properties(
      @Foundation.NSDictionary::of_pairs([
        (need(@ShazamKit.sh_media_item_title(), "title key"), @Foundation.NSString::of(title)),
        (need(@ShazamKit.sh_media_item_artist(), "artist key"), @Foundation.NSString::of(artist)),
        (need(@ShazamKit.sh_media_item_isrc(), "isrc key"), @Foundation.NSString::of("USRC17607839")),
      ]),
    ),
    "SHMediaItem",
  )
}

///|
test "SHSignature and SHSession" {
  let sig = need(@ShazamKit.SHSignature::new(), "SHSignature")
  assert_eq(sig.duration(), 0.0)
  let session = need(@ShazamKit.SHSession::new(), "SHSession")
  let cat = need(session.catalog(), "catalog")
  assert_true(cat.minimum_query_signature_duration() > 0.0)
  assert_true(
    cat.maximum_query_signature_duration() >= cat.minimum_query_signature_duration(),
  )
}

///|
test "SHSignatureGenerator and data representation round-trip" {
  let sig = silence_signature(3)
  assert_true((sig.duration() - 3.0).abs() < 0.1)
  let data = need(sig.data_representation(), "dataRepresentation")
  assert_true(data.len() > 0L)
  let back = need(
    @ShazamKit.SHSignature::signature_with_data_representation_error(data),
    "signatureWithDataRepresentation",
  )
  assert_true((back.duration() - sig.duration()).abs() < 0.001)
  assert_eq(need(back.data_representation(), "data'").to_bytes(), data.to_bytes())
}

///|
test "SHSignature from garbage data is an error" {
  let rejected = try
    @ShazamKit.SHSignature::signature_with_data_representation_error(
      need(@Foundation.NSData::from_bytes(b"not a signature"), "data"),
    )
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "SHMediaItem properties" {
  let item = media_item("Moon Song", "The Bits")
  assert_eq(need(item.title(), "title").to_str(), "Moon Song")
  assert_eq(need(item.artist(), "artist").to_str(), "The Bits")
  assert_eq(need(item.isrc(), "isrc").to_str(), "USRC17607839")
  assert_true(item.subtitle() is None)
  let v = need(
    item.value_for_property(need(@ShazamKit.sh_media_item_title(), "key")),
    "valueForProperty",
  )
  assert_true(v.is_equal(@Foundation.NSString::of("Moon Song").as_nsobject()))
}

///|
test "SHCustomCatalog add, data round-trip, write and reload" {
  let catalog = need(@ShazamKit.SHCustomCatalog::new(), "SHCustomCatalog")
  let sig = silence_signature(4)
  catalog.add_reference_signature_representing_media_items_error(
    sig,
    @Foundation.NSArrayOf::from_array([media_item("Moon Song", "The Bits")]),
  )
  let data = need(catalog.data_representation(), "dataRepresentation")
  assert_true(data.len() > 0L)
  let copy = need(
    need(@ShazamKit.SHCustomCatalog::alloc(), "alloc").init_with_data_representation_error(data),
    "initWithDataRepresentation",
  )
  assert_true(need(copy.data_representation(), "data'").len() > 0L)

  let url = need(
    @Foundation.NSURL::file_url_with_path(
      @Foundation.NSString::of("/tmp/objc2-shazamkit-test.shazamcatalog"),
    ),
    "url",
  )
  catalog.write_to_url_error(url)
  let reloaded = need(@ShazamKit.SHCustomCatalog::new(), "SHCustomCatalog")
  reloaded.add_custom_catalog_from_url_error(url)
  assert_true(need(reloaded.data_representation(), "reloaded data").len() > 0L)
}

///|
test "SHRange and error codes" {
  let r = need(@ShazamKit.SHRange::range_with_lower_bound_upper_bound(1.5, 4.25), "SHRange")
  assert_eq(r.lower_bound(), 1.5)
  assert_eq(r.upper_bound(), 4.25)
  assert_eq(@ShazamKit.SHErrorCodeInvalidAudioFormat, 100L)
  assert_eq(@ShazamKit.SHErrorCodeSignatureDurationInvalid, 201L)
  assert_eq(@ShazamKit.SHErrorCodeCustomCatalogInvalidURL, 301L)
  assert_eq(@ShazamKit.SHErrorCodeMediaItemFetchFailed, 600L)
  assert_eq(need(@ShazamKit.sh_error_domain(), "SHErrorDomain").to_str(), "com.apple.ShazamKit")
}