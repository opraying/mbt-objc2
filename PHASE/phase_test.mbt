///|
/// Black-box PHASE. No objc2 `src/tests`. Offline value objects:
/// `PHASENumericPair`, `PHASEEnvelopeSegment` / `PHASEEnvelope` (SIMD
/// `simd_double2` points; envelope evaluation), meta-parameter definitions,
/// `PHASEGroup`, distance-model and directivity parameters,
/// `PHASESpatialPipeline`. No `PHASEEngine` is created or started.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn fourcc(s : String) -> Int64 {
  let mut v = 0L
  for c in s {
    v = (v << 8) | c.to_int().to_int64()
  }
  v
}

///|
test "PHASENumericPair initWithFirstValue:secondValue: and setters" {
  let p = @PHASE.PHASENumericPair::alloc().init_with_first_value(
      1.5,
      second_value=-2.25,
    )
  assert_eq(p.first(), 1.5)
  assert_eq(p.second(), -2.25)
  p.set_first(10.0)
  p.set_second(20.0)
  assert_eq(p.first(), 10.0)
  assert_eq(p.second(), 20.0)
}

///|
test "PHASEEnvelope over PHASEEnvelopeSegment evaluates linearly" {
  let seg = @PHASE.PHASEEnvelopeSegment::alloc().init_with_end_point(
      (10.0, 1.0),
      curve_type=@PHASE.PHASECurveTypeLinear,
    )
  assert_eq(seg.end_point(), (10.0, 1.0))
  assert_eq(seg.curve_type(), @PHASE.PHASECurveTypeLinear)
  seg.set_end_point((8.0, 4.0))
  assert_eq(seg.end_point().0, 8.0)
  assert_eq(seg.end_point().1, 4.0)

  let env = need(
    @PHASE.PHASEEnvelope::alloc().init_with_start_point(
      (0.0, 0.0),
      segments=@Foundation.NSArrayOf::from_array([seg]),
    ),
    "PHASEEnvelope",
  )
  assert_eq(env.start_point(), (0.0, 0.0))
  assert_eq(env.segments().count(), 1UL)
  // Linear 0..8 -> 0..4: f(2) = 1, f(4) = 2.
  let d1 = env.evaluate_for_value(2.0) - 1.0
  let d2 = env.evaluate_for_value(4.0) - 2.0
  assert_true(d1 < 1.0e-6 && d1 > -1.0e-6)
  assert_true(d2 < 1.0e-6 && d2 > -1.0e-6)
  let domain = env.domain()
  assert_eq((domain.first(), domain.second()), (0.0, 8.0))
  let range = env.range()
  assert_eq((range.first(), range.second()), (0.0, 4.0))
}

///|
test "PHASE meta-parameter definitions and PHASEGroup" {
  let num = @PHASE.PHASENumberMetaParameterDefinition::alloc().init_with_value_minimum_maximum_identifier(
      0.5,
      0.0,
      2.0,
      @Foundation.NSString::of("gain_param"),
    )
  assert_eq(num.minimum(), 0.0)
  assert_eq(num.maximum(), 2.0)
  assert_eq(
    num.as_phasedefinition().identifier(),
    "gain_param",
  )
  let v : @Foundation.NSNumber = need(
    @Objc2Runtime.cast(num.as_phasemetaparameterdefinition().value()),
    "cast NSNumber",
  )
  assert_eq(v.as_f64(), 0.5)

  let str = @PHASE.PHASEStringMetaParameterDefinition::alloc().init_with_value_identifier(
      @Foundation.NSString::of("grass"),
      @Foundation.NSString::of("terrain"),
    )
  let sv : @Foundation.NSString = need(
    @Objc2Runtime.cast(str.as_phasemetaparameterdefinition().value()),
    "cast NSString",
  )
  assert_eq(sv.to_string(), "grass")
  assert_eq(str.as_phasedefinition().identifier(), "terrain")

  let group = @PHASE.PHASEGroup::alloc().init_with_identifier(
      @Foundation.NSString::of("music"),
    )
  assert_eq(group.identifier(), "music")
  // Unity gain / rate until the group is registered with an engine.
  assert_eq(group.gain(), 1.0)
  assert_eq(group.rate(), 1.0)
  assert_false(group.is_muted())
  assert_false(group.is_soloed())
}

///|
test "PHASE distance model, directivity, and spatial pipeline" {
  let fade = @PHASE.PHASEDistanceModelFadeOutParameters::alloc().init_with_cull_distance(
      50.0,
    )
  assert_eq(fade.cull_distance(), 50.0)
  // `+new` is NS_UNAVAILABLE on PHASEDistanceModelParameters (it throws, and
  // the binding returns None), while the subclass re-declares `-init`.
  assert_true(@PHASE.PHASEGeometricSpreadingDistanceModelParameters::new() is None)
  let geo = @PHASE.PHASEGeometricSpreadingDistanceModelParameters::alloc().init()
  geo.set_rolloff_factor(2.0)
  assert_eq(geo.rolloff_factor(), 2.0)
  let base = geo.as_phasedistancemodelparameters()
  assert_true(base.fade_out_parameters() is None)
  base.set_fade_out_parameters(Some(fade))
  assert_eq(need(base.fade_out_parameters(), "fade").cull_distance(), 50.0)

  let sub = @PHASE.PHASECardioidDirectivityModelSubbandParameters::new()
  sub.set_frequency(1000.0)
  sub.set_pattern(0.5)
  sub.set_sharpness(2.0)
  assert_eq(sub.frequency(), 1000.0)
  assert_eq(sub.pattern(), 0.5)
  assert_eq(sub.sharpness(), 2.0)

  let flags = @PHASE.PHASESpatialPipelineFlags::direct_path_transmission() |
    @PHASE.PHASESpatialPipelineFlags::early_reflections()
  let pipe = need(
    @PHASE.PHASESpatialPipeline::alloc().init_with_flags(flags),
    "PHASESpatialPipeline",
  )
  assert_eq(pipe.flags(), flags)
  assert_eq(pipe.flags().bits(), 3L)
  assert_eq(pipe.entries().count(), 2UL)
}

///|
test "PHASE curve types are FourCCs" {
  assert_eq(@PHASE.PHASECurveTypeLinear, fourcc("crLn"))
  assert_eq(@PHASE.PHASECurveTypeSquared, fourcc("crSq"))
  assert_eq(@PHASE.PHASECurveTypeInverseSquared, fourcc("crIQ"))
  assert_eq(@PHASE.PHASECurveTypeSine, fourcc("crSn"))
  assert_eq(@PHASE.PHASECurveTypeJumpToEndValue, fourcc("crJE"))
  assert_eq(@PHASE.PHASEUpdateModeManual, 1L)
  assert_eq(@PHASE.PHASENormalizationModeDynamic, 1L)
}