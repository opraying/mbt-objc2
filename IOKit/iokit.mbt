///|
/// IOReturn codes from `src/error.rs` (`IOReturn` constants are toml-skipped
/// in favour of these). Do not re-express `iokit_common_err!`.
pub const IO_RETURN_SUCCESS : Int = 0

///|
/// `kIOReturnError` = `sys_iokit | sub_iokit_common | 0x2bc`.
pub const IO_RETURN_ERROR : Int = -536870212
