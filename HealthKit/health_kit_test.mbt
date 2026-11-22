///|
/// Black-box HealthKit. `HKUnit` algebra, `HKQuantity` conversions &
/// comparison, `HKQuantityType` / `HKQuantitySample`, walking steadiness
/// quantity bounds, `HKFHIRVersion` parsing + error handling, and
/// `HKAudiogramSensitivityPoint` validation.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "HKUnit algebra and HKQuantity unit conversions & compare" {
  ignore(@HealthKit.HKHealthStore::is_health_data_available())
  let g = @HealthKit.HKUnit::gram_unit()
  assert_false(g.is_null())
  assert_eq(g.unit_string(), "g")

  let kg = @HealthKit.HKUnit::unit_from_string("kg")
  let q_2kg = @HealthKit.HKQuantity::quantity_with_unit(kg, double_value=2.5)
  assert_true(q_2kg.is_compatible_with_unit(g))
  assert_eq(q_2kg.double_value_for_unit(g), 2500.0)
  assert_eq(q_2kg.double_value_for_unit(kg), 2.5)

  let q_3kg = @HealthKit.HKQuantity::quantity_with_unit(kg, double_value=3.0)
  assert_eq(q_2kg.compare(q_3kg), -1L)
  assert_eq(q_3kg.compare(q_2kg), 1L)
  assert_eq(q_2kg.compare(q_2kg), 0L)

  // Unit division: meter / second
  let m = @HealthKit.HKUnit::meter_unit()
  let s = @HealthKit.HKUnit::second_unit()
  let m_per_s = m.unit_divided_by_unit(s)
  let parsed_mps = @HealthKit.HKUnit::unit_from_string("m/s")
  let speed = @HealthKit.HKQuantity::quantity_with_unit(m_per_s, double_value=10.0)
  assert_true(speed.is_compatible_with_unit(parsed_mps))
  assert_eq(speed.double_value_for_unit(parsed_mps), 10.0)
}

///|
test "HKQuantityType, HKQuantitySample, and AppleWalkingSteadiness bounds" {
  let ws_id = need(
    @HealthKit.hk_quantity_type_identifier_apple_walking_steadiness(),
    "hk_quantity_type_identifier_apple_walking_steadiness",
  )
  let qtype = need(
    @HealthKit.HKObjectType::quantity_type_for_identifier(ws_id),
    "quantity_type_for_identifier",
  )
  let pct = @HealthKit.HKUnit::percent_unit()
  assert_true(qtype.is_compatible_with_unit(pct))

  let qty = @HealthKit.HKQuantity::quantity_with_unit(pct, double_value=0.75)
  let start = @Foundation.NSDate::date_with_time_interval_since1970(1700000000.0)
  let end = @Foundation.NSDate::date_with_time_interval_since1970(1700000060.0)
  let sample = @HealthKit.HKQuantitySample::quantity_sample_with_type(
      qtype,
      quantity=qty,
      start_date=start,
      end_date=end,
    )
  assert_eq(sample.count(), 1L)
  let got_qty = sample.quantity()
  assert_eq(got_qty.double_value_for_unit(pct), 0.75)

  // HKAppleWalkingSteadinessMinimum/MaximumQuantityForClassification(1 = OK)
  let min_q = @HealthKit.hk_apple_walking_steadiness_minimum_quantity_for_classification(
        1L,
      )
  let max_q = @HealthKit.hk_apple_walking_steadiness_maximum_quantity_for_classification(
        1L,
      )
  assert_true(min_q.is_compatible_with_unit(pct))
  assert_true(max_q.is_compatible_with_unit(pct))
  assert_true(min_q.double_value_for_unit(pct) >= 0.0)
  assert_true(
    max_q.double_value_for_unit(pct) >= min_q.double_value_for_unit(pct),
  )
}

///|
test "HKFHIRVersion and HKAudiogramSensitivityPoint round-trips and error paths" {
  let v = @HealthKit.HKFHIRVersion::version_from_version_string(
      @Foundation.NSString::of("4.0.1"),
    )
  assert_eq(v.major_version(), 4L)
  assert_eq(v.minor_version(), 0L)
  assert_eq(v.patch_version(), 1L)
  assert_eq(v.string_representation(), "4.0.1")

  let r4 = @HealthKit.HKFHIRVersion::primary_r4_version()
  assert_eq(r4.major_version(), 4L)

  // Invalid FHIR version string raises Failed(NSError)
  try
    @HealthKit.HKFHIRVersion::version_from_version_string(
      @Foundation.NSString::of("not-a-fhir-version"),
    )
  catch {
    @Objc2Runtime.Failed(raw_err) => {
      let err = @Foundation.NSError::from_runtime(raw_err)
      assert_true(err.domain_str().length() > 0)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected Failed for invalid FHIR version string")
  }

  // HKAudiogramSensitivityPoint at 1000 Hz, 15 dBHL left, 20 dBHL right
  let hz = @HealthKit.HKUnit::hertz_unit()
  let dbhl = @HealthKit.HKUnit::decibel_hearing_level_unit()
  let freq = @HealthKit.HKQuantity::quantity_with_unit(hz, double_value=1000.0)
  let left = @HealthKit.HKQuantity::quantity_with_unit(dbhl, double_value=15.0)
  let right = @HealthKit.HKQuantity::quantity_with_unit(dbhl, double_value=20.0)
  let pt = @HealthKit.HKAudiogramSensitivityPoint::sensitivity_point_with_frequency_left_ear_sensitivity(
      freq,
      left_ear_sensitivity=left,
      right_ear_sensitivity=right,
    )
  assert_eq(
    pt.frequency().double_value_for_unit(hz),
    1000.0,
  )
  assert_eq(
    need(pt.left_ear_sensitivity(), "pt.left").double_value_for_unit(dbhl),
    15.0,
  )
  assert_eq(
    need(pt.right_ear_sensitivity(), "pt.right").double_value_for_unit(dbhl),
    20.0,
  )
}