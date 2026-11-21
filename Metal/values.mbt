///|
/// C value structs declared by Metal headers (`MTLTypes.h`).
/// Field order is the C layout order.

///|
/// Metal `MTLOrigin` (`NSUInteger` fields).
#derive(Eq, Debug, Default)
pub(all) struct MTLOrigin {
  x : UInt64
  y : UInt64
  z : UInt64
}

///|
pub extend MTLOrigin with Eq::{equal, not_equal}

///|
pub extend MTLOrigin with Default::{default}

///|
pub extend MTLOrigin with @debug.Debug::{to_repr}

///|
pub extend MTLOrigin with Show::{output, to_string}

///|
impl Show for MTLOrigin with output(self, logger) {
  logger.write_string("MTLOrigin { ")
  logger.write_string("x: ")
  logger.write_string(self.x.to_string())
  logger.write_string(", y: ")
  logger.write_string(self.y.to_string())
  logger.write_string(", z: ")
  logger.write_string(self.z.to_string())
  logger.write_string(" }")
}

///|
/// `MTLOriginMake`.
pub fn MTLOrigin::new(x : UInt64, y : UInt64, z : UInt64) -> MTLOrigin {
  { x, y, z }
}

///|
/// Metal `MTLSize` (`NSUInteger` fields).
#derive(Eq, Debug, Default)
pub(all) struct MTLSize {
  width : UInt64
  height : UInt64
  depth : UInt64
}

///|
pub extend MTLSize with Eq::{equal, not_equal}

///|
pub extend MTLSize with Default::{default}

///|
pub extend MTLSize with @debug.Debug::{to_repr}

///|
pub extend MTLSize with Show::{output, to_string}

///|
impl Show for MTLSize with output(self, logger) {
  logger.write_string("MTLSize { ")
  logger.write_string("width: ")
  logger.write_string(self.width.to_string())
  logger.write_string(", height: ")
  logger.write_string(self.height.to_string())
  logger.write_string(", depth: ")
  logger.write_string(self.depth.to_string())
  logger.write_string(" }")
}

///|
/// `MTLSizeMake`.
pub fn MTLSize::new(width : UInt64, height : UInt64, depth : UInt64) -> MTLSize {
  { width, height, depth }
}

///|
/// Metal `MTLRegion` (`NSUInteger` fields).
#derive(Eq, Debug, Default)
pub(all) struct MTLRegion {
  origin : MTLOrigin
  size : MTLSize
}

///|
pub extend MTLRegion with Eq::{equal, not_equal}

///|
pub extend MTLRegion with Default::{default}

///|
pub extend MTLRegion with @debug.Debug::{to_repr}

///|
pub extend MTLRegion with Show::{output, to_string}

///|
impl Show for MTLRegion with output(self, logger) {
  logger.write_string("MTLRegion { ")
  logger.write_string("origin: ")
  logger.write_string(self.origin.to_string())
  logger.write_string(", size: ")
  logger.write_string(self.size.to_string())
  logger.write_string(" }")
}

///|
/// `MTLRegionMake2D`.
pub fn MTLRegion::new_2d(x : UInt64, y : UInt64, width : UInt64, height : UInt64) -> MTLRegion {
  { origin: { x, y, z: 0UL }, size: { width, height, depth: 1UL } }
}

///|
/// `MTLRegionMake3D`.
pub fn MTLRegion::new_3d(origin : MTLOrigin, size : MTLSize) -> MTLRegion {
  { origin, size }
}
