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
  assert_eq(
    @CoreVideo.cv_pixel_buffer_lock_base_address(
      named,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    0,
  )
  let bpr = @CoreVideo.cv_pixel_buffer_get_bytes_per_row(named)
  assert_true(bpr >= 16UL)
  assert_true(@CoreVideo.cv_pixel_buffer_get_data_size(named) >= bpr * 2UL)
  let base = @CoreVideo.cv_pixel_buffer_get_base_address(named).as_ptr()
  assert_false(@Objc2Runtime.ptr_is_null(base))
  @Objc2Runtime.ptr_write_bytes(base, b"\x01\x02\x03\xFF")
  assert_eq(@Objc2Runtime.ptr_read_bytes(base, 4), b"\x01\x02\x03\xFF")
  assert_eq(
    @CoreVideo.cv_pixel_buffer_unlock_base_address(
      named,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    0,
  )
}
///|
fn cf_key(k : @Objc2Runtime.CFType?) -> @Objc2Runtime.CFType {
  need(k, "CoreVideo key")
}

///|
fn cf_num(v : Int64) -> @Objc2Runtime.CFRetained[@Objc2Runtime.CFType] {
  need(@CoreFoundation.cf_number_i64(v), "CFNumber")
}

///|
/// Pixel buffer attributes: width / height / format, IOSurface-backed and
/// Metal-compatible. Values are kept alive by the returned dictionary.
fn pb_attrs(
  width : Int64,
  height : Int64,
  format : UInt,
) -> @Objc2Runtime.CFRetained[@Objc2Runtime.CFType] {
  let pairs : Array[(@Objc2Runtime.CFType, @Objc2Runtime.CFType)] = [
    (cf_key(@CoreVideo.k_cv_pixel_buffer_width_key()), cf_num(width).raw()),
    (cf_key(@CoreVideo.k_cv_pixel_buffer_height_key()), cf_num(height).raw()),
    (
      cf_key(@CoreVideo.k_cv_pixel_buffer_pixel_format_type_key()),
      cf_num(format.to_int64()).raw(),
    ),
  ]
  match @CoreVideo.k_cv_pixel_buffer_io_surface_properties_key() {
    Some(k) => {
      let surface = need(@CoreFoundation.cf_mutable_dictionary(), "dict")
      pairs.push((k, surface.raw()))
    }
    None => ()
  }
  match @CoreVideo.k_cv_pixel_buffer_metal_compatibility_key() {
    Some(k) => pairs.push((k, @CoreFoundation.cf_boolean(true)))
    None => ()
  }
  need(@CoreFoundation.cf_dictionary_from_pairs(pairs), "attrs")
}

///|
/// Generated 5-arg `CVPixelBufferCreate`; +1 adopted into `CFRetained`.
fn make_pb(
  width : Int64,
  height : Int64,
  format : UInt,
) -> @Objc2Runtime.CFRetained[@CoreVideo.CVPixelBuffer] {
  let attrs = pb_attrs(width, height, format)
  need(
    @CoreVideo.adopt_cvpixelbuffer_retained(
      @CoreVideo.cv_pixel_buffer_create(
        @Objc2Runtime.null_cftype(),
        width.reinterpret_as_uint64(),
        height.reinterpret_as_uint64(),
        format,
        Some(attrs.raw()),
      ),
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
    assert_eq(@CoreVideo.cv_iosurface_plane_size(surf.as_cftype(), 0L), (48L, 20L))
  }
  // Mismatched width is not compatible; our own attributes are.
  let same = pb_attrs(48L, 20L, @CoreVideo.kCVPixelFormatType_32BGRA)
  assert_true(@CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(pb, Some(same.raw())))
  let other = pb_attrs(64L, 20L, @CoreVideo.kCVPixelFormatType_32BGRA)
  assert_false(@CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(pb, Some(other.raw())))
  // Invalid size fails: generated create returns NULL on non-zero CVReturn.
  let bad = @CoreVideo.cv_pixel_buffer_create(
    @Objc2Runtime.null_cftype(),
    0UL,
    0UL,
    @CoreVideo.kCVPixelFormatType_32BGRA,
    None,
  )
  assert_true(@Objc2Runtime.ptr_is_null(bad.as_ptr()))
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
  assert_true(@CoreVideo.cv_pixel_buffer_get_bytes_per_row_of_plane(pb, 0UL) >= 64UL)
  // CbCr plane: 32 two-byte samples per row.
  assert_true(@CoreVideo.cv_pixel_buffer_get_bytes_per_row_of_plane(pb, 1UL) >= 64UL)
  assert_eq(
    @CoreVideo.cv_pixel_buffer_lock_base_address(
      pb,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    0,
  )
  let y = @CoreVideo.cv_pixel_buffer_get_base_address_of_plane(pb, 0UL).as_ptr()
  let uv = @CoreVideo.cv_pixel_buffer_get_base_address_of_plane(pb, 1UL).as_ptr()
  assert_false(@Objc2Runtime.ptr_is_null(y))
  assert_false(@Objc2Runtime.ptr_is_null(uv))
  assert_false(y == uv)
  @Objc2Runtime.ptr_write_bytes(y, b"\x10\x20")
  @Objc2Runtime.ptr_write_bytes(uv, b"\x80\x81")
  assert_eq(@Objc2Runtime.ptr_read_bytes(y, 2), b"\x10\x20")
  assert_eq(@Objc2Runtime.ptr_read_bytes(uv, 2), b"\x80\x81")
  assert_eq(
    @CoreVideo.cv_pixel_buffer_unlock_base_address(
      pb,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    0,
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
  assert_eq(@CoreFoundation.cf_number_get_i64(got), 42L)
  assert_eq(mode.val, @CoreVideo.CVAttachmentMode::should_propagate())
  let got7 = @CoreVideo.cv_buffer_get_attachment(buf, key_n.raw(), Some(mode)).unwrap()
  assert_eq(@CoreFoundation.cf_number_get_i64(got7), 7L)
  assert_eq(mode.val, @CoreVideo.CVAttachmentMode::should_not_propagate())
  // Mode dictionaries split by propagation.
  let prop = @CoreVideo.cv_buffer_get_attachments(
    buf,
    @CoreVideo.kCVAttachmentMode_ShouldPropagate,
  ).unwrap()
  assert_true(@CoreFoundation.cf_dictionary_get(prop, key_p.raw()) is Some(_))
  assert_true(@CoreFoundation.cf_dictionary_get(prop, key_n.raw()) is None)
  let noprop = @CoreVideo.cv_buffer_get_attachments(
    buf,
    @CoreVideo.kCVAttachmentMode_ShouldNotPropagate,
  ).unwrap()
  assert_true(@CoreFoundation.cf_dictionary_get(noprop, key_n.raw()) is Some(_))
  // Copy variant is +1.
  let copied = @CoreVideo.cv_buffer_copy_attachment(buf, key_p.raw(), None).unwrap()
  assert_eq(@CoreFoundation.cf_number_get_i64(copied.raw()), 42L)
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
    @CoreVideo.adopt_cvpixelbufferpool_retained(
      @CoreVideo.cv_pixel_buffer_pool_create(
        @Objc2Runtime.null_cftype(),
        None,
        Some(attrs.raw()),
      ),
    ),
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
  assert_eq(@CoreFoundation.cf_number_get_i64(w), 32L)
  let a = need(
    @CoreVideo.adopt_cvpixelbuffer_retained(
      @CoreVideo.cv_pixel_buffer_pool_create_pixel_buffer(
        @Objc2Runtime.null_cftype(),
        pool.raw(),
      ),
    ),
    "pool buffer a",
  )
  let b = need(
    @CoreVideo.adopt_cvpixelbuffer_retained(
      @CoreVideo.cv_pixel_buffer_pool_create_pixel_buffer(
        @Objc2Runtime.null_cftype(),
        pool.raw(),
      ),
    ),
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
  assert_true(@CoreVideo.cv_pixel_buffer_is_compatible_with_attributes(a.raw(), Some(attrs.raw())))
  a.release_now()
  b.release_now()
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
    @CoreVideo.adopt_cvmetaltexturecache_retained(
      @CoreVideo.cv_metal_texture_cache_create(
        @Objc2Runtime.null_cftype(),
        None,
        device,
        None,
      ),
    ),
    "CVMetalTextureCacheCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(cache.raw().as_cftype()),
    @CoreVideo.cv_metal_texture_cache_get_type_id(),
  )
  // BGRA8Unorm = 80.
  let pb = make_pb(40L, 24L, @CoreVideo.kCVPixelFormatType_32BGRA)
  let cvtex = need(
    @CoreVideo.adopt_cvmetaltexture_retained(
      @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
        @Objc2Runtime.null_cftype(),
        cache.raw(),
        pb.raw().as_cvimagebuffer(),
        None,
        80UL,
        40UL,
        24UL,
        0UL,
      ),
    ),
    "CVMetalTextureCacheCreateTextureFromImage",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(cvtex.raw().as_cftype()),
    @CoreVideo.cv_metal_texture_get_type_id(),
  )
  let tex = need(
    @CoreVideo.cv_metal_texture_get_texture(cvtex.raw()).map(fn(o) { o.as_object() }),
    "MTLTexture",
  )
  assert_eq(texture_size(tex), (40L, 24L))
  assert_eq(
    @Objc2Runtime.msg_send_i64(tex, @Objc2Runtime.sel_register(b"pixelFormat")),
    80L,
  )
  // Hand-written helper path agrees.
  let hcache = need(@CoreVideo.cv_cache_from_device(device.as_object()), "helper cache")
  let htex = need(
    @CoreVideo.cv_texture_from_image(hcache.raw(), pb.raw().as_cftype(), 80UL, 40L, 24L),
    "helper texture",
  )
  assert_eq(texture_size(need(@CoreVideo.cv_metal_texture(htex.raw()), "tex")), (40L, 24L))
  @CoreVideo.cv_metal_texture_cache_flush(cache.raw(), 0UL)
}

///|
test "CVMetalTextureCache bi-planar luma / chroma textures" {
  let device = match metal_device() {
    None => return
    Some(d) => d
  }
  let cache = need(
    @CoreVideo.adopt_cvmetaltexturecache_retained(
      @CoreVideo.cv_metal_texture_cache_create(
        @Objc2Runtime.null_cftype(),
        None,
        device,
        None,
      ),
    ),
    "cache",
  )
  let pb = make_pb(64L, 32L, @CoreVideo.kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
  let image = pb.raw().as_cvimagebuffer()
  // R8Unorm = 10 (Y), RG8Unorm = 30 (CbCr).
  let y = need(
    @CoreVideo.adopt_cvmetaltexture_retained(
      @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
        @Objc2Runtime.null_cftype(),
        cache.raw(),
        image,
        None,
        10UL,
        64UL,
        32UL,
        0UL,
      ),
    ),
    "Y texture",
  )
  let uv = need(
    @CoreVideo.adopt_cvmetaltexture_retained(
      @CoreVideo.cv_metal_texture_cache_create_texture_from_image(
        @Objc2Runtime.null_cftype(),
        cache.raw(),
        image,
        None,
        30UL,
        32UL,
        16UL,
        1UL,
      ),
    ),
    "CbCr texture",
  )
  let ytex = need(@CoreVideo.cv_metal_texture_get_texture(y.raw()).map(fn(o) { o.as_object() }), "Y")
  let uvtex = need(@CoreVideo.cv_metal_texture_get_texture(uv.raw()).map(fn(o) { o.as_object() }), "UV")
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
// - `cv_pixel_buffer_get_base_address*` return the `void *` as `CFType`
//   (raw memory, not a CF object); tests go through `.as_ptr()`.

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