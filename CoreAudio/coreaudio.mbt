///|
/// `kAudioObjectSystemObject` (`AudioHardwareBase.h`). The SDK spells it
/// as an untyped enum, so the generated constant is skipped in
/// `translation-config.toml`; upstream `src/lib.rs` defines it by hand as an
/// `AudioObjectID`. `UInt` matches the `UInt32` object-ID arguments.
pub let kAudioObjectSystemObject : UInt = 1U
