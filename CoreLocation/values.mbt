///|
/// C value structs declared by CoreLocation headers (`CLLocation.h`).
/// Field order is the C layout order.

///|
/// `CLLocationCoordinate2D` (degrees).
#derive(Eq, Debug, Default)
pub(all) struct CLLocationCoordinate2D {
  latitude : Double
  longitude : Double
}

///|
pub extend CLLocationCoordinate2D with Eq::{equal, not_equal}

///|
pub extend CLLocationCoordinate2D with Default::{default}

///|
pub extend CLLocationCoordinate2D with @debug.Debug::{to_repr}

///|
pub impl Show for CLLocationCoordinate2D with fn output(self, logger) {
  logger.write_string("CLLocationCoordinate2D { ")
  logger.write_string("latitude: ")
  logger.write_string(self.latitude.to_string())
  logger.write_string(", longitude: ")
  logger.write_string(self.longitude.to_string())
  logger.write_string(" }")
}

///|
pub extend CLLocationCoordinate2D with Show::{output, to_string}

///|
pub fn CLLocationCoordinate2D::new(
  latitude : Double,
  longitude : Double,
) -> CLLocationCoordinate2D {
  { latitude, longitude, }
}

///|
/// `CLLocationCoordinate2DIsValid`: latitude in [-90, 90], longitude in
/// [-180, 180].
pub fn CLLocationCoordinate2D::is_valid(self : CLLocationCoordinate2D) -> Bool {
  self.latitude >= -90.0 &&
  self.latitude <= 90.0 &&
  self.longitude >= -180.0 &&
  self.longitude <= 180.0
}
