///|
/// Black-box CoreHaptics. No objc2 `src/tests`; offline pattern model:
/// event / dynamic parameters, events, parameter curves, `CHHapticPattern`
/// duration and dictionary export / re-import round-trip, error code values
/// vs `CHHapticErrors.h`. Does not start a `CHHapticEngine` (hardware).
/// No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : @Foundation.NSString?) -> @Foundation.NSObject {
  need(s, "constant").as_nsobject()
}

///|
fn intensity(v : Double) -> @CoreHaptics.CHHapticEventParameter {
  need(
    need(@CoreHaptics.CHHapticEventParameter::alloc(), "alloc").init_with_parameter_id_value(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_event_parameter_id_haptic_intensity()).as_object()),
      v,
    ),
    "CHHapticEventParameter",
  )
}

///|
test "CHHapticEngine capabilities_for_hardware" {
  let caps = need(
    @CoreHaptics.CHHapticEngine::capabilities_for_hardware(),
    "capabilitiesForHardware",
  )
  let cap = @CoreHaptics.CHHapticDeviceCapability::from_object(caps.as_object())
  // Value is hardware dependent; the send must not raise.
  ignore(cap.supports_haptics())
  ignore(cap.supports_audio())
}

///|
test "CHHapticEventParameter and CHHapticDynamicParameter round-trip" {
  let p = intensity(0.75)
  assert_eq(p.value(), 0.75)
  p.set_value(0.5)
  assert_eq(p.value(), 0.5)
  assert_true(
    need(p.parameter_id(), "parameterID").is_equal(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_event_parameter_id_haptic_intensity()).as_object()),
    ),
  )
  let d = need(
    need(@CoreHaptics.CHHapticDynamicParameter::alloc(), "alloc").init_with_parameter_id_value_relative_time(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_dynamic_parameter_id_haptic_sharpness_control()).as_object()),
      -0.25,
      1.5,
    ),
    "CHHapticDynamicParameter",
  )
  assert_eq(d.value(), -0.25)
  assert_eq(d.relative_time(), 1.5)
  d.set_relative_time(2.0)
  assert_eq(d.relative_time(), 2.0)
}

///|
test "CHHapticEvent and CHHapticPattern duration" {
  let transient = need(
    need(@CoreHaptics.CHHapticEvent::alloc(), "alloc").init_with_event_type_parameters_relative_time(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_event_type_haptic_transient()).as_object()),
      @Foundation.NSArrayOf::from_array([intensity(1.0)]),
      0.0,
    ),
    "transient",
  )
  let continuous = need(
    need(@CoreHaptics.CHHapticEvent::alloc(), "alloc").init_with_event_type_parameters_relative_time_duration(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_event_type_haptic_continuous()).as_object()),
      @Foundation.NSArrayOf::from_array([intensity(0.4)]),
      0.5,
      1.25,
    ),
    "continuous",
  )
  assert_eq(continuous.relative_time(), 0.5)
  assert_eq(continuous.duration(), 1.25)
  assert_eq(need(continuous.event_parameters(), "eventParameters").len(), 1)
  assert_true(
    need(transient.type_(), "type").is_equal(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_event_type_haptic_transient()).as_object()),
    ),
  )

  let pattern = match
    need(@CoreHaptics.CHHapticPattern::alloc(), "alloc").init_with_events_parameters_error(
      @Foundation.NSArrayOf::from_array([transient, continuous]),
      @Foundation.NSArrayOf::from_array(([] : Array[@CoreHaptics.CHHapticDynamicParameter])),
    ) {
    Some(p) => p
    None => abort("pattern nil")
  }
  assert_eq(pattern.duration(), 1.75)

  // Export to an AHAP-style dictionary and rebuild from it.
  let dict = match pattern.export_dictionary_and_return_error() {
    Some(d) => d
    None => abort("export nil")
  }
  let events = need(
    dict.get(need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "key")),
    "Pattern key",
  )
  let events_arr = @Foundation.NSArray::from_object(events.as_object())
  assert_eq(events_arr.len(), 2L)
  let rebuilt = match
    need(@CoreHaptics.CHHapticPattern::alloc(), "alloc").init_with_dictionary_error(
      dict.as_nsdictionary(),
    ) {
    Some(p) => p
    None => abort("initWithDictionary")
  }
  assert_eq(rebuilt.duration(), 1.75)
}

///|
test "CHHapticPattern init from bad dictionary fails" {
  let bad = @Foundation.NSDictionary::of_pairs([
    (
      need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "Pattern"),
      @Foundation.NSString::of("not an array"),
    ),
  ])
  let alloc = need(@CoreHaptics.CHHapticPattern::alloc(), "alloc")
  try alloc.init_with_dictionary_error(bad) catch {
    @Objc2Runtime.Failed(_) => ()
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError")
  }
}

///|
test "CHHapticParameterCurve control points" {
  let p0 = need(
    need(@CoreHaptics.CHHapticParameterCurveControlPoint::alloc(), "alloc").init_with_relative_time_value(
      0.0, 0.0,
    ),
    "p0",
  )
  let p1 = need(
    need(@CoreHaptics.CHHapticParameterCurveControlPoint::alloc(), "alloc").init_with_relative_time_value(
      0.5, 1.0,
    ),
    "p1",
  )
  // `float` property: use a value exact in f32.
  p1.set_value(0.625)
  assert_eq(p1.value(), 0.625)
  assert_eq(p1.relative_time(), 0.5)
  let curve = need(
    need(@CoreHaptics.CHHapticParameterCurve::alloc(), "alloc").init_with_parameter_id_control_points_relative_time(
      @Foundation.NSString::from_object(ns(@CoreHaptics.ch_haptic_dynamic_parameter_id_haptic_intensity_control()).as_object()),
      @Foundation.NSArrayOf::from_array([p0, p1]),
      0.25,
    ),
    "CHHapticParameterCurve",
  )
  assert_eq(curve.relative_time(), 0.25)
  assert_eq(need(curve.control_points(), "controlPoints").len(), 2)
}

///|
test "CHHaptic error codes and constants" {
  assert_eq(@CoreHaptics.CHHapticErrorCodeEngineNotRunning, -4805L)
  assert_eq(@CoreHaptics.CHHapticErrorCodeInvalidPatternDictionary, -4814L)
  assert_eq(@CoreHaptics.CHHapticErrorCodeMemoryError, -4899L)
  assert_eq(@CoreHaptics.CHHapticEngineStoppedReasonSystemError, -1L)
  assert_eq(
    need(@CoreHaptics.ch_haptic_event_type_haptic_transient(), "type").to_str(),
    "HapticTransient",
  )
  assert_eq(
    need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "Pattern").to_str(),
    "Pattern",
  )
}