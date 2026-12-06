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
/// Look up a live `IOSurface` by its global `IOSurfaceID` (`IOSurfaceLookup`),
/// adopting the `+1` `CF_RETURNS_RETAINED` reference into `CFRetained[IOSurface]`.
/// Returns `None` if `csid == 0` or the surface no longer exists.
pub fn IOSurface::lookup(csid : UInt32) -> @Objc2Runtime.CFRetained[IOSurface]? {
  if csid == 0U {
    return None
  }
  io_surface_lookup(csid)
}

///|
/// Look up a live `IOSurface` from a Mach port (`IOSurfaceLookupFromMachPort`),
/// adopting the `+1` `CF_RETURNS_RETAINED` reference into `CFRetained[IOSurface]`.
/// Returns `None` if `port == 0` or the lookup fails.
pub fn IOSurface::lookup_from_mach_port(
  port : UInt32,
) -> @Objc2Runtime.CFRetained[IOSurface]? {
  if port == 0U {
    return None
  }
  io_surface_lookup_from_mach_port(port)
}

///|
/// Lock `self` for CPU access, pass `(base_address, width, height, bytes_per_row)`
/// to `f`, and guarantee `io_surface_unlock` via `defer` even if `f` raises.
/// Returns `None` if `self` is null or locking fails.
pub fn[T] IOSurface::with_locked_bytes(
  self : IOSurface,
  read_only~ : Bool = false,
  f : (@Objc2Runtime.Ptr, Int32, Int32, Int32) -> T raise?,
) -> T? raise? {
  if @Objc2Runtime.ptr_is_null(self.as_ptr()) {
    return None
  }
  let opts = if read_only {
    IOSurfaceLockOptions::read_only()
  } else {
    @Objc2Runtime.Bitflags::empty()
  }
  if io_surface_lock_status(self, opts, None) != 0 {
    return None
  }
  defer ignore(io_surface_unlock_status(self, opts, None))
  let base = self.base_address()
  let w = self.width().to_int()
  let h = self.height().to_int()
  let bpr = self.bytes_per_row().to_int()
  Some(f(base, w, h, bpr))
}

///|
/// Lock `self` for CPU access on `plane` (0 for single-plane surfaces or
/// `0 ..< self.plane_count()` for multi-plane surfaces such as NV12), pass
/// `(base_address, width, height, bytes_per_row)` to `f`, and guarantee
/// `io_surface_unlock` via `defer` even if `f` raises.
/// Returns `None` when `self` is null, `plane` is out of range, or locking fails.
pub fn[T] IOSurface::with_locked_plane_raw(
  self : IOSurface,
  plane~ : Int32 = 0,
  read_only~ : Bool = false,
  f : (@Objc2Runtime.Ptr, Int32, Int32, Int32) -> T raise?,
) -> T? raise? {
  if @Objc2Runtime.ptr_is_null(self.as_ptr()) || plane < 0 {
    return None
  }
  let planes = self.plane_count()
  if planes > 0UL {
    if plane.to_uint64() >= planes {
      return None
    }
  } else if plane != 0 {
    return None
  }
  let opts = if read_only {
    IOSurfaceLockOptions::read_only()
  } else {
    @Objc2Runtime.Bitflags::empty()
  }
  if io_surface_lock_status(self, opts, None) != 0 {
    return None
  }
  defer ignore(io_surface_unlock_status(self, opts, None))
  let (base, w, h, bpr) = if planes > 0UL {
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
