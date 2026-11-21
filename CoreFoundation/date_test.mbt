// Dates and time zones.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "date: system_time_roundtrip" {
  // SystemTime <-> CFDate maps to Unix seconds <-> CFDate (cf_date_from_unix).
  let alloc = @CoreFoundation.cf_null()
  let date1 = need(
    @CoreFoundation.cf_date_create(
      alloc,
      @CoreFoundation.cf_absolute_time_get_current(),
    ),
    "date1",
  )
  let at1 = @CoreFoundation.cf_date_get_absolute_time(date1.raw())
  let unix = at1 + @CoreFoundation.CF_ABSOLUTE_TIME_INTERVAL_SINCE_1970
  let date2 = need(@CoreFoundation.cf_date_from_unix(unix), "date2")
  let diff = at1 - @CoreFoundation.cf_date_get_absolute_time(date2.raw())
  assert_true(diff.abs() <= 1.0)
  date1.release_now()
  date2.release_now()
}

///|
test "date: system_time_from_odd" {
  // Ten seconds before the Unix epoch.
  let d = need(@CoreFoundation.cf_date_from_unix(-10.0), "d")
  assert_eq(
    @CoreFoundation.cf_date_get_absolute_time(d.raw()),
    -10.0 - @CoreFoundation.CF_ABSOLUTE_TIME_INTERVAL_SINCE_1970,
  )
  d.release_now()
}

// ------------------------------------------------------------ dictionary.rs

///|
test "timezone: cmp" {
  let system = need(@CoreFoundation.cf_time_zone_copy_system(), "system")
  let default = need(@CoreFoundation.cf_time_zone_copy_default(), "default")
  assert_true(system == default)
  assert_eq(
    port_to_string(@CoreFoundation.cf_time_zone_get_name(system.raw())),
    port_to_string(@CoreFoundation.cf_time_zone_get_name(default.raw())),
  )
  system.release_now()
  default.release_now()
}

// ------------------------------------------------------------ url.rs