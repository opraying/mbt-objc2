///|
/// String forms of the runtime name APIs (`Sel`, `Class`, `Protocol`).
///
/// The `Bytes` APIs (`sel_register`, `sel_name`, `class_get`,
/// `protocol_get`) stay; these take and return MoonBit `String`s.

///|
extern "C" fn objc2_sel_null_ffi() -> Sel = "objc2_null_object"

///|
#borrow(sel)
extern "C" fn objc2_sel_is_null_ffi(sel : Sel) -> Bool = "objc2_is_null"

///|
fn runtime_utf8_to_string(bytes : Bytes) -> String {
  // `objc2_cstr_to_bytes` stops at the NUL; names are almost always ASCII.
  let ascii = for i in 0..<bytes.length() {
    if bytes[i] >= (0x80 : Byte) {
      break false
    }
  } nobreak {
    true
  }
  if ascii {
    let sb = StringBuilder()
    for b in bytes {
      sb.write_char(b.to_int().unsafe_to_char())
    }
    sb.to_string()
  } else {
    nsstring_to_string(nsstring_from_utf8(bytes))
  }
}

///|
/// `sel_registerName` from a MoonBit `String` (`Sel::from_string("copy:")`).
pub fn Sel::from_string(name : String) -> Sel {
  sel_register(cstring(name))
}

///|
/// Function form of `Sel::from_string`.
pub fn sel_from_string(name : String) -> Sel {
  sel_register(cstring(name))
}

///|
/// The NULL selector, for `SEL _Nullable` arguments
/// (`-[NSMenuItem initWithTitle:action:keyEquivalent:]` with no action).
pub fn Sel::null() -> Sel {
  objc2_sel_null_ffi()
}

///|
/// Function form of `Sel::null`.
pub fn sel_null() -> Sel {
  objc2_sel_null_ffi()
}

///|
/// `true` for the NULL selector (`Sel::null()`, or a nil `-action`).
pub fn sel_is_null(sel : Sel) -> Bool {
  objc2_sel_is_null_ffi(sel)
}

///|
/// Method form of `sel_is_null`.
pub fn Sel::is_null(self : Sel) -> Bool {
  objc2_sel_is_null_ffi(self)
}

///|
/// `sel_getName` as a `String` (`""` for the NULL selector).
pub fn sel_name_str(sel : Sel) -> String {
  runtime_utf8_to_string(sel_name(sel))
}

///|
/// The selector name (`"\{sel}"` / `sel.to_string()`); `""` for NULL.
pub impl Show for Sel with output(self, logger) {
  logger.write_string(sel_name_str(self))
}

///|
pub extend Sel with Show::{output, to_string}

///|
/// `objc_getClass` from a `String`. NULL `Class` sentinel when missing,
/// like `class_get`; prefer `Class::lookup_str`.
pub fn class_get_str(name : String) -> Class {
  class_get(cstring(name))
}

///|
/// `objc_getClass` from a `String` as an option.
pub fn Class::lookup_str(name : String) -> Class? {
  adopt_class(class_get(cstring(name)))
}

///|
/// `class_getName` as a `String` (`""` for a NULL `Class`).
pub fn Class::name_str(self : Class) -> String {
  runtime_utf8_to_string(class_name(self))
}

///|
/// `objc_getProtocol` from a `String` (`protocol_get_str("NSCopying")`).
pub fn protocol_get_str(name : String) -> Protocol? {
  protocol_get(cstring(name))
}

///|
/// Method form of `protocol_get_str`.
pub fn Protocol::lookup_str(name : String) -> Protocol? {
  protocol_get(cstring(name))
}
