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
  seconds : Int32,
) -> @ShazamKit.SHSignature raise @Objc2Runtime.CocoaError {
  let format = need(
    @AVFAudio.AVAudioFormat::alloc().init_standard_format_with_sample_rate_channels(
      48000.0, 1,
    ),
    "AVAudioFormat",
  )
  let frames = 48000U * seconds.reinterpret_as_uint()
  let buf = need(
    @AVFAudio.AVAudioPCMBuffer::alloc().init_with_pcm_format(
      format,
      frame_capacity=frames,
    ),
    "AVAudioPCMBuffer",
  )
  buf.set_frame_length(frames)
  let gen = @ShazamKit.SHSignatureGenerator::new()
  gen.append_buffer(@AVFAudio.AVAudioPCMBuffer::from_object(buf.as_object()))
  gen.signature()
}

///|
fn media_item(title : String, artist : String) -> @ShazamKit.SHMediaItem {
  @ShazamKit.SHMediaItem::media_item_with_properties(
    @Foundation.NSDictionary::of_pairs([
      (
        @Foundation.NSString::of(
          need(@ShazamKit.sh_media_item_title(), "title key"),
        ),
        @Foundation.NSString::of(title),
      ),
      (
        @Foundation.NSString::of(
          need(@ShazamKit.sh_media_item_artist(), "artist key"),
        ),
        @Foundation.NSString::of(artist),
      ),
      (
        @Foundation.NSString::of(
          need(@ShazamKit.sh_media_item_isrc(), "isrc key"),
        ),
        @Foundation.NSString::of("USRC17607839"),
      ),
    ]),
  )
}

///|
test "SHSignature and SHSession" {
  let sig = @ShazamKit.SHSignature::new()
  assert_eq(sig.duration(), 0.0)
  let session = @ShazamKit.SHSession::new()
  let cat = session.catalog()
  assert_true(cat.minimum_query_signature_duration() > 0.0)
  assert_true(
    cat.maximum_query_signature_duration() >=
    cat.minimum_query_signature_duration(),
  )
}

///|
test "SHSignatureGenerator and data representation round-trip" {
  let sig = silence_signature(3)
  assert_true((sig.duration() - 3.0).abs() < 0.1)
  let data = sig.data_representation()
  assert_true(data.len() > 0L)
  let back = @ShazamKit.SHSignature::signature_with_data_representation(data)
  assert_true((back.duration() - sig.duration()).abs() < 0.001)
  assert_eq(back.data_representation().to_bytes(), data.to_bytes())
}

///|
test "SHSignature from garbage data is an error" {
  let rejected = try
    @ShazamKit.SHSignature::signature_with_data_representation(
      @Foundation.NSData::from_bytes(b"not a signature"),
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
  assert_eq(need(item.title(), "title"), "Moon Song")
  assert_eq(need(item.artist(), "artist"), "The Bits")
  assert_eq(need(item.isrc(), "isrc"), "USRC17607839")
  assert_true(item.subtitle() is None)
  let v = item.value_for_property(need(@ShazamKit.sh_media_item_title(), "key"))
  assert_true(v.is_equal(@Foundation.NSString::of("Moon Song").as_nsobject()))
}

///|
test "SHCustomCatalog add, data round-trip, write and reload" {
  let catalog = @ShazamKit.SHCustomCatalog::new()
  let sig = silence_signature(4)
  catalog.add_reference_signature(
    sig,
    representing_media_items=@Foundation.NSArrayOf::from_array([
      media_item("Moon Song", "The Bits"),
    ]),
  )
  let data = catalog.data_representation()
  assert_true(data.len() > 0L)
  let copy = @ShazamKit.SHCustomCatalog::alloc().init_with_data_representation(
    data,
  )
  assert_true(copy.data_representation().len() > 0L)

  let url = @Foundation.NSURL::file_url_with_path(
    @Foundation.NSString::of("/tmp/objc2-shazamkit-test.shazamcatalog"),
  )
  catalog.write_to_url(url)
  let reloaded = @ShazamKit.SHCustomCatalog::new()
  reloaded.add_custom_catalog_from_url(url)
  assert_true(reloaded.data_representation().len() > 0L)
}

///|
test "SHRange and error codes" {
  let r = @ShazamKit.SHRange::range_with_lower_bound(1.5, upper_bound=4.25)
  assert_eq(r.lower_bound(), 1.5)
  assert_eq(r.upper_bound(), 4.25)
  assert_eq(@ShazamKit.SHErrorCodeInvalidAudioFormat, 100L)
  assert_eq(@ShazamKit.SHErrorCodeSignatureDurationInvalid, 201L)
  assert_eq(@ShazamKit.SHErrorCodeCustomCatalogInvalidURL, 301L)
  assert_eq(@ShazamKit.SHErrorCodeMediaItemFetchFailed, 600L)
  assert_eq(
    need(@ShazamKit.sh_error_domain(), "SHErrorDomain"),
    "com.apple.ShazamKit",
  )
}
