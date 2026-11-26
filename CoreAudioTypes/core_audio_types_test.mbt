///|
/// Black-box CoreAudioTypes. No objc2 `#[test]`; spec is `src/base_types.rs`
/// (macOS canonical flags) plus the `CoreAudioBaseTypes.h` values. Types-only
/// framework (`link = false`): generate emits constants, no classes or C
/// functions, so the checks are generated constants vs header encodings and
/// the handwritten cover.
// port-status: accepted

///|
fn fourcc(s : String) -> UInt32 {
  let mut v = 0U
  for c in s {
    v = (v << 8) | c.to_int().reinterpret_as_uint()
  }
  v
}

///|
test "AudioFormatFlags canonical macOS" {
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAGS_CANONICAL,
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_SIGNED_INTEGER |
    @CoreAudioTypes.AUDIO_FORMAT_FLAGS_NATIVE_ENDIAN |
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_PACKED,
  )
  let fraction = @CoreAudioTypes.AUDIO_UNIT_SAMPLE_FRACTION_BITS <<
    @CoreAudioTypes.LINEAR_PCM_FORMAT_FLAGS_SAMPLE_FRACTION_SHIFT.reinterpret_as_int()
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAGS_AUDIO_UNIT_CANONICAL,
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_SIGNED_INTEGER |
    @CoreAudioTypes.AUDIO_FORMAT_FLAGS_NATIVE_ENDIAN |
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_PACKED |
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_NON_INTERLEAVED |
    fraction,
  )
}

///|
test "handwritten cover agrees with generated header constants" {
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_FLOAT,
    @CoreAudioTypes.kAudioFormatFlagIsFloat,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_BIG_ENDIAN,
    @CoreAudioTypes.kAudioFormatFlagIsBigEndian,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_SIGNED_INTEGER,
    @CoreAudioTypes.kAudioFormatFlagIsSignedInteger,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_PACKED,
    @CoreAudioTypes.kAudioFormatFlagIsPacked,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_ALIGNED_HIGH,
    @CoreAudioTypes.kAudioFormatFlagIsAlignedHigh,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAG_IS_NON_INTERLEAVED,
    @CoreAudioTypes.kAudioFormatFlagIsNonInterleaved,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_FLAGS_NATIVE_ENDIAN,
    @CoreAudioTypes.kAudioFormatFlagsNativeEndian,
  )
  assert_eq(
    @CoreAudioTypes.LINEAR_PCM_FORMAT_FLAGS_SAMPLE_FRACTION_SHIFT,
    @CoreAudioTypes.kLinearPCMFormatFlagsSampleFractionShift,
  )
  assert_eq(
    @CoreAudioTypes.AUDIO_FORMAT_LINEAR_PCM,
    @CoreAudioTypes.kAudioFormatLinearPCM,
  )
  // LinearPCM flags alias the AudioFormat flags.
  assert_eq(
    @CoreAudioTypes.kLinearPCMFormatFlagIsFloat, @CoreAudioTypes.kAudioFormatFlagIsFloat,
  )
  assert_eq(
    @CoreAudioTypes.kLinearPCMFormatFlagIsNonMixable, @CoreAudioTypes.kAudioFormatFlagIsNonMixable,
  )
  // kLinearPCMFormatFlagsSampleFractionMask == 0x3F << shift.
  assert_eq(
    @CoreAudioTypes.kLinearPCMFormatFlagsSampleFractionMask,
    0x3FU <<
    @CoreAudioTypes.kLinearPCMFormatFlagsSampleFractionShift.reinterpret_as_int(),
  )
  assert_eq(
    @CoreAudioTypes.kAudioFormatFlagsNativeFloatPacked,
    @CoreAudioTypes.kAudioFormatFlagIsFloat |
    @CoreAudioTypes.kAudioFormatFlagsNativeEndian |
    @CoreAudioTypes.kAudioFormatFlagIsPacked,
  )
  assert_eq(@CoreAudioTypes.kAudioFormatFlagsAreAllClear, 0x80000000U)
}

///|
test "AudioFormatID four-character codes" {
  assert_eq(@CoreAudioTypes.kAudioFormatLinearPCM, fourcc("lpcm"))
  assert_eq(@CoreAudioTypes.kAudioFormatMPEG4AAC, fourcc("aac "))
  assert_eq(@CoreAudioTypes.kAudioFormatMPEG4AAC_HE, fourcc("aach"))
  assert_eq(@CoreAudioTypes.kAudioFormatAppleLossless, fourcc("alac"))
  assert_eq(@CoreAudioTypes.kAudioFormatFLAC, fourcc("flac"))
  assert_eq(@CoreAudioTypes.kAudioFormatOpus, fourcc("opus"))
}

///|
test "AudioTimeStamp flags and AudioChannelLayoutTag encoding" {
  assert_eq(
    @CoreAudioTypes.AudioTimeStampFlags::sample_host_time_valid(),
    @CoreAudioTypes.AudioTimeStampFlags::sample_time_valid() |
    @CoreAudioTypes.AudioTimeStampFlags::host_time_valid(),
  )
  assert_eq(@CoreAudioTypes.AudioTimeStampFlags::smpte_time_valid().bits(), 16L)
  // Tag = (index << 16) | channel count (AudioChannelLayoutTag_GetNumberOfChannels).
  assert_eq(@CoreAudioTypes.kAudioChannelLayoutTag_Mono, (100U << 16) | 1U)
  assert_eq(@CoreAudioTypes.kAudioChannelLayoutTag_Stereo, (101U << 16) | 2U)
  assert_eq(@CoreAudioTypes.kAudioChannelLayoutTag_MPEG_5_1_A & 0xFFFFU, 6U)
  assert_eq(@CoreAudioTypes.kAudioChannelLayoutTag_UseChannelBitmap, 1U << 16)
  assert_eq(@CoreAudioTypes.kAudioChannelLayoutTag_UseChannelDescriptions, 0U)
  assert_eq(@CoreAudioTypes.kAudioChannelLabel_Left, 1U)
  assert_eq(@CoreAudioTypes.kAudioChannelLabel_Right, 2U)
  assert_eq(
    (@CoreAudioTypes.AudioChannelBitmap::bit_left() |
    @CoreAudioTypes.AudioChannelBitmap::bit_right()).bits(),
    3L,
  )
}
