///|
/// Zero-copy `CVPixelBuffer` creation, `RGBA8` upload/readback, `CGImage`
/// conversion, and `IOSurface` interop helpers (`CoreVideo`).

///|
extern "C" fn objc2_cv_pixel_buffer_create_fmt(
  width : Int32,
  height : Int32,
  pixel_format : UInt32,
) -> CVPixelBuffer = "objc2_cv_pixel_buffer_create_fmt"

///|
#borrow(bytes)
extern "C" fn objc2_cv_pixel_buffer_create_from_bytes_zero_copy(
  width : Int32,
  height : Int32,
  bytes : Bytes,
  pixel_format : UInt32,
  offset : Int32,
  bytes_per_row : Int32,
) -> CVPixelBuffer = "objc2_cv_pixel_buffer_create_from_bytes_zero_copy"

///|
#borrow(bytes)
extern "C" fn objc2_cv_pixel_buffer_upload_rgba8(
  pb : CVPixelBuffer,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset : Int32,
  bytes_per_row : Int32,
  dst_x : Int32,
  dst_y : Int32,
) -> Bool = "objc2_cv_pixel_buffer_upload_rgba8"

///|
extern "C" fn objc2_cv_pixel_buffer_read_rgba8(pb : CVPixelBuffer) -> Bytes = "objc2_cv_pixel_buffer_read_rgba8"

///|
extern "C" fn objc2_cv_pixel_buffer_to_cgimage(
  pb : CVPixelBuffer,
  use_srgb : Bool,
) -> @CoreGraphics.CGImage = "objc2_cv_pixel_buffer_to_cgimage"

///|
extern "C" fn objc2_cv_pixel_buffer_from_iosurface(
  surface : @IOSurface.IOSurface,
) -> CVPixelBuffer = "objc2_cv_pixel_buffer_from_iosurface"

///|
extern "C" fn objc2_cv_pixel_buffer_create_nv12(
  width : Int32,
  height : Int32,
  full_range : Bool,
) -> CVPixelBuffer = "objc2_cv_pixel_buffer_create_nv12"

///|
#borrow(cache, image)
extern "C" fn objc2_cv_texture_from_image_plane(
  cache : CVMetalTextureCache,
  image : CVPixelBuffer,
  pixel_format : Int64,
  width : Int32,
  height : Int32,
  plane_index : Int32,
) -> CVMetalTexture = "objc2_cv_texture_from_image_plane"

///|
#borrow(cache)
extern "C" fn objc2_cv_cache_flush(cache : CVMetalTextureCache) -> Unit = "objc2_cv_cache_flush"

///|
/// Create an IOSurface + Metal compatible `32RGBA` `CVPixelBuffer`.
pub fn cv_pixel_buffer_rgba8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[CVPixelBuffer]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_cv_pixel_buffer_create_fmt(width, height, kCVPixelFormatType_32RGBA),
  )
}

///|
/// Create an IOSurface + Metal compatible `32BGRA` `CVPixelBuffer`.
pub fn cv_pixel_buffer_bgra8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[CVPixelBuffer]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_cv_pixel_buffer_create_fmt(width, height, kCVPixelFormatType_32BGRA),
  )
}

///|
/// Wrap MoonBit `bytes` directly as a `CVPixelBuffer` without copying pixel
/// memory (`CVPixelBufferCreateWithBytes`).
///
/// The C release callback keeps `bytes` alive until CoreVideo frees the
/// buffer.
pub fn CVPixelBuffer::create_from_bytes_zero_copy(
  width : Int32,
  height : Int32,
  bytes : Bytes,
  pixel_format~ : UInt32 = kCVPixelFormatType_32BGRA,
  offset~ : Int32 = 0,
  bytes_per_row? : Int32,
) -> @Objc2Runtime.CFRetained[CVPixelBuffer]? {
  if width <= 0 || height <= 0 || offset < 0 {
    return None
  }
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  @Objc2Runtime.CFRetained::adopt(
    objc2_cv_pixel_buffer_create_from_bytes_zero_copy(
      width, height, bytes, pixel_format, offset, bpr,
    ),
  )
}

///|
/// Upload tight or strided 8-bpc RGBA pixels from `bytes` into a `32BGRA`
/// (auto-swizzled) or `32RGBA` (direct `memcpy`) `CVPixelBuffer`.
pub fn CVPixelBuffer::upload_rgba8(
  self : CVPixelBuffer,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset~ : Int32 = 0,
  bytes_per_row? : Int32,
  dst_x~ : Int32 = 0,
  dst_y~ : Int32 = 0,
) -> Bool {
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  objc2_cv_pixel_buffer_upload_rgba8(
    self, width, height, bytes, offset, bpr, dst_x, dst_y,
  )
}

///|
/// Read tight-row 8-bpc RGBA pixels from a `32BGRA` or `32RGBA` `CVPixelBuffer`,
/// returning `(width, height, rgba_bytes)`.
pub fn CVPixelBuffer::read_rgba8(
  self : CVPixelBuffer,
) -> (Int32, Int32, Bytes)? {
  let w = self.width().to_int()
  let h = self.height().to_int()
  if w <= 0 || h <= 0 {
    return None
  }
  let bytes = objc2_cv_pixel_buffer_read_rgba8(self)
  if bytes.length() != w * h * 4 {
    return None
  }
  Some((w, h, bytes))
}

///|
/// Snapshot a `32BGRA` or `32RGBA` `CVPixelBuffer` into a GC-managed
/// `CFRetained[CGImage]`.
pub fn CVPixelBuffer::to_cgimage(
  self : CVPixelBuffer,
  srgb~ : Bool = true,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]? {
  @Objc2Runtime.CFRetained::adopt(objc2_cv_pixel_buffer_to_cgimage(self, srgb))
}

///|
/// Create a zero-copy `CVPixelBuffer` backed by an existing `IOSurface`
/// (`CVPixelBufferCreateWithIOSurface`). Returns `None` on watchOS.
pub fn CVPixelBuffer::create_from_iosurface(
  surface : @IOSurface.IOSurface,
) -> @Objc2Runtime.CFRetained[CVPixelBuffer]? {
  @Objc2Runtime.CFRetained::adopt(objc2_cv_pixel_buffer_from_iosurface(surface))
}

///|
/// Create an IOSurface + Metal-compatible bi-planar NV12 `CVPixelBuffer`
/// (`'420v'` video range by default, or `'420f'` when `full_range=true`).
/// Requires positive even `width` and `height`.
pub fn CVPixelBuffer::create_nv12(
  width : Int32,
  height : Int32,
  full_range~ : Bool = false,
) -> @Objc2Runtime.CFRetained[CVPixelBuffer]? {
  if width <= 0 || height <= 0 || (width & 1) != 0 || (height & 1) != 0 {
    return None
  }
  @Objc2Runtime.CFRetained::adopt(
    objc2_cv_pixel_buffer_create_nv12(width, height, full_range),
  )
}

///|
/// Return the backing `+0` `IOSurface` of `self` (`CVPixelBufferGetIOSurface`),
/// or `None` when not IOSurface-backed (or on watchOS).
pub fn CVPixelBuffer::iosurface(self : CVPixelBuffer) -> @IOSurface.IOSurface? {
  let raw = objc2_cv_pixel_buffer_get_iosurface(self.as_cftype())
  if @Objc2Runtime.ptr_is_null(raw.as_ptr()) {
    None
  } else {
    @IOSurface.adopt_iosurface(@IOSurface.IOSurface::from_cftype(raw))
  }
}

///|
/// Return `(width, height)` for `plane` on planar buffers, or `(width, height)`
/// for `plane == 0` on non-planar buffers. Returns `(0, 0)` if `plane` is out
/// of range.
pub fn CVPixelBuffer::plane_size(
  self : CVPixelBuffer,
  plane : Int32,
) -> (Int32, Int32) {
  if plane < 0 {
    return (0, 0)
  }
  if self.is_planar() {
    let idx = plane.to_uint64()
    if idx >= self.plane_count() {
      return (0, 0)
    }
    (self.width_of_plane(idx).to_int(), self.height_of_plane(idx).to_int())
  } else if plane == 0 {
    (self.width().to_int(), self.height().to_int())
  } else {
    (0, 0)
  }
}

///|
/// Lock `self` for CPU access, pass `(base_address, width, height, bytes_per_row)`
/// to `f`, and guarantee `CVPixelBufferUnlockBaseAddress` via `defer` even if
/// `f` raises. Pass `plane < 0` for non-planar buffers or `plane >= 0` for a
/// specific plane (`0` = Y, `1` = CbCr on NV12). Returns `None` if `plane` is
/// out of range or locking fails.
pub fn[T] CVPixelBuffer::with_locked_plane_raw(
  self : CVPixelBuffer,
  plane~ : Int32 = -1,
  read_only~ : Bool = true,
  f : (@Objc2Runtime.Ptr, Int32, Int32, Int32) -> T raise?,
) -> T? raise? {
  let planar = self.is_planar()
  if planar {
    if plane < 0 || plane.to_uint64() >= self.plane_count() {
      return None
    }
  } else if plane > 0 {
    return None
  }
  let flags = if read_only {
    CVPixelBufferLockFlags::read_only()
  } else {
    @Objc2Runtime.Bitflags::empty()
  }
  if cv_pixel_buffer_lock_base_address_status(self, flags) != CV_RETURN_SUCCESS {
    return None
  }
  defer ignore(cv_pixel_buffer_unlock_base_address_status(self, flags))
  let (base, w, h, bpr) = if planar {
    let idx = plane.to_uint64()
    (
      self.base_address_of_plane(idx),
      self.width_of_plane(idx).to_int(),
      self.height_of_plane(idx).to_int(),
      self.bytes_per_row_of_plane(idx).to_int(),
    )
  } else {
    (
      self.base_address(),
      self.width().to_int(),
      self.height().to_int(),
      self.bytes_per_row().to_int(),
    )
  }
  Some(f(base, w, h, bpr))
}

///|
/// Create a GC-managed `CVMetalTextureCache` for `device` (`CVMetalTextureCacheCreate`
/// with default allocator and attributes). Returns `None` on watchOS or failure.
pub fn CVMetalTextureCache::from_device(
  device : @Metal.MTLDevice,
) -> @Objc2Runtime.CFRetained[CVMetalTextureCache]? {
  let raw = objc2_cv_cache_create(device.as_object())
  if @Objc2Runtime.ptr_is_null(raw.as_ptr()) {
    None
  } else {
    adopt_cvmetaltexturecache_retained(CVMetalTextureCache::from_cftype(raw))
  }
}

///|
/// Import `plane` of an IOSurface-backed `CVPixelBuffer` as a zero-copy
/// `CVMetalTexture` (`CVMetalTextureCacheCreateTextureFromImage`). Supports
/// single-plane BGRA (`plane=0`) and bi-planar NV12 (`plane=0` `R8Unorm`,
/// `plane=1` `RG8Unorm`).
pub fn CVMetalTextureCache::texture_from_pixel_buffer(
  self : CVMetalTextureCache,
  pixel_buffer : CVPixelBuffer,
  pixel_format : @Metal.MTLPixelFormat,
  width : Int32,
  height : Int32,
  plane~ : Int32 = 0,
) -> @Objc2Runtime.CFRetained[CVMetalTexture]? {
  if width <= 0 || height <= 0 || plane < 0 {
    return None
  }
  adopt_cvmetaltexture_retained(
    objc2_cv_texture_from_image_plane(
      self,
      pixel_buffer,
      pixel_format.to_raw(),
      width,
      height,
      plane,
    ),
  )
}

///|
/// Recycle unused transient textures in `self` (`CVMetalTextureCacheFlush(self, 0)`).
pub fn CVMetalTextureCache::flush_unused(self : CVMetalTextureCache) -> Unit {
  objc2_cv_cache_flush(self)
}

///|
/// Unwrap the underlying `MTLTexture` from `self` (`CVMetalTextureGetTexture`,
/// safely retaining the `+0` Metal texture). Returns `None` on failure/watchOS.
pub fn CVMetalTexture::metal_texture(
  self : CVMetalTexture,
) -> @Metal.MTLTexture? {
  @Objc2Runtime.adopt_object(
    objc2_cv_metal_texture_get_texture(self.as_cftype()),
  ).map(fn(o) { @Metal.MTLTexture::from_object(o) })
}
