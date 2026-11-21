///|
/// Handwritten NSNumber constructors / getters (objc2 `number.rs`).
/// Non-BOOL `c` / `C` (`numberWithChar:`, `charValue`, …) are `Int` lanes;
/// the Apple ABI extends small ints, so i8 / u8 ride an `Int`.

///|
/// Boxed `BOOL` (`numberWithBool:`).
pub fn NSNumber::new_bool(val : Bool) -> NSNumber? {
  NSNumber::number_with_bool(val)
}

///|
/// Boxed `int` (`numberWithInt:`).
pub fn NSNumber::new_i32(val : Int32) -> NSNumber? {
  NSNumber::number_with_int(val)
}

///|
/// Boxed `long long` (`numberWithLongLong:`).
pub fn NSNumber::new_i64(val : Int64) -> NSNumber? {
  NSNumber::number_with_long_long(val)
}

///|
/// Boxed `NSInteger` (`numberWithInteger:`).
pub fn NSNumber::new_isize(val : Int64) -> NSNumber? {
  NSNumber::number_with_integer(val)
}

///|
/// Boxed `double` (`numberWithDouble:`).
pub fn NSNumber::new_f64(val : Double) -> NSNumber? {
  NSNumber::number_with_double(val)
}

///|
/// `numberWithFloat:`. Encode `f` is long-tail C promoted to `Double`.
pub fn NSNumber::new_f32(val : Double) -> NSNumber? {
  NSNumber::number_with_float(val)
}

///|
/// `boolValue`.
pub fn NSNumber::as_bool(self : NSNumber) -> Bool {
  self.bool_value()
}

///|
/// `intValue` (truncates / wraps like Objective-C).
pub fn NSNumber::as_i32(self : NSNumber) -> Int32 {
  self.int_value()
}

///|
/// `longLongValue`.
pub fn NSNumber::as_i64(self : NSNumber) -> Int64 {
  self.long_long_value()
}

///|
/// `integerValue`.
pub fn NSNumber::as_isize(self : NSNumber) -> Int64 {
  self.integer_value()
}

///|
/// `doubleValue`.
pub fn NSNumber::as_f64(self : NSNumber) -> Double {
  self.double_value()
}

///|
/// `floatValue`. Encode `f` is long-tail C promoted to `Double`.
pub fn NSNumber::as_f32(self : NSNumber) -> Double {
  self.float_value()
}

///|
/// `numberWithChar:` (objc2 `new_i8`). `val` is truncated to `-128..=127`.
pub fn NSNumber::new_i8(val : Int) -> NSNumber? {
  NSNumber::number_with_char(val)
}

///|
/// `numberWithUnsignedChar:` (objc2 `new_u8`). `val` is truncated to `0..=255`.
pub fn NSNumber::new_u8(val : Int) -> NSNumber? {
  NSNumber::number_with_unsigned_char(val)
}

///|
/// `charValue` (objc2 `as_i8`), sign-extended.
pub fn NSNumber::as_i8(self : NSNumber) -> Int {
  self.char_value()
}

///|
/// `unsignedCharValue` (objc2 `as_u8`), zero-extended.
pub fn NSNumber::as_u8(self : NSNumber) -> Int {
  self.unsigned_char_value()
}

///|
/// Boxed `short` (`numberWithShort:`; `val` is truncated to 16 bits).
pub fn NSNumber::new_i16(val : Int) -> NSNumber? {
  NSNumber::number_with_short(val)
}

///|
/// Boxed `unsigned short` (`numberWithUnsignedShort:`).
pub fn NSNumber::new_u16(val : UInt16) -> NSNumber? {
  NSNumber::number_with_unsigned_short(val)
}

///|
/// Boxed `unsigned int` (`numberWithUnsignedInt:`).
pub fn NSNumber::new_u32(val : UInt) -> NSNumber? {
  NSNumber::number_with_unsigned_int(val)
}

///|
/// Boxed `unsigned long long` (`numberWithUnsignedLongLong:`).
pub fn NSNumber::new_u64(val : UInt64) -> NSNumber? {
  NSNumber::number_with_unsigned_long_long(val)
}

///|
/// Boxed `NSUInteger` (`numberWithUnsignedInteger:`).
pub fn NSNumber::new_usize(val : UInt64) -> NSNumber? {
  NSNumber::number_with_unsigned_integer(val)
}

///|
/// Boxed `CGFloat` (a `double` on every supported target).
pub fn NSNumber::new_cgfloat(val : Double) -> NSNumber? {
  NSNumber::new_f64(val)
}

///|
/// `shortValue`.
pub fn NSNumber::as_i16(self : NSNumber) -> Int {
  self.short_value()
}

///|
/// `unsignedShortValue`.
pub fn NSNumber::as_u16(self : NSNumber) -> UInt16 {
  self.unsigned_short_value()
}

///|
/// `unsignedIntValue`.
pub fn NSNumber::as_u32(self : NSNumber) -> UInt {
  self.unsigned_int_value()
}

///|
/// `unsignedLongLongValue`.
pub fn NSNumber::as_u64(self : NSNumber) -> UInt64 {
  self.unsigned_long_long_value()
}

///|
/// `unsignedIntegerValue`.
pub fn NSNumber::as_usize(self : NSNumber) -> UInt64 {
  self.unsigned_integer_value()
}

///|
/// `CGFloat` value (`doubleValue`).
pub fn NSNumber::as_cgfloat(self : NSNumber) -> Double {
  self.as_f64()
}

///|
/// `stringValue` as a MoonBit `String` (empty when nil).
pub fn NSNumber::to_str(self : NSNumber) -> String {
  match self.string_value() {
    Some(s) => s.to_str()
    None => ""
  }
}
