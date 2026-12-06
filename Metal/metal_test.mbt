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

///|
test "MTLDevice::new_texture_from_iosurface zero-copy GPU<->CPU round-trip and validation" {
  let device = system_device()
  // Null surface rejected safely.
  let null_surf = @IOSurface.IOSurface::from_ptr(@Objc2Runtime.Ptr::null())
  assert_true(device.new_texture_from_iosurface(null_surf) is None)

  let surf = need(@IOSurface.IOSurface::create_bgra8(16, 8), "create_bgra8")
  // Plane and invalid-format bounds checks.
  surf.with_raw(raw => {
    assert_true(device.new_texture_from_iosurface(raw, plane=-1) is None)
    assert_true(device.new_texture_from_iosurface(raw, plane=1) is None)
    assert_true(
      device.new_texture_from_iosurface(
        raw,
        pixel_format=@Metal.MTLPixelFormat::invalid(),
      )
      is None,
    )
  })

  // Auto-inferred BGRA8Unorm with shader_read | render_target.
  let usage = @Metal.MTLTextureUsage::shader_read() |
    @Metal.MTLTextureUsage::render_target()
  let tex = need(
    surf.with_raw(fn(raw) { device.new_texture_from_iosurface(raw, usage~) }),
    "new_texture_from_iosurface BGRA8",
  )
  assert_eq(tex.width(), 16UL)
  assert_eq(tex.height(), 8UL)
  assert_eq(tex.pixel_format(), @Metal.MTLPixelFormat::bgra8_unorm())
  assert_eq(tex.iosurface_plane(), 0UL)
  if device.has_unified_memory() {
    assert_eq(
      tex.as_mtlresource().storage_mode(),
      @Metal.MTLStorageMode::shared(),
    )
  }
  surf.with_raw(raw => {
    assert_true(tex.iosurface().as_ptr() == raw.as_ptr())
    assert_eq(tex.iosurface().id(), raw.id())
  })

  // 1) GPU render pass clears IOSurface-backed MTLTexture to solid green (0,1,0,1).
  let queue = need(device.new_command_queue(), "queue")
  let pass = @Metal.MTLRenderPassDescriptor::render_pass_descriptor()
  let color = pass.color_attachments().object_at_indexed_subscript(0UL)
  let att = color.as_mtlrenderpassattachmentdescriptor()
  att.set_texture(Some(tex))
  att.set_load_action(@Metal.MTLLoadActionClear)
  att.set_store_action(@Metal.MTLStoreActionStore)
  color.set_clear_color((0.0, 1.0, 0.0, 1.0))
  let cmd = need(queue.command_buffer(), "cmd")
  let enc = need(cmd.render_command_encoder_with_descriptor(pass), "enc")
  enc.as_mtlcommandencoder().end_encoding()
  cmd.commit()
  cmd.wait_until_completed()

  // Read directly from IOSurface memory (no getBytes / blit copy): BGRA green = 0xFF00FF00.
  let gpu_px = need(
    surf.with_raw(raw => {
      raw.with_locked_plane_raw(read_only=true, (ptr, w, h, bpr) => {
        assert_eq(w, 16)
        assert_eq(h, 8)
        assert_true(bpr >= 64)
        ptr.read_u32(offset=0L)
      })
    }),
    "read GPU output via IOSurface",
  )
  assert_eq(gpu_px, 0xFF00FF00U)

  // 2) CPU writes directly into IOSurface -> GPU blit from MTLTexture sees it immediately.
  ignore(
    need(
      surf.with_raw(fn(raw) {
        raw.with_locked_plane_raw(read_only=false, fn(ptr, _w, _h, _bpr) {
          ptr.write_bytes_view(b"\x33\x22\x11\xFF"[:])
          true
        })
      }),
      "write CPU pixel via IOSurface",
    ),
  )
  let readback = @Metal.MTLBuffer::from_object(
    need(
      device.new_buffer_with_length(
        64UL,
        options=@Objc2Runtime.Bitflags::new(
          @Metal.MTL_RESOURCE_STORAGE_MODE_SHARED.reinterpret_as_int64(),
        ),
      ),
      "readback MTLBuffer",
    ).as_object(),
  )
  let cmd2 = need(queue.command_buffer(), "cmd2")
  let blit = need(cmd2.blit_command_encoder(), "blit")
  blit.copy_from_texture_source_slice_source_level_source_origin_source_size_to_buffer_destination_offset_destination_bytes_per_row_destination_bytes_per_image(
    tex,
    0UL,
    0UL,
    @Metal.MTLOrigin::new(0UL, 0UL, 0UL),
    @Metal.MTLSize::new(1UL, 1UL, 1UL),
    readback,
    0UL,
    64UL,
    64UL,
  )
  blit.as_mtlcommandencoder().end_encoding()
  cmd2.commit()
  cmd2.wait_until_completed()
  assert_eq(readback.read_bytes(4), b"\x33\x22\x11\xFF")

  // Explicit sRGB format override + RGBA8 auto-inference.
  let srgb_tex = need(
    surf.with_raw(fn(raw) {
      device.new_texture_from_iosurface(
        raw,
        pixel_format=@Metal.MTLPixelFormat::bgra8_unorms_rgb(),
      )
    }),
    "sRGB override",
  )
  assert_eq(srgb_tex.pixel_format(), @Metal.MTLPixelFormat::bgra8_unorms_rgb())

  let rgba_surf = need(@IOSurface.IOSurface::create_rgba8(8, 4), "create_rgba8")
  let rgba_tex = need(
    rgba_surf.with_raw(fn(raw) { device.new_texture_from_iosurface(raw) }),
    "RGBA8 auto-infer",
  )
  assert_eq(rgba_tex.width(), 8UL)
  assert_eq(rgba_tex.height(), 4UL)
  assert_eq(rgba_tex.pixel_format(), @Metal.MTLPixelFormat::rgba8_unorm())
  rgba_surf.release()
  surf.release()
}
// objc2 test map
// acceleration_structure_types::test_packed_float -> Objc2Encode "objc2 Metal encodings (...)" (encoding round trip)
// types::encoding -> Objc2Encode "objc2 Metal encodings (...)" + Objc2Tools union widening (`{MTLResourceID=(?=QQ)}` -> `Q`) + "MTLDevice buffer and texture" (gpu_resource_id)
