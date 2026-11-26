///|
/// - **Overlay**: builder-values
///
/// Handwritten NSUserDefaults covers with MoonBit `String` keys and values.

///|
/// Return the shared defaults object (`+[NSUserDefaults standardUserDefaults]`).
pub fn NSUserDefaults::standard() -> NSUserDefaults {
  NSUserDefaults::standard_user_defaults()
}

///|
/// Return the string associated with `key`, or `None` if absent or non-string.
pub fn NSUserDefaults::get_string(
  self : NSUserDefaults,
  key : String,
) -> String? {
  self.string_for_key(key)
}

///|
/// Store string `value` under `key` (`-[NSUserDefaults setObject:forKey:]`).
pub fn NSUserDefaults::set_string(
  self : NSUserDefaults,
  value : String,
  key : String,
) -> Unit {
  self.set_object(
    Some(NSString::of(value).as_nsobject()),
    for_key=NSString::of(key),
  )
}

///|
/// Store string `value` under `key` with unambiguous labeled arguments.
pub fn NSUserDefaults::set_string_for_key(
  self : NSUserDefaults,
  key~ : String,
  value~ : String,
) -> Unit {
  self.set_object(
    Some(NSString::of(value).as_nsobject()),
    for_key=NSString::of(key),
  )
}

///|
/// Return the string associated with `key`, or `None` if absent or non-string.
pub fn NSUserDefaults::string_value_for_key(
  self : NSUserDefaults,
  key~ : String,
) -> String? {
  self.string_for_key(key)
}

///|
/// Remove any value stored for `key` (`-[NSUserDefaults removeObjectForKey:]`).
pub fn NSUserDefaults::remove_key(self : NSUserDefaults, key~ : String) -> Unit {
  self.remove_object_for_key(key)
}

///|
/// Return the boolean value associated with `key` (`false` if absent).
pub fn NSUserDefaults::get_bool(self : NSUserDefaults, key : String) -> Bool {
  self.bool_for_key(key)
}

///|
/// Store boolean `value` under `key` (`-[NSUserDefaults setBool:forKey:]`).
pub fn NSUserDefaults::set_bool(
  self : NSUserDefaults,
  value : Bool,
  key : String,
) -> Unit {
  self.set_bool_for_key(value, key)
}

///|
/// Remove any value stored for `key` (`-[NSUserDefaults removeObjectForKey:]`).
pub fn NSUserDefaults::remove(self : NSUserDefaults, key : String) -> Unit {
  self.remove_object_for_key(key)
}

///|
/// Read a `String` from `NSUserDefaults.standardUserDefaults` for `key`.
pub fn user_defaults_get_string(key : String) -> String? {
  NSUserDefaults::standard_user_defaults().string_for_key(key)
}

///|
/// Store a `String` in `NSUserDefaults.standardUserDefaults` under `key`.
pub fn user_defaults_set_string(key : String, value : String) -> Unit {
  NSUserDefaults::standard_user_defaults().set_string(value, key)
}

///|
/// Read an `Int64` from `NSUserDefaults.standardUserDefaults` for `key`,
/// returning `None` when `key` is absent.
pub fn user_defaults_get_int(key : String) -> Int64? {
  let defaults = NSUserDefaults::standard_user_defaults()
  if defaults.object_for_key(key) is Some(_) {
    Some(defaults.integer_for_key(key))
  } else {
    None
  }
}

///|
/// Store an `Int64` in `NSUserDefaults.standardUserDefaults` under `key`.
pub fn user_defaults_set_int(key : String, value : Int64) -> Unit {
  NSUserDefaults::standard_user_defaults().set_integer(value, for_key=key)
}

///|
/// Read a `Double` from `NSUserDefaults.standardUserDefaults` for `key`,
/// returning `None` when `key` is absent.
pub fn user_defaults_get_double(key : String) -> Double? {
  let defaults = NSUserDefaults::standard_user_defaults()
  if defaults.object_for_key(key) is Some(_) {
    Some(defaults.double_for_key(key))
  } else {
    None
  }
}

///|
/// Store a `Double` in `NSUserDefaults.standardUserDefaults` under `key`.
pub fn user_defaults_set_double(key : String, value : Double) -> Unit {
  NSUserDefaults::standard_user_defaults().set_double(value, for_key=key)
}

///|
/// Read a `Bool` from `NSUserDefaults.standardUserDefaults` for `key`,
/// returning `None` when `key` is absent.
pub fn user_defaults_get_bool(key : String) -> Bool? {
  let defaults = NSUserDefaults::standard_user_defaults()
  if defaults.object_for_key(key) is Some(_) {
    Some(defaults.bool_for_key(key))
  } else {
    None
  }
}

///|
/// Store a `Bool` in `NSUserDefaults.standardUserDefaults` under `key`.
pub fn user_defaults_set_bool(key : String, value : Bool) -> Unit {
  NSUserDefaults::standard_user_defaults().set_bool_for_key(value, key)
}

///|
/// Read `Bytes` from `NSUserDefaults.standardUserDefaults` for `key`,
/// returning `None` when `key` is absent or not `NSData`.
pub fn user_defaults_get_bytes(key : String) -> Bytes? {
  NSUserDefaults::standard_user_defaults()
  .data_for_key(key)
  .map(fn(d) { d.to_bytes() })
}

///|
/// Store `Bytes` in `NSUserDefaults.standardUserDefaults` under `key`.
pub fn user_defaults_set_bytes(key : String, value : Bytes) -> Unit {
  NSUserDefaults::standard_user_defaults().set_object(
    Some(NSData::from_bytes(value).as_nsobject()),
    for_key=NSString::of(key),
  )
}

///|
/// Remove any value stored for `key` in `NSUserDefaults.standardUserDefaults`.
pub fn user_defaults_remove(key : String) -> Unit {
  NSUserDefaults::standard_user_defaults().remove_object_for_key(key)
}
