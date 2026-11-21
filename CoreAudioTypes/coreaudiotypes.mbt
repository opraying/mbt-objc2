///|
/// Handwritten CoreAudioTypes constants (objc2 `src/base_types.rs`).
/// Generate is empty: this framework is types/constants only (`link = false`).
/// macOS canonical flags are signed integer + packed (not float).
/// `AudioFormatFlags` / `AudioFormatID` (`UInt32`) are `UInt`.

///|
pub const AUDIO_FORMAT_FLAG_IS_FLOAT : UInt = 1U

///|
pub const AUDIO_FORMAT_FLAG_IS_BIG_ENDIAN : UInt = 2U

///|
pub const AUDIO_FORMAT_FLAG_IS_SIGNED_INTEGER : UInt = 4U

///|
pub const AUDIO_FORMAT_FLAG_IS_PACKED : UInt = 8U

///|
pub const AUDIO_FORMAT_FLAG_IS_ALIGNED_HIGH : UInt = 16U

///|
pub const AUDIO_FORMAT_FLAG_IS_NON_INTERLEAVED : UInt = 32U

///|
/// Little-endian host: 0.
pub const AUDIO_FORMAT_FLAGS_NATIVE_ENDIAN : UInt = 0U

///|
pub const LINEAR_PCM_FORMAT_FLAGS_SAMPLE_FRACTION_SHIFT : UInt = 7U

///|
pub const AUDIO_UNIT_SAMPLE_FRACTION_BITS : UInt = 24U

///|
/// FourCC `'lpcm'`.
pub const AUDIO_FORMAT_LINEAR_PCM : UInt = 1819304813U

///|
/// macOS `kAudioFormatFlagsCanonical`.
pub const AUDIO_FORMAT_FLAGS_CANONICAL : UInt = 12U

///|
/// macOS `kAudioFormatFlagsAudioUnitCanonical`.
pub const AUDIO_FORMAT_FLAGS_AUDIO_UNIT_CANONICAL : UInt = 3116U