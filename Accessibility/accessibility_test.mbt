///|
/// Black-box Accessibility. No objc2 `src/tests` (thin `lib.rs`).
/// Offline `AXCustomContent` (+ NSKeyedArchiver round-trip), audio-graph
/// chart model (`AXDataPointValue`, `AXDataPoint`, `AXDataSeriesDescriptor`,
/// `AXCategoricalDataAxisDescriptor`, `AXChartDescriptor`), the
/// `AXMathExpression` tree, and SDK enum / string constants.
/// Skips: none in generate. `AXNumericDataAxisDescriptor` is built with an
/// `NSString *(^)(double)` provider (`block_f64_ret_id`).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
test "AXCustomContent label, value, importance" {
  let c = @Accessibility.AXCustomContent::custom_content_with_label(
      ns("Rating"),
      value=ns("4 stars"),
    )
  assert_eq(c.label(), "Rating")
  assert_eq(c.value(), "4 stars")
  assert_eq(c.importance(), @Accessibility.AXCustomContentImportanceDefault)
  c.set_importance(@Accessibility.AXCustomContentImportanceHigh)
  assert_eq(c.importance(), @Accessibility.AXCustomContentImportanceHigh)
  // The attributed forms mirror the plain strings.
  assert_eq(
    c.attributed_label().string(),
    "Rating",
  )
}

///|
test "AXCustomContent attributed constructor" {
  let label = @Foundation.NSAttributedString::alloc().init_with_string(
      ns("Size"),
    )
  let value = @Foundation.NSAttributedString::alloc().init_with_string(
      ns("XL"),
    )
  let c = @Accessibility.AXCustomContent::custom_content_with_attributed_label(
      label,
      attributed_value=value,
    )
  assert_eq(c.label(), "Size")
  assert_eq(c.value(), "XL")
}

///|
test "AXCustomContent NSSecureCoding round-trip" {
  let c = @Accessibility.AXCustomContent::custom_content_with_label(
      ns("Color"),
      value=ns("Blue"),
    )
  c.set_importance(@Accessibility.AXCustomContentImportanceHigh)
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
      c.as_nsobject(),
      true,
    )
  assert_true(data.length() > 0UL)
  let obj = @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      @Accessibility.AXCustomContent::class(),
      from_data=data,
    )
  let back : @Accessibility.AXCustomContent = need(
    @Objc2Runtime.cast(obj),
    "cast AXCustomContent",
  )
  assert_eq(back.label(), "Color")
  assert_eq(back.value(), "Blue")
  assert_eq(back.importance(), @Accessibility.AXCustomContentImportanceHigh)
}

///|
test "AXDataPointValue number and category" {
  let n = @Accessibility.AXDataPointValue::value_with_number(42.5)
  assert_eq(n.number(), 42.5)
  n.set_number(-3.25)
  assert_eq(n.number(), -3.25)
  let c = @Accessibility.AXDataPointValue::value_with_category(ns("Q1"))
  assert_eq(c.category(), "Q1")
  c.set_category(ns("Q2"))
  assert_eq(c.category(), "Q2")
}

///|
test "AXChartDescriptor with categorical axis and series" {
  let q1 = @Accessibility.AXDataPointValue::value_with_category(ns("Q1"))
  let q2 = @Accessibility.AXDataPointValue::value_with_category(ns("Q2"))
  let p1 = @Accessibility.AXDataPoint::alloc().init_with_x(
      q1,
      y=@Accessibility.AXDataPointValue::value_with_number(10.0),
      label=ns("first"),
    )
  let p2 = @Accessibility.AXDataPoint::alloc().init_with_x_y(
      q2,
      y_value=@Accessibility.AXDataPointValue::value_with_number(20.0),
    )
  assert_eq(need(p1.label(), "label"), "first")
  assert_eq(need(p1.y_value(), "y").number(), 10.0)
  assert_eq(
    p2.x_value().category(),
    "Q2",
  )
  p2.set_label(Some(ns("second")))
  assert_eq(need(p2.label(), "label"), "second")

  let series = @Accessibility.AXDataSeriesDescriptor::alloc().init_with_name(
      ns("Revenue"),
      is_continuous=false,
      data_points=@Foundation.NSArrayOf::from_array([p1, p2]),
    )
  assert_eq(need(series.name(), "name"), "Revenue")
  assert_true(!series.is_continuous())
  series.set_is_continuous(true)
  assert_true(series.is_continuous())
  assert_eq(series.data_points().count(), 2UL)

  let x_axis = @Accessibility.AXCategoricalDataAxisDescriptor::alloc().init_with_title(
      ns("Quarter"),
      category_order=@Foundation.NSArrayOf::from_array([ns("Q1"), ns("Q2")]),
    )
  assert_eq(x_axis.category_order().count(), 2UL)

  let chart = @Accessibility.AXChartDescriptor::alloc().init_with_title(
      Some(ns("Sales")),
      summary=Some(ns("Revenue by quarter")),
      x_axis_descriptor=@Accessibility.AXDataAxisDescriptor::from_object(x_axis.as_object()),
      y_axis_descriptor=None,
      series=@Foundation.NSArrayOf::from_array([series]),
    )
  assert_eq(need(chart.title(), "title"), "Sales")
  assert_eq(need(chart.summary(), "summary"), "Revenue by quarter")
  assert_eq(chart.series().count(), 1UL)
  assert_true(chart.y_axis() is None)
  chart.set_content_direction(
    @Accessibility.AXChartContentDirectionRadialClockwise,
  )
  assert_eq(
    chart.content_direction(),
    @Accessibility.AXChartContentDirectionRadialClockwise,
  )
  chart.set_content_frame(@CoreFoundation.CGRect::new(1.0, 2.0, 300.0, 400.0))
  assert_eq(
    chart.content_frame(),
    @CoreFoundation.CGRect::new(1.0, 2.0, 300.0, 400.0),
  )
  let x_back : @Accessibility.AXCategoricalDataAxisDescriptor = need(
    @Objc2Runtime.cast(chart.x_axis()),
    "cast xAxis",
  )
  // AXDataAxisDescriptor is a protocol: view the same object through it.
  let as_axis = @Accessibility.AXDataAxisDescriptor::from_object(
    x_back.as_object(),
  )
  assert_eq(as_axis.title(), "Quarter")
}

///|
test "AXNumericDataAxisDescriptor bounds and scale" {
  // `-init` / `+new` are NS_UNAVAILABLE: use the designated initializer.
  // The value-description block is only called by VoiceOver, never here.
  let axis = @Accessibility.AXNumericDataAxisDescriptor::alloc().init_with_title_raw(
      @Foundation.NSString::of("Axis"),
      lower_bound=1.0,
      upper_bound=2.0,
      gridline_positions=None,
      value_description_provider=need(@Objc2Runtime.block_main_void(fn() {  }), "block"),
    )
  axis.set_lower_bound(0.0)
  axis.set_upper_bound(100.0)
  axis.set_scale_type(@Accessibility.AXScaleTypeLog10)
  assert_eq(axis.lower_bound(), 0.0)
  assert_eq(axis.upper_bound(), 100.0)
  assert_eq(axis.scale_type(), @Accessibility.AXScaleTypeLog10)
  axis.set_gridline_positions(
    @Foundation.NSArrayOf::from_array([
      @Foundation.NSNumber::new_f64(25.0),
      @Foundation.NSNumber::new_f64(50.0),
    ]),
  )
  assert_eq(axis.gridline_positions().count(), 2UL)
}

///|
test "AXMathExpression tree" {
  let one = @Accessibility.AXMathExpressionNumber::alloc().init_with_content(
      ns("1"),
    )
  let x = @Accessibility.AXMathExpressionIdentifier::alloc().init_with_content(
      ns("x"),
    )
  let plus = @Accessibility.AXMathExpressionOperator::alloc().init_with_content(
      ns("+"),
    )
  assert_eq(plus.content(), "+")
  let frac = @Accessibility.AXMathExpressionFraction::alloc().init_with_numerator_expression(
      one.as_axmathexpression(),
      denimonator_expression=x.as_axmathexpression(),
    )
  let num : @Accessibility.AXMathExpressionNumber = need(
    @Objc2Runtime.cast(frac.numerator_expression()),
    "cast numerator",
  )
  assert_eq(num.content(), "1")
  let den : @Accessibility.AXMathExpressionIdentifier = need(
    @Objc2Runtime.cast(frac.denimonator_expression()),
    "cast denominator",
  )
  assert_eq(den.content(), "x")
  let row = @Accessibility.AXMathExpressionRow::alloc().init_with_expressions(
      @Foundation.NSArrayOf::from_array([
        one.as_axmathexpression(),
        plus.as_axmathexpression(),
        frac.as_axmathexpression(),
      ]),
    )
  // Apple's AXMathExpressionRow does not keep -expressions (nil in plain
  // ObjC too, macOS 26), so check the row through a fenced wrapper instead.
  let fenced = @Accessibility.AXMathExpressionFenced::alloc().init_with_expressions(
      @Foundation.NSArrayOf::from_array([row.as_axmathexpression()]),
      open_string=ns("("),
      close_string=ns(")"),
    )
  assert_eq(fenced.open_string(), "(")
  assert_eq(fenced.close_string(), ")")
  let inner : @Accessibility.AXMathExpressionRow = need(
    @Objc2Runtime.cast(
      need(fenced.expressions().object_at_index(0UL), "[0]"),
    ),
    "cast row",
  )
  assert_true(inner.as_nsobject().is_equal(row.as_nsobject()))
  let root = @Accessibility.AXMathExpressionRoot::alloc().init_with_radicand_expressions(
      @Foundation.NSArrayOf::from_array([x.as_axmathexpression()]),
      root_index_expression=@Accessibility.AXMathExpressionNumber::alloc().init_with_content(
          ns("3"),
        ).as_axmathexpression(),
    )
  let idx : @Accessibility.AXMathExpressionNumber = need(
    @Objc2Runtime.cast(root.root_index_expression()),
    "cast rootIndex",
  )
  assert_eq(idx.content(), "3")
  assert_eq(root.radicand_expressions().count(), 1UL)
}

///|
test "Accessibility enum and string constants" {
  // AXSettings / AXChart / AXCustomContent headers.
  assert_eq(@Accessibility.AXScaleTypeLinear, 0L)
  assert_eq(@Accessibility.AXScaleTypeLn, 2L)
  assert_eq(@Accessibility.AXChartContentDirectionBottomToTop, 3L)
  assert_eq(@Accessibility.AXHearingDeviceEar::both().bits(), 6L)
  assert_eq(
    @Accessibility.AXHearingDeviceEar::both(),
    @Accessibility.AXHearingDeviceEar::left() |
    @Accessibility.AXHearingDeviceEar::right(),
  )
  assert_eq(@Accessibility.AXFeatureOverrideSessionOptions::zoom().bits(), 16L)
  let vo = need(@Accessibility.ax_technology_voice_over(), "AXTechnologyVoiceOver")
  let sc = need(
    @Accessibility.ax_technology_switch_control(),
    "AXTechnologySwitchControl",
  )
  assert_eq(vo, "VoiceOver")
  assert_eq(sc, "SwitchControl")
  let ssml = need(@Accessibility.ax_speech_attribute_ssml(), "AXSpeechAttributeSSML")
  assert_eq(ssml, "AXSpeechAttributeSSML")
}
///|
test "AXNumericDataAxisDescriptor valueDescriptionProvider Block" {
  let provider = need(
    @Objc2Runtime.block_f64_ret_id(v => Some(ns("\{v.to_int()} dB").as_object())),
    "block_f64_ret_id",
  )
  let axis = @Accessibility.AXNumericDataAxisDescriptor::alloc().init_with_title_raw(
      ns("Level"),
      lower_bound=0.0,
      upper_bound=100.0,
      gridline_positions=None,
      value_description_provider=provider,
    )
  assert_eq(axis.lower_bound(), 0.0)
  assert_eq(axis.upper_bound(), 100.0)
  let got = need(axis.value_description_provider(), "valueDescriptionProvider")
  let s = need(@Objc2Runtime.block_call_f64_ret_id(got, 42.0), "description")
  assert_eq(@Foundation.NSString::from_object(s).to_string(), "42 dB")
}