///|
/// Black-box MapKit. No objc2 `src/tests`. Offline: annotations / shapes,
/// MKMapPoint / MKMapRect / MKCoordinateRegion C geometry (named
/// CLLocationCoordinate2D; unnamed MKMapPoint / MKMapRect as tuples), `MKDistanceFormatter` both ways, map items,
/// point-of-interest filters, and a local search request (never started).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn near(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn coord(lat : Double, lon : Double) -> @CoreLocation.CLLocationCoordinate2D {
  @CoreLocation.CLLocationCoordinate2D::new(lat, lon)
}

///|
let world : Double = 268435456.0 // MKMapSizeWorld width/height (2^28)

///|
test "MKPointAnnotation title" {
  let pin = need(@MapKit.MKPointAnnotation::new(), "MKPointAnnotation")
  let title = need(@Foundation.NSString::from_str(b"objc2"), "title")
  pin.as_mkshape().set_title(Some(title))
  match pin.as_mkshape().title() {
    None => abort("title")
    Some(t) => assert_true(t.is_equal(title))
  }
}

///|
test "MKPointAnnotation coordinate and subtitle round-trip" {
  let pin = need(
    need(@MapKit.MKPointAnnotation::alloc(), "alloc").init_with_coordinate_title_subtitle(
      coord(35.6812, 139.7671),
      Some(@Foundation.NSString::of("Tokyo Station")),
      Some(@Foundation.NSString::of("Marunouchi")),
    ),
    "initWithCoordinate:title:subtitle:",
  )
  assert_eq(pin.coordinate(), coord(35.6812, 139.7671))
  assert_eq(need(pin.as_mkshape().subtitle(), "subtitle").to_str(), "Marunouchi")
  pin.set_coordinate(coord(-33.8568, 151.2153))
  assert_eq(pin.coordinate().latitude, -33.8568)
  assert_eq(pin.coordinate().longitude, 151.2153)
}

///|
test "MKMapPoint <-> coordinate projection" {
  let (x, y) = @MapKit.mk_map_point_for_coordinate(coord(0.0, 0.0))
  assert_true(near(x, world / 2.0, 1.0e-3))
  assert_true(near(y, world / 2.0, 1.0e-3))
  let origin = @MapKit.mk_coordinate_for_map_point((x, y))
  assert_true(near(origin.latitude, 0.0, 1.0e-9))
  assert_true(near(origin.longitude, 0.0, 1.0e-9))
  let (px, py) = @MapKit.mk_map_point_for_coordinate(coord(51.5007, -0.1246))
  let back = @MapKit.mk_coordinate_for_map_point((px, py))
  assert_true(near(back.latitude, 51.5007, 1.0e-6))
  assert_true(near(back.longitude, -0.1246, 1.0e-6))
  // Northern latitudes have smaller y.
  assert_true(py < world / 2.0)
  // Scale factors are inverses of each other.
  let m = @MapKit.mk_meters_per_map_point_at_latitude(45.0)
  let p = @MapKit.mk_map_points_per_meter_at_latitude(45.0)
  assert_true(near(m * p, 1.0, 1.0e-9))
  // One degree of longitude on the equator is ~111.32 km.
  let a = @MapKit.mk_map_point_for_coordinate(coord(0.0, 0.0))
  let b = @MapKit.mk_map_point_for_coordinate(coord(0.0, 1.0))
  let d = @MapKit.mk_meters_between_map_points(a, b)
  assert_true(near(d, 111319.0, 200.0))
}

///|
test "MKMapRect union, intersection, inset, offset, containment" {
  let unit = (0.0, 0.0, 10.0, 10.0)
  assert_eq(
    @MapKit.mk_map_rect_union(unit, (20.0, 5.0, 10.0, 10.0)),
    (0.0, 0.0, 30.0, 15.0),
  )
  assert_eq(
    @MapKit.mk_map_rect_intersection(unit, (5.0, 5.0, 10.0, 10.0)),
    (5.0, 5.0, 5.0, 5.0),
  )
  assert_eq(@MapKit.mk_map_rect_inset(unit, 2.0, 3.0), (2.0, 3.0, 6.0, 4.0))
  assert_eq(
    @MapKit.mk_map_rect_offset((1.0, 1.0, 4.0, 4.0), 10.0, -1.0),
    (11.0, 0.0, 4.0, 4.0),
  )
  assert_true(@MapKit.mk_map_rect_contains_point(unit, (5.0, 5.0)))
  assert_false(@MapKit.mk_map_rect_contains_point(unit, (15.0, 5.0)))
  assert_true(@MapKit.mk_map_rect_contains_rect(unit, (2.0, 2.0, 3.0, 3.0)))
  assert_true(@MapKit.mk_map_rect_intersects_rect(unit, (9.0, 9.0, 3.0, 3.0)))
  assert_false(@MapKit.mk_map_rect_intersects_rect(unit, (11.0, 11.0, 3.0, 3.0)))
  assert_false(@MapKit.mk_map_rect_spans180th_meridian(unit))
  assert_true(@MapKit.mk_map_rect_spans180th_meridian((world - 5.0, 0.0, 10.0, 10.0)))
}

///|
test "MKCoordinateRegion from distance and from map rect" {
  let (clat, clon, dlat, dlon) = @MapKit.mk_coordinate_region_make_with_distance(
    coord(0.0, 0.0),
    111000.0,
    111000.0,
  )
  assert_eq((clat, clon), (0.0, 0.0))
  assert_true(near(dlat, 1.0, 0.02))
  assert_true(near(dlon, 1.0, 0.02))
  // The whole-world rect maps to a region centred on (0, 0) spanning 360 deg.
  let (wlat, wlon, _, wdlon) = @MapKit.mk_coordinate_region_for_map_rect((
    0.0, 0.0, world, world,
  ))
  assert_true(near(wlat, 0.0, 1.0e-6))
  assert_true(near(wlon, 0.0, 1.0e-6))
  assert_true(near(wdlon, 360.0, 1.0e-6))
}

///|
test "MKCircle center, radius and bounding map rect" {
  let circle = need(
    @MapKit.MKCircle::circle_with_center_coordinate_radius(
      coord(48.8584, 2.2945),
      500.0,
    ),
    "MKCircle",
  )
  assert_eq(circle.coordinate(), coord(48.8584, 2.2945))
  assert_eq(circle.radius(), 500.0)
  let rect = circle.bounding_map_rect()
  let (_, _, rw, rh) = rect
  let center = @MapKit.mk_map_point_for_coordinate(coord(48.8584, 2.2945))
  assert_true(@MapKit.mk_map_rect_contains_point(rect, center))
  assert_true(rw > 0.0 && rh > 0.0)
  assert_eq(circle.bounding_map_rect().2, rw)
}

///|
test "MKDistanceFormatter formats and parses metric distances" {
  let f = need(@MapKit.MKDistanceFormatter::new(), "MKDistanceFormatter")
  f.set_locale(
    need(
      @Foundation.NSLocale::locale_with_locale_identifier(@Foundation.NSString::of("en_US")),
      "en_US",
    ),
  )
  f.set_units(@MapKit.MKDistanceFormatterUnitsMetric)
  f.set_unit_style(@MapKit.MKDistanceFormatterUnitStyleAbbreviated)
  assert_eq(f.units(), @MapKit.MKDistanceFormatterUnitsMetric)
  assert_eq(f.unit_style(), @MapKit.MKDistanceFormatterUnitStyleAbbreviated)
  assert_eq(need(f.string_from_distance(1500.0), "1500 m").to_str(), "1.5 km")
  assert_eq(f.distance_from_string(@Foundation.NSString::of("2 km")), 2000.0)
  f.set_unit_style(@MapKit.MKDistanceFormatterUnitStyleFull)
  assert_true(
    need(f.string_from_distance(1500.0), "full").to_str().contains("kilometers"),
  )
}

///|
test "MKMapItem from MKPlacemark with editable fields" {
  let place = need(
    need(@MapKit.MKPlacemark::alloc(), "alloc").init_with_coordinate(coord(37.3349, -122.009)),
    "MKPlacemark",
  )
  let item = need(
    need(@MapKit.MKMapItem::alloc(), "alloc").init_with_placemark(place),
    "MKMapItem",
  )
  assert_false(item.is_current_location())
  item.set_name(Some(@Foundation.NSString::of("Apple Park")))
  item.set_phone_number(Some(@Foundation.NSString::of("+1-408-996-1010")))
  item.set_url(@Foundation.NSURL::parse("https://www.apple.com"))
  assert_eq(need(item.name(), "name").to_str(), "Apple Park")
  // MapKit normalises the phone number's formatting.
  assert_true(need(item.phone_number(), "phone").to_str().contains("996-1010"))
  assert_eq(
    need(need(item.url(), "url").absolute_string(), "abs").to_str(),
    "https://www.apple.com",
  )
  let cafe = need(@MapKit.mk_point_of_interest_category_cafe(), "cafe")
  item.set_point_of_interest_category(Some(cafe))
  assert_eq(
    @Foundation.NSString::from_object(
      need(item.point_of_interest_category(), "category").as_object(),
    ).to_str(),
    cafe.to_str(),
  )
  assert_true(item.placemark() is Some(_))
}

///|
test "MKPointOfInterestFilter include / exclude" {
  let cafe = need(@MapKit.mk_point_of_interest_category_cafe(), "cafe")
  let bank = need(@MapKit.mk_point_of_interest_category_bank(), "bank")
  let only_cafe = need(
    need(@MapKit.MKPointOfInterestFilter::alloc(), "alloc").init_including_categories(
      @Foundation.NSArrayOf::from_array([cafe]),
    ),
    "including",
  )
  assert_true(only_cafe.includes_category(cafe))
  assert_false(only_cafe.includes_category(bank))
  assert_true(only_cafe.excludes_category(bank))
  let all = need(@MapKit.MKPointOfInterestFilter::filter_including_all_categories(), "all")
  assert_true(all.includes_category(bank))
  let none = need(@MapKit.MKPointOfInterestFilter::filter_excluding_all_categories(), "none")
  assert_true(none.excludes_category(cafe))
}

///|
test "MKLocalSearchRequest query and region (not started)" {
  let req = need(
    need(@MapKit.MKLocalSearchRequest::alloc(), "alloc").init_with_natural_language_query(
      @Foundation.NSString::of("coffee"),
    ),
    "MKLocalSearchRequest",
  )
  assert_eq(need(req.natural_language_query(), "query").to_str(), "coffee")
  req.set_natural_language_query(Some(@Foundation.NSString::of("tea")))
  assert_eq(need(req.natural_language_query(), "query").to_str(), "tea")
  assert_eq(need(@MapKit.mk_error_domain(), "MKErrorDomain").to_str(), "MKErrorDomain")
  assert_eq(@MapKit.MKErrorUnknown, 1UL)
}