///|
/// - **Overlay**: builder-values
///
/// Handwritten CoreLocation covers and `_LocationEssentials` bindings
/// (mirroring objc2 `CoreLocation/src/location.rs`, which inlines
/// `CLLocationEssentials.h`).

///|
extern "C" fn objc2_cl_coord2d_is_valid(
  latitude : Double,
  longitude : Double,
) -> Bool = "objc2_CLLocationCoordinate2DIsValid"

///|
extern "C" fn objc2_k_cl_coord2d_invalid_lat() -> Double = "objc2_kCLLocationCoordinate2DInvalid_lat"

///|
extern "C" fn objc2_k_cl_coord2d_invalid_lon() -> Double = "objc2_kCLLocationCoordinate2DInvalid_lon"

///|
/// `CLLocationCoordinate2DMake`.
pub fn cl_location_coordinate2d_make(
  latitude : Double,
  longitude : Double,
) -> CLLocationCoordinate2D {
  { latitude, longitude, }
}

///|
/// Whether `coordinate` has valid latitude (`[-90, 90]`) and longitude
/// (`[-180, 180]`) (`CLLocationCoordinate2DIsValid`).
pub fn cl_location_coordinate2d_is_valid(
  coordinate : CLLocationCoordinate2D,
) -> Bool {
  objc2_cl_coord2d_is_valid(coordinate.latitude, coordinate.longitude)
}

///|
/// Sentinel invalid coordinate (`kCLLocationCoordinate2DInvalid`).
pub fn k_cl_location_coordinate2d_invalid() -> CLLocationCoordinate2D {
  {
    latitude: objc2_k_cl_coord2d_invalid_lat(),
    longitude: objc2_k_cl_coord2d_invalid_lon(),
  }
}

///|
/// `kCLDistanceFilterNone`.
pub fn k_cl_distance_filter_none() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLDistanceFilterNone")
}

///|
/// `kCLLocationAccuracyBestForNavigation`.
pub fn k_cl_location_accuracy_best_for_navigation() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyBestForNavigation")
}

///|
/// `kCLLocationAccuracyBest`.
pub fn k_cl_location_accuracy_best() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyBest")
}

///|
/// `kCLLocationAccuracyNearestTenMeters`.
pub fn k_cl_location_accuracy_nearest_ten_meters() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyNearestTenMeters")
}

///|
/// `kCLLocationAccuracyHundredMeters`.
pub fn k_cl_location_accuracy_hundred_meters() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyHundredMeters")
}

///|
/// `kCLLocationAccuracyKilometer`.
pub fn k_cl_location_accuracy_kilometer() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyKilometer")
}

///|
/// `kCLLocationAccuracyThreeKilometers`.
pub fn k_cl_location_accuracy_three_kilometers() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyThreeKilometers")
}

///|
/// `kCLLocationAccuracyReduced`.
pub fn k_cl_location_accuracy_reduced() -> Double {
  @Objc2Runtime.symbol_f64(b"kCLLocationAccuracyReduced")
}

///|
/// `CLLocationDistanceMax`.
pub fn cl_location_distance_max() -> Double {
  @Objc2Runtime.symbol_f64(b"CLLocationDistanceMax")
}

///|
/// `CLTimeIntervalMax`.
pub fn cl_time_interval_max() -> Double {
  @Objc2Runtime.symbol_f64(b"CLTimeIntervalMax")
}

///|
/// Logical building floor (`CLFloor`).
pub struct CLFloor(Object)

///|
pub fn CLFloor::from_object(obj : Object) -> CLFloor {
  CLFloor(obj)
}

///|
pub fn CLFloor::as_object(self : CLFloor) -> Object {
  self.0
}

///|
pub fn CLFloor::as_nsobject(self : CLFloor) -> @Foundation.NSObject {
  @Foundation.NSObject::from_object(self.0)
}

///|
pub fn CLFloor::adopt(p : NullableObject) -> CLFloor? {
  match @Objc2Runtime.adopt_object(p) {
    None => None
    Some(o) => Some(CLFloor::from_object(o))
  }
}

///|
pub fn CLFloor::static_class() -> Class? {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"CLFloor"))
}

///|
pub impl @Objc2Runtime.ObjCObject for CLFloor with fn as_object(self) {
  self.as_object()
}

///|
pub impl @Objc2Runtime.ObjCObject for CLFloor with fn from_object(obj) {
  CLFloor::from_object(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for CLFloor with fn static_class() {
  CLFloor::static_class()
}

///|
pub extend CLFloor with @Objc2Runtime.ObjCObject::{tap}

///|
pub impl Eq for CLFloor with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.as_object(), other.as_object())
}

///|
pub extend CLFloor with Eq::{equal, not_equal}

///|
pub impl Hash for CLFloor with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.as_object()))
}

///|
pub extend CLFloor with Hash::{hash_combine, hash}

///|
pub impl Show for CLFloor with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.as_object()))
}

///|
pub extend CLFloor with Show::{output, to_string}

///|
pub fn CLFloor::alloc() -> CLFloor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLFloor"),
      @Objc2Runtime.sel_register(b"alloc"),
      @Objc2Runtime.Alloc,
    ) {
    None => None
    Some(o) => Some(CLFloor::from_object(o))
  }
}

///|
pub fn CLFloor::init(self : CLFloor) -> CLFloor? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"init"),
      @Objc2Runtime.Init,
    ) {
    None => None
    Some(o) => Some(CLFloor::from_object(o))
  }
}

///|
pub fn CLFloor::new() -> CLFloor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLFloor"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(CLFloor::from_object(o))
  }
}

///|
/// `-[CLFloor level]`.
pub fn CLFloor::level(self : CLFloor) -> Int64 {
  @Objc2Runtime.msg_send_i64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"level"),
  )
}

///|
/// Metadata about the origin of a `CLLocation` (`CLLocationSourceInformation`).
pub struct CLLocationSourceInformation(Object)

///|
pub fn CLLocationSourceInformation::from_object(
  obj : Object,
) -> CLLocationSourceInformation {
  CLLocationSourceInformation(obj)
}

///|
pub fn CLLocationSourceInformation::as_object(
  self : CLLocationSourceInformation,
) -> Object {
  self.0
}

///|
pub fn CLLocationSourceInformation::as_nsobject(
  self : CLLocationSourceInformation,
) -> @Foundation.NSObject {
  @Foundation.NSObject::from_object(self.0)
}

///|
pub fn CLLocationSourceInformation::adopt(
  p : NullableObject,
) -> CLLocationSourceInformation? {
  match @Objc2Runtime.adopt_object(p) {
    None => None
    Some(o) => Some(CLLocationSourceInformation::from_object(o))
  }
}

///|
pub fn CLLocationSourceInformation::static_class() -> Class? {
  @Objc2Runtime.adopt_class(
    @Objc2Runtime.class_get(b"CLLocationSourceInformation"),
  )
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocationSourceInformation with fn as_object(
  self,
) {
  self.as_object()
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocationSourceInformation with fn from_object(
  obj,
) {
  CLLocationSourceInformation::from_object(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocationSourceInformation with fn static_class() {
  CLLocationSourceInformation::static_class()
}

///|
pub extend CLLocationSourceInformation with @Objc2Runtime.ObjCObject::{tap}

///|
pub impl Eq for CLLocationSourceInformation with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.as_object(), other.as_object())
}

///|
pub extend CLLocationSourceInformation with Eq::{equal, not_equal}

///|
pub impl Hash for CLLocationSourceInformation with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.as_object()))
}

///|
pub extend CLLocationSourceInformation with Hash::{hash_combine, hash}

///|
pub impl Show for CLLocationSourceInformation with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.as_object()))
}

///|
pub extend CLLocationSourceInformation with Show::{output, to_string}

///|
pub fn CLLocationSourceInformation::alloc() -> CLLocationSourceInformation? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLLocationSourceInformation"),
      @Objc2Runtime.sel_register(b"alloc"),
      @Objc2Runtime.Alloc,
    ) {
    None => None
    Some(o) => Some(CLLocationSourceInformation::from_object(o))
  }
}

///|
pub fn CLLocationSourceInformation::init(
  self : CLLocationSourceInformation,
) -> CLLocationSourceInformation? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"init"),
      @Objc2Runtime.Init,
    ) {
    None => None
    Some(o) => Some(CLLocationSourceInformation::from_object(o))
  }
}

///|
pub fn CLLocationSourceInformation::new() -> CLLocationSourceInformation? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLLocationSourceInformation"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(CLLocationSourceInformation::from_object(o))
  }
}

///|
#borrow(obj)
extern "C" fn objc2_cl_source_info_init_states(
  obj : Object,
  is_software : Bool,
  is_accessory : Bool,
) -> NullableObject = "objc2_CLLocationSourceInformation_initWithStates"

///|
/// `-[CLLocationSourceInformation initWithSoftwareSimulationState:andExternalAccessoryState:]`.
pub fn CLLocationSourceInformation::init_with_software_simulation_state_and_external_accessory_state(
  self : CLLocationSourceInformation,
  is_software : Bool,
  is_accessory : Bool,
) -> CLLocationSourceInformation? {
  CLLocationSourceInformation::adopt(
    objc2_cl_source_info_init_states(
      self.as_object(),
      is_software,
      is_accessory,
    ),
  )
}

///|
/// Allocate and initialize a `CLLocationSourceInformation` with simulation and accessory flags.
pub fn CLLocationSourceInformation::from_states(
  is_software : Bool,
  is_accessory : Bool,
) -> CLLocationSourceInformation? {
  match CLLocationSourceInformation::alloc() {
    None => None
    Some(s) =>
      s.init_with_software_simulation_state_and_external_accessory_state(
        is_software, is_accessory,
      )
  }
}

///|
/// `-[CLLocationSourceInformation isSimulatedBySoftware]`.
pub fn CLLocationSourceInformation::is_simulated_by_software(
  self : CLLocationSourceInformation,
) -> Bool {
  @Objc2Runtime.msg_send_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"isSimulatedBySoftware"),
  )
}

///|
/// `-[CLLocationSourceInformation isProducedByAccessory]`.
pub fn CLLocationSourceInformation::is_produced_by_accessory(
  self : CLLocationSourceInformation,
) -> Bool {
  @Objc2Runtime.msg_send_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"isProducedByAccessory"),
  )
}

///|
/// Geographical location with altitude, accuracy, course, speed, and timestamp (`CLLocation`).
pub struct CLLocation(Object)

///|
pub fn CLLocation::from_object(obj : Object) -> CLLocation {
  CLLocation(obj)
}

///|
pub fn CLLocation::as_object(self : CLLocation) -> Object {
  self.0
}

///|
pub fn CLLocation::as_nsobject(self : CLLocation) -> @Foundation.NSObject {
  @Foundation.NSObject::from_object(self.0)
}

///|
pub fn CLLocation::adopt(p : NullableObject) -> CLLocation? {
  match @Objc2Runtime.adopt_object(p) {
    None => None
    Some(o) => Some(CLLocation::from_object(o))
  }
}

///|
pub fn CLLocation::static_class() -> Class? {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"CLLocation"))
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocation with fn as_object(self) {
  self.as_object()
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocation with fn from_object(obj) {
  CLLocation::from_object(obj)
}

///|
pub impl @Objc2Runtime.ObjCObject for CLLocation with fn static_class() {
  CLLocation::static_class()
}

///|
pub extend CLLocation with @Objc2Runtime.ObjCObject::{tap}

///|
pub impl Eq for CLLocation with fn equal(self, other) {
  @Objc2Runtime.object_is_equal(self.as_object(), other.as_object())
}

///|
pub extend CLLocation with Eq::{equal, not_equal}

///|
pub impl Hash for CLLocation with fn hash_combine(self, hasher) {
  hasher.combine_int(@Objc2Runtime.object_hash(self.as_object()))
}

///|
pub extend CLLocation with Hash::{hash_combine, hash}

///|
pub impl Show for CLLocation with fn output(self, logger) {
  logger.write_string(@Objc2Runtime.object_description_string(self.as_object()))
}

///|
pub extend CLLocation with Show::{output, to_string}

///|
pub fn CLLocation::alloc() -> CLLocation? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLLocation"),
      @Objc2Runtime.sel_register(b"alloc"),
      @Objc2Runtime.Alloc,
    ) {
    None => None
    Some(o) => Some(CLLocation::from_object(o))
  }
}

///|
pub fn CLLocation::init(self : CLLocation) -> CLLocation? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"init"),
      @Objc2Runtime.Init,
    ) {
    None => None
    Some(o) => Some(CLLocation::from_object(o))
  }
}

///|
pub fn CLLocation::new() -> CLLocation? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"CLLocation"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(CLLocation::from_object(o))
  }
}

///|
/// `-[CLLocation initWithLatitude:longitude:]`.
pub fn CLLocation::init_with_latitude_longitude(
  self : CLLocation,
  latitude : Double,
  longitude : Double,
) -> CLLocation? {
  match
    @Objc2Runtime.msg_send_id_f64_f64(
      self.as_object(),
      @Objc2Runtime.sel_register(b"initWithLatitude:longitude:"),
      latitude,
      longitude,
      @Objc2Runtime.Init,
    ) {
    None => None
    Some(o) => Some(CLLocation::from_object(o))
  }
}

///|
/// Create a `CLLocation` from `(latitude, longitude)` (`alloc` + `initWithLatitude:longitude:`).
pub fn CLLocation::from_lat_lon(
  latitude : Double,
  longitude : Double,
) -> CLLocation? {
  match CLLocation::alloc() {
    None => None
    Some(loc) => loc.init_with_latitude_longitude(latitude, longitude)
  }
}

///|
#borrow(obj, timestamp)
extern "C" fn objc2_cl_location_init5(
  obj : Object,
  lat : Double,
  lon : Double,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  timestamp : Object,
) -> NullableObject = "objc2_CLLocation_initWithCoordinate5"

///|
#borrow(obj, timestamp)
extern "C" fn objc2_cl_location_init7(
  obj : Object,
  lat : Double,
  lon : Double,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  speed : Double,
  timestamp : Object,
) -> NullableObject = "objc2_CLLocation_initWithCoordinate7"

///|
#borrow(obj, timestamp)
extern "C" fn objc2_cl_location_init9(
  obj : Object,
  lat : Double,
  lon : Double,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  course_accuracy : Double,
  speed : Double,
  speed_accuracy : Double,
  timestamp : Object,
) -> NullableObject = "objc2_CLLocation_initWithCoordinate9"

///|
#borrow(obj, timestamp, source_info)
extern "C" fn objc2_cl_location_init10(
  obj : Object,
  lat : Double,
  lon : Double,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  course_accuracy : Double,
  speed : Double,
  speed_accuracy : Double,
  timestamp : Object,
  source_info : Object,
) -> NullableObject = "objc2_CLLocation_initWithCoordinate10"

///|
/// `-[CLLocation initWithCoordinate:altitude:horizontalAccuracy:verticalAccuracy:timestamp:]`.
pub fn CLLocation::init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_timestamp(
  self : CLLocation,
  coordinate : CLLocationCoordinate2D,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  timestamp : @Foundation.NSDate,
) -> CLLocation? {
  CLLocation::adopt(
    objc2_cl_location_init5(
      self.as_object(),
      coordinate.latitude,
      coordinate.longitude,
      altitude,
      h_accuracy,
      v_accuracy,
      timestamp.as_object(),
    ),
  )
}

///|
/// `-[CLLocation initWithCoordinate:altitude:horizontalAccuracy:verticalAccuracy:course:speed:timestamp:]`.
pub fn CLLocation::init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_course_speed_timestamp(
  self : CLLocation,
  coordinate : CLLocationCoordinate2D,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  speed : Double,
  timestamp : @Foundation.NSDate,
) -> CLLocation? {
  CLLocation::adopt(
    objc2_cl_location_init7(
      self.as_object(),
      coordinate.latitude,
      coordinate.longitude,
      altitude,
      h_accuracy,
      v_accuracy,
      course,
      speed,
      timestamp.as_object(),
    ),
  )
}

///|
/// `-[CLLocation initWithCoordinate:altitude:horizontalAccuracy:verticalAccuracy:course:courseAccuracy:speed:speedAccuracy:timestamp:]`.
pub fn CLLocation::init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_course_course_accuracy_speed_speed_accuracy_timestamp(
  self : CLLocation,
  coordinate : CLLocationCoordinate2D,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  course_accuracy : Double,
  speed : Double,
  speed_accuracy : Double,
  timestamp : @Foundation.NSDate,
) -> CLLocation? {
  CLLocation::adopt(
    objc2_cl_location_init9(
      self.as_object(),
      coordinate.latitude,
      coordinate.longitude,
      altitude,
      h_accuracy,
      v_accuracy,
      course,
      course_accuracy,
      speed,
      speed_accuracy,
      timestamp.as_object(),
    ),
  )
}

///|
/// `-[CLLocation initWithCoordinate:altitude:horizontalAccuracy:verticalAccuracy:course:courseAccuracy:speed:speedAccuracy:timestamp:sourceInfo:]`.
pub fn CLLocation::init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_course_course_accuracy_speed_speed_accuracy_timestamp_source_info(
  self : CLLocation,
  coordinate : CLLocationCoordinate2D,
  altitude : Double,
  h_accuracy : Double,
  v_accuracy : Double,
  course : Double,
  course_accuracy : Double,
  speed : Double,
  speed_accuracy : Double,
  timestamp : @Foundation.NSDate,
  source_info : CLLocationSourceInformation,
) -> CLLocation? {
  CLLocation::adopt(
    objc2_cl_location_init10(
      self.as_object(),
      coordinate.latitude,
      coordinate.longitude,
      altitude,
      h_accuracy,
      v_accuracy,
      course,
      course_accuracy,
      speed,
      speed_accuracy,
      timestamp.as_object(),
      source_info.as_object(),
    ),
  )
}

///|
/// Create a `CLLocation` from a `CLLocationCoordinate2D`, altitude, accuracies, and timestamp.
pub fn CLLocation::from_coordinate(
  coordinate : CLLocationCoordinate2D,
  altitude : Double,
  horizontal_accuracy : Double,
  vertical_accuracy : Double,
  timestamp : @Foundation.NSDate,
) -> CLLocation? {
  match CLLocation::alloc() {
    None => None
    Some(loc) =>
      loc.init_with_coordinate_altitude_horizontal_accuracy_vertical_accuracy_timestamp(
        coordinate, altitude, horizontal_accuracy, vertical_accuracy, timestamp,
      )
  }
}

///|
/// `-[CLLocation coordinate]`.
pub fn CLLocation::coordinate(self : CLLocation) -> CLLocationCoordinate2D {
  let (latitude, longitude) = @Objc2Runtime.msg_send_d2_tuple(
    self.as_object(),
    @Objc2Runtime.sel_register(b"coordinate"),
  )
  { latitude, longitude, }
}

///|
/// `-[CLLocation altitude]`.
pub fn CLLocation::altitude(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"altitude"),
  )
}

///|
/// `-[CLLocation ellipsoidalAltitude]`.
pub fn CLLocation::ellipsoidal_altitude(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"ellipsoidalAltitude"),
  )
}

///|
/// `-[CLLocation horizontalAccuracy]`.
pub fn CLLocation::horizontal_accuracy(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"horizontalAccuracy"),
  )
}

///|
/// `-[CLLocation verticalAccuracy]`.
pub fn CLLocation::vertical_accuracy(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"verticalAccuracy"),
  )
}

///|
/// `-[CLLocation course]`.
pub fn CLLocation::course(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"course"),
  )
}

///|
/// `-[CLLocation courseAccuracy]`.
pub fn CLLocation::course_accuracy(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"courseAccuracy"),
  )
}

///|
/// `-[CLLocation speed]`.
pub fn CLLocation::speed(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"speed"),
  )
}

///|
/// `-[CLLocation speedAccuracy]`.
pub fn CLLocation::speed_accuracy(self : CLLocation) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"speedAccuracy"),
  )
}

///|
/// `-[CLLocation timestamp]`.
pub fn CLLocation::timestamp(self : CLLocation) -> @Foundation.NSDate? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"timestamp"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(@Foundation.NSDate::from_object(o))
  }
}

///|
/// `-[CLLocation floor]`.
pub fn CLLocation::floor(self : CLLocation) -> CLFloor? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"floor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(CLFloor::from_object(o))
  }
}

///|
/// `-[CLLocation sourceInformation]`.
pub fn CLLocation::source_information(
  self : CLLocation,
) -> CLLocationSourceInformation? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"sourceInformation"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(CLLocationSourceInformation::from_object(o))
  }
}

///|
/// Lateral distance in meters between `self` and `location` (`-[CLLocation distanceFromLocation:]`).
pub fn CLLocation::distance_from_location(
  self : CLLocation,
  location : CLLocation,
) -> Double {
  @Objc2Runtime.msg_send_f64_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"distanceFromLocation:"),
    location.as_object(),
  )
}

///|
/// Deprecated alias for `distance_from_location` (`-[CLLocation getDistanceFrom:]`).
pub fn CLLocation::get_distance_from(
  self : CLLocation,
  location : CLLocation,
) -> Double {
  @Objc2Runtime.msg_send_f64_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"getDistanceFrom:"),
    location.as_object(),
  )
}

///|
/// Create a `CLCircularRegion` from a `CLLocationCoordinate2D`, radius (meters), and identifier.
pub fn CLCircularRegion::from_center(
  center : CLLocationCoordinate2D,
  radius : Double,
  identifier : String,
) -> CLCircularRegion {
  CLCircularRegion::alloc().init_with_center(
    center,
    radius~,
    identifier=@Foundation.NSString::of(identifier),
  )
}

///|
/// Query the current CoreLocation authorization status using the non-deprecated
/// `-[CLLocationManager authorizationStatus]` instance property (macOS 11+ /
/// iOS 14+). Returns `CLAuthorizationStatus::restricted()` when
/// `CLLocationManager` is unavailable.
pub fn CLLocationManager::current_authorization_status() -> CLAuthorizationStatus {
  guard CLLocationManager::static_class() is Some(_) else {
    return CLAuthorizationStatus::restricted()
  }
  CLLocationManager::new().authorization_status()
}
