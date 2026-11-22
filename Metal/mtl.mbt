///|
/// Runtime `Object` so generated stubs typecheck in this package.
///
/// Handwritten vs objc2 `src/*.rs`:
/// - Cover: `device.rs` copy_all_devices, `resource.rs` option shifts/masks.
///   `MTLOrigin` / `MTLSize` / `MTLRegion` are the runtime named structs
///   (`values.mbt`).
/// - Skip: slice traits, capture protocol casts, MTLPackedFloat3 union,
///   MTLResourceID encode, rasterization_rate, private, texture swizzle
///   (generated types not emitted yet).
pub using @Objc2Runtime { type Object, type NullableObject, type Class, type Sel }
pub using @CoreFoundation { type CFType }
pub using @Foundation { type NSArray, type NSObject }

///|
/// `MTLCopyAllDevices`, typed (objc2 `device.rs`). `None` where the call
/// is unavailable: below the iOS 18 / tvOS 18 / visionOS 2 it needs (use
/// `mtl_create_system_default_device()` there).
pub fn copy_all_devices() -> @Foundation.NSArrayOf[MTLDevice]? {
  mtl_copy_all_devices() catch {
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
/// `-[MTLDevice name]`. Nil → None.
pub fn mtl_device_name(device : Object) -> Object? {
  match MTLDevice::from_object(device).name() {
    None => None
    Some(s) => Some(s.as_object())
  }
}

///|
/// `-[MTLDevice newCommandQueue]`. Family New (+1). Nil → None.
pub fn mtl_device_new_command_queue(device : Object) -> Object? {
  match MTLDevice::from_object(device).new_command_queue() {
    None => None
    Some(q) => Some(q.as_object())
  }
}