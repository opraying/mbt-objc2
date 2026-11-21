///|
/// Idiomatic MoonBit `String`-based helpers for `JSContext` and `JSValue`.

///|
/// Evaluate a JavaScript source string in `self` (`-[JSContext evaluateScript:]`).
pub fn JSContext::eval(self : JSContext, script : String) -> JSValue? {
  self.evaluate_script(@Foundation.NSString::of(script))
}

///|
/// Read a global property by name (`-[JSContext objectForKeyedSubscript:]`).
pub fn JSContext::get_global(self : JSContext, name : String) -> JSValue? {
  self.object_for_keyed_subscript(@Foundation.NSString::of(name).as_nsobject())
}

///|
/// Set a global property by name (`-[JSContext setObject:forKeyedSubscript:]`).
pub fn JSContext::set_global(
  self : JSContext,
  name : String,
  value : JSValue,
) -> Unit {
  self.set_object_for_keyed_subscript(
    value.as_nsobject(),
    @Foundation.NSString::of(name).as_nsobject(),
  )
}

///|
/// Convert `self` to a MoonBit `String` (`-[JSValue toString]`).
pub fn JSValue::to_str(self : JSValue) -> String? {
  match self.to_string() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Read an object property by key (`-[JSValue objectForKeyedSubscript:]`).
pub fn JSValue::get_prop(self : JSValue, prop : String) -> JSValue? {
  self.object_for_keyed_subscript(@Foundation.NSString::of(prop).as_nsobject())
}

///|
/// Set an object property by key (`-[JSValue setObject:forKeyedSubscript:]`).
pub fn JSValue::set_prop(
  self : JSValue,
  prop : String,
  value : JSValue,
) -> Unit {
  self.set_object_for_keyed_subscript(
    value.as_nsobject(),
    @Foundation.NSString::of(prop).as_nsobject(),
  )
}

///|
/// Check whether `self` has a named property (`-[JSValue hasProperty:]`).
pub fn JSValue::has_prop(self : JSValue, prop : String) -> Bool {
  self.has_property(@Foundation.NSString::of(prop).as_nsobject())
}

///|
/// Delete a named property on `self` (`-[JSValue deleteProperty:]`).
pub fn JSValue::delete_prop(self : JSValue, prop : String) -> Bool {
  self.delete_property(@Foundation.NSString::of(prop).as_nsobject())
}

///|
/// Read an element by array index (`-[JSValue objectAtIndexedSubscript:]`).
pub fn JSValue::at(self : JSValue, index : Int) -> JSValue? {
  self.object_at_indexed_subscript(index.to_int64().reinterpret_as_uint64())
}

///|
/// Write an element by array index (`-[JSValue setObject:atIndexedSubscript:]`).
pub fn JSValue::set_at(
  self : JSValue,
  index : Int,
  value : JSValue,
) -> Unit {
  self.set_object_at_indexed_subscript(value.as_nsobject(), index.to_int64().reinterpret_as_uint64())
}
