///|
/// Black-box CoreVideo. Spec: `src/error.rs` CVReturn codes plus live
/// round-trips: CVPixelBuffer create / getters / lock, a bi-planar 420
/// buffer, CVBuffer attachments, CVPixelBufferPool, and
/// CVMetalTextureCache -> MTLTexture. Create is +1. Gaps at end of file.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CVReturn error codes" {
  assert_true(@CoreVideo.cv_return_is_success(@CoreVideo.CV_RETURN_SUCCESS))
  assert_false(@CoreVideo.cv_return_is_success(@CoreVideo.CV_RETURN_ERROR))
  assert_eq(@CoreVideo.CV_RETURN_INVALID_ARGUMENT, -6661)
}

///|
test "CVPixelBuffer 32BGRA create" {
  let pb = need(@CoreVideo.cv_pixel_buffer_32bgra(64L, 64L), "CVPixelBuffer")
  let named = @CoreVideo.cftype_as_cvpixelbuffer(pb.raw())
  assert_eq(@CoreVideo.cv_pixel_buffer_get_width(named), 64UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_height(named), 64UL)
  assert_eq(
    @CoreFoundation.cf_get_type_id(pb.raw()),
    @CoreVideo.cv_pixel_buffer_get_type_id(),
  )
  match @CoreVideo.cv_pixel_buffer_iosurface(pb.raw()) {
    None => ()
    Some(surf) => {
      let (w, h) = @CoreVideo.cv_iosurface_plane_size(surf, 0L)
      assert_eq(w, 64L)
      assert_eq(h, 64L)
    }
  }
}

///|
test "CVPixelBuffer lock, base address write/read, bytes per row" {
  let pb = need(@CoreVideo.cv_pixel_buffer_32bgra(4L, 2L), "CVPixelBuffer")
  let named = @CoreVideo.cftype_as_cvpixelbuffer(pb.raw())
  assert_false(@CoreVideo.cv_pixel_buffer_is_planar(named))
  assert_eq(@CoreVideo.cv_pixel_buffer_get_plane_count(named), 0UL)
  @CoreVideo.cv_pixel_buffer_lock_base_address(
    named,
    @Objc2Runtime.Bitflags::new(0L),
  )
  let bpr = @CoreVideo.cv_pixel_buffer_get_bytes_per_row(named)
  assert_true(bpr >= 16UL)
  assert_true(@CoreVideo.cv_pixel_buffer_get_data_size(named) >= bpr * 2UL)
  let base = @CoreVideo.cv_pixel_buffer_get_base_address(named)
  assert_false(@Objc2Runtime.ptr_is_null(base))
  @Objc2Runtime.ptr_write_bytes(base, b"\x01\x02\x03\xFF")
  assert_eq(@Objc2Runtime.ptr_read_bytes(base, 4), b"\x01\x02\x03\xFF")
  @CoreVideo.cv_pixel_buffer_unlock_base_address(
    named,
    @Objc2Runtime.Bitflags::new(0L),
  )
}

///|
fn cf_key(k : @CoreFoundation.CFString?) -> @CoreFoundation.CFString {
  need(k, "CoreVideo key")
}

///|
fn cf_num(v : Int64) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFNumber] {
  need(@CoreFoundation.cf_number_i64(v), "CFNumber")
}

///|
/// Pixel buffer attributes: width / height / format, IOSurface-backed and
/// Metal-compatible. Values are kept alive by the returned dictionary.
fn pb_attrs(
  width : Int64,
  height : Int64,
  format : UInt32,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFDictionary] {
  let pairs : Array[(@CoreFoundation.CFString, @Objc2Runtime.CFType)] = [
    (
      cf_key(@CoreVideo.k_cv_pixel_buffer_width_key()),
      cf_num(width).raw().as_cftype(),
    ),
    (
      cf_key(@CoreVideo.k_cv_pixel_buffer_height_key()),
      cf_num(height).raw().as_cftype(),
    ),
    (
      cf_key(@CoreVideo.k_cv_pixel_buffer_pixel_format_type_key()),
      cf_num(format.to_int64()).raw().as_cftype(),
    ),
  ]
  match @CoreVideo.k_cv_pixel_buffer_io_surface_properties_key() {
    Some(k) => {
      let surface = need(@CoreFoundation.cf_mutable_dictionary(), "dict")
      pairs.push((k, surface.raw().as_cftype()))
    }
    None => ()
  }
  match @CoreVideo.k_cv_pixel_buffer_metal_compatibility_key() {
    Some(k) => pairs.push((k, @CoreFoundation.cf_boolean(true).as_cftype()))
    None => ()
  }
  need(@CoreFoundation.cf_dictionary_from_pairs(pairs), "attrs")
}

///|
/// Generated 5-arg `CVPixelBufferCreate`; +1 adopted into `CFRetained`.
fn make_pb(
  width : Int64,
  height : Int64,
  format : UInt32,
) -> @Objc2Runtime.CFRetained[@CoreVideo.CVPixelBuffer] raise {
  let attrs = pb_attrs(width, height, format)
  need(
    @CoreVideo.cv_pixel_buffer_create(
      width.reinterpret_as_uint64(),
      height.reinterpret_as_uint64(),
      format,
      Some(attrs.raw()),
    ),
    "CVPixelBufferCreate",
  )
}

///|
test "CVPixelBuffer getters (generated create)" {
  let owned = make_pb(48L, 20L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let pb = owned.raw()
  assert_eq(@CoreVideo.cv_pixel_buffer_get_width(pb), 48UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_height(pb), 20UL)
  assert_eq(
    @CoreVideo.cv_pixel_buffer_get_pixel_format_type(pb),
    @CoreVideo.kCVPixelFormatType_32BGRA,
  )
  // 'BGRA' four-char code.
  assert_eq(@CoreVideo.kCVPixelFormatType_32BGRA, 0x42475241U)
  assert_false(@CoreVideo.cv_pixel_buffer_is_planar(pb))
  assert_eq(@CoreVideo.cv_pixel_buffer_get_plane_count(pb), 0UL)
  let bpr = @CoreVideo.cv_pixel_buffer_get_bytes_per_row(pb)
  assert_true(bpr >= 48UL * 4UL)
  assert_true(@CoreVideo.cv_pixel_buffer_get_data_size(pb) >= bpr * 20UL)
  assert_eq(
    @CoreFoundation.cf_get_type_id(pb.as_cftype()),
    @CoreVideo.cv_pixel_buffer_get_type_id(),
  )
  let image = pb.as_cvimagebuffer()
  assert_eq(
    @CoreVideo.cv_image_buffer_get_encoded_size(image),
    @CoreFoundation.CGSize::new(48.0, 20.0),
  )
  assert_eq(@CoreVideo.cv_image_buffer_get_display_size(image).width, 48.0)
  assert_eq(
    @CoreVideo.cv_image_buffer_get_clean_rect(image),
    @CoreFoundation.CGRect::new(0.0, 0.0, 48.0, 20.0),
  )
  // IOSurface-backed because of kCVPixelBufferIOSurfacePropertiesKey
  // (IOSurface does not exist on watchOS).
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    ()
  } else {
    let surf = @CoreVideo.cv_pixel_buffer_get_io_surface(Some(pb))
    assert_false(@Objc2Runtime.ptr_is_null(surf.as_ptr()))
    assert_eq(
      @CoreVideo.cv_iosurface_plane_size(surf.as_cftype(), 0L),
      (48L, 20L),
    )
  }
  // Mismatched width is not compatible; our own attributes are.
  let same = pb_attrs(48L, 20L, @CoreVideo.kCVPixelFormatType_32BGRA)
  assert_true(
    @CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(
      pb,
      Some(same.raw()),
    ),
  )
  let other = pb_attrs(64L, 20L, @CoreVideo.kCVPixelFormatType_32BGRA)
  assert_false(
    @CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(
      pb,
      Some(other.raw()),
    ),
  )
  // Invalid size fails: the generated create raises the CVReturn, and the
  // `_status` form returns it with `None`.
  let (code, bad) = @CoreVideo.cv_pixel_buffer_create_status(
    0UL,
    0UL,
    @CoreVideo.kCVPixelFormatType_32BGRA,
    None,
  )
  assert_eq(code, @CoreVideo.CV_RETURN_INVALID_ARGUMENT)
  assert_true(bad is None)
  let msg = try {
    @CoreVideo.cv_pixel_buffer_create(
      0UL,
      0UL,
      @CoreVideo.kCVPixelFormatType_32BGRA,
      None,
    )
    |> ignore
    ""
  } catch {
    e => e.to_string()
  }
  inspect(msg, content="CVReturn -6661: kCVReturnInvalidArgument")
}

///|
test "CVPixelBuffer 420YpCbCr8BiPlanarFullRange planes" {
  let fmt = @CoreVideo.kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
  // '420f'
  assert_eq(fmt, 0x34323066U)
  let owned = make_pb(64L, 32L, fmt)
  let pb = owned.raw()
  assert_true(@CoreVideo.cv_pixel_buffer_is_planar(pb))
  assert_eq(@CoreVideo.cv_pixel_buffer_get_plane_count(pb), 2UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_pixel_format_type(pb), fmt)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_width_of_plane(pb, 0UL), 64UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_height_of_plane(pb, 0UL), 32UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_width_of_plane(pb, 1UL), 32UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_height_of_plane(pb, 1UL), 16UL)
  assert_true(
    @CoreVideo.cv_pixel_buffer_get_bytes_per_row_of_plane(pb, 0UL) >= 64UL,
  )
  // CbCr plane: 32 two-byte samples per row.
  assert_true(
    @CoreVideo.cv_pixel_buffer_get_bytes_per_row_of_plane(pb, 1UL) >= 64UL,
  )
  @CoreVideo.cv_pixel_buffer_lock_base_address(
    pb,
    @Objc2Runtime.Bitflags::new(0L),
  )
  let y = @CoreVideo.cv_pixel_buffer_get_base_address_of_plane(pb, 0UL)
  let uv = @CoreVideo.cv_pixel_buffer_get_base_address_of_plane(pb, 1UL)
  assert_false(@Objc2Runtime.ptr_is_null(y))
  assert_false(@Objc2Runtime.ptr_is_null(uv))
  assert_false(y == uv)
  @Objc2Runtime.ptr_write_bytes(y, b"\x10\x20")
  @Objc2Runtime.ptr_write_bytes(uv, b"\x80\x81")
  assert_eq(@Objc2Runtime.ptr_read_bytes(y, 2), b"\x10\x20")
  assert_eq(@Objc2Runtime.ptr_read_bytes(uv, 2), b"\x80\x81")
  @CoreVideo.cv_pixel_buffer_unlock_base_address(
    pb,
    @Objc2Runtime.Bitflags::new(0L),
  )
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    ()
  } else {
    let surf = @CoreVideo.cv_pixel_buffer_get_io_surface(Some(pb)).as_cftype()
    assert_eq(@CoreVideo.cv_iosurface_plane_size(surf, 0L), (64L, 32L))
    assert_eq(@CoreVideo.cv_iosurface_plane_size(surf, 1L), (32L, 16L))
  }
}

///|
test "CVBuffer attachments set / get / propagate / remove" {
  let src = make_pb(8L, 8L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let dst = make_pb(8L, 8L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let buf = src.raw().as_cvbuffer()
  let key_p = need(@CoreFoundation.cf_string_from_utf8(b"objc2.prop"), "key")
  let key_n = need(@CoreFoundation.cf_string_from_utf8(b"objc2.noprop"), "key")
  let v42 = cf_num(42L)
  let v7 = cf_num(7L)
  assert_false(@CoreVideo.cv_buffer_has_attachment(buf, key_p.raw()))
  @CoreVideo.cv_buffer_set_attachment(
    buf,
    key_p.raw(),
    v42.raw(),
    @CoreVideo.kCVAttachmentMode_ShouldPropagate,
  )
  @CoreVideo.cv_buffer_set_attachment(
    buf,
    key_n.raw(),
    v7.raw(),
    @CoreVideo.kCVAttachmentMode_ShouldNotPropagate,
  )
  assert_true(@CoreVideo.cv_buffer_has_attachment(buf, key_p.raw()))
  // `CVAttachmentMode *` is `Ref[CVAttachmentMode]?` (`None` passes NULL).
  let mode = Ref(@CoreVideo.CVAttachmentMode(0xFFFFFFFFU))
  let got = @CoreVideo.cv_buffer_get_attachment(buf, key_p.raw(), Some(mode)).unwrap()
  assert_eq(
    @CoreFoundation.cf_number_get_i64(
      @CoreFoundation.CFNumber::from_cftype(got),
    ),
    42L,
  )
  assert_eq(mode.val, @CoreVideo.CVAttachmentMode::should_propagate())
  let got7 = @CoreVideo.cv_buffer_get_attachment(buf, key_n.raw(), Some(mode)).unwrap()
  assert_eq(
    @CoreFoundation.cf_number_get_i64(
      @CoreFoundation.CFNumber::from_cftype(got7),
    ),
    7L,
  )
  assert_eq(mode.val, @CoreVideo.CVAttachmentMode::should_not_propagate())
  // Mode dictionaries split by propagation.
  let prop = @CoreVideo.cv_buffer_get_attachments(
    buf, @CoreVideo.kCVAttachmentMode_ShouldPropagate,
  ).unwrap()
  assert_true(@CoreFoundation.cf_dictionary_get(prop, key_p.raw()) is Some(_))
  assert_true(@CoreFoundation.cf_dictionary_get(prop, key_n.raw()) is None)
  let noprop = @CoreVideo.cv_buffer_get_attachments(
    buf, @CoreVideo.kCVAttachmentMode_ShouldNotPropagate,
  ).unwrap()
  assert_true(@CoreFoundation.cf_dictionary_get(noprop, key_n.raw()) is Some(_))
  // Copy variant is +1.
  let copied = @CoreVideo.cv_buffer_copy_attachment(buf, key_p.raw(), None).unwrap()
  assert_eq(
    @CoreFoundation.cf_number_get_i64(
      @CoreFoundation.CFNumber::from_cftype(copied.raw()),
    ),
    42L,
  )
  // Only ShouldPropagate attachments travel.
  let dbuf = dst.raw().as_cvbuffer()
  @CoreVideo.cv_buffer_propagate_attachments(buf, dbuf)
  assert_true(@CoreVideo.cv_buffer_has_attachment(dbuf, key_p.raw()))
  assert_false(@CoreVideo.cv_buffer_has_attachment(dbuf, key_n.raw()))
  @CoreVideo.cv_buffer_remove_attachment(buf, key_p.raw())
  assert_false(@CoreVideo.cv_buffer_has_attachment(buf, key_p.raw()))
  assert_true(
    @CoreVideo.cv_buffer_get_attachment(buf, key_p.raw(), None) is None,
  )
  assert_true(@CoreVideo.cv_buffer_has_attachment(buf, key_n.raw()))
  @CoreVideo.cv_buffer_remove_all_attachments(buf)
  assert_false(@CoreVideo.cv_buffer_has_attachment(buf, key_n.raw()))
}

///|
test "CVPixelBufferPool create and vend pixel buffers" {
  let attrs = pb_attrs(32L, 16L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let pool = need(
    @CoreVideo.cv_pixel_buffer_pool_create(None, Some(attrs.raw())),
    "CVPixelBufferPoolCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(pool.raw().as_cftype()),
    @CoreVideo.cv_pixel_buffer_pool_get_type_id(),
  )
  let pb_attrs_out = @CoreVideo.cv_pixel_buffer_pool_get_pixel_buffer_attributes(
    pool.raw(),
  ).unwrap()
  let w = need(
    @CoreFoundation.cf_dictionary_get(
      pb_attrs_out,
      cf_key(@CoreVideo.k_cv_pixel_buffer_width_key()),
    ),
    "width attr",
  )
  assert_eq(
    @CoreFoundation.cf_number_get_i64(@CoreFoundation.CFNumber::from_cftype(w)),
    32L,
  )
  let a = need(
    @CoreVideo.cv_pixel_buffer_pool_create_pixel_buffer(pool.raw()),
    "pool buffer a",
  )
  let b = need(
    @CoreVideo.cv_pixel_buffer_pool_create_pixel_buffer(pool.raw()),
    "pool buffer b",
  )
  assert_eq(@CoreVideo.cv_pixel_buffer_get_width(a.raw()), 32UL)
  assert_eq(@CoreVideo.cv_pixel_buffer_get_height(a.raw()), 16UL)
  assert_eq(
    @CoreVideo.cv_pixel_buffer_get_pixel_format_type(b.raw()),
    @CoreVideo.kCVPixelFormatType_32BGRA,
  )
  // Two live buffers from one pool are distinct.
  assert_false(a.raw().as_ptr() == b.raw().as_ptr())
  assert_true(
    @CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(
      a.raw(),
      Some(attrs.raw()),
    ),
  )
  a.release()
  b.release()
  @CoreVideo.cv_pixel_buffer_pool_flush(
    pool.raw(),
    @CoreVideo.CVPixelBufferPoolFlushFlags::excess_buffers(),
  )
}

///|
/// System Metal device (`None` on watchOS where Metal is unavailable).
fn metal_device() -> @Metal.MTLDevice? {
  @CoreVideo.cv_default_metal_device()
}

///|
fn texture_size(tex : @Objc2Runtime.Object) -> (Int64, Int64) {
  (
    @Objc2Runtime.msg_send_i64(tex, @Objc2Runtime.sel_register(b"width")),
    @Objc2Runtime.msg_send_i64(tex, @Objc2Runtime.sel_register(b"height")),
  )
}

///|
test "CVMetalTextureCache texture from pixel buffer" {
  let device = match metal_device() {
    None => return
    Some(d) => d
  }
  let cache = need(
    @CoreVideo.cv_metal_texture_cache_create(None, device, None),
    "CVMetalTextureCacheCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(cache.raw().as_cftype()),
    @CoreVideo.cv_metal_texture_cache_get_type_id(),
  )
  // BGRA8Unorm = 80.
  let pb = make_pb(40L, 24L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let cvtex = need(
    @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
      cache.raw(),
      pb.raw().as_cvimagebuffer(),
      None,
      80UL,
      40UL,
      24UL,
      0UL,
    ),
    "CVMetalTextureCacheCreateTextureFromImage",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(cvtex.raw().as_cftype()),
    @CoreVideo.cv_metal_texture_get_type_id(),
  )
  let tex = need(
    @CoreVideo.cv_metal_texture_get_texture(cvtex.raw()).map(fn(o) {
      o.as_object()
    }),
    "MTLTexture",
  )
  assert_eq(texture_size(tex), (40L, 24L))
  assert_eq(
    @Objc2Runtime.msg_send_i64(tex, @Objc2Runtime.sel_register(b"pixelFormat")),
    80L,
  )
  // Hand-written helper path agrees.
  let hcache = need(
    @CoreVideo.cv_cache_from_device(device.as_object()),
    "helper cache",
  )
  let htex = need(
    @CoreVideo.cv_texture_from_image(
      hcache.raw(),
      pb.raw().as_cftype(),
      80UL,
      40L,
      24L,
    ),
    "helper texture",
  )
  assert_eq(
    texture_size(need(@CoreVideo.cv_metal_texture(htex.raw()), "tex")),
    (40L, 24L),
  )
  @CoreVideo.cv_metal_texture_cache_flush(cache.raw(), 0UL)
}

///|
test "CVMetalTextureCache bi-planar luma / chroma textures" {
  let device = match metal_device() {
    None => return
    Some(d) => d
  }
  let cache = need(
    @CoreVideo.cv_metal_texture_cache_create(None, device, None),
    "cache",
  )
  let pb = make_pb(
    64L, 32L, @CoreVideo.kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
  )
  let image = pb.raw().as_cvimagebuffer()
  // R8Unorm = 10 (Y), RG8Unorm = 30 (CbCr).
  let y = need(
    @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
      cache.raw(),
      image,
      None,
      10UL,
      64UL,
      32UL,
      0UL,
    ),
    "Y texture",
  )
  let uv = need(
    @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
      cache.raw(),
      image,
      None,
      30UL,
      32UL,
      16UL,
      1UL,
    ),
    "CbCr texture",
  )
  let ytex = need(
    @CoreVideo.cv_metal_texture_get_texture(y.raw()).map(fn(o) { o.as_object() }),
    "Y",
  )
  let uvtex = need(
    @CoreVideo.cv_metal_texture_get_texture(uv.raw()).map(fn(o) {
      o.as_object()
    }),
    "UV",
  )
  assert_eq(texture_size(ytex), (64L, 32L))
  assert_eq(texture_size(uvtex), (32L, 16L))
}

// gaps
// - `cv_buffer_get_attachment` / `cv_buffer_copy_attachment` type the
//   `CVAttachmentMode *attachmentMode` out-param (scalar `uint32_t *`) as
//   `CFType`; only NULL can be passed, so the mode of a single attachment
//   cannot be read back. Tests use `cv_buffer_get_attachments(mode)` instead.
// - `kCVAttachmentMode_*`, `kCVPixelFormatType_*` are `Int64` lets, but
//   `cv_buffer_set_attachment` / `cv_buffer_get_attachments` take
//   `Int32` modes, `cv_pixel_buffer_create` takes an `Int32` OSType and
//   `cv_pixel_buffer_get_pixel_format_type` returns `Int32`
//   (callers need `.to_int()` / `.to_int64()`).
// - Generated `*Create*` functions (pixel buffer, pool, texture cache,
//   texture) drop the `CVReturn`: failure is only a NULL result, so a test
//   cannot assert e.g. `kCVReturnInvalidSize`.
// - No subtype upcasts between CF opaques (`CVPixelBuffer` ->
//   `CVImageBuffer` / `CVBuffer`); tests rebuild them via `from_ptr`.
// - CoreVideo does not import Metal (tests do), so `cv_metal_texture_get_texture`
//   returns an untyped `NullableObject`.
// - `cv_pixel_buffer_get_base_address*` returns `@Objc2Runtime.Ptr` (raw pixel
//   memory, not a CF object).

///|
test "CVPixelBuffer upcasts to CVImageBuffer and CVBuffer (typedef chain)" {
  let owned = make_pb(16L, 8L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let pb = owned.raw()
  let image = pb.as_cvimagebuffer()
  let buf = pb.as_cvbuffer()
  assert_true(image.as_cvbuffer() == buf)
  assert_eq(
    @CoreVideo.cv_image_buffer_get_encoded_size(image),
    @CoreFoundation.CGSize::new(16.0, 8.0),
  )
  // `CVBufferRetain(CVBufferRef)` takes the pixel buffer as a CVBuffer.
  let again = @CoreVideo.cv_buffer_retain(Some(buf))
  assert_true(again == buf)
  @CoreFoundation.cf_release_now(pb.as_cftype())
  // Nullable CF argument: None passes NULL (CVBufferRetain(NULL) is NULL).
  let none = @CoreVideo.cv_buffer_retain(None)
  assert_true(@Objc2Runtime.ptr_is_null(none.as_ptr()))
}

///|
test "Wave 22: CVPixelBuffer zero-copy bytes, upload_rgba8/read_rgba8, to_cgimage, and IOSurface interop" {
  let px = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF"
  let pb = need(@CoreVideo.cv_pixel_buffer_bgra8(2, 2), "cv_pixel_buffer_bgra8")
  assert_true(pb.raw().upload_rgba8(2, 2, px))
  let (w, h, read_back) = need(pb.raw().read_rgba8(), "read_rgba8")
  assert_eq(w, 2)
  assert_eq(h, 2)
  assert_eq(read_back, px)

  let cg_img = need(pb.raw().to_cgimage(srgb=false), "to_cgimage")
  let (_, _, cg_px) = need(
    cg_img.raw().to_rgba_bytes(premultiplied=true, srgb=false),
    "cg_img to_rgba_bytes",
  )
  assert_eq(cg_px, px)
  cg_img.release()
  pb.release()

  // Zero-copy CVPixelBufferCreateWithBytes (32BGRA default)
  let bgra_px = b"\x00\x00\xFF\xFF\x00\xFF\x00\xFF\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF"
  let zc_pb = need(
    @CoreVideo.CVPixelBuffer::create_from_bytes_zero_copy(2, 2, bgra_px),
    "create_from_bytes_zero_copy",
  )
  let (_, _, zc_read) = need(zc_pb.raw().read_rgba8(), "zc read_rgba8")
  assert_eq(zc_read, px)
  zc_pb.release()

  match @CoreVideo.cv_pixel_buffer_rgba8(2, 2) {
    Some(rpb) => {
      assert_true(rpb.raw().upload_rgba8(2, 2, px))
      let (_, _, rr) = need(rpb.raw().read_rgba8(), "rpb read_rgba8")
      assert_eq(rr, px)
      rpb.release()
    }
    None => ()
  }

  if !(@Objc2Runtime.target_os() is @Objc2Runtime.WatchOS) {
    let surf = need(@IOSurface.IOSurface::create_bgra8(2, 2), "iosurface")
    assert_true(surf.raw().upload_pixels(2, 2, px, swizzle_rb=true))
    let surf_pb = need(
      @CoreVideo.CVPixelBuffer::create_from_iosurface(surf.raw()),
      "create_from_iosurface",
    )
    let (_, _, s_read) = need(surf_pb.raw().read_rgba8(), "surf_pb read_rgba8")
    assert_eq(s_read, px)
    surf_pb.release()
    surf.release()
  }
}

///|
suberror TestCvLockAbort {
  AbortCvLock
}

///|
test "Wave 3: typed IOSurface->CVPixelBuffer->CVMetalTextureCache (BGRA8 + bi-planar NV12) and planar lock" {
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    return ()
  }
  // 1. IOSurface::lookup -> CVPixelBuffer::create_from_iosurface -> CVMetalTextureCache (BGRA8)
  let surf = need(@IOSurface.IOSurface::create_bgra8(32, 16), "create_bgra8")
  let looked = need(@IOSurface.IOSurface::lookup(surf.raw().id()), "lookup")
  let bgra_pb = need(
    @CoreVideo.CVPixelBuffer::create_from_iosurface(looked.raw()),
    "create_from_iosurface",
  )
  assert_eq(bgra_pb.raw().plane_size(0), (32, 16))
  assert_eq(bgra_pb.raw().plane_size(1), (0, 0))
  let backing_surf = need(bgra_pb.raw().iosurface(), "iosurface")
  assert_eq(backing_surf.id(), surf.raw().id())

  match @CoreVideo.cv_default_metal_device() {
    Some(dev) => {
      let cache = need(
        @CoreVideo.CVMetalTextureCache::from_device(dev),
        "CVMetalTextureCache::from_device",
      )
      let cv_tex = need(
        cache
        .raw()
        .texture_from_pixel_buffer(
          bgra_pb.raw(),
          @Metal.MTLPixelFormat::bgra8_unorm(),
          32,
          16,
          plane=0,
        ),
        "texture_from_pixel_buffer bgra",
      )
      let mtl_tex = need(cv_tex.raw().metal_texture(), "metal_texture bgra")
      assert_eq(mtl_tex.width(), 32UL)
      assert_eq(mtl_tex.height(), 16UL)
      cv_tex.release()

      // 2. Bi-planar NV12 ('420v') zero-copy Metal import: plane 0 (R8Unorm 64x64) + plane 1 (RG8Unorm 32x32)
      let nv12 = need(
        @CoreVideo.CVPixelBuffer::create_nv12(64, 64),
        "create_nv12",
      )
      assert_true(nv12.raw().is_planar())
      assert_eq(nv12.raw().plane_count(), 2UL)
      assert_eq(nv12.raw().plane_size(0), (64, 64))
      assert_eq(nv12.raw().plane_size(1), (32, 32))
      assert_eq(nv12.raw().plane_size(2), (0, 0))

      // Write Y and CbCr test bytes through with_locked_plane_raw.
      let y_ok = need(
        nv12
        .raw()
        .with_locked_plane_raw(plane=0, read_only=false, (ptr, w, h, bpr) => {
          assert_eq(w, 64)
          assert_eq(h, 64)
          assert_true(bpr >= 64)
          ptr.write_bytes_view(b"\x10\x20\x30\x40"[:])
          true
        }),
        "lock plane 0",
      )
      assert_true(y_ok)
      let uv_ok = need(
        nv12
        .raw()
        .with_locked_plane_raw(plane=1, read_only=false, (ptr, w, h, bpr) => {
          assert_eq(w, 32)
          assert_eq(h, 32)
          assert_true(bpr >= 64)
          ptr.write_bytes_view(b"\x80\x80"[:])
          true
        }),
        "lock plane 1",
      )
      assert_true(uv_ok)

      let y_cv = need(
        cache
        .raw()
        .texture_from_pixel_buffer(
          nv12.raw(),
          @Metal.MTLPixelFormat::r8_unorm(),
          64,
          64,
          plane=0,
        ),
        "nv12 plane 0",
      )
      let uv_cv = need(
        cache
        .raw()
        .texture_from_pixel_buffer(
          nv12.raw(),
          @Metal.MTLPixelFormat::rg8_unorm(),
          32,
          32,
          plane=1,
        ),
        "nv12 plane 1",
      )
      let y_mtl = need(y_cv.raw().metal_texture(), "y_mtl")
      let uv_mtl = need(uv_cv.raw().metal_texture(), "uv_mtl")
      assert_eq(y_mtl.width(), 64UL)
      assert_eq(y_mtl.height(), 64UL)
      assert_eq(uv_mtl.width(), 32UL)
      assert_eq(uv_mtl.height(), 32UL)
      uv_cv.release()
      y_cv.release()
      cache.raw().flush_unused()
      cache.release()

      // 3. Early-raise unlock guarantee on with_locked_plane_raw.
      let mut raised = false
      try {
        let _ : Int32? = nv12
          .raw()
          .with_locked_plane_raw(plane=0, read_only=true, (_, _, _, _) => {
            raise TestCvLockAbort::AbortCvLock
          })
        ()
      } catch {
        TestCvLockAbort::AbortCvLock => raised = true
      }
      assert_true(raised)
      let y_bytes = need(
        nv12
        .raw()
        .with_locked_plane_raw(plane=0, read_only=true, (ptr, _, _, _) => {
          ptr.read_bytes(4)
        }),
        "read y after raise",
      )
      assert_eq(y_bytes, b"\x10\x20\x30\x40")
      nv12.release()
    }
    None => ()
  }
  bgra_pb.release()
  looked.release()
  surf.release()
}

///|
test "CVPixelBuffer::create_from_bytes_zero_copy preserves gil_source_count and protects rodata/shared Bytes" {
  let gil_before = @Objc2Runtime.gil_source_count()

  // 1. Static .rodata literal (rc < 0): must copy into writable CVPixelBuffer
  //    rather than aliasing read-only memory (which would SIGBUS on write).
  let rodata_bgra = b"\x00\x00\xFF\xFF\x00\xFF\x00\xFF\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF"
  let pb_ro = need(
    @CoreVideo.CVPixelBuffer::create_from_bytes_zero_copy(2, 2, rodata_bgra),
    "rodata pb",
  )
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)
  @CoreVideo.cv_pixel_buffer_lock_base_address(
    pb_ro.raw(),
    @Objc2Runtime.Bitflags::new(0L),
  )
  let base_ro = @CoreVideo.cv_pixel_buffer_get_base_address(pb_ro.raw())
  assert_false(@Objc2Runtime.ptr_is_null(base_ro))
  @Objc2Runtime.ptr_write_bytes(base_ro, b"\x11\x22\x33\x44")
  assert_eq(@Objc2Runtime.ptr_read_bytes(base_ro, 4), b"\x11\x22\x33\x44")
  @CoreVideo.cv_pixel_buffer_unlock_base_address(
    pb_ro.raw(),
    @Objc2Runtime.Bitflags::new(0L),
  )
  // Static literal remains completely untouched.
  assert_eq(rodata_bgra[0], b'\x00')
  assert_eq(rodata_bgra[2], b'\xFF')
  pb_ro.release()
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)

  // 2. Shared dynamic Bytes (rc > 1): must copy so mutating the CVPixelBuffer
  //    never mutates immutable MoonBit Bytes observed elsewhere.
  let shared_bgra = Bytes::makei(16, fn(i) { rodata_bgra[i] })
  let shared_keep : Array[Bytes] = [shared_bgra]
  let pb_shared = need(
    @CoreVideo.CVPixelBuffer::create_from_bytes_zero_copy(2, 2, shared_bgra),
    "shared pb",
  )
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)
  @CoreVideo.cv_pixel_buffer_lock_base_address(
    pb_shared.raw(),
    @Objc2Runtime.Bitflags::new(0L),
  )
  let base_shared = @CoreVideo.cv_pixel_buffer_get_base_address(pb_shared.raw())
  @Objc2Runtime.ptr_write_bytes(base_shared, b"\x55\x66\x77\x88")
  @CoreVideo.cv_pixel_buffer_unlock_base_address(
    pb_shared.raw(),
    @Objc2Runtime.Bitflags::new(0L),
  )
  assert_eq(shared_keep[0], rodata_bgra)
  pb_shared.release()
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)

  // 3. Unique dynamic Bytes (rc == 1): zero-copy path, never bumps gil_sources.
  let pb_unique = need(
    @CoreVideo.CVPixelBuffer::create_from_bytes_zero_copy(
      2,
      2,
      Bytes::makei(16, fn(i) { rodata_bgra[i] }),
    ),
    "unique pb",
  )
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)
  let (_, _, rgba_out) = need(pb_unique.raw().read_rgba8(), "unique read_rgba8")
  assert_eq(
    rgba_out, b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF",
  )
  pb_unique.release()
  assert_eq(@Objc2Runtime.gil_source_count(), gil_before)
}

///|
test "MTLDevice::new_texture_from_iosurface bi-planar NV12 Y and CbCr planes" {
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    return
  }
  let device = @Metal.MTLDevice::from_object(
    need(@Metal.mtl_system_default_device(), "Metal device"),
  )
  let nv12 = need(@CoreVideo.CVPixelBuffer::create_nv12(32, 16), "create_nv12")
  let surf = need(nv12.raw().iosurface(), "nv12 iosurface")
  assert_eq(surf.plane_count(), 2UL)
  let y_tex = need(
    device.new_texture_from_iosurface(surf, plane=0),
    "NV12 Y plane",
  )
  assert_eq(y_tex.width(), 32UL)
  assert_eq(y_tex.height(), 16UL)
  assert_eq(y_tex.pixel_format(), @Metal.MTLPixelFormat::r8_unorm())
  assert_eq(y_tex.iosurface_plane(), 0UL)
  assert_eq(y_tex.iosurface().id(), surf.id())

  let uv_tex = need(
    device.new_texture_from_iosurface(surf, plane=1),
    "NV12 CbCr plane",
  )
  assert_eq(uv_tex.width(), 16UL)
  assert_eq(uv_tex.height(), 8UL)
  assert_eq(uv_tex.pixel_format(), @Metal.MTLPixelFormat::rg8_unorm())
  // iOS Simulator's MTLSimTexture returns 0 for iosurfacePlane on plane 1.
  if @Objc2Runtime.target_os() is @Objc2Runtime.MacOS {
    assert_eq(uv_tex.iosurface_plane(), 1UL)
  }
  assert_eq(uv_tex.iosurface().id(), surf.id())

  assert_true(device.new_texture_from_iosurface(surf, plane=2) is None)
  nv12.release()
}

///|
test "P0-2: CVPixelBuffer::upload_rgba8 fast path does not over-read last row padding" {
  // Prefer kCVPixelFormatType_32RGBA (direct !swizzle fast path) where supported,
  // falling back to kCVPixelFormatType_32BGRA on macOS where CoreVideo restricts 32RGBA.
  let pb = match @CoreVideo.cv_pixel_buffer_rgba8(3, 2) {
    Some(p) => p
    None =>
      match
        @CoreVideo.CVPixelBuffer::create_from_bytes_zero_copy(
          3,
          2,
          Bytes::make(32, b'\x00'),
          pixel_format=@CoreVideo.kCVPixelFormatType_32RGBA,
          bytes_per_row=16,
        ) {
        Some(p) => p
        None => need(@CoreVideo.cv_pixel_buffer_bgra8(3, 2), "cvpb bgra8 3x2")
      }
  }
  let bpr = @CoreVideo.cv_pixel_buffer_get_bytes_per_row(pb.raw()).to_int()
  assert_true(bpr > 12)
  let exact_len = bpr + 12
  let src = FixedArray::make(exact_len, b'\x00')
  for i in 0..<12 {
    src[i] = (0x30 + i).to_byte()
    src[bpr + i] = (0x90 + i).to_byte()
  }
  let tight = src.unsafe_reinterpret_as_bytes()
  assert_true(pb.raw().upload_rgba8(3, 2, tight, bytes_per_row=bpr))
  let (w, h, out) = need(pb.raw().read_rgba8(), "read_rgba8 3x2")
  assert_eq((w, h), (3, 2))
  assert_eq(out[0:12].to_owned(), tight[0:12].to_owned())
  assert_eq(out[12:24].to_owned(), tight[bpr:bpr + 12].to_owned())
  pb.release()
}

///|
test "P1-17/P0-13: cv_display_link_bind_waker attaches lock-free waker and stops cleanly" {
  let waker = @Objc2Runtime.MainLoopWaker::new(fn() { () })
  defer waker.close()
  if !(@Objc2Runtime.target_os() is @Objc2Runtime.MacOS) {
    assert_eq(
      @CoreVideo.cv_display_link_bind_waker(
        @CoreVideo.null_cvdisplaylink(),
        waker,
      ),
      @CoreVideo.CV_RETURN_UNSUPPORTED,
    )
    return
  }
  let maybe_link = @CoreVideo.cv_display_link_create_with_active_cg_displays() catch {
    _ => None
  }
  match maybe_link {
    None => ()
    Some(link) => {
      defer link.release()
      let st = @CoreVideo.cv_display_link_bind_waker(link.raw(), waker)
      assert_eq(st, @CoreVideo.CV_RETURN_SUCCESS)
      // Start and stop must never deadlock with the MoonBit GIL.
      let started = try {
        @CoreVideo.cv_display_link_start(link.raw())
        true
      } catch {
        _ => false
      }
      if started {
        @CoreVideo.cv_display_link_stop(link.raw()) catch {
          _ => ()
        }
      }
    }
  }
}
