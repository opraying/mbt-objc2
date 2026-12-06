///|
/// - **Overlay**: builder-values
///
/// Runtime `Object` so generated stubs typecheck in this package.
///
/// Handwritten vs objc2 `src/*.rs`:
/// - Cover: `device.rs` copy_all_devices, `resource.rs` option shifts/masks.
///   `MTLOrigin` / `MTLSize` / `MTLRegion` are the runtime named structs
///   (`values.mbt`).
/// - Skip: slice traits, capture protocol casts, MTLPackedFloat3 union,
///   MTLResourceID encode, rasterization_rate, private, texture swizzle
///   (generated types not emitted yet).
pub using @Objc2Runtime {type Object, type NullableObject, type Class, type Sel}

///|
pub using @CoreFoundation {type CFType}

///|
pub using @Foundation {type NSArray, type NSObject}

///|
/// `MTLCopyAllDevices`, typed (objc2 `device.rs`). `None` where the call
/// is unavailable: below the iOS 18 / tvOS 18 / visionOS 2 it needs (use
/// `mtl_create_system_default_device()` there).
pub fn copy_all_devices() -> @Foundation.NSArrayOf[MTLDevice]? {
  Some(mtl_copy_all_devices()) catch {
    _ => None
  }
}

///|
pub const MTL_RESOURCE_CPU_CACHE_MODE_SHIFT : Int64 = 0

///|
pub const MTL_RESOURCE_CPU_CACHE_MODE_MASK : UInt64 = 15UL

///|
pub const MTL_RESOURCE_STORAGE_MODE_SHIFT : Int64 = 4

///|
pub const MTL_RESOURCE_STORAGE_MODE_MASK : UInt64 = 240UL

///|
pub const MTL_RESOURCE_HAZARD_TRACKING_MODE_SHIFT : Int64 = 8

///|
pub const MTL_RESOURCE_HAZARD_TRACKING_MODE_MASK : UInt64 = 768UL

///|
/// `MTLResourceCPUCacheModeDefaultCache` (`0 << MTLResourceCPUCacheModeShift`).
pub const MTL_RESOURCE_CPU_CACHE_MODE_DEFAULT_CACHE : UInt64 = 0UL

///|
/// `MTLResourceCPUCacheModeWriteCombined` (`1 << MTLResourceCPUCacheModeShift`).
pub const MTL_RESOURCE_CPU_CACHE_MODE_WRITE_COMBINED : UInt64 = 1UL

///|
/// `MTLResourceStorageModeShared` (`0 << MTLResourceStorageModeShift`).
pub const MTL_RESOURCE_STORAGE_MODE_SHARED : UInt64 = 0UL

///|
/// `MTLResourceStorageModeManaged` (`1 << MTLResourceStorageModeShift`).
pub const MTL_RESOURCE_STORAGE_MODE_MANAGED : UInt64 = 16UL

///|
/// `MTLResourceStorageModePrivate` (`2 << MTLResourceStorageModeShift`).
pub const MTL_RESOURCE_STORAGE_MODE_PRIVATE : UInt64 = 32UL

///|
/// `MTLResourceStorageModeMemoryless` (`3 << MTLResourceStorageModeShift`).
pub const MTL_RESOURCE_STORAGE_MODE_MEMORYLESS : UInt64 = 48UL

///|
/// `MTLResourceHazardTrackingModeDefault` (`0 << MTLResourceHazardTrackingModeShift`).
pub const MTL_RESOURCE_HAZARD_TRACKING_MODE_DEFAULT : UInt64 = 0UL

///|
/// `MTLResourceHazardTrackingModeUntracked` (`1 << MTLResourceHazardTrackingModeShift`).
pub const MTL_RESOURCE_HAZARD_TRACKING_MODE_UNTRACKED : UInt64 = 256UL

///|
/// `MTLResourceHazardTrackingModeTracked` (`2 << MTLResourceHazardTrackingModeShift`).
pub const MTL_RESOURCE_HAZARD_TRACKING_MODE_TRACKED : UInt64 = 512UL

///|
/// `MTLResourceID` (objc2 `types.rs`).
pub struct MTLResourceID {
  raw : Int64
}

///|
pub fn MTLResourceID::from_raw(raw : Int64) -> MTLResourceID {
  { raw, }
}

///|
pub fn MTLResourceID::to_raw(self : MTLResourceID) -> Int64 {
  self.raw
}

///|
/// `MTLPixelFormatInvalid`.
pub const MTL_PIXEL_FORMAT_INVALID : UInt64 = 0UL

///|
/// `MTLPixelFormatRGBA8Unorm`.
pub const MTL_PIXEL_FORMAT_RGBA8_UNORM : UInt64 = 70UL

///|
/// `MTLPixelFormatRGBA8Unorm_sRGB`.
pub const MTL_PIXEL_FORMAT_RGBA8_UNORM_SRGB : UInt64 = 71UL

///|
/// `MTLPixelFormatBGRA8Unorm`.
pub const MTL_PIXEL_FORMAT_BGRA8_UNORM : UInt64 = 80UL

///|
/// `MTLPixelFormatBGRA8Unorm_sRGB`.
pub const MTL_PIXEL_FORMAT_BGRA8_UNORM_SRGB : UInt64 = 81UL

///|
/// `MTLCreateSystemDefaultDevice` via generated stub.
/// NS_RETURNS_RETAINED: +1 wrap. Nil → None.
/// macOS check: result is non-nil on Macs with Metal.
#deprecated("Use mtl_create_system_default_device() returning MTLDevice? instead.")
pub fn mtl_system_default_device() -> Object? {
  match mtl_create_system_default_device() {
    None => None
    Some(d) => Some(d.as_object())
  }
}

///|
/// `-[MTLDevice name]`.
#deprecated("Use MTLDevice::name() instead.")
pub fn mtl_device_name(device : Object) -> Object {
  @Foundation.NSString::of(MTLDevice::from_object(device).name()).as_object()
}

///|
/// `-[MTLDevice newCommandQueue]`. Family New (+1). Nil → None.
#deprecated("Use MTLDevice::new_command_queue() instead.")
pub fn mtl_device_new_command_queue(device : Object) -> Object? {
  match MTLDevice::from_object(device).new_command_queue() {
    None => None
    Some(q) => Some(q.as_object())
  }
}

///|
/// Borrow the CPU-accessible interior pointer `(ptr, len)` of a shared/managed
/// `MTLBuffer` safely across `f`. Keeps `self` alive via
/// `defer @Objc2Runtime.keep_alive(self)` so Perceus cannot release the buffer
/// while `f` reads or writes `ptr`. Propagates any error raised by `f` (`raise?`).
pub fn[R] MTLBuffer::with_contents_raw(
  self : MTLBuffer,
  f : (@Objc2Runtime.Ptr, Int32) -> R raise?,
) -> R raise? {
  let len = self.length().to_int()
  let ptr = self.contents()
  defer @Objc2Runtime.keep_alive(self)
  f(ptr, len)
}

///|
/// Copy a `BytesView` slice directly into a CPU-accessible `MTLBuffer` at `offset`
/// with zero intermediate `Bytes` allocation. Bounds-checked and Perceus-safe.
pub fn MTLBuffer::write_bytes(
  self : MTLBuffer,
  bytes : BytesView,
  offset~ : Int32 = 0,
) -> Unit {
  let total = self.length()
  let n = bytes.length()
  if offset < 0 || offset.to_uint64() + n.to_uint64() > total {
    abort(
      "MTLBuffer::write_bytes: slice [\{offset}..\{offset + n}] out of bounds (len=\{total})",
    )
  }
  if n == 0 {
    return
  }
  self.with_contents_raw(fn(ptr, _) {
    @Objc2Runtime.ptr_write_bytes_view(
      @Objc2Runtime.ptr_offset(ptr, offset.to_int64()),
      bytes,
    )
  })
}

///|
/// Read `len` bytes starting at `offset` out of a CPU-accessible `MTLBuffer`.
/// Bounds-checked and Perceus-safe.
pub fn MTLBuffer::read_bytes(
  self : MTLBuffer,
  len : Int32,
  offset~ : Int32 = 0,
) -> Bytes {
  let total = self.length()
  if offset < 0 || len < 0 || offset.to_uint64() + len.to_uint64() > total {
    abort(
      "MTLBuffer::read_bytes: slice [\{offset}..\{offset + len}] out of bounds (len=\{total})",
    )
  }
  if len == 0 {
    return b""
  }
  self.with_contents_raw(fn(ptr, _) {
    @Objc2Runtime.ptr_read_bytes(
      @Objc2Runtime.ptr_offset(ptr, offset.to_int64()),
      len,
    )
  })
}

///|
/// Create a zero-copy 2D `MTLTexture` backed directly by `surface` (or one of
/// its planes on multi-plane surfaces such as NV12) via
/// `-[MTLDevice newTextureWithDescriptor:iosurface:plane:]`.
///
/// Validates that `surface` is non-null, `plane` is in bounds (`0` for
/// single-plane surfaces where `surface.plane_count() == 0`, or
/// `0 ..< surface.plane_count()` for planar surfaces), and the resolved plane
/// dimensions are positive.
///
/// - `pixel_format`: Metal pixel format for the texture. When omitted, inferred
///   for common surface formats (`'BGRA'` -> `BGRA8Unorm`, `'RGBA'` ->
///   `RGBA8Unorm`, NV12 `'420v'`/`'420f'` plane 0 -> `R8Unorm`, plane 1 ->
///   `RG8Unorm`); returns `None` if unrecognized.
/// - `usage`: Texture usage bitflags (defaults to `MTLTextureUsage::shader_read()`).
/// - `storage_mode`: Storage mode (defaults to `MTLStorageMode::shared()` on
///   unified-memory GPUs such as Apple Silicon, or `MTLStorageMode::managed()`
///   on discrete GPUs).
/// - `plane`: Zero-based plane index (defaults to `0`).
pub fn MTLDevice::new_texture_from_iosurface(
  self : MTLDevice,
  surface : @IOSurface.IOSurface,
  pixel_format? : MTLPixelFormat,
  usage~ : @Objc2Runtime.Bitflags[MTLTextureUsage] = MTLTextureUsage::shader_read(),
  storage_mode? : MTLStorageMode,
  plane~ : Int32 = 0,
) -> MTLTexture? {
  if @Objc2Runtime.ptr_is_null(surface.as_ptr()) || plane < 0 {
    return None
  }
  let planes = surface.plane_count()
  let (w, h) = if planes > 0UL {
    let idx = plane.to_uint64()
    if idx >= planes {
      return None
    }
    (surface.width_of_plane(idx), surface.height_of_plane(idx))
  } else {
    if plane != 0 {
      return None
    }
    (surface.width(), surface.height())
  }
  if w == 0UL || h == 0UL {
    return None
  }
  let fmt = match pixel_format {
    Some(f) => f
    None => {
      let fourcc = surface.pixel_format()
      if fourcc == @IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA && plane == 0 {
        MTLPixelFormat::bgra8_unorm()
      } else if fourcc == @IOSurface.IO_SURFACE_PIXEL_FORMAT_RGBA && plane == 0 {
        MTLPixelFormat::rgba8_unorm()
      } else if fourcc == 0x34323076U || fourcc == 0x34323066U {
        // Bi-planar NV12 ('420v' video range / '420f' full range).
        if plane == 0 {
          MTLPixelFormat::r8_unorm()
        } else if plane == 1 {
          MTLPixelFormat::rg8_unorm()
        } else {
          return None
        }
      } else {
        return None
      }
    }
  }
  if fmt.0 == MTL_PIXEL_FORMAT_INVALID {
    return None
  }
  let desc = MTLTextureDescriptor::texture2_d_descriptor_with_pixel_format(
    fmt,
    width=w,
    height=h,
    mipmapped=false,
  )
  desc.set_usage(usage)
  let mode = match storage_mode {
    Some(m) => m
    None =>
      if self.has_unified_memory() ||
        !(@Objc2Runtime.target_os() is @Objc2Runtime.MacOS) {
        MTLStorageMode::shared()
      } else {
        MTLStorageMode::managed()
      }
  }
  desc.set_storage_mode(mode)
  self.new_texture_with_descriptor_iosurface(
    desc,
    surface,
    plane=plane.to_uint64(),
  )
}
