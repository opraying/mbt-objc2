///|
/// The Apple platform this binary was built for.
#derive(Eq, Debug)
pub(all) enum ApplePlatform {
  MacOS
  IOS
  TvOS
  WatchOS
  VisionOS
  /// iPad app running on macOS (Mac Catalyst).
  MacCatalyst
}

///|
pub impl Show for ApplePlatform with fn output(self, logger) {
  logger.write_string(
    match self {
      MacOS => "macOS"
      IOS => "iOS"
      TvOS => "tvOS"
      WatchOS => "watchOS"
      VisionOS => "visionOS"
      MacCatalyst => "Mac Catalyst"
    },
  )
}

///|
extern "C" fn objc2_current_platform_ffi() -> Int32 = "objc2_current_platform"

///|
extern "C" fn objc2_is_simulator_ffi() -> Int32 = "objc2_is_simulator"

///|
/// The platform of the running binary (fixed at build time, from
/// `OBJC2_TARGET`). Use it for platform-specific code paths instead of
/// probing symbols.
pub fn current_platform() -> ApplePlatform {
  match objc2_current_platform_ffi() {
    0 => MacOS
    2 => TvOS
    3 => WatchOS
    4 => VisionOS
    5 => MacCatalyst
    _ => IOS
  }
}

///|
/// Whether this binary is built for a Simulator.
pub fn is_simulator() -> Bool {
  objc2_is_simulator_ffi() != 0
}
