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
impl Show for MTLOrigin with fn output(self, logger) {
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
  { x, y, z, }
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
impl Show for MTLSize with fn output(self, logger) {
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
  { width, height, depth, }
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
impl Show for MTLRegion with fn output(self, logger) {
  logger.write_string("MTLRegion { ")
  logger.write_string("origin: ")
  logger.write_string(self.origin.to_string())
  logger.write_string(", size: ")
  logger.write_string(self.size.to_string())
  logger.write_string(" }")
}

///|
/// `MTLRegionMake2D`.
pub fn MTLRegion::new_2d(
  x : UInt64,
  y : UInt64,
  width : UInt64,
  height : UInt64,
) -> MTLRegion {
  { origin: { x, y, z: 0UL, }, size: { width, height, depth: 1UL, }, }
}

///|
/// `MTLRegionMake3D`.
pub fn MTLRegion::new_3d(origin : MTLOrigin, size : MTLSize) -> MTLRegion {
  { origin, size, }
}

///|
/// Metal `MTLClearColor` (`red`, `green`, `blue`, `alpha`).
#derive(Eq, Debug, Default)
pub(all) struct MTLClearColor {
  red : Double
  green : Double
  blue : Double
  alpha : Double
}

///|
pub fn MTLClearColor::new(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> MTLClearColor {
  { red, green, blue, alpha, }
}

///|
pub fn MTLClearColor::to_tuple(
  self : MTLClearColor,
) -> (Double, Double, Double, Double) {
  (self.red, self.green, self.blue, self.alpha)
}

///|
pub fn MTLClearColor::from_tuple(
  t : (Double, Double, Double, Double),
) -> MTLClearColor {
  { red: t.0, green: t.1, blue: t.2, alpha: t.3, }
}

///|
pub extend MTLClearColor with Eq::{equal, not_equal}

///|
pub extend MTLClearColor with Default::{default}

///|
pub extend MTLClearColor with @debug.Debug::{to_repr}

///|
pub impl Show for MTLClearColor with fn output(self, logger) {
  logger.write_string("MTLClearColor { ")
  logger.write_string("red: ")
  logger.write_string(self.red.to_string())
  logger.write_string(", green: ")
  logger.write_string(self.green.to_string())
  logger.write_string(", blue: ")
  logger.write_string(self.blue.to_string())
  logger.write_string(", alpha: ")
  logger.write_string(self.alpha.to_string())
  logger.write_string(" }")
}

///|
pub extend MTLClearColor with Show::{output, to_string}

///|
/// Metal `MTLViewport`.
#derive(Eq, Debug, Default)
pub(all) struct MTLViewport {
  origin_x : Double
  origin_y : Double
  width : Double
  height : Double
  znear : Double
  zfar : Double
}

///|
pub fn MTLViewport::new(
  origin_x : Double,
  origin_y : Double,
  width : Double,
  height : Double,
  znear : Double,
  zfar : Double,
) -> MTLViewport {
  { origin_x, origin_y, width, height, znear, zfar, }
}

///|
pub fn MTLViewport::to_tuple(
  self : MTLViewport,
) -> (Double, Double, Double, Double, Double, Double) {
  (self.origin_x, self.origin_y, self.width, self.height, self.znear, self.zfar)
}

///|
pub fn MTLViewport::from_tuple(
  t : (Double, Double, Double, Double, Double, Double),
) -> MTLViewport {
  {
    origin_x: t.0,
    origin_y: t.1,
    width: t.2,
    height: t.3,
    znear: t.4,
    zfar: t.5,
  }
}

///|
pub extend MTLViewport with Eq::{equal, not_equal}

///|
pub extend MTLViewport with Default::{default}

///|
pub extend MTLViewport with @debug.Debug::{to_repr}

///|
pub impl Show for MTLViewport with fn output(self, logger) {
  logger.write_string("MTLViewport { ")
  logger.write_string("origin_x: ")
  logger.write_string(self.origin_x.to_string())
  logger.write_string(", origin_y: ")
  logger.write_string(self.origin_y.to_string())
  logger.write_string(", width: ")
  logger.write_string(self.width.to_string())
  logger.write_string(", height: ")
  logger.write_string(self.height.to_string())
  logger.write_string(", znear: ")
  logger.write_string(self.znear.to_string())
  logger.write_string(", zfar: ")
  logger.write_string(self.zfar.to_string())
  logger.write_string(" }")
}

///|
pub extend MTLViewport with Show::{output, to_string}

///|
/// Metal `MTLScissorRect`.
#derive(Eq, Debug, Default)
pub(all) struct MTLScissorRect {
  x : UInt64
  y : UInt64
  width : UInt64
  height : UInt64
}

///|
pub fn MTLScissorRect::new(
  x : UInt64,
  y : UInt64,
  width : UInt64,
  height : UInt64,
) -> MTLScissorRect {
  { x, y, width, height, }
}

///|
pub fn MTLScissorRect::to_tuple(
  self : MTLScissorRect,
) -> (UInt64, UInt64, UInt64, UInt64) {
  (self.x, self.y, self.width, self.height)
}

///|
pub fn MTLScissorRect::from_tuple(
  t : (UInt64, UInt64, UInt64, UInt64),
) -> MTLScissorRect {
  { x: t.0, y: t.1, width: t.2, height: t.3, }
}

///|
pub extend MTLScissorRect with Eq::{equal, not_equal}

///|
pub extend MTLScissorRect with Default::{default}

///|
pub extend MTLScissorRect with @debug.Debug::{to_repr}

///|
pub impl Show for MTLScissorRect with fn output(self, logger) {
  logger.write_string("MTLScissorRect { ")
  logger.write_string("x: ")
  logger.write_string(self.x.to_string())
  logger.write_string(", y: ")
  logger.write_string(self.y.to_string())
  logger.write_string(", width: ")
  logger.write_string(self.width.to_string())
  logger.write_string(", height: ")
  logger.write_string(self.height.to_string())
  logger.write_string(" }")
}

///|
pub extend MTLScissorRect with Show::{output, to_string}

///|
/// Ergonomic `MTLViewport` struct wrapper around `MTLRenderCommandEncoder::set_viewport`.
pub fn MTLRenderCommandEncoder::set_viewport_struct(
  self : MTLRenderCommandEncoder,
  viewport : MTLViewport,
) -> Unit {
  self.set_viewport(viewport.to_tuple())
}

///|
/// Ergonomic `MTLScissorRect` struct wrapper around `MTLRenderCommandEncoder::set_scissor_rect`.
pub fn MTLRenderCommandEncoder::set_scissor_rect_struct(
  self : MTLRenderCommandEncoder,
  rect : MTLScissorRect,
) -> Unit {
  self.set_scissor_rect(rect.to_tuple())
}
