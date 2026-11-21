///|
/// Toll-free bridging between Foundation classes and their CoreFoundation
/// twins: `NSString::to_cf(s)` is the same object as a `CFRetained[CFString]`
/// (+1, released by the GC), `NSString::from_cf(cf)` the same object as an
/// `NSString` (retained by the wrapper). No copy either way. `from_cf`
/// aborts on a NULL handle; `CFBoolean` bridges to `NSNumber`. A
/// `CFString` / `CFMutableString` is also `ToNSString`, so it passes where
/// an `NSString` parameter is expected.

///|
/// The toll-free bridged `CFStringRef` of `self` (same object, +1 owned).
pub fn NSString::to_cf(self : NSString) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFString] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSString` view of a `CFStringRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSString::from_cf(cf : @CoreFoundation.CFString) -> NSString {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSString::from_cf: NULL CFStringRef")
  }
}

///|
/// The toll-free bridged `CFMutableStringRef` of `self` (same object, +1 owned).
pub fn NSMutableString::to_cf(self : NSMutableString) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableString] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableString` view of a `CFMutableStringRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableString::from_cf(cf : @CoreFoundation.CFMutableString) -> NSMutableString {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableString::from_cf: NULL CFMutableStringRef")
  }
}

///|
/// The toll-free bridged `CFArrayRef` of `self` (same object, +1 owned).
pub fn NSArray::to_cf(self : NSArray) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFArray] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSArray` view of a `CFArrayRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSArray::from_cf(cf : @CoreFoundation.CFArray) -> NSArray {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSArray::from_cf: NULL CFArrayRef")
  }
}

///|
/// The toll-free bridged `CFMutableArrayRef` of `self` (same object, +1 owned).
pub fn NSMutableArray::to_cf(self : NSMutableArray) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableArray] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableArray` view of a `CFMutableArrayRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableArray::from_cf(cf : @CoreFoundation.CFMutableArray) -> NSMutableArray {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableArray::from_cf: NULL CFMutableArrayRef")
  }
}

///|
/// The toll-free bridged `CFDictionaryRef` of `self` (same object, +1 owned).
pub fn NSDictionary::to_cf(self : NSDictionary) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFDictionary] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSDictionary` view of a `CFDictionaryRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSDictionary::from_cf(cf : @CoreFoundation.CFDictionary) -> NSDictionary {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSDictionary::from_cf: NULL CFDictionaryRef")
  }
}

///|
/// The toll-free bridged `CFMutableDictionaryRef` of `self` (same object, +1 owned).
pub fn NSMutableDictionary::to_cf(self : NSMutableDictionary) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableDictionary] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableDictionary` view of a `CFMutableDictionaryRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableDictionary::from_cf(cf : @CoreFoundation.CFMutableDictionary) -> NSMutableDictionary {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableDictionary::from_cf: NULL CFMutableDictionaryRef")
  }
}

///|
/// The toll-free bridged `CFDataRef` of `self` (same object, +1 owned).
pub fn NSData::to_cf(self : NSData) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFData] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSData` view of a `CFDataRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSData::from_cf(cf : @CoreFoundation.CFData) -> NSData {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSData::from_cf: NULL CFDataRef")
  }
}

///|
/// The toll-free bridged `CFMutableDataRef` of `self` (same object, +1 owned).
pub fn NSMutableData::to_cf(self : NSMutableData) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableData] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableData` view of a `CFMutableDataRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableData::from_cf(cf : @CoreFoundation.CFMutableData) -> NSMutableData {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableData::from_cf: NULL CFMutableDataRef")
  }
}

///|
/// The toll-free bridged `CFNumberRef` of `self` (same object, +1 owned).
pub fn NSNumber::to_cf(self : NSNumber) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFNumber] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSNumber` view of a `CFNumberRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSNumber::from_cf(cf : @CoreFoundation.CFNumber) -> NSNumber {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSNumber::from_cf: NULL CFNumberRef")
  }
}

///|
/// The toll-free bridged `CFURLRef` of `self` (same object, +1 owned).
pub fn NSURL::to_cf(self : NSURL) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFURL] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSURL` view of a `CFURLRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSURL::from_cf(cf : @CoreFoundation.CFURL) -> NSURL {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSURL::from_cf: NULL CFURLRef")
  }
}

///|
/// The toll-free bridged `CFDateRef` of `self` (same object, +1 owned).
pub fn NSDate::to_cf(self : NSDate) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFDate] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSDate` view of a `CFDateRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSDate::from_cf(cf : @CoreFoundation.CFDate) -> NSDate {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSDate::from_cf: NULL CFDateRef")
  }
}

///|
/// The toll-free bridged `CFSetRef` of `self` (same object, +1 owned).
pub fn NSSet::to_cf(self : NSSet) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFSet] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSSet` view of a `CFSetRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSSet::from_cf(cf : @CoreFoundation.CFSet) -> NSSet {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSSet::from_cf: NULL CFSetRef")
  }
}

///|
/// The toll-free bridged `CFMutableSetRef` of `self` (same object, +1 owned).
pub fn NSMutableSet::to_cf(self : NSMutableSet) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableSet] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableSet` view of a `CFMutableSetRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableSet::from_cf(cf : @CoreFoundation.CFMutableSet) -> NSMutableSet {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableSet::from_cf: NULL CFMutableSetRef")
  }
}

///|
/// The toll-free bridged `CFErrorRef` of `self` (same object, +1 owned).
pub fn NSError::to_cf(self : NSError) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFError] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSError` view of a `CFErrorRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSError::from_cf(cf : @CoreFoundation.CFError) -> NSError {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSError::from_cf: NULL CFErrorRef")
  }
}

///|
/// The toll-free bridged `CFAttributedStringRef` of `self` (same object, +1 owned).
pub fn NSAttributedString::to_cf(self : NSAttributedString) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFAttributedString] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSAttributedString` view of a `CFAttributedStringRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSAttributedString::from_cf(cf : @CoreFoundation.CFAttributedString) -> NSAttributedString {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSAttributedString::from_cf: NULL CFAttributedStringRef")
  }
}

///|
/// The toll-free bridged `CFMutableAttributedStringRef` of `self` (same object, +1 owned).
pub fn NSMutableAttributedString::to_cf(self : NSMutableAttributedString) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableAttributedString] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableAttributedString` view of a `CFMutableAttributedStringRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableAttributedString::from_cf(cf : @CoreFoundation.CFMutableAttributedString) -> NSMutableAttributedString {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableAttributedString::from_cf: NULL CFMutableAttributedStringRef")
  }
}

///|
/// The toll-free bridged `CFCharacterSetRef` of `self` (same object, +1 owned).
pub fn NSCharacterSet::to_cf(self : NSCharacterSet) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFCharacterSet] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSCharacterSet` view of a `CFCharacterSetRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSCharacterSet::from_cf(cf : @CoreFoundation.CFCharacterSet) -> NSCharacterSet {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSCharacterSet::from_cf: NULL CFCharacterSetRef")
  }
}

///|
/// The toll-free bridged `CFMutableCharacterSetRef` of `self` (same object, +1 owned).
pub fn NSMutableCharacterSet::to_cf(self : NSMutableCharacterSet) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFMutableCharacterSet] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSMutableCharacterSet` view of a `CFMutableCharacterSetRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSMutableCharacterSet::from_cf(cf : @CoreFoundation.CFMutableCharacterSet) -> NSMutableCharacterSet {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSMutableCharacterSet::from_cf: NULL CFMutableCharacterSetRef")
  }
}

///|
/// The toll-free bridged `CFLocaleRef` of `self` (same object, +1 owned).
pub fn NSLocale::to_cf(self : NSLocale) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFLocale] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSLocale` view of a `CFLocaleRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSLocale::from_cf(cf : @CoreFoundation.CFLocale) -> NSLocale {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSLocale::from_cf: NULL CFLocaleRef")
  }
}

///|
/// The toll-free bridged `CFTimeZoneRef` of `self` (same object, +1 owned).
pub fn NSTimeZone::to_cf(self : NSTimeZone) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFTimeZone] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSTimeZone` view of a `CFTimeZoneRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSTimeZone::from_cf(cf : @CoreFoundation.CFTimeZone) -> NSTimeZone {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSTimeZone::from_cf: NULL CFTimeZoneRef")
  }
}

///|
/// The toll-free bridged `CFCalendarRef` of `self` (same object, +1 owned).
pub fn NSCalendar::to_cf(self : NSCalendar) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFCalendar] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSCalendar` view of a `CFCalendarRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSCalendar::from_cf(cf : @CoreFoundation.CFCalendar) -> NSCalendar {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSCalendar::from_cf: NULL CFCalendarRef")
  }
}

///|
/// The toll-free bridged `CFReadStreamRef` of `self` (same object, +1 owned).
pub fn NSInputStream::to_cf(self : NSInputStream) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFReadStream] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSInputStream` view of a `CFReadStreamRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSInputStream::from_cf(cf : @CoreFoundation.CFReadStream) -> NSInputStream {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSInputStream::from_cf: NULL CFReadStreamRef")
  }
}

///|
/// The toll-free bridged `CFWriteStreamRef` of `self` (same object, +1 owned).
pub fn NSOutputStream::to_cf(self : NSOutputStream) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFWriteStream] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSOutputStream` view of a `CFWriteStreamRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSOutputStream::from_cf(cf : @CoreFoundation.CFWriteStream) -> NSOutputStream {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSOutputStream::from_cf: NULL CFWriteStreamRef")
  }
}

///|
/// The toll-free bridged `CFRunLoopTimerRef` of `self` (same object, +1 owned).
pub fn NSTimer::to_cf(self : NSTimer) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFRunLoopTimer] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSTimer` view of a `CFRunLoopTimerRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSTimer::from_cf(cf : @CoreFoundation.CFRunLoopTimer) -> NSTimer {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSTimer::from_cf: NULL CFRunLoopTimerRef")
  }
}

///|
/// The toll-free bridged `CFNullRef` of `self` (same object, +1 owned).
pub fn NSNull::to_cf(self : NSNull) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFNull] {
  @Objc2Runtime.bridge_to_cf(self).cast_unchecked()
}

///|
/// The `NSNull` view of a `CFNullRef` (same object, retained by the wrapper).
/// Aborts on NULL.
pub fn NSNull::from_cf(cf : @CoreFoundation.CFNull) -> NSNull {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSNull::from_cf: NULL CFNullRef")
  }
}

///|
/// `kCFBooleanTrue` / `kCFBooleanFalse` as an `NSNumber` (`__NSCFBoolean`).
pub fn NSNumber::from_cfboolean(cf : @CoreFoundation.CFBoolean) -> NSNumber {
  match @Objc2Runtime.bridge_from_cf(cf) {
    Some(o) => o
    None => abort("NSNumber::from_cfboolean: NULL CFBooleanRef")
  }
}

///|
pub impl ToNSString for @CoreFoundation.CFString with to_nsstring(self) {
  NSString::from_cf(self)
}

///|
pub impl ToNSString for @CoreFoundation.CFMutableString with to_nsstring(self) {
  NSMutableString::from_cf(self).as_nsstring()
}
