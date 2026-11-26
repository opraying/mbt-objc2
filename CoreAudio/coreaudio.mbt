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
  box : AudioListenerBox,
  invoke : FuncRef[(AudioListenerBox, @Objc2Runtime.Ptr, Int32) -> Unit],
) -> NullableObject = "objc2_ca_add_property_listener"

///|
#borrow(handle)
extern "C" fn objc2_ca_remove_property_listener(
  handle : AudioListenerHandle,
) -> Unit = "objc2_ca_remove_property_listener"

///|
/// Register a HAL property listener (`AudioObjectAddPropertyListener`) on macOS
/// and return an idempotent `@Objc2Runtime.Subscription` whose `cancel()`
/// calls `AudioObjectRemovePropertyListener` and frees the closure box.
/// Returns an inactive subscription on non-macOS platforms or if registration fails.
pub fn on_audio_property_changed(
  object_id : UInt32,
  address : AudioObjectPropertyAddress,
  handler : (Array[AudioObjectPropertyAddress]) -> Unit,
) -> @Objc2Runtime.Subscription {
  let box : AudioListenerBox = { handler, }
  let raw = objc2_ca_add_property_listener(
    object_id,
    address.selector,
    address.scope,
    address.element,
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
