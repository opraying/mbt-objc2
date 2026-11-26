///|
/// Black-box EventKit. Offline `EKRecurrenceEnd`, `EKRecurrenceDayOfWeek`,
/// `EKRecurrenceRule`, `EKAlarm`, `EKStructuredLocation`, and
/// `EKVirtualConference*` descriptor round-trips. Avoids `EKEventStore::new`
/// or `requestFullAccess*` which prompt Calendar TCC permission dialogs.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "EKRecurrenceEnd, EKRecurrenceDayOfWeek, and EKRecurrenceRule round-trip" {
  let end_count = @EventKit.EKRecurrenceEnd::recurrence_end_with_occurrence_count(
    10UL,
  )
  assert_eq(end_count.occurrence_count(), 10UL)

  let target_date = @Foundation.NSDate::date_with_time_interval_since1970(
    1800000000.0,
  )
  let end_date_obj = @EventKit.EKRecurrenceEnd::recurrence_end_with_end_date(
    target_date,
  )
  let got_end_date = need(end_date_obj.end_date(), "end_date")
  assert_eq(got_end_date.time_interval_since1970(), 1800000000.0)

  // EKRecurrenceDayOfWeek (2 = Monday, week 3)
  let dow1 = @EventKit.EKRecurrenceDayOfWeek::day_of_week(2L)
  assert_eq(dow1.day_of_the_week(), 2L)
  assert_eq(dow1.week_number(), 0L)

  let dow2 = @EventKit.EKRecurrenceDayOfWeek::day_of_week_week_number(6L, 3L)
  assert_eq(dow2.day_of_the_week(), 6L)
  assert_eq(dow2.week_number(), 3L)

  // EKRecurrenceRule (1 = Weekly, interval 2)
  let rule_alloc = @EventKit.EKRecurrenceRule::alloc()
  let rule = rule_alloc.init_recurrence_with_frequency(
    1L,
    interval=2L,
    end=end_count,
  )
  assert_eq(rule.frequency(), 1L)
  assert_eq(rule.interval(), 2L)
  let got_end = need(rule.recurrence_end(), "rule.recurrence_end")
  assert_eq(got_end.occurrence_count(), 10UL)
  assert_true(rule.calendar_identifier().length() > 0)
}

///|
test "EKAlarm and EKStructuredLocation property round-trips" {
  let alarm = @EventKit.EKAlarm::alarm_with_relative_offset(-900.0)
  assert_eq(alarm.relative_offset(), -900.0)
  alarm.set_relative_offset(-300.0)
  assert_eq(alarm.relative_offset(), -300.0)

  let loc = @EventKit.EKStructuredLocation::location_with_title(
    @Foundation.NSString::of("Apple Park"),
  )
  assert_eq(need(loc.title(), "loc.title"), "Apple Park")
  loc.set_radius(150.0)
  assert_eq(loc.radius(), 150.0)

  alarm.set_structured_location(Some(loc))
  alarm.set_proximity(1L) // EKAlarmProximityEnter
  assert_eq(alarm.proximity(), 1L)
  let got_loc = need(alarm.structured_location(), "alarm.structured_location")
  assert_eq(need(got_loc.title(), "got_loc.title"), "Apple Park")
  assert_eq(got_loc.radius(), 150.0)

  alarm.set_email_address(Some(@Foundation.NSString::of("notify@example.com")))
  assert_eq(
    need(alarm.email_address(), "alarm.email_address"),
    "notify@example.com",
  )
  alarm.set_sound_name(Some(@Foundation.NSString::of("Basso")))
  assert_eq(need(alarm.sound_name(), "alarm.sound_name"), "Basso")
}

///|
test "EKVirtualConferenceDescriptor, URLDescriptor, RoomTypeDescriptor, and authorizationStatus" {
  let room_alloc = @EventKit.EKVirtualConferenceRoomTypeDescriptor::alloc()
  let room_id = @Foundation.NSString::of("room-main")
  let room = room_alloc.init_with_title(
    @Foundation.NSString::of("Main Conference Room"),
    identifier=room_id,
  )
  assert_eq(room.title(), "Main Conference Room")
  assert_eq(room.identifier(), "room-main")

  let url = need(
    @Foundation.NSURL::url_with_string(
      @Foundation.NSString::of("https://meet.example.com/objc2"),
    ),
    "NSURL",
  )
  let url_desc_alloc = @EventKit.EKVirtualConferenceURLDescriptor::alloc()
  let url_desc = url_desc_alloc.init_with_title(
    Some(@Foundation.NSString::of("Join Video Call")),
    url~,
  )
  assert_eq(need(url_desc.title(), "url_desc.title"), "Join Video Call")
  assert_eq(
    need(url_desc.url().absolute_string(), "abs"),
    "https://meet.example.com/objc2",
  )

  let conf_alloc = @EventKit.EKVirtualConferenceDescriptor::alloc()
  let conf = conf_alloc.init_with_title(
    Some(@Foundation.NSString::of("Team Sync")),
    url_descriptors=@Foundation.NSArrayOf::from_array([url_desc]),
    conference_details=@Foundation.NSString::of("Dial-in passcode: 1234"),
  )
  assert_eq(need(conf.title(), "conf.title"), "Team Sync")
  assert_eq(conf.url_descriptors().count(), 1UL)
  assert_eq(
    need(conf.conference_details(), "conf.conference_details"),
    "Dial-in passcode: 1234",
  )

  // Preflight authorization status check (never prompts UI)
  let status = @EventKit.EKEventStore::authorization_status_for_entity_type(0UL)
  assert_true(status.0 >= 0L && status.0 <= 5L)
}
