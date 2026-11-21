///|
/// Black-box MetalPerformanceShaders. No objc2 `src/tests` beyond
/// packed-float encode; `MPSPackedFloat3` union stays skipped. Cover
/// MPSImageDescriptor create plus MPSImageSobel type-id, then live GPU work:
/// `MPSImage` write / read round-trip, `MPSMatrixMultiplication` of two
/// float32 matrices checked element by element, kernel properties, and
/// matrix / vector descriptor sizing.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// `MPSImageFeatureChannelFormatUnorm8`.
const MPS_IMAGE_FEATURE_CHANNEL_FORMAT_UNORM8 : UInt64 = 1

///|
test "MPSImageDescriptor create" {
  let desc = need(
    @MetalPerformanceShaders.MPSImageDescriptor::image_descriptor_with_channel_format(
      MPS_IMAGE_FEATURE_CHANNEL_FORMAT_UNORM8,
      width=8UL,
      height=8UL,
      feature_channels=3UL,
    ),
    "MPSImageDescriptor",
  )
  assert_eq(desc.width(), 8UL)
  assert_eq(desc.height(), 8UL)
  assert_eq(desc.feature_channels(), 3UL)
}

///|
test "MPSImageSobel type-id" {
  match @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"MPSImageSobel")) {
    None => abort("MPSImageSobel")
    Some(_) => ()
  }
  assert_true(
    @MetalPerformanceShaders.MPSImageSobel::is_subclass_of_class(
      @MetalPerformanceShaders.MPSKernel::class(),
    ),
  )
}

///|
fn mps_device() -> @Metal.MTLDevice {
  @Metal.MTLDevice::from_object(need(@Metal.mtl_system_default_device(), "no Metal device"))
}

///|
fn f32_bytes(values : Array[Double], row_bytes : Int, cols : Int) -> Bytes {
  let rows = values.length() / cols
  let buf = FixedArray::make(rows * row_bytes, b'\x00')
  for r = 0; r < rows; r = r + 1 {
    for c = 0; c < cols; c = c + 1 {
      let bits = Float::from_double(values[r * cols + c]).reinterpret_as_int()
      let at = r * row_bytes + c * 4
      for k = 0; k < 4; k = k + 1 {
        buf[at + k] = ((bits >> (8 * k)) & 0xFF).to_byte()
      }
    }
  }
  Bytes::from_array(buf)
}

///|
fn f32_at(b : Bytes, at : Int) -> Double {
  let mut bits = 0
  for k = 3; k >= 0; k = k - 1 {
    bits = (bits << 8) | b[at + k].to_int()
  }
  Float::reinterpret_from_int(bits).to_double()
}

///|
test "MPSSupportsMTLDevice and MPSImage write / read round-trip" {
  let device = mps_device()
  assert_true(@MetalPerformanceShaders.mps_supports_mtl_device(Some(device)))
  let desc = need(
    @MetalPerformanceShaders.MPSImageDescriptor::image_descriptor_with_channel_format(
      @MetalPerformanceShaders.MPSImageFeatureChannelFormatUnorm8,
      width=4UL,
      height=2UL,
      feature_channels=1UL,
    ),
    "descriptor",
  )
  let image = need(
    need(@MetalPerformanceShaders.MPSImage::alloc(), "MPSImage::alloc").init_with_device(
      @Metal.MTLDevice::from_object(@Foundation.NSObject::from_object(device.as_object()).as_object()),
      image_descriptor=desc,
    ),
    "initWithDevice:imageDescriptor:",
  )
  assert_eq(image.width(), 4UL)
  assert_eq(image.height(), 2UL)
  assert_eq(image.feature_channels(), 1UL)
  assert_eq(image.pixel_size(), 1UL)
  image.set_label(Some(@Foundation.NSString::of("objc2-mps")))
  assert_eq(need(image.label(), "label").to_str(), "objc2-mps")
  let src = b"\x00\x10\x20\x30\x40\x50\x60\xff"
  image.write_bytes(
    src,
    data_layout=@MetalPerformanceShaders.MPSDataLayoutHeightxWidthxFeatureChannels,
    image_index=0UL,
  )
  let dst = Bytes::make(8, b'\x01')
  image.read_bytes(
    dst,
    data_layout=@MetalPerformanceShaders.MPSDataLayoutHeightxWidthxFeatureChannels,
    image_index=0UL,
  )
  assert_eq(dst, src)
}

///|
test "MPSMatrixMultiplication computes a 2x3 * 3x2 float32 product on the GPU" {
  let device = mps_device()
  let f32 = @MetalPerformanceShaders.MPSDataTypeFloat32
  let rb3 = @MetalPerformanceShaders.MPSMatrixDescriptor::row_bytes_for_columns(3UL, data_type=f32)
  let rb2 = @MetalPerformanceShaders.MPSMatrixDescriptor::row_bytes_for_columns(2UL, data_type=f32)
  assert_true(rb3 >= 12UL && rb2 >= 8UL)
  let a_desc = need(
    @MetalPerformanceShaders.MPSMatrixDescriptor::matrix_descriptor_with_rows(
      2UL,
      columns=3UL,
      row_bytes=rb3,
      data_type=f32,
    ),
    "A descriptor",
  )
  let b_desc = need(
    @MetalPerformanceShaders.MPSMatrixDescriptor::matrix_descriptor_with_rows(
      3UL,
      columns=2UL,
      row_bytes=rb2,
      data_type=f32,
    ),
    "B descriptor",
  )
  let c_desc = need(
    @MetalPerformanceShaders.MPSMatrixDescriptor::matrix_descriptor_with_rows(
      2UL,
      columns=2UL,
      row_bytes=rb2,
      data_type=f32,
    ),
    "C descriptor",
  )
  assert_eq(a_desc.rows(), 2UL)
  assert_eq(a_desc.columns(), 3UL)
  assert_eq(a_desc.data_type(), f32)
  let a_bytes = f32_bytes([1.0, 2.0, 3.0, 4.0, 5.0, 6.0], rb3.to_int(), 3)
  let b_bytes = f32_bytes([7.0, 8.0, 9.0, 10.0, 11.0, 12.0], rb2.to_int(), 2)
  let shared : @Objc2Runtime.Bitflags[@Metal.MTLResourceOptions] = @Objc2Runtime.Bitflags::new(0L)
  let a_buf = need(
    device.new_buffer_with_bytes(a_bytes, length=a_bytes.length().to_uint64(), options=shared),
    "A buffer",
  )
  let b_buf = need(
    device.new_buffer_with_bytes(b_bytes, length=b_bytes.length().to_uint64(), options=shared),
    "B buffer",
  )
  let c_buf = need(device.new_buffer_with_length(2UL * rb2, options=shared), "C buffer")
  let a = need(
    need(@MetalPerformanceShaders.MPSMatrix::alloc(), "alloc").init_with_buffer(a_buf, descriptor=a_desc),
    "A",
  )
  let b = need(
    need(@MetalPerformanceShaders.MPSMatrix::alloc(), "alloc").init_with_buffer(b_buf, descriptor=b_desc),
    "B",
  )
  let c = need(
    need(@MetalPerformanceShaders.MPSMatrix::alloc(), "alloc").init_with_buffer(c_buf, descriptor=c_desc),
    "C",
  )
  assert_eq(c.rows(), 2UL)
  assert_eq(c.columns(), 2UL)
  let mul = need(
    need(@MetalPerformanceShaders.MPSMatrixMultiplication::alloc(), "alloc").init_with_device_transpose_left(
      @Metal.MTLDevice::from_object(@Foundation.NSObject::from_object(device.as_object()).as_object()),
      false,
      transpose_right=false,
      result_rows=2UL,
      result_columns=2UL,
      interior_columns=3UL,
      alpha=1.0,
      beta=0.0,
    ),
    "MPSMatrixMultiplication",
  )
  assert_eq(mul.result_matrix_origin(), { x: 0UL, y: 0UL, z: 0UL })
  let queue = @Metal.MTLCommandQueue::from_object(
    need(device.new_command_queue(), "queue").as_object(),
  )
  let cmd = @Metal.MTLCommandBuffer::from_object(
    need(queue.command_buffer(), "command buffer").as_object(),
  )
  mul.encode_to_command_buffer(
    @Metal.MTLCommandBuffer::from_object(@Foundation.NSObject::from_object(cmd.as_object()).as_object()),
    left_matrix=a,
    right_matrix=b,
    result_matrix=c,
  )
  cmd.commit()
  cmd.wait_until_completed()
  let out = @Objc2Runtime.ptr_read_bytes(
    @Metal.MTLBuffer::from_object(c_buf.as_object()).contents(),
    (2UL * rb2).to_int(),
  )
  let row = rb2.to_int()
  assert_eq(f32_at(out, 0), 58.0)
  assert_eq(f32_at(out, 4), 64.0)
  assert_eq(f32_at(out, row), 139.0)
  assert_eq(f32_at(out, row + 4), 154.0)
}

///|
test "MPSImageGaussianBlur sigma, kernel label, and vector descriptor sizing" {
  let device = mps_device()
  let blur = need(
    need(@MetalPerformanceShaders.MPSImageGaussianBlur::alloc(), "alloc").init_with_device(
      @Metal.MTLDevice::from_object(@Foundation.NSObject::from_object(device.as_object()).as_object()),
      sigma=2.5,
    ),
    "initWithDevice:sigma:",
  )
  assert_eq(blur.sigma(), 2.5)
  let kernel = blur.as_mpskernel()
  assert_eq(kernel.options(), @MetalPerformanceShaders.MPSKernelOptions::none())
  kernel.set_label(Some(@Foundation.NSString::of("blur")))
  assert_eq(need(kernel.label(), "label").to_str(), "blur")
  let f16 = @MetalPerformanceShaders.MPSDataTypeFloat16
  let v = need(
    @MetalPerformanceShaders.MPSVectorDescriptor::vector_descriptor_with_length(10UL, data_type=f16),
    "vector descriptor",
  )
  assert_eq(v.length(), 10UL)
  assert_eq(v.vectors(), 1UL)
  assert_eq(v.vector_bytes(), 20UL)
  // The recommended stride is padded for alignment (32 on Apple GPUs).
  let stride = @MetalPerformanceShaders.MPSVectorDescriptor::vector_bytes_for_length(
    10UL,
    data_type=f16,
  )
  assert_true(stride >= 20UL && stride % 16UL == 0UL)
}