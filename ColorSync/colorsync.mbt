///|
/// Handwritten ColorSync entry points. objc2 has no extra `src/*.rs`.
/// `kColorSyncSRGBProfile` is `com.apple.ColorSync.sRGB`.

///|
pub const COLORSYNC_SRGB_PROFILE : Bytes = b"com.apple.ColorSync.sRGB"

///|
/// GC-managed sRGB `ColorSyncProfile` (`ColorSyncProfileCreateWithName`).
pub fn color_sync_srgb_profile() -> @Objc2Runtime.CFRetained[ColorSyncProfile]? {
  match @CoreFoundation.cf_string_from_utf8(COLORSYNC_SRGB_PROFILE) {
    None => None
    Some(name) =>
      name.with_raw(fn(raw) {
        @Objc2Runtime.CFRetained::adopt(color_sync_profile_create_with_name(raw))
      })
  }
}
