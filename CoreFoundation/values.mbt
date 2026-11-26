///|
/// C value structs declared by CoreFoundation headers: the CG geometry types
/// (`CFCGTypes.h`; CoreGraphics re-exports them) and `CFRange` (`CFBase.h`).
/// Field order is the C layout order.

///|
/// `CGPoint` / `NSPoint`.
#derive(Eq, Debug, Default)
pub(all) struct CGPoint {
  x : Double
  y : Double
}

///|
pub fn CGPoint::new(x : Double, y : Double) -> CGPoint {
  { x, y, }
}

///|
/// Labeled `CGPoint` constructor.
pub fn CGPoint::make(x~ : Double, y~ : Double) -> CGPoint {
  { x, y, }
}

///|
pub extend CGPoint with Eq::{equal, not_equal}

///|
pub extend CGPoint with Default::{default}

///|
pub extend CGPoint with @debug.Debug::{to_repr}

///|
pub impl Show for CGPoint with fn output(self, logger) {
  logger.write_string("CGPoint { ")
  logger.write_string("x: ")
  logger.write_string(self.x.to_string())
  logger.write_string(", y: ")
  logger.write_string(self.y.to_string())
  logger.write_string(" }")
}

///|
pub extend CGPoint with Show::{output, to_string}

///|
pub fn CGPoint::zero() -> CGPoint {
  { x: 0.0, y: 0.0, }
}

///|
/// `CGSize` / `NSSize`.
#derive(Eq, Debug, Default)
pub(all) struct CGSize {
  width : Double
  height : Double
}

///|
pub fn CGSize::new(width : Double, height : Double) -> CGSize {
  { width, height, }
}

///|
/// Labeled `CGSize` constructor.
pub fn CGSize::make(width~ : Double, height~ : Double) -> CGSize {
  { width, height, }
}

///|
pub extend CGSize with Eq::{equal, not_equal}

///|
pub extend CGSize with Default::{default}

///|
pub extend CGSize with @debug.Debug::{to_repr}

///|
pub impl Show for CGSize with fn output(self, logger) {
  logger.write_string("CGSize { ")
  logger.write_string("width: ")
  logger.write_string(self.width.to_string())
  logger.write_string(", height: ")
  logger.write_string(self.height.to_string())
  logger.write_string(" }")
}

///|
pub extend CGSize with Show::{output, to_string}

///|
pub fn CGSize::zero() -> CGSize {
  { width: 0.0, height: 0.0, }
}

///|
/// `CGRect` / `NSRect`.
#derive(Eq, Debug, Default)
pub(all) struct CGRect {
  origin : CGPoint
  size : CGSize
}

///|
pub fn CGRect::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> CGRect {
  { origin: { x, y, }, size: { width, height, }, }
}

///|
/// Labeled `CGRect` constructor (`x` and `y` default to `0.0`).
pub fn CGRect::make(
  x~ : Double = 0.0,
  y~ : Double = 0.0,
  width~ : Double,
  height~ : Double,
) -> CGRect {
  { origin: { x, y, }, size: { width, height, }, }
}

///|
pub fn CGRect::min_x(self : CGRect) -> Double {
  self.origin.x
}

///|
pub fn CGRect::min_y(self : CGRect) -> Double {
  self.origin.y
}

///|
pub fn CGRect::max_x(self : CGRect) -> Double {
  self.origin.x + self.size.width
}

///|
pub fn CGRect::max_y(self : CGRect) -> Double {
  self.origin.y + self.size.height
}

///|
pub extend CGRect with Eq::{equal, not_equal}

///|
pub extend CGRect with Default::{default}

///|
pub extend CGRect with @debug.Debug::{to_repr}

///|
pub impl Show for CGRect with fn output(self, logger) {
  logger.write_string("CGRect { ")
  logger.write_string("origin: ")
  logger.write_string(self.origin.to_string())
  logger.write_string(", size: ")
  logger.write_string(self.size.to_string())
  logger.write_string(" }")
}

///|
pub extend CGRect with Show::{output, to_string}

///|
pub fn CGRect::zero() -> CGRect {
  { origin: CGPoint::zero(), size: CGSize::zero(), }
}

///|
/// `CGVector`.
#derive(Eq, Debug, Default)
pub(all) struct CGVector {
  dx : Double
  dy : Double
}

///|
pub fn CGVector::new(dx : Double, dy : Double) -> CGVector {
  { dx, dy, }
}

///|
pub extend CGVector with Eq::{equal, not_equal}

///|
pub extend CGVector with Default::{default}

///|
pub extend CGVector with @debug.Debug::{to_repr}

///|
pub impl Show for CGVector with fn output(self, logger) {
  logger.write_string("CGVector { ")
  logger.write_string("dx: ")
  logger.write_string(self.dx.to_string())
  logger.write_string(", dy: ")
  logger.write_string(self.dy.to_string())
  logger.write_string(" }")
}

///|
pub extend CGVector with Show::{output, to_string}

///|
/// `CGAffineTransform`: `[a b 0; c d 0; tx ty 1]`.
#derive(Eq, Debug, Default)
pub(all) struct CGAffineTransform {
  a : Double
  b : Double
  c : Double
  d : Double
  tx : Double
  ty : Double
}

///|
/// `CGAffineTransformIdentity`.
pub fn CGAffineTransform::identity() -> CGAffineTransform {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, tx: 0.0, ty: 0.0, }
}

///|
pub extend CGAffineTransform with Eq::{equal, not_equal}

///|
pub extend CGAffineTransform with Default::{default}

///|
pub extend CGAffineTransform with @debug.Debug::{to_repr}

///|
pub impl Show for CGAffineTransform with fn output(self, logger) {
  logger.write_string("CGAffineTransform { ")
  logger.write_string("a: ")
  logger.write_string(self.a.to_string())
  logger.write_string(", b: ")
  logger.write_string(self.b.to_string())
  logger.write_string(", c: ")
  logger.write_string(self.c.to_string())
  logger.write_string(", d: ")
  logger.write_string(self.d.to_string())
  logger.write_string(", tx: ")
  logger.write_string(self.tx.to_string())
  logger.write_string(", ty: ")
  logger.write_string(self.ty.to_string())
  logger.write_string(" }")
}

///|
pub extend CGAffineTransform with Show::{output, to_string}

///|
/// `CFRange`.
#derive(Eq, Debug, Default)
pub(all) struct CFRange {
  location : Int64
  length : Int64
}

///|
pub fn CFRange::new(location : Int64, length : Int64) -> CFRange {
  { location, length, }
}

///|
pub extend CFRange with Eq::{equal, not_equal}

///|
pub extend CFRange with Default::{default}

///|
pub extend CFRange with @debug.Debug::{to_repr}

///|
pub impl Show for CFRange with fn output(self, logger) {
  logger.write_string("CFRange { ")
  logger.write_string("location: ")
  logger.write_string(self.location.to_string())
  logger.write_string(", length: ")
  logger.write_string(self.length.to_string())
  logger.write_string(" }")
}

///|
pub extend CFRange with Show::{output, to_string}
