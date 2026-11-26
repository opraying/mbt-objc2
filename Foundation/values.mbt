///|
/// - **Overlay**: builder-values
///
/// C value structs declared by Foundation headers (`NSRange.h`, `NSGeometry.h`,
/// `NSProcessInfo.h`).
/// Field order is the C layout order.

///|
/// `NSRange`.
#derive(Eq, Debug, Default)
pub(all) struct NSRange {
  location : UInt64
  length : UInt64
}

///|
/// Range starting at `location` spanning `length` elements.
pub fn NSRange::new(location : UInt64, length : UInt64) -> NSRange {
  { location, length, }
}

///|
/// One past the last index (`NSMaxRange`).
pub fn NSRange::end(self : NSRange) -> UInt64 {
  self.location + self.length
}

///|
pub extend NSRange with Eq::{equal, not_equal}

///|
pub extend NSRange with Default::{default}

///|
pub extend NSRange with @debug.Debug::{to_repr}

///|
pub impl Show for NSRange with fn output(self, logger) {
  logger.write_string("NSRange { ")
  logger.write_string("location: ")
  logger.write_string(self.location.to_string())
  logger.write_string(", length: ")
  logger.write_string(self.length.to_string())
  logger.write_string(" }")
}

///|
pub extend NSRange with Show::{output, to_string}

///|
/// `NSLocationInRange`.
pub fn NSRange::contains(self : NSRange, index : UInt64) -> Bool {
  index >= self.location && index - self.location < self.length
}

///|
/// `true` when `length` is zero.
pub fn NSRange::is_empty(self : NSRange) -> Bool {
  self.length == 0UL
}

///|
/// `NSEdgeInsets`.
#derive(Eq, Debug, Default)
pub(all) struct NSEdgeInsets {
  top : Double
  left : Double
  bottom : Double
  right : Double
}

///|
/// Insets in `top, left, bottom, right` order (as `NSEdgeInsetsMake`).
pub fn NSEdgeInsets::new(
  top : Double,
  left : Double,
  bottom : Double,
  right : Double,
) -> NSEdgeInsets {
  { top, left, bottom, right, }
}

///|
pub extend NSEdgeInsets with Eq::{equal, not_equal}

///|
pub extend NSEdgeInsets with Default::{default}

///|
pub extend NSEdgeInsets with @debug.Debug::{to_repr}

///|
pub impl Show for NSEdgeInsets with fn output(self, logger) {
  logger.write_string("NSEdgeInsets { ")
  logger.write_string("top: ")
  logger.write_string(self.top.to_string())
  logger.write_string(", left: ")
  logger.write_string(self.left.to_string())
  logger.write_string(", bottom: ")
  logger.write_string(self.bottom.to_string())
  logger.write_string(", right: ")
  logger.write_string(self.right.to_string())
  logger.write_string(" }")
}

///|
pub extend NSEdgeInsets with Show::{output, to_string}

///|
/// `NSOperatingSystemVersion` (`NSProcessInfo::operating_system_version`).
#derive(Eq, Debug, Default)
pub(all) struct NSOperatingSystemVersion {
  major_version : Int64
  minor_version : Int64
  patch_version : Int64
}

///|
/// Version `major.minor.patch`.
pub fn NSOperatingSystemVersion::new(
  major_version : Int64,
  minor_version : Int64,
  patch_version : Int64,
) -> NSOperatingSystemVersion {
  { major_version, minor_version, patch_version, }
}

///|
pub extend NSOperatingSystemVersion with Eq::{equal, not_equal}

///|
pub extend NSOperatingSystemVersion with Default::{default}

///|
pub extend NSOperatingSystemVersion with @debug.Debug::{to_repr}

///|
/// `major.minor.patch`.
pub impl Show for NSOperatingSystemVersion with fn output(self, logger) {
  logger.write_string(self.major_version.to_string())
  logger.write_string(".")
  logger.write_string(self.minor_version.to_string())
  logger.write_string(".")
  logger.write_string(self.patch_version.to_string())
}

///|
pub extend NSOperatingSystemVersion with Show::{output, to_string}
