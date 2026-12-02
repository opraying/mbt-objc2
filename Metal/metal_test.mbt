///|
/// Black-box Metal. Spec: `Metal/tests/*.rs` plus device/buffer/texture
/// round-trips on APIs we emit. Skipped on purpose:
/// - `MTLCopyAllDevicesWithObserver` (Block `@?`)
/// - reflection `id *` mid-args, float `f`, SIMD swizzle, `{?=QQ}` size-and-align
/// Hello still covers device name/queue; this is a loop accept.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn system_device() -> @Metal.MTLDevice {
  let obj = need(@Metal.mtl_system_default_device(), "no Metal device")
  @Metal.MTLDevice::from_object(obj)
}

///|
test "MTLCreateSystemDefaultDevice" {
  let device = system_device()
  assert_true(device.name().length() > 0)
  match device.new_command_queue() {
    None => abort("MTLCommandQueue")
    Some(_) => ()
  }
}

///|
test "MTLOrigin and resource masks" {
  let o = @Metal.MTLOrigin::new(1UL, 2UL, 3UL)
  assert_eq(o.x, 1UL)
  assert_eq(o.y, 2UL)
  assert_eq(o.z, 3UL)
  let r = @Metal.MTLRegion::new_2d(0UL, 0UL, 64UL, 32UL)
  assert_eq(r.size, @Metal.MTLSize::new(64UL, 32UL, 1UL))
  assert_eq(@Metal.MTL_RESOURCE_STORAGE_MODE_SHIFT, 4L)
  assert_eq(@Metal.MTL_RESOURCE_STORAGE_MODE_MASK, 240UL)
}

///|
test "MTLCopyAllDevices" {
  let arr = need(@Metal.copy_all_devices(), "MTLCopyAllDevices")
  assert_true(arr.len() > 0)
}

///|
test "MTLDevice buffer and texture" {
  let device = system_device()
  assert_true(device.max_buffer_length() > 0UL)
  let buf_obj = need(
    device.new_buffer_with_length(
      1024UL,
      options=@Objc2Runtime.Bitflags::new(0L),
    ),
    "MTLBuffer",
  )
  let buf = @Metal.MTLBuffer::from_object(buf_obj.as_object())
  assert_eq(buf.length(), 1024UL)
  let desc = @Metal.MTLTextureDescriptor::texture2_d_descriptor_with_pixel_format(
    @Metal.MTL_PIXEL_FORMAT_RGBA8_UNORM,
    width=64UL,
    height=32UL,
    mipmapped=false,
  )
  let tex_obj = need(device.new_texture_with_descriptor(desc), "MTLTexture")
  let tex = @Metal.MTLTexture::from_object(tex_obj.as_object())
  assert_eq(tex.width(), 64UL)
  assert_eq(tex.height(), 32UL)
  assert_eq(tex.pixel_format(), @Metal.MTL_PIXEL_FORMAT_RGBA8_UNORM)
  // MTLResourceID is {Q} on macOS and a one-scalar union on iOS; the union
  // generator collapses both to one Int64 lane. Stable per resource.
  assert_eq(tex.gpu_resource_id_f0(), tex.gpu_resource_id_f0())
  let threads = device.max_threads_per_threadgroup()
  assert_true(threads.width > 0UL)
  assert_true(threads.height > 0UL)
  assert_true(threads.depth > 0UL)
}

///|
test "MTLBinaryArchive serializeToURL error" {
  let device = system_device()
  let desc = @Metal.MTLBinaryArchiveDescriptor::new()
  let archive_obj = device.new_binary_archive_with_descriptor(desc)
  let archive = @Metal.MTLBinaryArchive::from_object(archive_obj.as_object())
  let path = need(
    @Foundation.NSString::from_utf8(b"file://missing.metallib"),
    "path",
  )
  let url = need(@Foundation.NSURL::url_with_string(path), "NSURL")
  try archive.serialize_to_url(url) catch {
    @Objc2Runtime.Failed(_) as e => {
      let domain = e.domain()
      assert_true(
        domain == "__objc2.missingError" || domain == "MTLBinaryArchiveDomain",
      )
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("serialize should fail")
  }
}

///|
test "MTL resource option mode constants" {
  assert_eq(@Metal.MTL_RESOURCE_CPU_CACHE_MODE_DEFAULT_CACHE, 0UL)
  assert_eq(@Metal.MTL_RESOURCE_STORAGE_MODE_SHARED, 0UL)
  assert_eq(@Metal.MTL_RESOURCE_STORAGE_MODE_MANAGED, 16UL)
  assert_eq(@Metal.MTL_RESOURCE_STORAGE_MODE_PRIVATE, 32UL)
  assert_eq(@Metal.MTL_RESOURCE_HAZARD_TRACKING_MODE_DEFAULT, 0UL)
  assert_eq(
    @Metal.MTL_RESOURCE_STORAGE_MODE_PRIVATE &
    @Metal.MTL_RESOURCE_STORAGE_MODE_MASK,
    @Metal.MTL_RESOURCE_STORAGE_MODE_PRIVATE,
  )
  let device = system_device()
  let buf_obj = need(
    device.new_buffer_with_length(
      256UL,
      options=@Objc2Runtime.Bitflags::new(
        (@Metal.MTL_RESOURCE_STORAGE_MODE_SHARED |
        @Metal.MTL_RESOURCE_CPU_CACHE_MODE_DEFAULT_CACHE |
        @Metal.MTL_RESOURCE_HAZARD_TRACKING_MODE_DEFAULT).reinterpret_as_int64(),
      ),
    ),
    "shared MTLBuffer",
  )
  let buf = @Metal.MTLBuffer::from_object(buf_obj.as_object())
  assert_eq(buf.length(), 256UL)
  let rid = @Metal.MTLResourceID::from_raw(42L)
  assert_eq(rid.to_raw(), 42L)
}

///|
test "mtl_copy_all_devices non-empty on macOS" {
  let raw_arr = @Metal.mtl_copy_all_devices()
  assert_true(raw_arr.len() > 0)
  let first : @Metal.MTLDevice = need(raw_arr.get_as(0), "first MTLDevice")
  let name = first.name()
  assert_true(name.length() > 0)
  let wrapped = need(@Metal.copy_all_devices(), "copy_all_devices")
  assert_eq(wrapped.len(), raw_arr.len())
}

///|
suberror MetalBorrowTestError {
  Stop(Int32)
}

///|
test "MTLBuffer::write_bytes, read_bytes, and with_contents_raw Perceus-safe borrow" {
  let device = system_device()
  let buf_obj = need(
    device.new_buffer_with_length(
      64UL,
      options=@Objc2Runtime.Bitflags::new(
        @Metal.MTL_RESOURCE_STORAGE_MODE_SHARED.reinterpret_as_int64(),
      ),
    ),
    "shared MTLBuffer",
  )
  let buf = @Metal.MTLBuffer::from_object(buf_obj.as_object())
  let payload = b"XX_METAL_GPU_SLICE_YY"
  buf.write_bytes(payload[3:18], offset=8)
  assert_eq(buf.read_bytes(15, offset=8), b"METAL_GPU_SLICE")
  assert_eq(buf.read_bytes(0, offset=8), b"")

  let first_byte = buf.with_contents_raw((ptr, len) => {
    assert_eq(len, 64)
    @Objc2Runtime.ptr_read_bytes(@Objc2Runtime.ptr_offset(ptr, 8L), 5)
  })
  assert_eq(first_byte, b"METAL")

  let err_res : Result[Unit, MetalBorrowTestError] = Ok(
    buf.with_contents_raw(fn(_ptr, len) raise MetalBorrowTestError {
      raise Stop(len)
    }),
  ) catch {
    e => Err(e)
  }
  match err_res {
    Err(Stop(n)) => assert_eq(n, 64)
    Ok(_) => fail("expected Stop")
  }
}
// objc2 test map
// acceleration_structure_types::test_packed_float -> Objc2Encode "objc2 Metal encodings (...)" (encoding round trip)
// types::encoding -> Objc2Encode "objc2 Metal encodings (...)" + Objc2Tools union widening (`{MTLResourceID=(?=QQ)}` -> `Q`) + "MTLDevice buffer and texture" (gpu_resource_id)
