///|
/// Black-box MLCompute. Spec: `tests/tensor.rs` (`MLCTensor::tensorWithShape:dataType:`)
/// plus `MLCDevice::cpuDevice`, `MLCTensorDescriptor`, `MLCActivationLayer`,
/// and `MLCGraph` node construction.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "MLCTensor tensorWithShape:dataType: and MLCTensorDescriptor (tensor.rs)" {
  let d4_a = @Foundation.NSNumber::new_i64(4L)
  let d4_b = @Foundation.NSNumber::new_i64(4L)
  let shape = @Foundation.NSArrayOf::from_array([d4_a, d4_b])

  // MLCDataTypeFloat32 == 1
  let tensor = @MLCompute.MLCTensor::tensor_with_shape_data_type(shape, 1)
  tensor.set_label("weights_4x4")
  assert_eq(tensor.label(), "weights_4x4")

  let desc = tensor.descriptor()
  assert_eq(desc.data_type(), 1)
  assert_eq(desc.dimension_count(), 2UL)
  assert_eq(desc.shape().count(), 2UL)
  assert_true(desc.tensor_allocation_size_in_bytes() >= 64UL)
  assert_true(@MLCompute.MLCTensorDescriptor::max_tensor_dimensions() >= 4UL)
}

///|
test "MLCDevice cpu, MLCActivationLayer ReLU, and MLCGraph nodeWithLayer:source:" {
  let cpu = @MLCompute.MLCDevice::cpu_device()
  assert_eq(cpu.type_(), 0) // MLCDeviceTypeCPU == 0

  let img_desc = need(
    @MLCompute.MLCTensorDescriptor::descriptor_with_width(
      8UL,
      height=8UL,
      feature_channel_count=3UL,
      batch_size=1UL,
    ),
    "descriptor_with_width_height_feature_channel_count_batch_size",
  )
  assert_eq(img_desc.dimension_count(), 4UL)
  let src = @MLCompute.MLCTensor::tensor_with_descriptor(img_desc)

  let relu = @MLCompute.MLCActivationLayer::relu_layer()
  let graph = @MLCompute.MLCGraph::graph()
  let out = need(
    graph.node_with_layer_source(relu.as_mlclayer(), src),
    "node_with_layer_source",
  )
  assert_eq(out.descriptor().dimension_count(), 4UL)
  assert_eq(graph.layers().count(), 1UL)
  let dot = graph.summarized_dot_description()
  assert_true(dot.length() > 0)
}

///|
test "MLCTensor fillWithData and MLCTensorData round-trip through tensor.data" {
  let shape = @Foundation.NSArrayOf::from_array([
    @Foundation.NSNumber::new_i64(2L),
    @Foundation.NSNumber::new_i64(2L),
  ])
  // MLCDataTypeFloat32 == 1; 3.5f is 0x40600000 (little-endian 00 00 60 40).
  let filled = @MLCompute.MLCTensor::tensor_with_shape_fill_with_data(
    shape,
    @Foundation.NSNumber::new_f64(3.5),
    data_type=1,
  )
  assert_eq(
    need(filled.data(), "filled.data").to_bytes(),
    b"\x00\x00\x60\x40\x00\x00\x60\x40\x00\x00\x60\x40\x00\x00\x60\x40",
  )
  // Not bound to a device yet.
  assert_true(filled.device() is None)

  // 1.0f, 2.0f, 3.0f, 4.0f
  let raw = b"\x00\x00\x80\x3f\x00\x00\x00\x40\x00\x00\x40\x40\x00\x00\x80\x40"
  let td = @MLCompute.MLCTensorData::data_with_immutable_bytes_no_copy(
    raw,
    length=16UL,
  )
  assert_eq(td.length(), 16UL)
  let tensor = @MLCompute.MLCTensor::tensor_with_shape_data(
    shape,
    td,
    data_type=1,
  )
  assert_eq(need(tensor.data(), "tensor.data").to_bytes(), raw)
  assert_eq(tensor.descriptor().tensor_allocation_size_in_bytes(), 16UL)
}
