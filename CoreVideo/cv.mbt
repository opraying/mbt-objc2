///|
/// CoreVideo allowlist v1 plus hand-written helpers. Out-params stay on
/// the C stack. `CFType` is shared from `opraying/objc2/CoreFoundation`.
/// objc2 `error.rs` is a `Result` wrapper; we keep the C `CVReturn` codes.
pub const CV_RETURN_SUCCESS : Int32 = 0

///|
pub const CV_RETURN_ERROR : Int32 = -6660

///|
pub const CV_RETURN_INVALID_ARGUMENT : Int32 = -6661

///|
pub const CV_RETURN_ALLOCATION_FAILED : Int32 = -6662

///|
pub const CV_RETURN_UNSUPPORTED : Int32 = -6663

///|
pub const CV_RETURN_INVALID_PIXEL_FORMAT : Int32 = -6680

///|
pub const CV_RETURN_INVALID_SIZE : Int32 = -6681

///|
pub fn cv_return_is_success(code : Int32) -> Bool {
  code == CV_RETURN_SUCCESS
}

///|
pub using @Objc2Runtime {type Object, type NullableObject, type Class, type Sel}

///|
pub using @CoreFoundation {type CFType}

///|
pub extern "C" fn objc2_cv_default_metal_device() -> NullableObject = "objc2_cv_default_metal_device"

///|
/// System default Metal device (`MTLCreateSystemDefaultDevice`), or `None` on
/// platforms without Metal (watchOS). Keeps `CoreVideo` linkable on watchOS.
pub fn cv_default_metal_device() -> @Metal.MTLDevice? {
  @Objc2Runtime.adopt_object(objc2_cv_default_metal_device()).map(fn(o) {
    @Objc2Runtime.ObjCObject::from_object(o)
  })
}

///|
#borrow(device)
pub extern "C" fn objc2_cv_cache_create(device : Object) -> CFType = "objc2_cv_cache_create"

///|
pub extern "C" fn objc2_cv_pixel_buffer_create(
  width : Int64,
  height : Int64,
) -> CFType = "objc2_cv_pixel_buffer_create"

///|
#borrow(cache, image)
pub extern "C" fn objc2_cv_texture_from_image(
  cache : CFType,
  image : CFType,
  pixelFormat : Int64,
  width : Int64,
  height : Int64,
) -> CFType = "objc2_cv_texture_from_image"

///|
#borrow(cvTex)
pub extern "C" fn objc2_cv_metal_texture_get_texture(
  cvTex : CFType,
) -> NullableObject = "objc2_cv_metal_texture_get_texture"

///|
#borrow(p)
pub extern "C" fn cftype_as_cvpixelbuffer(p : CFType) -> CVPixelBuffer = "objc2_assume_object"

///|
#borrow(pb)
pub extern "C" fn objc2_cv_pixel_buffer_get_iosurface(pb : CFType) -> CFType = "objc2_cv_pixel_buffer_get_iosurface"

///|
/// GC-managed `CVMetalTextureCache` (`CVMetalTextureCacheCreate`, default
/// allocator / no attributes); `None` on failure.
pub fn cv_cache_from_device(
  device : Object,
) -> @Objc2Runtime.CFRetained[CFType]? {
  @Objc2Runtime.CFRetained::adopt(objc2_cv_cache_create(device))
}

///|
/// GC-managed 32BGRA `CVPixelBuffer` (`CVPixelBufferCreate`, default
/// allocator, no attributes); `None` on failure. Named apart from the
/// generated 5-arg `cv_pixel_buffer_create`.
pub fn cv_pixel_buffer_32bgra(
  width : Int64,
  height : Int64,
) -> @Objc2Runtime.CFRetained[CFType]? {
  @Objc2Runtime.CFRetained::adopt(objc2_cv_pixel_buffer_create(width, height))
}

///|
/// GC-managed `CVMetalTexture` (`CVMetalTextureCacheCreateTextureFromImage`
/// at plane 0); `None` on failure.
pub fn cv_texture_from_image(
  cache : CFType,
  image : CFType,
  pixel_format : UInt64,
  width : Int64,
  height : Int64,
) -> @Objc2Runtime.CFRetained[CFType]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_cv_texture_from_image(
      cache,
      image,
      pixel_format.reinterpret_as_int64(),
      width,
      height,
    ),
  )
}

///|
/// Cocoa `id<MTLTexture>` from `CVMetalTextureGetTexture`. +0 then retain.
/// Nil → `None`.
pub fn cv_metal_texture(cvTex : CFType) -> Object? {
  @Objc2Runtime.adopt_object(objc2_cv_metal_texture_get_texture(cvTex))
}

///|
/// +0 `IOSurfaceRef` from `CVPixelBufferGetIOSurface`. May be `None`.
pub fn cv_pixel_buffer_iosurface(pb : CFType) -> CFType? {
  @CoreFoundation.adopt_cftype(objc2_cv_pixel_buffer_get_iosurface(pb))
}

///|
#borrow(buffer)
pub extern "C" fn objc2_cv_iosurface_width_of_plane(
  buffer : CFType,
  planeIndex : Int64,
) -> Int64 = "objc2_cv_iosurface_width_of_plane"

///|
#borrow(buffer)
pub extern "C" fn objc2_cv_iosurface_height_of_plane(
  buffer : CFType,
  planeIndex : Int64,
) -> Int64 = "objc2_cv_iosurface_height_of_plane"

///|
/// Width/height of one IOSurface plane. `buffer` is this package's CFType
/// (e.g. from `cv_pixel_buffer_iosurface`).
pub fn cv_iosurface_plane_size(
  buffer : CFType,
  plane : Int64,
) -> (Int64, Int64) {
  (
    objc2_cv_iosurface_width_of_plane(buffer, plane),
    objc2_cv_iosurface_height_of_plane(buffer, plane),
  )
}

///|
#borrow(waker)
extern "C" fn objc2_cv_display_link_bind_waker(
  link : CVDisplayLink,
  waker : @Objc2Runtime.MainLoopWaker,
) -> Int32 = "objc2_cv_display_link_bind_waker"

///|
/// Bind `link` to signal `waker` directly from CoreVideo's VSync thread without
/// acquiring the MoonBit GIL or touching MoonBit RC (safe on real-time threads
/// and under `OBJC2_ABORT_ON_RT_GIL=1`). Returns `CV_RETURN_SUCCESS` (`0`) on
/// macOS or `CV_RETURN_UNSUPPORTED` on platforms without `CVDisplayLink`.
pub fn cv_display_link_bind_waker(
  link : CVDisplayLink,
  waker : @Objc2Runtime.MainLoopWaker,
) -> Int32 {
  objc2_cv_display_link_bind_waker(link, waker)
}
