///|
/// Handwritten CoreAudioTypes constants (objc2 `src/base_types.rs`).
/// Generate is empty: this framework is types/constants only (`link = false`).
/// macOS canonical flags are signed integer + packed (not float).
/// `AudioFormatFlags` / `AudioFormatID` (`UInt32`) are `UInt`.

///|
pub const AUDIO_FORMAT_FLAG_IS_FLOAT : UInt32 = 1U

///|
pub const AUDIO_FORMAT_FLAG_IS_BIG_ENDIAN : UInt32 = 2U

///|
pub const AUDIO_FORMAT_FLAG_IS_SIGNED_INTEGER : UInt32 = 4U

///|
pub const AUDIO_FORMAT_FLAG_IS_PACKED : UInt32 = 8U

///|
pub const AUDIO_FORMAT_FLAG_IS_ALIGNED_HIGH : UInt32 = 16U

///|
pub const AUDIO_FORMAT_FLAG_IS_NON_INTERLEAVED : UInt32 = 32U

///|
/// Little-endian host: 0.
pub const AUDIO_FORMAT_FLAGS_NATIVE_ENDIAN : UInt32 = 0U

///|
pub const LINEAR_PCM_FORMAT_FLAGS_SAMPLE_FRACTION_SHIFT : UInt32 = 7U

///|
pub const AUDIO_UNIT_SAMPLE_FRACTION_BITS : UInt32 = 24U

///|
/// FourCC `'lpcm'`.
pub const AUDIO_FORMAT_LINEAR_PCM : UInt32 = 1819304813U

///|
/// macOS `kAudioFormatFlagsCanonical`.
pub const AUDIO_FORMAT_FLAGS_CANONICAL : UInt32 = 12U

///|
/// macOS `kAudioFormatFlagsAudioUnitCanonical`.
pub const AUDIO_FORMAT_FLAGS_AUDIO_UNIT_CANONICAL : UInt32 = 3116U
