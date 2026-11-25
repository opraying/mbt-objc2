///|
/// - **Overlay**: builder-values
///
/// `[NSRunLoop]` mode from the exported CFString symbol, not a string
/// retyped from the constant's C name.
///
/// `NSRunLoopCommonModes` is the identifier. Its value is
/// `kCFRunLoopCommonModes`. Passing the identifier as an `NSString`
/// creates a private mode the application run loop never enters.
pub fn NSRunLoop::default_mode() -> NSString? {
  match @Objc2Runtime.cfstring_symbol("kCFRunLoopDefaultMode") {
    None => None
    Some(obj) => Some(NSString::from_object(obj))
  }
}

///|
/// `NSRunLoopCommonModes` / `kCFRunLoopCommonModes`.
pub fn NSRunLoop::common_modes() -> NSString? {
  match @Objc2Runtime.cfstring_symbol("kCFRunLoopCommonModes") {
    None => None
    Some(obj) => Some(NSString::from_object(obj))
  }
}
