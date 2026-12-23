///|
/// IOReturn codes from `src/error.rs` (`IOReturn` constants are toml-skipped
/// in favour of these). Do not re-express `iokit_common_err!`.
pub const IO_RETURN_SUCCESS : Int32 = 0

///|
/// `kIOReturnError` = `sys_iokit | sub_iokit_common | 0x2bc`.
pub const IO_RETURN_ERROR : Int32 = -536870212

///|
/// Core `IOReturn` constants (`IOKit/IOReturn.h`).
pub const K_IO_RETURN_SUCCESS : Int32 = 0

///|
pub const K_IO_RETURN_ERROR : Int32 = -536870212

///|
pub const K_IO_RETURN_NO_MEMORY : Int32 = -536870211

///|
pub const K_IO_RETURN_NO_RESOURCES : Int32 = -536870210

///|
pub const K_IO_RETURN_IPC_ERROR : Int32 = -536870209

///|
pub const K_IO_RETURN_NO_DEVICE : Int32 = -536870208

///|
pub const K_IO_RETURN_NOT_PRIVILEGED : Int32 = -536870207

///|
pub const K_IO_RETURN_BAD_ARGUMENT : Int32 = -536870206

///|
pub const K_IO_RETURN_UNSUPPORTED : Int32 = -536870201

///|
pub const K_IO_RETURN_NOT_OPEN : Int32 = -536870195

///|
pub const K_IO_RETURN_BUSY : Int32 = -536870187

///|
pub const K_IO_RETURN_TIMEOUT : Int32 = -536870186

///|
pub const K_IO_RETURN_NOT_READY : Int32 = -536870184

///|
pub const K_IO_RETURN_ABORTED : Int32 = -536870165

///|
pub const K_IO_RETURN_NOT_FOUND : Int32 = -536870160

///|
pub const K_IO_RETURN_INVALID : Int32 = -536870911

///|
extern "C" fn objc2_iokit_main_port_default() -> UInt32 = "objc2_iokit_main_port_default"

///|
#borrow(name)
extern "C" fn objc2_iokit_service_matching(
  name : Bytes,
) -> @CoreFoundation.CFMutableDictionary = "objc2_iokit_service_matching"

///|
#borrow(matching)
extern "C" fn objc2_iokit_service_get_matching_service(
  master_port : UInt32,
  matching : @CoreFoundation.CFMutableDictionary,
) -> UInt32 = "objc2_iokit_service_get_matching_service"

///|
#borrow(key)
extern "C" fn objc2_iokit_registry_entry_cf_property(
  entry : UInt32,
  key : @CoreFoundation.CFString,
) -> CFType = "objc2_iokit_registry_entry_cf_property"

///|
extern "C" fn objc2_iokit_object_release(obj : UInt32) -> Int32 = "objc2_iokit_object_release"

///|
/// Default IOKit master/main port (`kIOMainPortDefault`, 0 on non-macOS).
pub fn io_main_port_default() -> UInt32 {
  objc2_iokit_main_port_default()
}

///|
/// Create a GC-managed `CFMutableDictionary` matching `IOService` class `name`
/// (`IOServiceMatching`). Returns `None` on non-macOS or failure.
pub fn io_service_matching_dict(
  name : String,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableDictionary]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_iokit_service_matching(@Objc2Runtime.cstring(name)),
  )
}

///|
/// Look up the first matching `io_service_t` (`IOServiceGetMatchingService`),
/// retaining `matching` internally so callers never lose ownership of their
/// dictionary. Returns `0U` (`MACH_PORT_NULL`) on non-macOS or no match.
pub fn io_service_get_matching_service(
  master_port : UInt32,
  matching : @CoreFoundation.CFMutableDictionary,
) -> UInt32 {
  objc2_iokit_service_get_matching_service(master_port, matching)
}

///|
/// Read a `CFType` property from an IORegistry entry
/// (`IORegistryEntryCreateCFProperty`), managed by `CFRetained`.
pub fn io_registry_entry_cf_property(
  entry : UInt32,
  key : String,
) -> @Objc2Runtime.CFRetained[CFType]? {
  match @CoreFoundation.cfstring_from_string(key) {
    None => None
    Some(cf_key) =>
      cf_key.with_raw(fn(raw_key) {
        @Objc2Runtime.CFRetained::adopt(
          objc2_iokit_registry_entry_cf_property(entry, raw_key),
        )
      })
  }
}

///|
/// Release an IOKit `io_object_t` handle (`IOObjectRelease`), returning raw `IOReturn`.
pub fn io_object_release_code(obj : UInt32) -> Int32 {
  objc2_iokit_object_release(obj)
}

///|
extern "C" fn objc2_iokit_internal_battery() -> Int32 = "objc2_iokit_internal_battery"

///|
/// The battery inside the machine; `level` goes from 0 to 1.
#derive(Eq, Debug)
pub(all) struct InternalBattery {
  level : Double
  charging : Bool
  full : Bool
  plugged_in : Bool
}

///|
/// `None` on a machine without a battery (and off macOS).
pub fn internal_battery() -> InternalBattery? {
  let raw = objc2_iokit_internal_battery()
  if raw < 0 {
    return None
  }
  Some({
    level: (raw & 0xFFFF).to_double() / 10000.0,
    charging: (raw & (1 << 16)) != 0,
    full: (raw & (1 << 17)) != 0,
    plugged_in: (raw & (1 << 18)) != 0,
  })
}
