///|
/// - **Overlay**: builder-values
///
/// Handwritten NSString / NSMutableString entry points. Generated
/// selectors stay `string_with_utf8_string` / `init_with_bytes_length_encoding`;
/// this is the language-side API (objc2 `string.rs`). `NSUTF8StringEncoding`
/// comes from generate (enum const).

///|
/// `initWithBytes:length:encoding:` — copies `utf8`, including interior NUL.
/// Prefer this over `stringWithUTF8String:` (C string, stops at NUL).
pub fn NSString::from_utf8(utf8 : Bytes) -> NSString? {
  let s = NSString::alloc()
  s.init_with_bytes(
    utf8,
    length=utf8.length().to_uint64(),
    encoding=NSStringEncoding(NSUTF8StringEncoding),
  )
}

///|
/// Deprecated alias for `NSString::from_utf8`.
#deprecated("Use `NSString::from_utf8` instead.")
pub fn NSString::from_str(utf8 : Bytes) -> NSString? {
  NSString::from_utf8(utf8)
}

///|
/// UTF-8 code units (`lengthOfBytesUsingEncoding:`). Not UTF-16 `length`.
pub fn NSString::len(self : NSString) -> Int64 {
  self
  .length_of_bytes_using_encoding(NSStringEncoding(NSUTF8StringEncoding))
  .reinterpret_as_int64()
}

///|
/// UTF-16 code units (`-[NSString length]`).
pub fn NSString::len_utf16(self : NSString) -> Int64 {
  self.length().reinterpret_as_int64()
}

///|
/// `true` for the empty string.
pub fn NSString::is_empty(self : NSString) -> Bool {
  self.length() == 0UL
}

///|
/// Copy of `UTF8String`. Interior NUL in the NSString is not representable
/// in a C string; use `len` / `len_utf16` to observe those.
pub fn NSString::to_bytes(self : NSString) -> Bytes {
  @Objc2Runtime.utf8_bytes(self.utf8_string())
}

///|
/// `-[NSString isEqualToString:]`.
pub fn NSString::is_equal(self : NSString, other : NSString) -> Bool {
  self.is_equal_to_string(other)
}

///|
/// `-[NSObject isKindOfClass:]`.
pub fn NSString::is_kind_of(self : NSString, cls : Class) -> Bool {
  self.as_nsobject().is_kind_of_class(cls)
}

///|
/// `-[NSString lowercaseString]`. Family Other.
pub fn NSString::lowercase(self : NSString) -> NSString {
  NSString::of(self.lowercase_string())
}

///|
/// New mutable string decoded from UTF-8 `utf8` (interior NULs kept). `None` when `utf8` is not valid UTF-8.
pub fn NSMutableString::from_utf8(utf8 : Bytes) -> NSMutableString? {
  match NSString::from_utf8(utf8) {
    None => None
    Some(s) => Some(NSMutableString::string_with_string(s))
  }
}

///|
/// Deprecated alias for `NSMutableString::from_utf8`.
#deprecated("Use `NSMutableString::from_utf8` instead.")
pub fn NSMutableString::from_str(utf8 : Bytes) -> NSMutableString? {
  NSMutableString::from_utf8(utf8)
}

///|
/// Zero-transcode UTF-16 MoonBit `String` → `NSString`. Infallible; preserves
/// CJK, supplementary-plane emoji, and interior `\u{0000}`.
pub fn NSString::of(s : String) -> NSString {
  NSString::from_object(@Objc2Runtime.nsstring_from_string(s))
}

///|
/// Zero-transcode UTF-16 MoonBit `StringView` slice → `NSString` with zero
/// intermediate MoonBit `String` allocation.
pub fn NSString::from_view(view : StringView) -> NSString {
  NSString::from_object(@Objc2Runtime.nsstring_from_string_view(view))
}

///|
/// Zero-transcode UTF-16 `NSString` → MoonBit `String`. Preserves interior NUL.
#deprecated("Use `to_string()` instead.")
pub fn NSString::to_str(self : NSString) -> String {
  @Objc2Runtime.nsstring_to_string(self.as_object())
}

///|
/// New mutable string with the contents of `s` (`stringWithString:`).
pub fn NSMutableString::of(s : String) -> NSMutableString {
  NSMutableString::string_with_string(s)
}

///|
/// Contents as a MoonBit `String`.
#deprecated("Use `to_string()` instead.")
pub fn NSMutableString::to_str(self : NSMutableString) -> String {
  @Objc2Runtime.nsstring_to_string(self.as_object())
}

///|
/// Anything usable where an `NSString` parameter is expected. Generated
/// methods take `S : ToNSString` instead of `NSString`, so string literals
/// work directly: `label.set_string_value("Hi")` rather than
/// `label.set_string_value("Hi")`. Implemented for `String`
/// (copied into a new `NSString`), `NSString` (no copy) and
/// `NSMutableString` (no copy: the receiver sees the live mutable string,
/// as in Objective-C). Implement it for your own string-like wrappers.
pub(open) trait ToNSString {
  fn to_nsstring(Self) -> NSString
}

///|
pub impl ToNSString for String with fn to_nsstring(self) {
  NSString::of(self)
}

///|
pub impl ToNSString for StringView with fn to_nsstring(self) {
  NSString::from_view(self)
}

///|
pub impl ToNSString for NSString with fn to_nsstring(self) {
  self
}

///|
pub extend NSString with ToNSString::{to_nsstring}

///|
pub impl ToNSString for NSMutableString with fn to_nsstring(self) {
  self.as_nsstring()
}

///|
pub extend NSMutableString with ToNSString::{to_nsstring}
