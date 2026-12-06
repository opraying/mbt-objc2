///|
/// Black-box MetalPerformanceShadersGraph. No objc2 `src/tests`;
/// `MPSGraph` build + run on the system Metal device: placeholder fed with
/// `MPSGraphTensorData` from NSData, constant, add / multiply / reduce-sum,
/// results read back through `MPSNDArray readBytes:strideBytes:`; tensor
/// shape / data type; `MPSGraphDevice`. On the iOS Simulator only graph
/// construction runs (see `on_simulator`). No `/* skip */` in generated.
/// `MPSShape` / feeds / results dictionaries are typed `NSObject`
/// (generic `NSArray<NSNumber *>` / `NSDictionary<K, V>` typedefs).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn system_ns_device() -> @Foundation.NSObject {
  let dev = need(@Metal.mtl_create_system_default_device(), "no Metal device")
  @Foundation.NSObject::from_object(dev.as_object())
}

///|
/// iOS Simulator: `+[MPSGraphDevice deviceWithMTLDevice:]` raises inside a
/// dispatch_sync block (simulated Metal device has no descriptor), which
/// terminates the process, so device-bound steps run on macOS only.
fn on_simulator() -> Bool {
  let pi = @Foundation.NSProcessInfo::process_info()
  let v : @Foundation.NSString? = pi.environment().get_str("SIMULATOR_UDID")
  v is Some(_)
}

///|
fn f32_bytes(xs : Array[Float]) -> Bytes {
  let buf = FixedArray::make(xs.length() * 4, b'\x00')
  for i, x in xs {
    let u = x.reinterpret_as_uint()
    for k in 0..<4 {
      buf[i * 4 + k] = ((u >> (8 * k)) & 0xFF).to_byte()
    }
  }
  Bytes::from_array(buf)
}

///|
fn bytes_f32(b : Bytes) -> Array[Float] {
  let out = []
  for i in 0..<(b.length() / 4) {
    let mut u : UInt32 = 0
    for k in 0..<4 {
      u = u | (b[i * 4 + k].to_uint() << (8 * k))
    }
    out.push(Float::reinterpret_from_uint(u))
  }
  out
}

///|
fn shape(dims : Array[Int64]) -> @Foundation.NSObject {
  @Foundation.NSArray::of(dims.map(fn(d) { @Foundation.NSNumber::new_i64(d) })).as_nsobject()
}

///|
fn read_f32(
  data : @MetalPerformanceShadersGraph.MPSGraphTensorData,
  n : Int32,
) -> Array[Float] {
  let nd = data.mpsndarray()
  assert_eq(nd.number_of_dimensions(), 1UL) catch {
    _ => abort("rank")
  }
  let buf = Bytes::make(n * 4, b'\x00')
  // One dense stride per dimension (NSInteger).
  let stride = Bytes::from_array([b'\x04', 0, 0, 0, 0, 0, 0, 0])
  nd.read_bytes(buf, stride_bytes=stride)
  bytes_f32(buf)
}

///|
test "MPSGraph new and device" {
  let graph = @MetalPerformanceShadersGraph.MPSGraph::new()
  ignore(graph.options())
  if on_simulator() {
    return
  }
  let gdev = @MetalPerformanceShadersGraph.MPSGraphDevice::device_with_mtl_device(
    @Metal.MTLDevice::from_object(system_ns_device().as_object()),
  )
  match gdev.metal_device() {
    None => abort("metalDevice")
    Some(d) => assert_true(d.as_object() == system_ns_device().as_object())
  }
}

///|
test "MPSGraph placeholder + constant, multiply, reduce, run" {
  let f32 = @MetalPerformanceShaders.MPSDataTypeFloat32
  let graph = @MetalPerformanceShadersGraph.MPSGraph::new()
  let a = graph.placeholder_with_shape_data_type(
    Some(shape([4L])),
    f32,
    name=@Foundation.NSString::of("a"),
  )
  assert_eq(a.data_type(), f32)
  let a_shape = @Foundation.NSArray::from_object(
    need(a.shape(), "shape").as_object(),
  )
  assert_eq(a_shape.len(), 1L)
  let ten = graph.constant_with_scalar_shape(10.0, shape([4L]), data_type=f32)
  let two = graph.constant_with_scalar(2.0, data_type=f32)
  let sum = graph.addition_with_primary_tensor(a, secondary_tensor=ten)
  let prod = graph.multiplication_with_primary_tensor(sum, secondary_tensor=two)
  let total = graph.reduction_sum_with_tensor_axis(prod, 0L)
  assert_eq(graph.placeholder_tensors().len(), 1)
  if on_simulator() {
    return
  }

  let gdev = @MetalPerformanceShadersGraph.MPSGraphDevice::device_with_mtl_device(
    @Metal.MTLDevice::from_object(system_ns_device().as_object()),
  )
  let input = @MetalPerformanceShadersGraph.MPSGraphTensorData::alloc().init_with_device(
    gdev,
    data=@Foundation.NSData::from_bytes(f32_bytes([1.0, 2.0, 3.0, 4.0])),
    shape=shape([4L]),
    data_type=f32,
  )
  assert_eq(input.data_type(), f32)
  let feeds = @Foundation.NSDictionary::of_pairs([(a, input)])
  let results = @Foundation.NSDictionary::from_object(
    graph
    .run_with_feeds(
      feeds.as_nsobject(),
      target_tensors=@Foundation.NSArrayOf::from_array([prod, total]),
    )
    .as_object(),
  )
  assert_eq(results.len(), 2L)
  let prod_data = @MetalPerformanceShadersGraph.MPSGraphTensorData::from_object(
    need(results.get(prod.as_nsobject()), "prod result").as_object(),
  )
  assert_eq(read_f32(prod_data, 4), [22.0, 24.0, 26.0, 28.0])
  let total_data = @MetalPerformanceShadersGraph.MPSGraphTensorData::from_object(
    need(results.get(total.as_nsobject()), "total result").as_object(),
  )
  assert_eq(read_f32(total_data, 1), [100.0])
}

///|
test "MPSDataType values" {
  assert_eq(@MetalPerformanceShaders.MPSDataTypeFloat32, 0x10000020U)
  assert_eq(@MetalPerformanceShaders.MPSDataTypeInt32, 0x20000020U)
}
