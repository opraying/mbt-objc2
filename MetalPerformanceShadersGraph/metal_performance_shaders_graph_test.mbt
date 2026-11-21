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
  let obj = need(@Metal.mtl_system_default_device(), "no Metal device")
  @Foundation.NSObject::from_object(obj)
}

///|
/// iOS Simulator: `+[MPSGraphDevice deviceWithMTLDevice:]` raises inside a
/// dispatch_sync block (simulated Metal device has no descriptor), which
/// terminates the process, so device-bound steps run on macOS only.
fn on_simulator() -> Bool {
  match @Foundation.NSProcessInfo::process_info() {
    None => false
    Some(pi) =>
      match pi.environment() {
        None => false
        Some(env) => {
          let v : @Foundation.NSString? = env.get_str("SIMULATOR_UDID")
          v is Some(_)
        }
      }
  }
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
    let mut u : UInt = 0
    for k in 0..<4 {
      u = u | (b[i * 4 + k].to_uint() << (8 * k))
    }
    out.push(Float::reinterpret_from_uint(u))
  }
  out
}

///|
fn shape(dims : Array[Int64]) -> @Foundation.NSObject {
  @Foundation.NSArray::of(dims.map(fn(d) { need(@Foundation.NSNumber::new_i64(d), "n") })).as_nsobject()
}

///|
fn read_f32(data : @MetalPerformanceShadersGraph.MPSGraphTensorData, n : Int) -> Array[Float] {
  let nd = need(data.mpsndarray(), "mpsndarray")
  assert_eq(nd.number_of_dimensions(), 1UL) catch { _ => abort("rank") }
  let buf = Bytes::make(n * 4, b'\x00')
  // One dense stride per dimension (NSInteger).
  let stride = Bytes::from_array([b'\x04', 0, 0, 0, 0, 0, 0, 0])
  nd.read_bytes_stride_bytes(buf, stride)
  bytes_f32(buf)
}

///|
test "MPSGraph new and device" {
  let graph = need(@MetalPerformanceShadersGraph.MPSGraph::new(), "MPSGraph")
  ignore(graph.options())
  if on_simulator() {
    return
  }
  let gdev = need(
    @MetalPerformanceShadersGraph.MPSGraphDevice::device_with_mtl_device(
      @Metal.MTLDevice::from_object(system_ns_device().as_object()),
    ),
    "MPSGraphDevice",
  )
  match gdev.metal_device() {
    None => abort("metalDevice")
    Some(d) => assert_true(d.as_object() == system_ns_device().as_object())
  }
}

///|
test "MPSGraph placeholder + constant, multiply, reduce, run" {
  let f32 = @MetalPerformanceShaders.MPSDataTypeFloat32
  let graph = need(@MetalPerformanceShadersGraph.MPSGraph::new(), "MPSGraph")
  let a = need(
    graph.placeholder_with_shape_data_type_name(
      Some(shape([4L])),
      f32,
      Some(@Foundation.NSString::of("a")),
    ),
    "placeholder",
  )
  assert_eq(a.data_type(), f32)
  let a_shape = @Foundation.NSArray::from_object(need(a.shape(), "shape").as_object())
  assert_eq(a_shape.len(), 1L)
  let ten = need(graph.constant_with_scalar_shape_data_type(10.0, shape([4L]), f32), "10")
  let two = need(graph.constant_with_scalar_data_type(2.0, f32), "2")
  let sum = need(graph.addition_with_primary_tensor_secondary_tensor_name(a, ten, None), "add")
  let prod = need(
    graph.multiplication_with_primary_tensor_secondary_tensor_name(sum, two, None),
    "mul",
  )
  let total = need(graph.reduction_sum_with_tensor_axis_name(prod, 0L, None), "sum")
  assert_eq(need(graph.placeholder_tensors(), "placeholders").len(), 1)
  if on_simulator() {
    return
  }

  let gdev = need(
    @MetalPerformanceShadersGraph.MPSGraphDevice::device_with_mtl_device(
      @Metal.MTLDevice::from_object(system_ns_device().as_object()),
    ),
    "MPSGraphDevice",
  )
  let input = need(
    need(@MetalPerformanceShadersGraph.MPSGraphTensorData::alloc(), "alloc").init_with_device_data_shape_data_type(
      gdev,
      need(@Foundation.NSData::from_bytes(f32_bytes([1.0, 2.0, 3.0, 4.0])), "data"),
      shape([4L]),
      f32,
    ),
    "MPSGraphTensorData",
  )
  assert_eq(input.data_type(), f32)
  let feeds = @Foundation.NSDictionary::of_pairs([(a, input)])
  let results = @Foundation.NSDictionary::from_object(
    need(
      graph.run_with_feeds_target_tensors_target_operations(
        feeds.as_nsobject(),
        @Foundation.NSArrayOf::from_array([prod, total]),
        None,
      ),
      "run",
    ).as_object(),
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