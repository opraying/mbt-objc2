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
fn intensity(v : Double) -> @CoreHaptics.CHHapticEventParameter {
  @CoreHaptics.CHHapticEventParameter::alloc().init_with_parameter_id(
    need(
      @CoreHaptics.ch_haptic_event_parameter_id_haptic_intensity(),
      "constant",
    ),
    value=v,
  )
}

///|
test "CHHapticEngine capabilities_for_hardware" {
  let caps = @CoreHaptics.CHHapticEngine::capabilities_for_hardware()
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
  assert_eq(
    p.parameter_id(),
    need(
      @CoreHaptics.ch_haptic_event_parameter_id_haptic_intensity(),
      "constant",
    ),
  )
  let d = @CoreHaptics.CHHapticDynamicParameter::alloc().init_with_parameter_id(
    need(
      @CoreHaptics.ch_haptic_dynamic_parameter_id_haptic_sharpness_control(),
      "constant",
    ),
    value=-0.25,
    relative_time=1.5,
  )
  assert_eq(d.value(), -0.25)
  assert_eq(d.relative_time(), 1.5)
  d.set_relative_time(2.0)
  assert_eq(d.relative_time(), 2.0)
}

///|
test "CHHapticEvent and CHHapticPattern duration" {
  let transient = @CoreHaptics.CHHapticEvent::alloc().init_with_event_type(
    need(@CoreHaptics.ch_haptic_event_type_haptic_transient(), "constant"),
    parameters=@Foundation.NSArrayOf::from_array([intensity(1.0)]),
    relative_time=0.0,
  )
  let continuous = @CoreHaptics.CHHapticEvent::alloc().init_with_event_type_parameters(
    need(@CoreHaptics.ch_haptic_event_type_haptic_continuous(), "constant"),
    @Foundation.NSArrayOf::from_array([intensity(0.4)]),
    relative_time=0.5,
    duration=1.25,
  )
  assert_eq(continuous.relative_time(), 0.5)
  assert_eq(continuous.duration(), 1.25)
  assert_eq(continuous.event_parameters().len(), 1)
  assert_eq(
    transient.type_(),
    need(@CoreHaptics.ch_haptic_event_type_haptic_transient(), "constant"),
  )

  let pattern = @CoreHaptics.CHHapticPattern::alloc().init_with_events_parameters(
    @Foundation.NSArrayOf::from_array([transient, continuous]),
    @Foundation.NSArrayOf::from_array(
      ([] : Array[@CoreHaptics.CHHapticDynamicParameter]),
    ),
  )
  assert_eq(pattern.duration(), 1.75)

  // Export to an AHAP-style dictionary and rebuild from it.
  let dict = pattern.export_dictionary()
  let events = need(
    dict.get(
      @Foundation.NSString::of(
        need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "key"),
      ),
    ),
    "Pattern key",
  )
  let events_arr = @Foundation.NSArray::from_object(events.as_object())
  assert_eq(events_arr.len(), 2L)
  let rebuilt = @CoreHaptics.CHHapticPattern::alloc().init_with_dictionary(
    dict.as_nsdictionary(),
  )
  assert_eq(rebuilt.duration(), 1.75)
}

///|
test "CHHapticPattern init from bad dictionary fails" {
  let bad = @Foundation.NSDictionary::of_pairs([
    (
      @Foundation.NSString::of(
        need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "Pattern"),
      ),
      @Foundation.NSString::of("not an array"),
    ),
  ])
  let alloc = @CoreHaptics.CHHapticPattern::alloc()
  try alloc.init_with_dictionary(bad) catch {
    @Objc2Runtime.Failed(_) => ()
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected an NSError")
  }
}

///|
test "CHHapticParameterCurve control points" {
  let p0 = @CoreHaptics.CHHapticParameterCurveControlPoint::alloc().init_with_relative_time(
    0.0,
    value=0.0,
  )
  let p1 = @CoreHaptics.CHHapticParameterCurveControlPoint::alloc().init_with_relative_time(
    0.5,
    value=1.0,
  )
  // `float` property: use a value exact in f32.
  p1.set_value(0.625)
  assert_eq(p1.value(), 0.625)
  assert_eq(p1.relative_time(), 0.5)
  let curve = @CoreHaptics.CHHapticParameterCurve::alloc().init_with_parameter_id(
    need(
      @CoreHaptics.ch_haptic_dynamic_parameter_id_haptic_intensity_control(),
      "constant",
    ),
    control_points=@Foundation.NSArrayOf::from_array([p0, p1]),
    relative_time=0.25,
  )
  assert_eq(curve.relative_time(), 0.25)
  assert_eq(curve.control_points().len(), 2)
}

///|
test "CHHaptic error codes and constants" {
  assert_eq(@CoreHaptics.CHHapticErrorCodeEngineNotRunning, -4805L)
  assert_eq(@CoreHaptics.CHHapticErrorCodeInvalidPatternDictionary, -4814L)
  assert_eq(@CoreHaptics.CHHapticErrorCodeMemoryError, -4899L)
  assert_eq(@CoreHaptics.CHHapticEngineStoppedReasonSystemError, -1L)
  assert_eq(
    need(@CoreHaptics.ch_haptic_event_type_haptic_transient(), "type"),
    "HapticTransient",
  )
  assert_eq(
    need(@CoreHaptics.ch_haptic_pattern_key_pattern(), "Pattern"),
    "Pattern",
  )
}
