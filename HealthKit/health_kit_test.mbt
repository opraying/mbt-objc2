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
  let g = need(@HealthKit.HKUnit::gram_unit(), "gram_unit")
  assert_false(g.is_null())
  assert_eq(need(g.unit_string(), "g.unit_string").to_str(), "g")

  let kg = need(
    @HealthKit.HKUnit::unit_from_string(@Foundation.NSString::of("kg")),
    "kg unit",
  )
  let q_2kg = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(kg, 2.5),
    "2.5 kg",
  )
  assert_true(q_2kg.is_compatible_with_unit(g))
  assert_eq(q_2kg.double_value_for_unit(g), 2500.0)
  assert_eq(q_2kg.double_value_for_unit(kg), 2.5)

  let q_3kg = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(kg, 3.0),
    "3.0 kg",
  )
  assert_eq(q_2kg.compare(q_3kg), -1L)
  assert_eq(q_3kg.compare(q_2kg), 1L)
  assert_eq(q_2kg.compare(q_2kg), 0L)

  // Unit division: meter / second
  let m = need(@HealthKit.HKUnit::meter_unit(), "meter_unit")
  let s = need(@HealthKit.HKUnit::second_unit(), "second_unit")
  let m_per_s = need(m.unit_divided_by_unit(s), "m/s")
  let parsed_mps = need(
    @HealthKit.HKUnit::unit_from_string(@Foundation.NSString::of("m/s")),
    "parsed m/s",
  )
  let speed = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(m_per_s, 10.0),
    "10 m/s",
  )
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
  let pct = need(@HealthKit.HKUnit::percent_unit(), "percent_unit")
  assert_true(qtype.is_compatible_with_unit(pct))

  let qty = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(pct, 0.75),
    "0.75 pct",
  )
  let start = need(
    @Foundation.NSDate::date_with_time_interval_since1970(1700000000.0),
    "start",
  )
  let end = need(
    @Foundation.NSDate::date_with_time_interval_since1970(1700000060.0),
    "end",
  )
  let sample = need(
    @HealthKit.HKQuantitySample::quantity_sample_with_type_quantity_start_date_end_date(
      qtype,
      qty,
      start,
      end,
    ),
    "quantity_sample",
  )
  assert_eq(sample.count(), 1L)
  let got_qty = need(sample.quantity(), "sample.quantity")
  assert_eq(got_qty.double_value_for_unit(pct), 0.75)

  // HKAppleWalkingSteadinessMinimum/MaximumQuantityForClassification(1 = OK)
  let min_q = need(
    @HealthKit.hk_apple_walking_steadiness_minimum_quantity_for_classification(
        1L,
      ),
    "minimum_quantity_for_classification",
  )
  let max_q = need(
    @HealthKit.hk_apple_walking_steadiness_maximum_quantity_for_classification(
        1L,
      ),
    "maximum_quantity_for_classification",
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
  let v = match
    @HealthKit.HKFHIRVersion::version_from_version_string_error(
      @Foundation.NSString::of("4.0.1"),
    ) {
    Some(ver) => ver
    None => abort("HKFHIRVersion nil")
  }
  assert_eq(v.major_version(), 4L)
  assert_eq(v.minor_version(), 0L)
  assert_eq(v.patch_version(), 1L)
  assert_eq(need(v.string_representation(), "string_representation").to_str(), "4.0.1")

  let r4 = need(@HealthKit.HKFHIRVersion::primary_r4_version(), "primary_r4")
  assert_eq(r4.major_version(), 4L)

  // Invalid FHIR version string raises Failed(NSError)
  try
    @HealthKit.HKFHIRVersion::version_from_version_string_error(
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
  let hz = need(@HealthKit.HKUnit::hertz_unit(), "hertz_unit")
  let dbhl = need(
    @HealthKit.HKUnit::decibel_hearing_level_unit(),
    "decibel_hearing_level_unit",
  )
  let freq = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(hz, 1000.0),
    "1000 Hz",
  )
  let left = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(dbhl, 15.0),
    "15 dBHL",
  )
  let right = need(
    @HealthKit.HKQuantity::quantity_with_unit_double_value(dbhl, 20.0),
    "20 dBHL",
  )
  let pt = match
    @HealthKit.HKAudiogramSensitivityPoint::sensitivity_point_with_frequency_left_ear_sensitivity_right_ear_sensitivity_error(
      freq,
      Some(left),
      Some(right),
    ) {
    Some(p) => p
    None => abort("HKAudiogramSensitivityPoint nil")
  }
  assert_eq(
    need(pt.frequency(), "pt.frequency").double_value_for_unit(hz),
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