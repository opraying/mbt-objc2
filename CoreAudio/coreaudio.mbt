///|
/// - **Overlay**: c-procedural
///
/// Safe typed CoreAudio HAL property accessors, device enumeration, default
/// device switching, and property-change subscriptions on macOS.

///|
/// `kAudioObjectSystemObject` (`AudioHardwareBase.h`). The SDK spells it
/// as an untyped enum, so the generated constant is skipped in
/// `translation-config.toml`; upstream `src/lib.rs` defines it by hand as an
/// `AudioObjectID`. `UInt` matches the `UInt32` object-ID arguments.
pub let kAudioObjectSystemObject : UInt32 = 1U

///|
/// `kAudioObjectSystemObject`.
pub const K_AUDIO_OBJECT_SYSTEM_OBJECT : UInt32 = 1U

///|
/// `kAudioHardwarePropertyDefaultOutputDevice` (`'dOut'`).
pub const K_AUDIO_HARDWARE_PROPERTY_DEFAULT_OUTPUT_DEVICE : UInt32 = 1682929012U

///|
/// `kAudioHardwarePropertyDefaultInputDevice` (`'dIn '`).
pub const K_AUDIO_HARDWARE_PROPERTY_DEFAULT_INPUT_DEVICE : UInt32 = 1682533920U

///|
/// `kAudioHardwarePropertyDevices` (`'dev#'`).
pub const K_AUDIO_HARDWARE_PROPERTY_DEVICES : UInt32 = 1684370979U

///|
/// CoreAudio `AudioObjectPropertyAddress`.
#derive(Eq, Debug, Default)
pub(all) struct AudioObjectPropertyAddress {
  selector : UInt32
  scope : UInt32
  element : UInt32
}

///|
pub fn AudioObjectPropertyAddress::new(
  selector : UInt32,
  scope~ : UInt32 = 1735159650U,
  element~ : UInt32 = 0U,
) -> AudioObjectPropertyAddress {
  { selector, scope, element, }
}

///|
pub extend AudioObjectPropertyAddress with Eq::{equal, not_equal}

///|
pub extend AudioObjectPropertyAddress with Default::{default}

///|
pub extend AudioObjectPropertyAddress with @debug.Debug::{to_repr}

///|
pub impl Show for AudioObjectPropertyAddress with fn output(self, logger) {
  logger.write_string("AudioObjectPropertyAddress { ")
  logger.write_string("selector: ")
  logger.write_string(self.selector.to_string())
  logger.write_string(", scope: ")
  logger.write_string(self.scope.to_string())
  logger.write_string(", element: ")
  logger.write_string(self.element.to_string())
  logger.write_string(" }")
}

///|
pub extend AudioObjectPropertyAddress with Show::{output, to_string}

///|
priv type AudioListenerHandle

///|
priv struct AudioListenerBox {
  handler : (Array[AudioObjectPropertyAddress]) -> Unit
}

///|
#borrow(h)
extern "C" fn objc2_ca_listener_is_null(h : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(h)
extern "C" fn objc2_assume_ca_listener(
  h : NullableObject,
) -> AudioListenerHandle = "objc2_assume_object"

///|
#borrow(box)
extern "C" fn objc2_ca_add_property_listener(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
  on_main : Int32,
  box : AudioListenerBox,
  invoke : FuncRef[(AudioListenerBox, @Objc2Runtime.Ptr, Int32) -> Unit],
) -> NullableObject = "objc2_ca_add_property_listener"

///|
#borrow(handle)
extern "C" fn objc2_ca_remove_property_listener(
  handle : AudioListenerHandle,
) -> Unit = "objc2_ca_remove_property_listener"

///|
#borrow(out_val)
extern "C" fn objc2_ca_get_property_u32(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
  out_val : FixedArray[UInt32],
) -> Int32 = "objc2_ca_get_property_u32"

///|
extern "C" fn objc2_ca_set_property_u32(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
  val : UInt32,
) -> Int32 = "objc2_ca_set_property_u32"

///|
extern "C" fn objc2_ca_set_property_u32_async(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
  val : UInt32,
) -> Unit = "objc2_ca_set_property_u32_async"

///|
extern "C" fn objc2_ca_get_property_u32_array(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
) -> FixedArray[UInt32] = "objc2_ca_get_property_u32_array"

///|
#borrow(out_ok)
extern "C" fn objc2_ca_get_property_string(
  object_id : UInt32,
  selector : UInt32,
  scope : UInt32,
  element : UInt32,
  out_ok : FixedArray[Int32],
) -> String = "objc2_ca_get_property_string"

///|
extern "C" fn objc2_ca_get_stream_channel_count(
  device_id : UInt32,
  scope : UInt32,
) -> Int32 = "objc2_ca_get_stream_channel_count"

///|
/// Register a HAL property listener (`AudioObjectAddPropertyListener`) on macOS
/// and return an idempotent `@Objc2Runtime.Subscription` whose `cancel()`
/// calls `AudioObjectRemovePropertyListener` and frees the closure box.
/// When `on_main` is `true`, callbacks are dispatched asynchronously to
/// `dispatch_get_main_queue()`; this requires a running main queue
/// (`NSApplication.run`, `dispatch_main`, or `CFRunLoopRun`), and pending
/// callbacks keep the listener alive until drained.
/// Returns an inactive subscription on non-macOS platforms or if registration fails.
pub fn on_audio_property_changed(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
  handler : (Array[AudioObjectPropertyAddress]) -> Unit,
  on_main~ : Bool = false,
) -> @Objc2Runtime.Subscription {
  let box : AudioListenerBox = { handler, }
  let raw = objc2_ca_add_property_listener(
    object_id,
    address.selector,
    address.scope,
    address.element,
    if on_main {
      1
    } else {
      0
    },
    box,
    fn(b, addrs_ptr, count) {
      let arr : Array[AudioObjectPropertyAddress] = []
      if !addrs_ptr.is_null() && count > 0 {
        for i in 0..<count {
          let base = (i * 12).to_int64()
          arr.push({
            selector: addrs_ptr.read_u32(offset=base),
            scope: addrs_ptr.read_u32(offset=base + 4L),
            element: addrs_ptr.read_u32(offset=base + 8L),
          })
        }
      }
      (b.handler)(arr)
    },
  )
  if objc2_ca_listener_is_null(raw) {
    let sub = @Objc2Runtime.Subscription::new(fn() { () })
    sub.cancel()
    return sub
  }
  let handle = objc2_assume_ca_listener(raw)
  @Objc2Runtime.Subscription::new(fn() {
    objc2_ca_remove_property_listener(handle)
  })
}

///|
/// Read a `UInt32` CoreAudio HAL property (`AudioObjectGetPropertyData`) safely
/// without mutable-`Bytes` hazards. Returns `None` on non-macOS or if CoreAudio
/// reports an error.
pub fn audio_get_property_u32(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
) -> UInt32? {
  let out : FixedArray[UInt32] = [0U]
  let st = objc2_ca_get_property_u32(
    object_id,
    address.selector,
    address.scope,
    address.element,
    out,
  )
  if st == 0 {
    Some(out[0])
  } else {
    None
  }
}

///|
/// Write a `UInt32` CoreAudio HAL property (`AudioObjectSetPropertyData`),
/// returning the raw `OSStatus` (`0` = `noErr`).
pub fn audio_set_property_u32(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
  value : UInt32,
) -> Int32 {
  objc2_ca_set_property_u32(
    object_id,
    address.selector,
    address.scope,
    address.element,
    value,
  )
}

///|
/// Enqueue a coalesced background `UInt32` CoreAudio HAL property write
/// (`AudioObjectSetPropertyData`) on a dedicated serial GCD queue so slow USB
/// hardware control transfers never block the main UI thread. Repeated writes
/// to the same `(object_id, address)` coalesce in place to the latest value.
pub fn audio_set_property_u32_async(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
  value : UInt32,
) -> Unit {
  objc2_ca_set_property_u32_async(
    object_id,
    address.selector,
    address.scope,
    address.element,
    value,
  )
}

///|
/// Read a `UInt32[]` CoreAudio HAL property (such as
/// `kAudioHardwarePropertyDevices`). Returns an empty array on error or
/// non-macOS platforms.
pub fn audio_get_property_u32_array(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
) -> Array[UInt32] {
  let raw = objc2_ca_get_property_u32_array(
    object_id,
    address.selector,
    address.scope,
    address.element,
  )
  Array::from_iter(raw.iter())
}

///|
/// Read a `CFStringRef`-typed CoreAudio HAL property (such as
/// `kAudioObjectPropertyName` or `kAudioDevicePropertyDeviceUID`), converting
/// UTF-16 directly into a MoonBit `String` and releasing the `+1` `CFStringRef`.
pub fn audio_get_property_string(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
) -> String? {
  let ok : FixedArray[Int32] = [0]
  let s = objc2_ca_get_property_string(
    object_id,
    address.selector,
    address.scope,
    address.element,
    ok,
  )
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

///|
/// List all CoreAudio `AudioDeviceID`s currently known to the HAL.
pub fn audio_device_ids() -> Array[UInt32] {
  audio_get_property_u32_array(
    K_AUDIO_OBJECT_SYSTEM_OBJECT,
    AudioObjectPropertyAddress::new(K_AUDIO_HARDWARE_PROPERTY_DEVICES),
  )
}

///|
/// Return the system default input `AudioDeviceID`, or `None` if unavailable.
pub fn audio_default_input_device() -> UInt32? {
  match
    audio_get_property_u32(
      K_AUDIO_OBJECT_SYSTEM_OBJECT,
      AudioObjectPropertyAddress::new(
        K_AUDIO_HARDWARE_PROPERTY_DEFAULT_INPUT_DEVICE,
      ),
    ) {
    Some(id) if id != 0U => Some(id)
    _ => None
  }
}

///|
/// Return the system default output `AudioDeviceID`, or `None` if unavailable.
pub fn audio_default_output_device() -> UInt32? {
  match
    audio_get_property_u32(
      K_AUDIO_OBJECT_SYSTEM_OBJECT,
      AudioObjectPropertyAddress::new(
        K_AUDIO_HARDWARE_PROPERTY_DEFAULT_OUTPUT_DEVICE,
      ),
    ) {
    Some(id) if id != 0U => Some(id)
    _ => None
  }
}

///|
/// Set the system default input `AudioDeviceID`. Returns `true` on `noErr`.
pub fn audio_set_default_input_device(device_id : UInt32) -> Bool {
  audio_set_property_u32(
    K_AUDIO_OBJECT_SYSTEM_OBJECT,
    AudioObjectPropertyAddress::new(
      K_AUDIO_HARDWARE_PROPERTY_DEFAULT_INPUT_DEVICE,
    ),
    device_id,
  ) ==
  0
}

///|
/// Set the system default output `AudioDeviceID`. Returns `true` on `noErr`.
pub fn audio_set_default_output_device(device_id : UInt32) -> Bool {
  audio_set_property_u32(
    K_AUDIO_OBJECT_SYSTEM_OBJECT,
    AudioObjectPropertyAddress::new(
      K_AUDIO_HARDWARE_PROPERTY_DEFAULT_OUTPUT_DEVICE,
    ),
    device_id,
  ) ==
  0
}

///|
/// Read a device's display name (`kAudioObjectPropertyName`).
pub fn audio_device_name(device_id : UInt32) -> String? {
  audio_get_property_string(
    device_id,
    AudioObjectPropertyAddress::new(kAudioObjectPropertyName),
  )
}

///|
/// Read a device's persistent unique identifier (`kAudioDevicePropertyDeviceUID`).
pub fn audio_device_uid(device_id : UInt32) -> String? {
  audio_get_property_string(
    device_id,
    AudioObjectPropertyAddress::new(kAudioDevicePropertyDeviceUID),
  )
}

///|
/// Read a device's transport type FourCC (`kAudioDevicePropertyTransportType`).
pub fn audio_device_transport_type(device_id : UInt32) -> UInt32? {
  audio_get_property_u32(
    device_id,
    AudioObjectPropertyAddress::new(kAudioDevicePropertyTransportType),
  )
}

///|
/// Return the total input (`input = true`) or output (`input = false`) stream
/// channel count for `device_id` via `kAudioDevicePropertyStreamConfiguration`.
pub fn audio_device_channel_count(device_id : UInt32, input~ : Bool) -> Int32 {
  let scope = if input {
    kAudioObjectPropertyScopeInput
  } else {
    kAudioObjectPropertyScopeOutput
  }
  objc2_ca_get_stream_channel_count(device_id, scope)
}

///|
/// Whether `device_id` can be selected as the system default input
/// (`input = true`) or output (`input = false`) device.
pub fn audio_device_can_be_default(device_id : UInt32, input~ : Bool) -> Bool {
  let scope = if input {
    kAudioObjectPropertyScopeInput
  } else {
    kAudioObjectPropertyScopeOutput
  }
  match
    audio_get_property_u32(
      device_id,
      AudioObjectPropertyAddress::new(
        kAudioDevicePropertyDeviceCanBeDefaultDevice,
        scope~,
      ),
    ) {
    Some(v) => v != 0U
    None => false
  }
}
