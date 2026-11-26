///|
/// Ergonomic `IOSurface` 32-bpp pixel allocation, scoped locking, and fast
/// upload/readback helpers (`IOSurface`).

///|
/// `'RGBA'` FourCC for `kIOSurfacePixelFormat` (`0x52474241`).
pub const IO_SURFACE_PIXEL_FORMAT_RGBA : UInt32 = 0x52474241U

///|
extern "C" fn objc2_iosurface_create_pixel(
  width : Int32,
  height : Int32,
  pixel_format : UInt32,
) -> IOSurface = "objc2_iosurface_create_pixel"

///|
#borrow(bytes)
extern "C" fn objc2_iosurface_upload_pixels(
  surf : IOSurface,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset : Int32,
  bytes_per_row : Int32,
  dst_x : Int32,
  dst_y : Int32,
  swizzle_rb : Bool,
) -> Bool = "objc2_iosurface_upload_pixels"

///|
extern "C" fn objc2_iosurface_read_pixels(
  surf : IOSurface,
  swizzle_rb : Bool,
) -> Bytes = "objc2_iosurface_read_pixels"

///|
/// Create a 32-bpp `'BGRA'` (`IO_SURFACE_PIXEL_FORMAT_BGRA`) `IOSurface`
/// aligned for GPU/Metal/CoreVideo interop.
pub fn iosurface_create_bgra8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[IOSurface]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_iosurface_create_pixel(width, height, IO_SURFACE_PIXEL_FORMAT_BGRA),
  )
}

///|
/// Create a 32-bpp `'RGBA'` (`IO_SURFACE_PIXEL_FORMAT_RGBA`) `IOSurface`.
pub fn iosurface_create_rgba8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[IOSurface]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_iosurface_create_pixel(width, height, IO_SURFACE_PIXEL_FORMAT_RGBA),
  )
}

///|
/// Create a 32-bpp `'BGRA'` `IOSurface` (`IOSurface::create_bgra8`).
pub fn IOSurface::create_bgra8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[IOSurface]? {
  iosurface_create_bgra8(width, height)
}

///|
/// Create a 32-bpp `'RGBA'` `IOSurface` (`IOSurface::create_rgba8`).
pub fn IOSurface::create_rgba8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[IOSurface]? {
  iosurface_create_rgba8(width, height)
}

///|
/// Upload tight or strided 32-bpp pixels from `bytes` into `self` (optionally
/// swizzling `R<->B` when converting RGBA8 <-> BGRA8).
pub fn IOSurface::upload_pixels(
  self : IOSurface,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset~ : Int32 = 0,
  bytes_per_row? : Int32,
  dst_x~ : Int32 = 0,
  dst_y~ : Int32 = 0,
  swizzle_rb~ : Bool = false,
) -> Bool {
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  objc2_iosurface_upload_pixels(
    self, width, height, bytes, offset, bpr, dst_x, dst_y, swizzle_rb,
  )
}

///|
/// Read tight-row 32-bpp pixels from `self`, returning `(width, height, bytes)`.
/// Set `swizzle_rb=true` to convert `'BGRA'` surface bytes to `RGBA8`.
pub fn IOSurface::read_pixels(
  self : IOSurface,
  swizzle_rb~ : Bool = false,
) -> (Int32, Int32, Bytes)? {
  let w = self.width().to_int()
  let h = self.height().to_int()
  if w <= 0 || h <= 0 {
    return None
  }
  let bytes = objc2_iosurface_read_pixels(self, swizzle_rb)
  if bytes.length() != w * h * 4 {
    return None
  }
  Some((w, h, bytes))
}

///|
/// Lock `self` for CPU access, pass `(base_address, width, height, bytes_per_row)`
/// to `f`, and guarantee `io_surface_unlock` on return (even if `f` skips or
/// completes early). Returns `None` if locking fails.
pub fn[T] IOSurface::with_locked_bytes(
  self : IOSurface,
  read_only~ : Bool = false,
  f : (@Objc2Runtime.Ptr, Int32, Int32, Int32) -> T,
) -> T? {
  let opts = if read_only {
    IOSurfaceLockOptions::read_only()
  } else {
    @Objc2Runtime.Bitflags::empty()
  }
  if io_surface_lock_status(self, opts, None) != 0 {
    return None
  }
  let base = self.base_address()
  let w = self.width().to_int()
  let h = self.height().to_int()
  let bpr = self.bytes_per_row().to_int()
  let res = f(base, w, h, bpr)
  ignore(io_surface_unlock_status(self, opts, None))
  Some(res)
}
