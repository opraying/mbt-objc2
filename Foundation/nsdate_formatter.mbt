///|
/// - **Overlay**: builder-values
///
/// Handwritten NSDateFormatter covers for ISO 8601 and MoonBit `String`
/// formatting/parsing.

///|
/// Create an `NSDateFormatter` configured for deterministic ISO 8601 UTC
/// timestamps (`yyyy-MM-dd'T'HH:mm:ss'Z'` with `en_US_POSIX` locale and GMT).
pub fn NSDateFormatter::iso8601() -> NSDateFormatter {
  let fmt = NSDateFormatter::new()
  fmt.set_locale(NSLocale::locale_with_locale_identifier("en_US_POSIX"))
  fmt.set_time_zone(NSTimeZone::time_zone_for_seconds_from_gmt(0L))
  fmt.set_date_format("yyyy-MM-dd'T'HH:mm:ss'Z'")
  fmt
}

///|
/// Format `date` as a MoonBit `String` (`-[NSDateFormatter stringFromDate:]`).
pub fn NSDateFormatter::format(self : NSDateFormatter, date : NSDate) -> String {
  self.string_from_date(date)
}

///|
/// Parse a MoonBit `String` into an `NSDate` (`-[NSDateFormatter dateFromString:]`).
pub fn NSDateFormatter::parse(
  self : NSDateFormatter,
  string : String,
) -> NSDate? {
  self.date_from_string(string)
}
