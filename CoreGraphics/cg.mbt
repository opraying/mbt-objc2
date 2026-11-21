///|
/// Handwritten CoreGraphics entry points (objc2 `error.rs`, `image.rs`,
/// `lib.rs` window levels). Geometry lives in CoreFoundation.
/// Skip: `thread_safety.rs` Send/Sync, `pdf_context.rs` opaque types.

///|
pub const CG_ERROR_SUCCESS : Int = 0

///|
pub const CG_ERROR_FAILURE : Int = 1000

///|
pub const CG_ERROR_ILLEGAL_ARGUMENT : Int = 1001

///|
pub const CG_ERROR_INVALID_CONNECTION : Int = 1002

///|
pub const CG_ERROR_INVALID_CONTEXT : Int = 1003

///|
pub const CG_ERROR_CANNOT_COMPLETE : Int = 1004

///|
pub const CG_ERROR_NOT_IMPLEMENTED : Int = 1006

///|
pub const CG_ERROR_RANGE_CHECK : Int = 1007

///|
pub const CG_ERROR_TYPE_CHECK : Int = 1008

///|
pub const CG_ERROR_INVALID_OPERATION : Int = 1010

///|
pub const CG_ERROR_NONE_AVAILABLE : Int = 1011

///|
/// `kCGImageAlphaNoneSkipFirst`.
pub const CG_IMAGE_ALPHA_NONE_SKIP_FIRST : UInt = 6U

///|
/// `kCGImageByteOrder32Little` / `kCGBitmapByteOrder32Little`.
pub const CG_BITMAP_BYTE_ORDER_32_LITTLE : UInt = 8192U

///|
/// `kCGBitmapByteOrder32Host` on little-endian (all current Macs).
pub const CG_BITMAP_BYTE_ORDER_32_HOST : UInt = 8192U

///|
/// `kCGBitmapFloatComponents`.
pub const CG_BITMAP_FLOAT_COMPONENTS : UInt = 256U

///|
/// `CGBitmapInfoMake` analogue: OR of the four CGImage* fields.
pub fn cg_bitmap_info_new(alpha : UInt, component : UInt, byte_order : UInt, pixel_format : UInt) -> UInt {
  alpha | component | byte_order | pixel_format
}

///|
pub const CG_NUM_RESERVED_WINDOW_LEVELS : Int = 16

///|
pub const CG_NUM_RESERVED_BASE_WINDOW_LEVELS : Int = 5

///|
/// `kCGImageAlphaPremultipliedLast` (RGBA8).
pub const CG_IMAGE_ALPHA_PREMULTIPLIED_LAST : UInt = 1U

///|
/// GC-managed `CFRetained[CGColorSpace]` (`CGColorSpaceCreateDeviceRGB`).
pub fn cg_color_space_device_rgb() -> @Objc2Runtime.CFRetained[CGColorSpace]? {
  @Objc2Runtime.CFRetained::adopt(cg_color_space_create_device_rgb())
}

///|
/// GC-managed `CFRetained[CGColor]` (`CGColorCreateGenericRGB`).
pub fn cg_color_generic_rgb(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> @Objc2Runtime.CFRetained[CGColor]? {
  @Objc2Runtime.CFRetained::adopt(
    cg_color_create_generic_rgb(red, green, blue, alpha),
  )
}

///|
/// GC-managed `CFRetained[CGColor]` (`CGColorCreateSRGB`).
pub fn cg_color_srgb(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> @Objc2Runtime.CFRetained[CGColor]? {
  @Objc2Runtime.CFRetained::adopt(cg_color_create_srgb(red, green, blue, alpha))
}

///|
/// GC-managed `CFRetained[CGMutablePath]` (`CGPathCreateMutable`).
pub fn cg_path_mutable() -> @Objc2Runtime.CFRetained[CGMutablePath]? {
  @Objc2Runtime.CFRetained::adopt(cg_path_create_mutable())
}

///|
/// GC-managed `CFRetained[CGPath]` (`CGPathCreateWithRect`, `transform`
/// NULL).
pub fn cg_path_with_rect(rect : CGRect) -> @Objc2Runtime.CFRetained[CGPath]? {
  @Objc2Runtime.CFRetained::adopt(cg_path_create_with_rect(rect, None))
}

///|
/// Offscreen 8-bpc RGBA premultiplied `CGBitmapContext` managed by MoonBit GC.
pub fn cg_bitmap_context_rgba8(
  width : Int,
  height : Int,
) -> @Objc2Runtime.CFRetained[CGContext]? {
  let space = match cg_color_space_device_rgb() {
    Some(s) => s
    None => return None
  }
  let info : @Objc2Runtime.Bitflags[CGBitmapInfo] = @Objc2Runtime.Bitflags::new(
    (
      CG_IMAGE_ALPHA_PREMULTIPLIED_LAST | CG_BITMAP_BYTE_ORDER_32_HOST
    ).to_int64(),
  )
  @Objc2Runtime.CFRetained::adopt(
    cg_bitmap_context_create(
      b"", // NULL data: CoreGraphics allocates the bitmap
      width.to_uint64(),
      height.to_uint64(),
      8UL,
      (width * 4).to_uint64(),
      Some(space.raw()),
      info,
    ),
  )
}

///|
/// Snapshot a `CGBitmapContext` into a GC-managed `CFRetained[CGImage]`.
pub fn cg_bitmap_to_image(
  ctx : CGContext,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  @Objc2Runtime.CFRetained::adopt(cg_bitmap_context_create_image(Some(ctx)))
}

