///|
/// Black-box CoreMotion. No objc2 `src/tests`. Offline: `CMMotionManager`
/// update intervals and flags, authorization-status reads (no prompt), and
/// enum values against the SDK headers. Hardware updates and `query*` (TCC)
/// are never started. Data objects (`CMLogItem`, `CMAttitude`,
/// `CMAccelerometerData`) are framework-vended: `[CMAttitude new]` /
/// `[[CMLogItem new] timestamp]` segfault in plain Objective-C too, so they
/// are not constructed here.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CMMotionManager update intervals round-trip" {
  let mgr = need(@CoreMotion.CMMotionManager::new(), "CMMotionManager")
  mgr.set_accelerometer_update_interval(0.25)
  mgr.set_gyro_update_interval(0.125)
  mgr.set_device_motion_update_interval(0.0625)
  assert_eq(mgr.accelerometer_update_interval(), 0.25)
  assert_eq(mgr.gyro_update_interval(), 0.125)
  // The magnetometer interval is clamped by the framework (reads 0.04
  // without the sensor), so only its sign is checked.
  assert_true(mgr.magnetometer_update_interval() > 0.0)
  assert_eq(mgr.device_motion_update_interval(), 0.0625)
  // A second manager keeps its own defaults.
  let other = need(@CoreMotion.CMMotionManager::new(), "CMMotionManager 2")
  assert_true(other.accelerometer_update_interval() != 0.25)
  mgr.set_shows_device_movement_display(true)
  assert_true(mgr.shows_device_movement_display())
  mgr.set_shows_device_movement_display(false)
  assert_false(mgr.shows_device_movement_display())
}

///|
test "CMMotionManager is idle before any start*Updates" {
  let mgr = need(@CoreMotion.CMMotionManager::new(), "CMMotionManager")
  assert_false(mgr.is_accelerometer_active())
  assert_false(mgr.is_gyro_active())
  assert_false(mgr.is_magnetometer_active())
  assert_false(mgr.is_device_motion_active())
  assert_true(mgr.accelerometer_data() is None)
  assert_true(mgr.gyro_data() is None)
  assert_true(mgr.magnetometer_data() is None)
  assert_true(mgr.device_motion() is None)
  // Default reference frame is XArbitraryZVertical.
  assert_eq(
    mgr.attitude_reference_frame(),
    @CoreMotion.CMAttitudeReferenceFrame::x_arbitrary_z_vertical(),
  )
  // availableAttitudeReferenceFrames is a bitmask of the four frames.
  let frames = @CoreMotion.CMMotionManager::available_attitude_reference_frames()
  assert_eq(frames.bits() & 15L.lnot(), 0L)
}

///|
test "authorization status reads are in CMAuthorizationStatus range" {
  let in_range = fn(s : @CoreMotion.CMAuthorizationStatus) {
    s >= @CoreMotion.CMAuthorizationStatus::not_determined() &&
    s <= @CoreMotion.CMAuthorizationStatus::authorized()
  }
  assert_true(in_range(@CoreMotion.CMMotionManager::authorization_status()))
  assert_true(in_range(@CoreMotion.CMMotionActivityManager::authorization_status()))
  assert_true(in_range(@CoreMotion.CMPedometer::authorization_status()))
  assert_true(in_range(@CoreMotion.CMAltimeter::authorization_status()))
  assert_true(in_range(@CoreMotion.CMSensorRecorder::authorization_status()))
  ignore(@CoreMotion.CMPedometer::is_step_counting_available())
  ignore(@CoreMotion.CMAltimeter::is_relative_altitude_available())
  ignore(@CoreMotion.CMMotionActivityManager::is_activity_available())
}

///|
test "CoreMotion enum values match CMAttitude.h / CMError.h / CMAuthorization.h" {
  assert_eq(@CoreMotion.CMAuthorizationStatusNotDetermined, 0L)
  assert_eq(@CoreMotion.CMAuthorizationStatusAuthorized, 3L)
  assert_eq(@CoreMotion.CMAttitudeReferenceFrame::x_arbitrary_z_vertical().bits(), 1L)
  assert_eq(@CoreMotion.CMAttitudeReferenceFrame::x_arbitrary_corrected_z_vertical().bits(), 2L)
  assert_eq(@CoreMotion.CMAttitudeReferenceFrame::x_magnetic_north_z_vertical().bits(), 4L)
  assert_eq(@CoreMotion.CMAttitudeReferenceFrame::x_true_north_z_vertical().bits(), 8L)
  assert_eq(@CoreMotion.CMMagneticFieldCalibrationAccuracyUncalibrated, -1)
  assert_eq(@CoreMotion.CMErrorNULL, 100U)
  assert_eq(@CoreMotion.CMErrorNotAuthorized, 111U)
  assert_eq(@CoreMotion.CMMotionActivityConfidenceHigh, 2L)
}