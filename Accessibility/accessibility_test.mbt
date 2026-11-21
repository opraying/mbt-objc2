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
  let c = need(
    @Accessibility.AXCustomContent::custom_content_with_label_value(
      ns("Rating"),
      ns("4 stars"),
    ),
    "customContentWithLabel:value:",
  )
  assert_eq(need(c.label(), "label").to_str(), "Rating")
  assert_eq(need(c.value(), "value").to_str(), "4 stars")
  assert_eq(c.importance(), @Accessibility.AXCustomContentImportanceDefault)
  c.set_importance(@Accessibility.AXCustomContentImportanceHigh)
  assert_eq(c.importance(), @Accessibility.AXCustomContentImportanceHigh)
  // The attributed forms mirror the plain strings.
  assert_eq(
    need(need(c.attributed_label(), "attributedLabel").string(), "string").to_str(),
    "Rating",
  )
}

///|
test "AXCustomContent attributed constructor" {
  let label = need(
    need(@Foundation.NSAttributedString::alloc(), "alloc").init_with_string(
      ns("Size"),
    ),
    "label",
  )
  let value = need(
    need(@Foundation.NSAttributedString::alloc(), "alloc").init_with_string(
      ns("XL"),
    ),
    "value",
  )
  let c = need(
    @Accessibility.AXCustomContent::custom_content_with_attributed_label_attributed_value(
      label, value,
    ),
    "customContentWithAttributedLabel:attributedValue:",
  )
  assert_eq(need(c.label(), "label").to_str(), "Size")
  assert_eq(need(c.value(), "value").to_str(), "XL")
}

///|
test "AXCustomContent NSSecureCoding round-trip" {
  let c = need(
    @Accessibility.AXCustomContent::custom_content_with_label_value(
      ns("Color"),
      ns("Blue"),
    ),
    "customContentWithLabel:value:",
  )
  c.set_importance(@Accessibility.AXCustomContentImportanceHigh)
  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      c.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive returned nil")
  }
  assert_true(data.length() > 0UL)
  let obj = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      @Accessibility.AXCustomContent::class(),
      data,
    ) {
    Some(o) => o
    None => abort("unarchive returned nil")
  }
  let back : @Accessibility.AXCustomContent = need(
    @Objc2Runtime.cast(obj),
    "cast AXCustomContent",
  )
  assert_eq(need(back.label(), "label").to_str(), "Color")
  assert_eq(need(back.value(), "value").to_str(), "Blue")
  assert_eq(back.importance(), @Accessibility.AXCustomContentImportanceHigh)
}

///|
test "AXDataPointValue number and category" {
  let n = need(
    @Accessibility.AXDataPointValue::value_with_number(42.5),
    "valueWithNumber:",
  )
  assert_eq(n.number(), 42.5)
  n.set_number(-3.25)
  assert_eq(n.number(), -3.25)
  let c = need(
    @Accessibility.AXDataPointValue::value_with_category(ns("Q1")),
    "valueWithCategory:",
  )
  assert_eq(need(c.category(), "category").to_str(), "Q1")
  c.set_category(ns("Q2"))
  assert_eq(need(c.category(), "category").to_str(), "Q2")
}

///|
test "AXChartDescriptor with categorical axis and series" {
  let q1 = need(
    @Accessibility.AXDataPointValue::value_with_category(ns("Q1")),
    "Q1",
  )
  let q2 = need(
    @Accessibility.AXDataPointValue::value_with_category(ns("Q2")),
    "Q2",
  )
  let p1 = need(
    need(@Accessibility.AXDataPoint::alloc(), "alloc").init_with_x_y_additional_values_label(
      q1,
      @Accessibility.AXDataPointValue::value_with_number(10.0),
      None,
      Some(ns("first")),
    ),
    "AXDataPoint p1",
  )
  let p2 = need(
    need(@Accessibility.AXDataPoint::alloc(), "alloc").init_with_x_y(
      q2,
      @Accessibility.AXDataPointValue::value_with_number(20.0),
    ),
    "AXDataPoint p2",
  )
  assert_eq(need(p1.label(), "label").to_str(), "first")
  assert_eq(need(p1.y_value(), "y").number(), 10.0)
  assert_eq(
    need(need(p2.x_value(), "x").category(), "category").to_str(),
    "Q2",
  )
  p2.set_label(Some(ns("second")))
  assert_eq(need(p2.label(), "label").to_str(), "second")

  let series = need(
    need(@Accessibility.AXDataSeriesDescriptor::alloc(), "alloc").init_with_name_is_continuous_data_points(
      ns("Revenue"),
      false,
      @Foundation.NSArrayOf::from_array([p1, p2]),
    ),
    "AXDataSeriesDescriptor",
  )
  assert_eq(need(series.name(), "name").to_str(), "Revenue")
  assert_true(!series.is_continuous())
  series.set_is_continuous(true)
  assert_true(series.is_continuous())
  assert_eq(need(series.data_points(), "dataPoints").count(), 2UL)

  let x_axis = need(
    need(@Accessibility.AXCategoricalDataAxisDescriptor::alloc(), "alloc").init_with_title_category_order(
      ns("Quarter"),
      @Foundation.NSArrayOf::from_array([ns("Q1"), ns("Q2")]),
    ),
    "AXCategoricalDataAxisDescriptor",
  )
  assert_eq(need(x_axis.category_order(), "categoryOrder").count(), 2UL)

  let chart = need(
    need(@Accessibility.AXChartDescriptor::alloc(), "alloc").init_with_title_summary_x_axis_descriptor_y_axis_descriptor_series(
      Some(ns("Sales")),
      Some(ns("Revenue by quarter")),
      @Accessibility.AXDataAxisDescriptor::from_object(x_axis.as_object()),
      None,
      @Foundation.NSArrayOf::from_array([series]),
    ),
    "AXChartDescriptor",
  )
  assert_eq(need(chart.title(), "title").to_str(), "Sales")
  assert_eq(need(chart.summary(), "summary").to_str(), "Revenue by quarter")
  assert_eq(need(chart.series(), "series").count(), 1UL)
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
    @Objc2Runtime.cast(need(chart.x_axis(), "xAxis")),
    "cast xAxis",
  )
  // AXDataAxisDescriptor is a protocol: view the same object through it.
  let as_axis = @Accessibility.AXDataAxisDescriptor::from_object(
    x_back.as_object(),
  )
  assert_eq(need(as_axis.title(), "title").to_str(), "Quarter")
}

///|
test "AXNumericDataAxisDescriptor bounds and scale" {
  // `-init` / `+new` are NS_UNAVAILABLE: use the designated initializer.
  // The value-description block is only called by VoiceOver, never here.
  let axis = need(
    need(@Accessibility.AXNumericDataAxisDescriptor::alloc(), "alloc").init_with_title_lower_bound_upper_bound_gridline_positions_value_description_provider_raw(
      @Foundation.NSString::of("Axis"),
      1.0,
      2.0,
      None,
      need(@Objc2Runtime.block_main_void(fn() {  }), "block"),
    ),
    "AXNumericDataAxisDescriptor",
  )
  axis.set_lower_bound(0.0)
  axis.set_upper_bound(100.0)
  axis.set_scale_type(@Accessibility.AXScaleTypeLog10)
  assert_eq(axis.lower_bound(), 0.0)
  assert_eq(axis.upper_bound(), 100.0)
  assert_eq(axis.scale_type(), @Accessibility.AXScaleTypeLog10)
  axis.set_gridline_positions(
    @Foundation.NSArrayOf::from_array([
      need(@Foundation.NSNumber::new_f64(25.0), "n"),
      need(@Foundation.NSNumber::new_f64(50.0), "n"),
    ]),
  )
  assert_eq(need(axis.gridline_positions(), "gridlinePositions").count(), 2UL)
}

///|
test "AXMathExpression tree" {
  let one = need(
    need(@Accessibility.AXMathExpressionNumber::alloc(), "alloc").init_with_content(
      ns("1"),
    ),
    "number",
  )
  let x = need(
    need(@Accessibility.AXMathExpressionIdentifier::alloc(), "alloc").init_with_content(
      ns("x"),
    ),
    "identifier",
  )
  let plus = need(
    need(@Accessibility.AXMathExpressionOperator::alloc(), "alloc").init_with_content(
      ns("+"),
    ),
    "operator",
  )
  assert_eq(need(plus.content(), "content").to_str(), "+")
  let frac = need(
    need(@Accessibility.AXMathExpressionFraction::alloc(), "alloc").init_with_numerator_expression_denimonator_expression(
      one.as_axmathexpression(),
      x.as_axmathexpression(),
    ),
    "fraction",
  )
  let num : @Accessibility.AXMathExpressionNumber = need(
    @Objc2Runtime.cast(need(frac.numerator_expression(), "numerator")),
    "cast numerator",
  )
  assert_eq(need(num.content(), "content").to_str(), "1")
  let den : @Accessibility.AXMathExpressionIdentifier = need(
    @Objc2Runtime.cast(need(frac.denimonator_expression(), "denominator")),
    "cast denominator",
  )
  assert_eq(need(den.content(), "content").to_str(), "x")
  let row = need(
    need(@Accessibility.AXMathExpressionRow::alloc(), "alloc").init_with_expressions(
      @Foundation.NSArrayOf::from_array([
        one.as_axmathexpression(),
        plus.as_axmathexpression(),
        frac.as_axmathexpression(),
      ]),
    ),
    "row",
  )
  // Apple's AXMathExpressionRow does not keep -expressions (nil in plain
  // ObjC too, macOS 26), so check the row through a fenced wrapper instead.
  let fenced = need(
    need(@Accessibility.AXMathExpressionFenced::alloc(), "alloc").init_with_expressions_open_string_close_string(
      @Foundation.NSArrayOf::from_array([row.as_axmathexpression()]),
      ns("("),
      ns(")"),
    ),
    "fenced",
  )
  assert_eq(need(fenced.open_string(), "open").to_str(), "(")
  assert_eq(need(fenced.close_string(), "close").to_str(), ")")
  let inner : @Accessibility.AXMathExpressionRow = need(
    @Objc2Runtime.cast(
      need(need(fenced.expressions(), "fenced.expressions").object_at_index(0UL), "[0]"),
    ),
    "cast row",
  )
  assert_true(inner.as_nsobject().is_equal(row.as_nsobject()))
  let root = need(
    need(@Accessibility.AXMathExpressionRoot::alloc(), "alloc").init_with_radicand_expressions_root_index_expression(
      @Foundation.NSArrayOf::from_array([x.as_axmathexpression()]),
      need(
        need(@Accessibility.AXMathExpressionNumber::alloc(), "alloc").init_with_content(
          ns("3"),
        ),
        "3",
      ).as_axmathexpression(),
    ),
    "root",
  )
  let idx : @Accessibility.AXMathExpressionNumber = need(
    @Objc2Runtime.cast(need(root.root_index_expression(), "rootIndex")),
    "cast rootIndex",
  )
  assert_eq(need(idx.content(), "content").to_str(), "3")
  assert_eq(need(root.radicand_expressions(), "radicand").count(), 1UL)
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
  assert_eq(vo.to_str(), "VoiceOver")
  assert_eq(sc.to_str(), "SwitchControl")
  let ssml = need(@Accessibility.ax_speech_attribute_ssml(), "AXSpeechAttributeSSML")
  assert_eq(ssml.to_str(), "AXSpeechAttributeSSML")
}
///|
test "AXNumericDataAxisDescriptor valueDescriptionProvider Block" {
  let provider = need(
    @Objc2Runtime.block_f64_ret_id(v => Some(ns("\{v.to_int()} dB").as_object())),
    "block_f64_ret_id",
  )
  let axis = need(
    need(@Accessibility.AXNumericDataAxisDescriptor::alloc(), "alloc").init_with_title_lower_bound_upper_bound_gridline_positions_value_description_provider_raw(
      ns("Level"),
      0.0,
      100.0,
      None,
      provider,
    ),
    "initWithTitle:…valueDescriptionProvider:",
  )
  assert_eq(axis.lower_bound(), 0.0)
  assert_eq(axis.upper_bound(), 100.0)
  let got = need(axis.value_description_provider(), "valueDescriptionProvider")
  let s = need(@Objc2Runtime.block_call_f64_ret_id(got, 42.0), "description")
  assert_eq(@Foundation.NSString::from_object(s).to_str(), "42 dB")
}