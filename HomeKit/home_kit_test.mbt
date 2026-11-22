///|
/// Black-box HomeKit. No objc2 `src/tests` (thin `lib.rs`).
/// iOS-only on this SDK (macOS has no HomeKit dylib): on macOS the classes
/// are absent and each test checks that and returns. On the iOS Simulator
/// the offline event / range / trigger-predicate value objects round-trip.
/// `HMHomeManager` is never created (TCC prompt + entitlement).
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn hk_present() -> Bool {
  @HomeKit.HMNumberRange::static_class() is Some(_)
}

///|
fn num(v : Double) -> @Foundation.NSNumber {
  @Foundation.NSNumber::new_f64(v)
}

///|
test "HMHomeManager presence matches the rest of HomeKit" {
  let cls = @Objc2Runtime.class_get(b"HMHomeManager")
  let mgr = @Objc2Runtime.adopt_class(cls) is Some(_)
  assert_eq(mgr, hk_present())
}

///|
test "HMNumberRange min / max" {
  guard hk_present() else { return }
  let r = @HomeKit.HMNumberRange::number_range_with_min_value_max_value(
      num(18.0),
      num(24.5),
    )
  assert_eq(need(r.min_value(), "min").as_f64(), 18.0)
  assert_eq(need(r.max_value(), "max").as_f64(), 24.5)
  let open = @HomeKit.HMNumberRange::number_range_with_min_value(num(5.0))
  assert_true(open.max_value() is None)
  assert_eq(need(open.min_value(), "min").as_f64(), 5.0)
}

///|
test "HMDurationEvent and HMMutableDurationEvent" {
  guard hk_present() else { return }
  let ev = @HomeKit.HMDurationEvent::alloc().init_with_duration(90.0)
  assert_eq(ev.duration(), 90.0)
  let m = @HomeKit.HMMutableDurationEvent::alloc().as_hmdurationevent().init_with_duration(
      10.0,
    )
  let mev = @HomeKit.HMMutableDurationEvent::from_object(m.as_object())
  mev.set_duration(42.0)
  assert_eq(mev.duration(), 42.0)
}

///|
test "HMCalendarEvent and HMSignificantTimeEvent" {
  guard hk_present() else { return }
  let comps = @Foundation.NSDateComponents::new()
  comps.set_hour(7L)
  comps.set_minute(30L)
  let cal = @HomeKit.HMCalendarEvent::alloc().init_with_fire_date_components(
      comps,
    )
  let got = cal.fire_date_components()
  assert_eq((got.hour(), got.minute()), (7L, 30L))

  let sunrise = need(@HomeKit.hm_significant_event_sunrise(), "sunrise")
  let offset = @Foundation.NSDateComponents::new()
  offset.set_minute(-15L)
  let sig = @HomeKit.HMSignificantTimeEvent::alloc().init_with_significant_event(
      sunrise,
      offset=offset,
    )
  assert_true(sig.significant_event() == sunrise)
  assert_eq(need(sig.offset(), "offset").minute(), -15L)
}

///|
test "HMEventTrigger predicates and HMPresenceEvent" {
  guard hk_present() else { return }
  let comps = @Foundation.NSDateComponents::new()
  comps.set_hour(22L)
  let pred = @HomeKit.HMEventTrigger::predicate_for_evaluating_trigger_occurring_after_date_with_components(
      comps,
    )
  assert_true(pred.predicate_format().length() > 0)
  let presence = @HomeKit.HMPresenceEvent::alloc().init_with_presence_event_type(
      @HomeKit.HMPresenceEventTypeFirstEntry,
      presence_user_type=@HomeKit.HMPresenceEventUserTypeHomeUsers,
    )
  assert_eq(presence.presence_event_type(), @HomeKit.HMPresenceEventTypeFirstEntry)
  assert_eq(
    presence.presence_user_type(),
    @HomeKit.HMPresenceEventUserTypeHomeUsers,
  )
  let ppred = @HomeKit.HMEventTrigger::predicate_for_evaluating_trigger_with_presence(
      presence,
    )
  assert_true(ppred.predicate_format().length() > 0)
}

///|
test "HomeKit constants" {
  assert_eq(@HomeKit.HMPresenceEventTypeFirstEntry, 3UL)
  assert_eq(@HomeKit.HMPresenceEventTypeAtHome, @HomeKit.HMPresenceEventTypeFirstEntry)
  assert_eq(@HomeKit.HMHomeManagerAuthorizationStatus::authorized().bits(), 4L)
  assert_eq(@HomeKit.HMErrorCodeUnexpectedError, -1L)
  guard hk_present() else { return }
  let power = need(@HomeKit.hm_characteristic_type_power_state(), "power")
  let bright = need(@HomeKit.hm_characteristic_type_brightness(), "brightness")
  assert_true(power != bright)
  assert_eq(
    need(@HomeKit.hm_error_domain(), "HMErrorDomain"),
    "HMErrorDomain",
  )
}