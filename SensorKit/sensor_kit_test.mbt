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
  let req = need(@SensorKit.SRFetchRequest::new(), "SRFetchRequest")
  req.set_from(1.0)
  req.set_to(2.0)
  assert_eq(req.from(), 1.0)
  assert_eq(req.to(), 2.0)
  let dev = need(@SensorKit.SRDevice::current_device(), "SRDevice.currentDevice")
  assert_true(need(dev.model(), "model").length() > 0UL)
  assert_true(need(dev.system_name(), "systemName").length() > 0UL)
  assert_true(need(dev.product_type(), "productType").length() > 0UL)
  req.set_device(dev)
  let back = need(req.device(), "device")
  assert_true(back == dev)
  assert_eq(need(back.model(), "model").to_str(), need(dev.model(), "model").to_str())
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
  assert_eq(acc.to_str(), "com.apple.SensorKit.motion.accelerometer")
  let reader = need(@SensorKit.SRSensorReader::alloc(), "alloc").init_with_sensor(
    acc,
  )
  let sys = need(
    need(@SensorKit.SRDevice::current_device(), "currentDevice").system_name(),
    "systemName",
  ).to_str()
  let reader = match reader {
    Some(r) => r
    None => {
      // SRSensorReader is API_UNAVAILABLE(macos): the macOS stub returns nil.
      assert_false(sys.contains("iOS"))
      return
    }
  }
  let sensor : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(reader.sensor(), "sensor")),
    "cast NSString",
  )
  assert_eq(sensor.to_str(), acc.to_str())
  assert_true(reader.delegate() is None)
  let status = reader.authorization_status()
  assert_true(
    status.0 >= @SensorKit.SRAuthorizationStatusNotDetermined &&
    status.0 <= @SensorKit.SRAuthorizationStatusDenied,
  )
}

///|
test "SensorKit string constants" {
  let s = fn(o : @Foundation.NSString?, what : String) { need(o, what).to_str() }
  assert_eq(s(@SensorKit.sr_sensor_ambient_light_sensor(), "als"), "com.apple.SensorKit.als")
  assert_eq(s(@SensorKit.sr_error_domain(), "SRErrorDomain"), "SRErrorDomain")
  assert_eq(
    s(@SensorKit.sr_device_usage_category_games(), "games"),
    "SRDeviceUsageCategoryGames",
  )
  assert_eq(@SensorKit.SRAuthorizationStatusAuthorized, 1L)
}