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
