///|
/// Black-box IOKit. Spec: `src/error.rs` + upstream `tests/*.rs`.
///
/// Rust → MoonBit map:
/// - `error.rs` IOReturn constants → "IOReturn success and error"
/// - `tests/invalid_kernel_object.rs` `release` / `retain` → "IOObjectRelease / IOObjectRetain on an invalid port"
/// - `tests/strings.rs` `out_pointer` → "IOObjectGetClass out buffer matches IOObjectCopyClass"
/// - `tests/strings.rs` `in_pointer` / `in_pointer_too_long` → "IOObjectConformsTo in-strings"
/// - `tests/strings.rs` `entry_path` / `entry_path_too_long` → "IORegistryEntryFromPath / GetPath round-trip"
/// - `tests/matching.rs` `matching_ethernet_interface` → "IOServiceMatching builds a matching dictionary"
///   (partial: `IOServiceGetMatchingService` consumes its dictionary,
///   `CF_RELEASES_ARGUMENT` is toml-skipped as *Cannot* like `ns_consumed`)
/// - `tests/alignment.rs` `alignment` → n/a (`IOUSBHIDReportDesc` is a C
///   struct layout; MoonBit has no struct FFI, fields flatten)
///
/// `kIOMainPortDefault` / `kIOMasterPortDefault` are `MACH_PORT_NULL` (0);
/// `kIOServicePlane` is the string macro `"IOService"` (macros with string
/// values are not emitted).
// port-status: accepted

///|
let main_port : UInt32 = 0

///|
fn cstr(s : String) -> Bytes {
  let a : Array[Byte] = []
  for c in s {
    a.push(c.to_int().to_byte())
  }
  a.push(b'\x00')
  Bytes::from_array(a)
}

///|
fn until_nul(b : Bytes) -> String {
  let sb = StringBuilder()
  for x in b {
    if x == b'\x00' {
      break
    }
    sb.write_char(x.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
fn is_macos() -> Bool {
  // CFUserNotification is macOS-only CoreFoundation API.
  @Objc2Runtime.symbol_available(b"CFUserNotificationCreate")
}

///|
test "IOReturn success and error" {
  assert_eq(@IOKit.IO_RETURN_SUCCESS, 0)
  assert_true(@IOKit.IO_RETURN_ERROR != @IOKit.IO_RETURN_SUCCESS)
  assert_true(@IOKit.IO_RETURN_ERROR < 0)
  assert_eq(@IOKit.IO_RETURN_ERROR, -536870212)
}

///|
test "IOObjectRelease / IOObjectRetain on an invalid port" {
  assert_true(@IOKit.io_object_release_status(100) != 0)
  assert_true(@IOKit.io_object_retain_status(100) != 0)
}

///|
test "IOObjectGetClass out buffer matches IOObjectCopyClass" {
  let obj = @IOKit.io_registry_get_root_entry(main_port)
  guard obj != 0 else {
    // No registry access (simulator sandbox); macOS must have one.
    assert_false(is_macos())
    return
  }
  let name = Bytes::make(128, b'\x00')
  @IOKit.io_object_get_class(obj, name)
  let cf_name = @IOKit.io_object_copy_class(obj).unwrap()
  assert_eq(until_nul(name), @CoreFoundation.cfstring_to_string(cf_name.raw()))
  assert_eq(until_nul(name), "IORegistryEntry")
  @IOKit.io_object_release(obj)
}

///|
test "IOObjectConformsTo in-strings" {
  let obj = @IOKit.io_registry_get_root_entry(main_port)
  guard obj != 0 else {
    assert_false(is_macos())
    return
  }
  assert_true(@IOKit.io_object_conforms_to(obj, cstr("IORegistryEntry")) != 0)
  assert_true(@IOKit.io_object_conforms_to(obj, cstr("BogusClassName")) == 0)
  // in_pointer_too_long: a 1000-byte class name is rejected, not truncated.
  let long = cstr(String::make(1000, 'x'))
  assert_true(@IOKit.io_object_conforms_to(obj, long) == 0)
  @IOKit.io_object_release(obj)
}

///|
test "IORegistryEntryFromPath / GetPath round-trip" {
  let path = "IOService:/"
  let obj = @IOKit.io_registry_entry_from_path(main_port, cstr(path))
  guard obj != 0 else {
    assert_false(is_macos())
    return
  }
  let out = Bytes::make(512, b'\x00')
  @IOKit.io_registry_entry_get_path(obj, cstr("IOService"), out)
  assert_eq(until_nul(out), path)
  @IOKit.io_object_release(obj)
  // entry_path_too_long
  let bad = @IOKit.io_registry_entry_from_path(
    main_port,
    cstr(String::make(1000, 'x')),
  )
  assert_eq(bad, 0)
}

///|
test "IOServiceMatching builds a matching dictionary" {
  // IOServiceMatching is CF_RETURNS_RETAINED: directly returns CFRetained.
  match @IOKit.io_service_matching("IOEthernetInterface") {
    None => assert_false(is_macos())
    Some(dict) =>
      assert_eq(
        @CoreFoundation.cf_get_type_id(dict.raw()),
        @CoreFoundation.cf_dictionary_get_type_id(),
      )
  }
}

///|
test "OC-09: IOKit safe helpers and K_IO_RETURN_* constants" {
  assert_eq(@IOKit.K_IO_RETURN_SUCCESS, 0)
  assert_eq(@IOKit.K_IO_RETURN_ERROR, @IOKit.IO_RETURN_ERROR)
  assert_true(@IOKit.K_IO_RETURN_NOT_FOUND != 0)
  assert_true(@IOKit.K_IO_RETURN_INVALID != 0)
  assert_true(@IOKit.K_IO_RETURN_UNSUPPORTED != 0)

  let port = @IOKit.io_main_port_default()
  assert_eq(port, 0U)
  // macOS: a real matching dictionary; elsewhere the helpers are stubs.
  if @IOKit.io_service_matching_dict("IOPlatformExpertDevice") is Some(dict) {
    let svc = dict.with_raw(fn(raw) {
      @IOKit.io_service_get_matching_service(port, raw)
    })
    if svc != 0U {
      match @IOKit.io_registry_entry_cf_property(svc, "IOClass") {
        Some(cf) =>
          assert_true(
            cf
            .with_raw(fn(raw) { @Objc2Runtime.cfstring_to_string(raw) })
            .length() >
            0,
          )
        None => ()
      }
      assert_eq(@IOKit.io_object_release_code(svc), @IOKit.K_IO_RETURN_SUCCESS)
    }
  }
}

///|
test "the battery is read within its bounds, where there is one" {
  match @IOKit.internal_battery() {
    Some(b) => {
      assert_true(b.level >= 0.0 && b.level <= 1.0)
      assert_true(!b.charging || b.plugged_in)
    }
    None => ()
  }
}
