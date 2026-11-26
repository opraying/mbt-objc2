///|
/// Black-box MediaToolbox. No objc2 `src/tests`. `MTFormatNames.h` localized
/// names for media types / subtypes (an unknown four-char code comes back as
/// its own text), and the audio-processing-tap type ID and flag constants.
/// `MTRegisterProfessionalVideoWorkflowFormatReaders` is macOS-only but bound
/// as a direct `extern "C"` symbol, so calling it breaks the ios-sim link
/// (translator hole); it is not called here. Creating a tap
/// needs a `const MTAudioProcessingTapCallbacks *` of C function pointers
/// (typed `CFType`; the callbacks are IMP-like, *Cannot*). No `/* skip */`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn fourcc(s : Bytes) -> UInt32 {
  (s[0].to_uint() << 24) |
  (s[1].to_uint() << 16) |
  (s[2].to_uint() << 8) |
  s[3].to_uint()
}

///|
/// Copy rule: the CFString is owned (`CFRetained`); read it as a `String`.
fn take_string(
  cf : @Objc2Runtime.CFRetained[@CoreFoundation.CFString]?,
  what : String,
) -> String {
  @CoreFoundation.cfstring_to_string(need(cf, what).raw())
}

///|
test "localized name for video media type" {
  // kCMMediaType_Video = 'vide'
  let video = 1986618469U
  assert_eq(fourcc(b"vide"), video)
  assert_true(@MediaToolbox.mt_audio_processing_tap_get_type_id() > 0UL)
  let name = take_string(
    @MediaToolbox.mt_copy_localized_name_for_media_type(video),
    "MTCopyLocalizedNameForMediaType",
  )
  assert_true(name.length() > 0)
  let sound = take_string(
    @MediaToolbox.mt_copy_localized_name_for_media_type(fourcc(b"soun")),
    "MTCopyLocalizedNameForMediaType soun",
  )
  assert_true(sound.length() > 0)
  assert_true(sound != name)
}

///|
test "localized names for subtypes and unknown codes" {
  assert_eq(
    take_string(
      @MediaToolbox.mt_copy_localized_name_for_media_sub_type(
        fourcc(b"vide"),
        fourcc(b"avc1"),
      ),
      "vide/avc1",
    ),
    "H.264",
  )
  let aac = take_string(
    @MediaToolbox.mt_copy_localized_name_for_media_sub_type(
      fourcc(b"soun"),
      fourcc(b"aac "),
    ),
    "soun/aac",
  )
  assert_true(aac.contains("AAC"))
  // Unknown codes fall back to the four-char code itself.
  assert_eq(
    take_string(
      @MediaToolbox.mt_copy_localized_name_for_media_type(fourcc(b"zzzz")),
      "zzzz",
    ),
    "zzzz",
  )
}

///|
test "MTAudioProcessingTap constants" {
  // MTAudioProcessingTap.h
  assert_eq(@MediaToolbox.kMTAudioProcessingTapCreationFlag_PreEffects, 1U)
  assert_eq(@MediaToolbox.kMTAudioProcessingTapCreationFlag_PostEffects, 2U)
  assert_eq(@MediaToolbox.kMTAudioProcessingTapFlag_StartOfStream, 256U)
  assert_eq(@MediaToolbox.kMTAudioProcessingTapFlag_EndOfStream, 512U)
  assert_eq(@MediaToolbox.kMTAudioProcessingTapCallbacksVersion_0, 0)
}
