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
pub fn mtl_system_default_device() -> Object? {
  match mtl_create_system_default_device() {
    None => None
    Some(d) => Some(d.as_object())
  }
}

///|
/// `-[MTLDevice name]`.
pub fn mtl_device_name(device : Object) -> Object {
  @Foundation.NSString::of(MTLDevice::from_object(device).name()).as_object()
}

///|
/// `-[MTLDevice newCommandQueue]`. Family New (+1). Nil → None.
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
