///|
/// Black-box SensorKit. No objc2 `src/tests`. Offline: `SRFetchRequest`
/// configuration (time window + `SRDevice`), `SRDevice.currentDevice`,
/// `SRSensorReader` construction and status read (no authorization request,
/// no recording), `SRAbsoluteTime` C functions, sensor string constants.
/// ARFaceAnchor stays external.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SRFetchRequest from/to and device round-trip" {
  let req = @SensorKit.SRFetchRequest::new()
  req.set_from(1.0)
  req.set_to(2.0)
  assert_eq(req.from(), 1.0)
  assert_eq(req.to(), 2.0)
  let dev = @SensorKit.SRDevice::current_device()
  assert_true(dev.model().length() > 0)
  assert_true(dev.system_name().length() > 0)
  assert_true(dev.product_type().length() > 0)
  req.set_device(dev)
  let back = req.device()
  assert_true(back == dev)
  assert_eq(back.model(), dev.model())
}

///|
test "SRAbsoluteTime current and CFAbsoluteTime conversion" {
  let now = @SensorKit.sr_absolute_time_get_current()
  assert_true(now > 0.0)
  assert_true(@SensorKit.sr_absolute_time_get_current() >= now)
  let t = 12345.0
  let cf = @SensorKit.sr_absolute_time_to_cf_absolute_time(t)
  let back = @SensorKit.sr_absolute_time_from_cf_absolute_time(cf)
  let d = back - t
  assert_true(d < 0.001 && d > -0.001)
  // A one-second step survives the conversion.
  let cf2 = @SensorKit.sr_absolute_time_to_cf_absolute_time(t + 1.0)
  let step = cf2 - cf
  assert_true(step > 0.999 && step < 1.001)
}

///|
test "SRSensorReader initWithSensor: and status read" {
  let acc = need(@SensorKit.sr_sensor_accelerometer(), "SRSensorAccelerometer")
  assert_eq(acc, "com.apple.SensorKit.motion.accelerometer")
  let reader = @SensorKit.SRSensorReader::alloc().init_with_sensor(acc)
  let sys = @SensorKit.SRDevice::current_device().system_name()
  let reader = match reader {
    Some(r) => r
    None => {
      // SRSensorReader is API_UNAVAILABLE(macos): the macOS stub returns nil.
      assert_false(sys.contains("iOS"))
      return
    }
  }
  assert_eq(reader.sensor(), acc)
  assert_true(reader.delegate() is None)
  let status = reader.authorization_status()
  assert_true(
    status.0 >= @SensorKit.SRAuthorizationStatusNotDetermined &&
    status.0 <= @SensorKit.SRAuthorizationStatusDenied,
  )
}

///|
test "SensorKit string constants" {
  let s = fn(o : String?, what : String) { need(o, what) }
  assert_eq(
    s(@SensorKit.sr_sensor_ambient_light_sensor(), "als"),
    "com.apple.SensorKit.als",
  )
  assert_eq(s(@SensorKit.sr_error_domain(), "SRErrorDomain"), "SRErrorDomain")
  assert_eq(
    s(@SensorKit.sr_device_usage_category_games(), "games"),
    "SRDeviceUsageCategoryGames",
  )
  assert_eq(@SensorKit.SRAuthorizationStatusAuthorized, 1L)
}
