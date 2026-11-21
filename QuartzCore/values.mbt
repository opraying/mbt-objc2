///|
/// C value structs declared by QuartzCore headers (`CATransform3D.h`).
/// Field order is the C layout order.

///|
/// `CATransform3D` (row-major `m11` … `m44`).
#derive(Eq, Debug, Default)
pub(all) struct CATransform3D {
  m11 : Double
  m12 : Double
  m13 : Double
  m14 : Double
  m21 : Double
  m22 : Double
  m23 : Double
  m24 : Double
  m31 : Double
  m32 : Double
  m33 : Double
  m34 : Double
  m41 : Double
  m42 : Double
  m43 : Double
  m44 : Double
}

///|
/// `CATransform3DIdentity`.
pub fn CATransform3D::identity() -> CATransform3D {
  {
    m11: 1.0, m12: 0.0, m13: 0.0, m14: 0.0,
    m21: 0.0, m22: 1.0, m23: 0.0, m24: 0.0,
    m31: 0.0, m32: 0.0, m33: 1.0, m34: 0.0,
    m41: 0.0, m42: 0.0, m43: 0.0, m44: 1.0,
  }
}

///|
pub extend CATransform3D with Eq::{equal, not_equal}

///|
pub extend CATransform3D with Default::{default}

///|
pub extend CATransform3D with @debug.Debug::{to_repr}

///|
pub impl Show for CATransform3D with output(self, logger) {
  logger.write_string("CATransform3D { ")
  logger.write_string("m11: ")
  logger.write_string(self.m11.to_string())
  logger.write_string(", m12: ")
  logger.write_string(self.m12.to_string())
  logger.write_string(", m13: ")
  logger.write_string(self.m13.to_string())
  logger.write_string(", m14: ")
  logger.write_string(self.m14.to_string())
  logger.write_string(", m21: ")
  logger.write_string(self.m21.to_string())
  logger.write_string(", m22: ")
  logger.write_string(self.m22.to_string())
  logger.write_string(", m23: ")
  logger.write_string(self.m23.to_string())
  logger.write_string(", m24: ")
  logger.write_string(self.m24.to_string())
  logger.write_string(", m31: ")
  logger.write_string(self.m31.to_string())
  logger.write_string(", m32: ")
  logger.write_string(self.m32.to_string())
  logger.write_string(", m33: ")
  logger.write_string(self.m33.to_string())
  logger.write_string(", m34: ")
  logger.write_string(self.m34.to_string())
  logger.write_string(", m41: ")
  logger.write_string(self.m41.to_string())
  logger.write_string(", m42: ")
  logger.write_string(self.m42.to_string())
  logger.write_string(", m43: ")
  logger.write_string(self.m43.to_string())
  logger.write_string(", m44: ")
  logger.write_string(self.m44.to_string())
  logger.write_string(" }")
}

///|
pub extend CATransform3D with Show::{output, to_string}
