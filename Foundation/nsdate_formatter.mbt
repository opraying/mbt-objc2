///|
/// Handwritten NSDateFormatter covers for ISO 8601 and MoonBit `String`
/// formatting/parsing.

///|
/// Create an `NSDateFormatter` configured for deterministic ISO 8601 UTC
/// timestamps (`yyyy-MM-dd'T'HH:mm:ss'Z'` with `en_US_POSIX` locale and GMT).
pub fn NSDateFormatter::iso8601() -> NSDateFormatter? {
  match NSDateFormatter::new() {
    None => None
    Some(fmt) => {
      match NSLocale::locale_with_locale_identifier(NSString::of("en_US_POSIX")) {
        Some(loc) => fmt.set_locale(loc)
        None => ()
      }
      match NSTimeZone::time_zone_for_seconds_from_gmt(0L) {
        Some(tz) => fmt.set_time_zone(tz)
        None => ()
      }
      fmt.set_date_format(NSString::of("yyyy-MM-dd'T'HH:mm:ss'Z'"))
      Some(fmt)
    }
  }
}

///|
/// Format `date` as a MoonBit `String` (`-[NSDateFormatter stringFromDate:]`).
pub fn NSDateFormatter::format(self : NSDateFormatter, date : NSDate) -> String {
  match self.string_from_date(date) {
    Some(s) => s.to_str()
    None => ""
  }
}

///|
/// Parse a MoonBit `String` into an `NSDate` (`-[NSDateFormatter dateFromString:]`).
pub fn NSDateFormatter::parse(self : NSDateFormatter, string : String) -> NSDate? {
  self.date_from_string(NSString::of(string))
}
