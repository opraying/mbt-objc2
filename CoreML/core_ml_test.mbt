///|
/// Black-box CoreML. Offline `MLModelConfiguration`, `MLMultiArray` tensor
/// indexing, and `MLFeatureValue` round-trips.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "MLModelConfiguration new and property round-trips" {
  let cfg = @CoreML.MLModelConfiguration::new()
  assert_true(cfg.compute_units().0 >= 0L)
  cfg.set_compute_units(@CoreML.MLComputeUnitsCPUOnly)
  assert_eq(cfg.compute_units(), @CoreML.MLComputeUnitsCPUOnly)
  cfg.set_allow_low_precision_accumulation_on_gpu(true)
  assert_true(cfg.allow_low_precision_accumulation_on_gpu())
  cfg.set_model_display_name(Some(@Foundation.NSString::of("TestModel")))
  assert_eq(need(cfg.model_display_name(), "display_name"), "TestModel")
}

///|
test "MLMultiArray 2x3 Double and Float32 indexed and keyed subscripts" {
  let d0 = @Foundation.NSNumber::new_i64(2L)
  let d1 = @Foundation.NSNumber::new_i64(3L)
  let shape = @Foundation.NSArrayOf::from_array([d0, d1])

  let raw = @CoreML.MLMultiArray::alloc()
  let arr = raw.init_with_shape(
    shape,
    data_type=@CoreML.MLMultiArrayDataTypeDouble,
  )

  assert_eq(arr.count(), 6L)
  assert_eq(arr.data_type(), @CoreML.MLMultiArrayDataTypeDouble)
  assert_eq(arr.shape_dims(), [2L, 3L])
  assert_eq(arr.stride_dims(), [3L, 1L])

  let mut idx = 0L
  while idx < 6L {
    let v = @Foundation.NSNumber::new_f64((idx + 1L).to_double() * 1.5)
    arr.set_object_at_indexed_subscript(v, idx)
    idx = idx + 1L
  }
  assert_eq(arr.object_at_indexed_subscript(0L).as_f64(), 1.5)
  assert_eq(arr.object_at_indexed_subscript(5L).as_f64(), 9.0)

  // Keyed coordinate [1, 2] corresponds to linear index 1 * 3 + 2 = 5
  assert_eq(arr.get_at([1L, 2L]), 9.0)
  arr.set_at([0L, 1L], 42.25)
  assert_eq(arr.get_f64(1L), 42.25)

  // Also verify Float32 cover construction
  let f32_arr = @CoreML.MLMultiArray::with_shape(
    [2L, 3L],
    @CoreML.MLMultiArrayDataTypeFloat32,
  )
  assert_eq(f32_arr.count(), 6L)
  assert_eq(f32_arr.data_type(), @CoreML.MLMultiArrayDataTypeFloat32)
  f32_arr.set_f64(3L, -7.5)
  assert_eq(f32_arr.get_f64(3L), -7.5)
}

///|
test "MLFeatureValue int64, double, string, multiArray, and undefined round-trips" {
  let iv = @CoreML.MLFeatureValue::feature_value_with_int64(123456789L)
  assert_eq(iv.type_(), @CoreML.MLFeatureTypeInt64)
  assert_false(iv.is_undefined())
  assert_eq(iv.int64_value(), 123456789L)
  let iv_same = @CoreML.MLFeatureValue::feature_value_with_int64(123456789L)
  assert_true(iv.is_equal_to_feature_value(iv_same))

  let dv = @CoreML.MLFeatureValue::feature_value_with_double(2.75)
  assert_eq(dv.type_(), @CoreML.MLFeatureTypeDouble)
  assert_eq(dv.double_value(), 2.75)

  let sv = @CoreML.MLFeatureValue::feature_value_with_string("objc2-coreml")
  assert_eq(sv.type_(), @CoreML.MLFeatureTypeString)
  assert_eq(sv.string_value(), "objc2-coreml")
  assert_eq(sv.str_value(), "objc2-coreml")

  let sv2 = @CoreML.MLFeatureValue::of_str("日本語テスト")
  assert_eq(sv2.str_value(), "日本語テスト")

  let arr = @CoreML.MLMultiArray::with_shape(
    [2L, 3L],
    @CoreML.MLMultiArrayDataTypeDouble,
  )
  arr.set_f64(0L, 10.0)
  arr.set_f64(5L, 60.0)

  let mv = @CoreML.MLFeatureValue::feature_value_with_multi_array(arr)
  assert_eq(mv.type_(), @CoreML.MLFeatureTypeMultiArray)
  let rt_arr = need(mv.multi_array_value(), "multi_array_value")
  assert_eq(rt_arr.count(), 6L)
  assert_eq(rt_arr.get_f64(0L), 10.0)
  assert_eq(rt_arr.get_f64(5L), 60.0)

  let undef = @CoreML.MLFeatureValue::undefined_feature_value_with_type(
    @CoreML.MLFeatureTypeInt64,
  )
  assert_true(undef.is_undefined())
  assert_eq(undef.type_(), @CoreML.MLFeatureTypeInt64)
}

///|
test "MLModel load_contents_of_url_configuration_async and compile_model_at_url_async error round-trip" {
  @Objc2Runtime.run_async(() => {
    let bad_url = @Foundation.NSURL::file_url_with_path(
      "/nonexistent/objc2_missing_model.mlmodelc",
    )
    let cfg = @CoreML.MLModelConfiguration::new()
    try
      @CoreML.MLModel::load_contents_of_url_async(bad_url, configuration=cfg)
    catch {
      @Objc2Runtime.Failed(raw_err) => {
        let err = @Foundation.NSError::from_runtime(raw_err)
        assert_true(err.domain_str().length() > 0)
        assert_true(err.localized_description_str().length() > 0)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed for nonexistent mlmodelc URL")
    }

    try @CoreML.MLModel::compile_model_at_url_async(bad_url) catch {
      @Objc2Runtime.Failed(raw_err) => {
        let err = @Foundation.NSError::from_runtime(raw_err)
        assert_true(err.domain_str().length() > 0)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed for nonexistent mlmodel compile URL")
    }
  })
}
