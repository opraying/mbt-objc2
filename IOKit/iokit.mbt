///|
/// IOReturn codes from `src/error.rs` (`IOReturn` constants are toml-skipped
/// in favour of these). Do not re-express `iokit_common_err!`.
pub const IO_RETURN_SUCCESS : Int = 0

///|
/// `kIOReturnError` = `sys_iokit | sub_iokit_common | 0x2bc`.
pub const IO_RETURN_ERROR : Int = -536870212

///|
/// Core `IOReturn` constants (`IOKit/IOReturn.h`).
pub const K_IO_RETURN_SUCCESS : Int = 0

///|
pub const K_IO_RETURN_ERROR : Int = -536870212

///|
pub const K_IO_RETURN_NO_MEMORY : Int = -536870211

///|
pub const K_IO_RETURN_NO_RESOURCES : Int = -536870210

///|
pub const K_IO_RETURN_IPC_ERROR : Int = -536870209

///|
pub const K_IO_RETURN_NO_DEVICE : Int = -536870208

///|
pub const K_IO_RETURN_NOT_PRIVILEGED : Int = -536870207

///|
pub const K_IO_RETURN_BAD_ARGUMENT : Int = -536870206

///|
pub const K_IO_RETURN_UNSUPPORTED : Int = -536870201

///|
pub const K_IO_RETURN_NOT_OPEN : Int = -536870195

///|
pub const K_IO_RETURN_BUSY : Int = -536870187

///|
pub const K_IO_RETURN_TIMEOUT : Int = -536870186

///|
pub const K_IO_RETURN_NOT_READY : Int = -536870184

///|
pub const K_IO_RETURN_ABORTED : Int = -536870165

///|
pub const K_IO_RETURN_NOT_FOUND : Int = -536870160

///|
pub const K_IO_RETURN_INVALID : Int = -536870911

///|
extern "C" fn objc2_iokit_main_port_default() -> UInt = "objc2_iokit_main_port_default"

///|
#borrow(name)
extern "C" fn objc2_iokit_service_matching(
  name : Bytes,
) -> @CoreFoundation.CFMutableDictionary = "objc2_iokit_service_matching"

///|
#borrow(matching)
extern "C" fn objc2_iokit_service_get_matching_service(
  master_port : UInt,
  matching : @CoreFoundation.CFMutableDictionary,
) -> UInt = "objc2_iokit_service_get_matching_service"

///|
#borrow(key)
extern "C" fn objc2_iokit_registry_entry_cf_property(
  entry : UInt,
  key : @CoreFoundation.CFString,
) -> CFType = "objc2_iokit_registry_entry_cf_property"

///|
extern "C" fn objc2_iokit_object_release(obj : UInt) -> Int = "objc2_iokit_object_release"

///|
/// Default IOKit master/main port (`kIOMainPortDefault`, 0 on non-macOS).
pub fn io_main_port_default() -> UInt {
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
  master_port : UInt,
  matching : @CoreFoundation.CFMutableDictionary,
) -> UInt {
  objc2_iokit_service_get_matching_service(master_port, matching)
}

///|
/// Read a `CFType` property from an IORegistry entry
/// (`IORegistryEntryCreateCFProperty`), managed by `CFRetained`.
pub fn io_registry_entry_cf_property(
  entry : UInt,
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
pub fn io_object_release_code(obj : UInt) -> Int {
  objc2_iokit_object_release(obj)
}
