///|
/// Black-box ExposureNotification. No objc2 `src/tests` (lib.rs only).
/// iOS-only: absent on macOS, live on the iOS Simulator. Offline value
/// objects (`ENExposureConfiguration`, `ENTemporaryExposureKey`) round-trip
/// their properties; `ENManager` is never activated (needs an entitlement
/// and user consent). Constants are checked against `ENCommon.h`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn present() -> Bool {
  @ExposureNotification.ENExposureConfiguration::static_class() is Some(_)
}

///|
test "ENManager class presence matches the platform" {
  // macOS has no ExposureNotification classes; the Simulator has them all.
  let manager = @ExposureNotification.ENManager::static_class() is Some(_)
  assert_eq(manager, present())
  assert_eq(@ExposureNotification.ENTemporaryExposureKey::static_class() is Some(_), present())
}

///|
test "ENExposureConfiguration weight / threshold round-trip" {
  if !present() {
    return
  }
  let config = need(
    @ExposureNotification.ENExposureConfiguration::new(),
    "ENExposureConfiguration",
  )
  config.set_immediate_duration_weight(150.0)
  assert_eq(config.immediate_duration_weight(), 150.0)
  config.set_near_duration_weight(80.0)
  assert_eq(config.near_duration_weight(), 80.0)
  config.set_infectiousness_high_weight(200.0)
  assert_eq(config.infectiousness_high_weight(), 200.0)
  config.set_report_type_none_map(
    @ExposureNotification.ENDiagnosisReportTypeConfirmedTest,
  )
  assert_eq(
    config.report_type_none_map(),
    @ExposureNotification.ENDiagnosisReportTypeConfirmedTest,
  )
  config.set_days_since_last_exposure_threshold(14L)
  assert_eq(config.days_since_last_exposure_threshold(), 14L)
  config.set_minimum_risk_score_full_range(42.5)
  assert_eq(config.minimum_risk_score_full_range(), 42.5)
  let thresholds = @Foundation.NSArrayOf::from_array([
    need(@Foundation.NSNumber::new_i64(50L), "50"),
    need(@Foundation.NSNumber::new_i64(70L), "70"),
  ])
  config.set_attenuation_duration_thresholds(thresholds)
  let back = need(config.attenuation_duration_thresholds(), "thresholds")
  assert_eq(back.len(), 2)
  let second : @Foundation.NSNumber = need(back.get_as(1), "thresholds[1]")
  assert_eq(second.as_i64(), 70L)
}

///|
test "ENTemporaryExposureKey round-trip" {
  if !present() {
    return
  }
  let key = need(@ExposureNotification.ENTemporaryExposureKey::new(), "key")
  let bytes = b"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x09\x0a\x0b\x0c\x0d\x0e\x0f"
  key.set_key_data(need(@Foundation.NSData::from_bytes(bytes), "NSData"))
  assert_eq(need(key.key_data(), "keyData").to_bytes(), bytes)
  key.set_rolling_period(144)
  assert_eq(key.rolling_period(), 144)
  key.set_rolling_start_number(2_650_000)
  assert_eq(key.rolling_start_number(), 2_650_000)
  key.set_transmission_risk_level(@ExposureNotification.ENRiskLevelMax.reinterpret_as_int())
  assert_eq(key.transmission_risk_level().reinterpret_as_uint(), @ExposureNotification.ENRiskLevelMax)
}

///|
test "ExposureNotification constants match ENCommon.h" {
  assert_eq(@ExposureNotification.ENErrorCodeUnknown, 1L)
  assert_eq(@ExposureNotification.ENErrorCodeAPIMisuse, 10L)
  assert_eq(@ExposureNotification.ENErrorCodeTravelStatusNotAvailable, 17L)
  assert_eq(@ExposureNotification.ENAttenuationMax, 255U)
  assert_eq(@ExposureNotification.ENAuthorizationStatusAuthorized, 3L)
  assert_eq(@ExposureNotification.ENDiagnosisReportTypeRevoked, 5U)
  assert_eq(@ExposureNotification.ENRiskWeightMaxV2, 250U)
  assert_eq(@ExposureNotification.ENStatusUnauthorized, 6L)
}