///|
/// IOSurface allowlist v1: import plane (`IOSurfaceGetWidthOfPlane` /
/// `IOSurfaceGetHeightOfPlane`). Wrappers call those C symbols.
/// `CFType` is shared from `opraying/objc2/CoreFoundation`.

///|
pub const IO_SURFACE_PLANE_0 : Int64 = 0

///|
/// `'BGRA'` FourCC for `kIOSurfacePixelFormat`.
pub const IO_SURFACE_PIXEL_FORMAT_BGRA : UInt32 = 1111970369U

///|
/// `IOSurfaceRef` is a CF type. MoonBit keeps them distinct.
#borrow(p)
extern "C" fn cftype_as_iosurface(p : CFType) -> IOSurface = "objc2_assume_object"

///|
#borrow(p)
pub extern "C" fn iosurface_as_cftype(p : IOSurface) -> CFType = "objc2_assume_object"

///|
/// Width and height of one IOSurface plane.
pub fn iosurface_plane_size(buffer : CFType, plane : Int64) -> (Int64, Int64) {
  let surf = cftype_as_iosurface(buffer)
  let index = plane.reinterpret_as_uint64()
  (
    io_surface_get_width_of_plane(surf, index).reinterpret_as_int64(),
    io_surface_get_height_of_plane(surf, index).reinterpret_as_int64(),
  )
}

///|
/// Immortal `kIOSurfaceWidth`. Do not `CFRelease`.
pub extern "C" fn k_iosurface_width() -> CFType = "objc2_k_iosurface_width"

///|
/// Immortal `kIOSurfaceHeight`. Do not `CFRelease`.
pub extern "C" fn k_iosurface_height() -> CFType = "objc2_k_iosurface_height"

///|
/// Immortal `kIOSurfaceBytesPerElement`. Do not `CFRelease`.
pub extern "C" fn k_iosurface_bytes_per_element() -> CFType = "objc2_k_iosurface_bytes_per_element"

///|
/// Immortal `kIOSurfacePixelFormat`. Do not `CFRelease`.
pub extern "C" fn k_iosurface_pixel_format() -> CFType = "objc2_k_iosurface_pixel_format"
