///|
/// Black-box CoreLocation tests (coordinates, CLLocation distance & init
/// round-trips, CLCircularRegion, CLGeocoder).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  let diff = if a >= b { a - b } else { b - a }
  diff <= eps
}

///|
fn coord(
  latitude : Double,
  longitude : Double,
) -> @CoreLocation.CLLocationCoordinate2D {
  @CoreLocation.cl_location_coordinate2d_make(latitude, longitude)
}

///|
fn valid(c : @CoreLocation.CLLocationCoordinate2D) -> Bool {
  @CoreLocation.cl_location_coordinate2d_is_valid(c)
}

///|
test "CLGeocoder new" {
  let _ = @CoreLocation.CLGeocoder::new()
}

///|
test "CLLocationCoordinate2D validity and constants" {
  let sf = coord(37.7749, -122.4194)
  assert_true(valid(sf))
  assert_eq(sf.latitude, 37.7749)
  assert_eq(sf.longitude, -122.4194)

  let origin = coord(0.0, 0.0)
  assert_true(valid(origin))
  assert_true(valid(coord(-90.0, 180.0)))
  assert_true(valid(coord(90.0, -180.0)))

  let invalid_const = @CoreLocation.k_cl_location_coordinate2d_invalid()
  assert_false(valid(invalid_const))
  assert_false(invalid_const == sf)
  assert_true(
    invalid_const == @CoreLocation.k_cl_location_coordinate2d_invalid(),
  )

  let out_of_range = coord(999.0, 999.0)
  assert_false(valid(out_of_range))
  assert_false(valid(coord(90.001, 0.0)))
  assert_false(valid(coord(0.0, -180.001)))

  assert_true(@CoreLocation.k_cl_location_accuracy_nearest_ten_meters() == 10.0)
  assert_true(@CoreLocation.k_cl_location_accuracy_hundred_meters() == 100.0)
  assert_true(@CoreLocation.k_cl_location_accuracy_kilometer() == 1000.0)
  assert_true(@CoreLocation.cl_location_distance_max() > 0.0)
}

///|
test "CLLocation creation, coordinate, altitude, and distance" {
  // San Francisco (37.7749, -122.4194) to Cupertino Apple Park (37.3346, -122.0090)
  let sf = need(
    @CoreLocation.CLLocation::from_lat_lon(37.7749, -122.4194),
    "sf CLLocation",
  )
  let cupertino = need(
    @CoreLocation.CLLocation::from_lat_lon(37.3346, -122.0090),
    "cupertino CLLocation",
  )

  let sf_coord = sf.coordinate()
  assert_true(valid(sf_coord))
  assert_true(approx_eq(sf_coord.latitude, 37.7749, 1.0e-9))
  assert_true(approx_eq(sf_coord.longitude, -122.4194, 1.0e-9))
  assert_eq(sf.altitude(), 0.0)

  let dist_sf_cup = sf.distance_from_location(cupertino)
  let dist_cup_sf = cupertino.distance_from_location(sf)
  assert_true(dist_sf_cup > 40000.0 && dist_sf_cup < 80000.0)
  assert_true(approx_eq(dist_sf_cup, dist_cup_sf, 1.0e-3))

  let same_dist = sf.distance_from_location(sf)
  assert_eq(same_dist, 0.0)
}

///|
test "CLLocation detailed init and CLLocationSourceInformation round-trip" {
  let ts = @Foundation.NSDate::date_with_time_interval_since1970(1700000000.0)
  let raw_loc = need(@CoreLocation.CLLocation::alloc(), "CLLocation alloc")
  let loc = need(
    raw_loc.init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_timestamp(
      coord(37.3346, -122.0090),
      72.5,
      5.0,
      8.0,
      ts,
    ),
    "initWithCoordinate:altitude:horizontalAccuracy:verticalAccuracy:timestamp:",
  )
  let c = loc.coordinate()
  assert_true(approx_eq(c.latitude, 37.3346, 1.0e-9))
  assert_true(approx_eq(c.longitude, -122.0090, 1.0e-9))
  assert_true(approx_eq(loc.altitude(), 72.5, 1.0e-9))
  assert_true(approx_eq(loc.horizontal_accuracy(), 5.0, 1.0e-9))
  assert_true(approx_eq(loc.vertical_accuracy(), 8.0, 1.0e-9))
  let got_ts = need(loc.timestamp(), "timestamp")
  assert_true(approx_eq(got_ts.time_interval_since1970(), 1700000000.0, 1.0e-3))

  let src = need(
    @CoreLocation.CLLocationSourceInformation::from_states(true, false),
    "CLLocationSourceInformation",
  )
  assert_true(src.is_simulated_by_software())
  assert_false(src.is_produced_by_accessory())
}

///|
test "CLCircularRegion center, radius, and contains_coordinate" {
  let center = coord(37.3346, -122.0090)
  let region = @CoreLocation.CLCircularRegion::from_center(
    center, 1000.0, "apple-park",
  )
  let got_center = region.center()
  assert_true(approx_eq(got_center.latitude, 37.3346, 1.0e-7))
  assert_true(approx_eq(got_center.longitude, -122.0090, 1.0e-7))
  assert_true(approx_eq(region.radius(), 1000.0, 1.0e-6))

  let id = region.as_clregion().identifier()
  assert_eq(id, "apple-park")

  // Center and nearby point (~110m north) are inside; San Francisco is outside.
  assert_true(region.contains_coordinate(center))
  assert_true(region.contains_coordinate(coord(37.3356, -122.0090)))
  assert_false(region.contains_coordinate(coord(37.7749, -122.4194)))
}

///|
test "CLLocationManager::current_authorization_status returns valid CLAuthorizationStatus" {
  let raw = @CoreLocation.CLLocationManager::current_authorization_status().to_raw()
  assert_true(raw >= 0L && raw <= 4L)
}
