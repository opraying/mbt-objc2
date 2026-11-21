///|
/// Handwritten NSUserDefaults covers with MoonBit `String` keys and values.

///|
/// Return the shared defaults object (`+[NSUserDefaults standardUserDefaults]`).
pub fn NSUserDefaults::standard() -> NSUserDefaults? {
  NSUserDefaults::standard_user_defaults()
}

///|
/// Return the string associated with `key`, or `None` if absent or non-string.
pub fn NSUserDefaults::get_string(self : NSUserDefaults, key : String) -> String? {
  match self.string_for_key(NSString::of(key)) {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Store string `value` under `key` (`-[NSUserDefaults setObject:forKey:]`).
pub fn NSUserDefaults::set_string(
  self : NSUserDefaults,
  value : String,
  key : String,
) -> Unit {
  self.set_object_for_key(
    Some(NSString::of(value).as_nsobject()),
    NSString::of(key),
  )
}

///|
/// Return the boolean value associated with `key` (`false` if absent).
pub fn NSUserDefaults::get_bool(self : NSUserDefaults, key : String) -> Bool {
  self.bool_for_key(NSString::of(key))
}

///|
/// Store boolean `value` under `key` (`-[NSUserDefaults setBool:forKey:]`).
pub fn NSUserDefaults::set_bool(
  self : NSUserDefaults,
  value : Bool,
  key : String,
) -> Unit {
  self.set_bool_for_key(value, NSString::of(key))
}

///|
/// Remove any value stored for `key` (`-[NSUserDefaults removeObjectForKey:]`).
pub fn NSUserDefaults::remove(self : NSUserDefaults, key : String) -> Unit {
  self.remove_object_for_key(NSString::of(key))
}
