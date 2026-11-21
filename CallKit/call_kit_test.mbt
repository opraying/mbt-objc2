///|
/// Black-box CallKit. No objc2 `src/tests` (lib.rs only). Offline value
/// objects: `CXHandle` equality, `CXCallUpdate` / `CXProviderConfiguration`
/// property round-trips, call actions keyed by UUID, `CXTransaction`
/// composition, `NSSecureCoding` round-trip of `CXStartCallAction`, and the
/// error domain / enum constants. No `CXProvider` / `CXCallController`
/// (need a VoIP entitlement and talk to callservicesd).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn handle(type_ : Int64, value : String) -> @CallKit.CXHandle {
  need(
    need(@CallKit.CXHandle::alloc(), "alloc").init_with_type_value(
      type_,
      @Foundation.NSString::of(value),
    ),
    "CXHandle init",
  )
}

///|
test "CXHandle type, value, and isEqualToHandle:" {
  let a = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550100")
  assert_eq(a.type_(), @CallKit.CXHandleTypePhoneNumber)
  assert_eq(need(a.value(), "value").to_str(), "+15555550100")
  let same = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550100")
  let other_type = handle(@CallKit.CXHandleTypeEmailAddress, "+15555550100")
  let other_value = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550199")
  assert_true(a.is_equal_to_handle(same))
  assert_false(a.is_equal_to_handle(other_type))
  assert_false(a.is_equal_to_handle(other_value))
}

///|
test "CXCallUpdate property round-trip" {
  let update = need(@CallKit.CXCallUpdate::new(), "CXCallUpdate")
  assert_true(update.remote_handle() is None)
  update.set_remote_handle(Some(handle(@CallKit.CXHandleTypeGeneric, "alice")))
  assert_eq(
    need(need(update.remote_handle(), "remoteHandle").value(), "value").to_str(),
    "alice",
  )
  update.set_localized_caller_name(Some(@Foundation.NSString::of("Alice")))
  assert_eq(need(update.localized_caller_name(), "name").to_str(), "Alice")
  update.set_has_video(true)
  assert_true(update.has_video())
  update.set_supports_holding(false)
  assert_false(update.supports_holding())
  update.set_supports_dtmf(true)
  assert_true(update.supports_dtmf())
  update.set_supports_grouping(true)
  assert_true(update.supports_grouping())
  update.set_supports_ungrouping(false)
  assert_false(update.supports_ungrouping())
  update.set_localized_caller_name(None)
  assert_true(update.localized_caller_name() is None)
}

///|
test "CXProviderConfiguration property round-trip" {
  let config = need(@CallKit.CXProviderConfiguration::new(), "config")
  config.set_maximum_call_groups(3UL)
  assert_eq(config.maximum_call_groups(), 3UL)
  config.set_maximum_calls_per_call_group(2UL)
  assert_eq(config.maximum_calls_per_call_group(), 2UL)
  config.set_supports_video(true)
  assert_true(config.supports_video())
  config.set_includes_calls_in_recents(false)
  assert_false(config.includes_calls_in_recents())
  config.set_includes_calls_in_recents(true)
  assert_true(config.includes_calls_in_recents())
}

///|
test "CXStartCallAction and CXSetHeld / Muted / DTMF actions keep their call UUID" {
  let uuid = need(@Foundation.NSUUID::random(), "uuid")
  let start = need(
    need(@CallKit.CXStartCallAction::alloc(), "alloc").init_with_call_uuid_handle(
      uuid,
      handle(@CallKit.CXHandleTypeEmailAddress, "bob@example.com"),
    ),
    "CXStartCallAction",
  )
  assert_eq(
    need(start.as_cxcallaction().call_uuid(), "callUUID").to_str(),
    uuid.to_str(),
  )
  assert_eq(
    need(need(start.handle(), "handle").value(), "value").to_str(),
    "bob@example.com",
  )
  start.set_video(true)
  assert_true(start.is_video())
  start.set_contact_identifier(Some(@Foundation.NSString::of("contact-1")))
  assert_eq(need(start.contact_identifier(), "contactIdentifier").to_str(), "contact-1")
  let base = start.as_cxaction()
  assert_false(base.is_complete())
  assert_true(base.uuid() is Some(_))

  let held = need(
    need(@CallKit.CXSetHeldCallAction::alloc(), "alloc").init_with_call_uuid_on_hold(
      uuid, true,
    ),
    "CXSetHeldCallAction",
  )
  assert_true(held.is_on_hold())
  held.set_on_hold(false)
  assert_false(held.is_on_hold())

  let muted = need(
    need(@CallKit.CXSetMutedCallAction::alloc(), "alloc").init_with_call_uuid_muted(
      uuid, true,
    ),
    "CXSetMutedCallAction",
  )
  assert_true(muted.is_muted())

  let dtmf = need(
    need(@CallKit.CXPlayDTMFCallAction::alloc(), "alloc").init_with_call_uuid_digits_type(
      uuid,
      @Foundation.NSString::of("123#"),
      @CallKit.CXPlayDTMFCallActionTypeSoftPause,
    ),
    "CXPlayDTMFCallAction",
  )
  assert_eq(need(dtmf.digits(), "digits").to_str(), "123#")
  assert_eq(dtmf.type_(), @CallKit.CXPlayDTMFCallActionTypeSoftPause)
  dtmf.set_type(@CallKit.CXPlayDTMFCallActionTypeHardPause)
  assert_eq(dtmf.type_(), @CallKit.CXPlayDTMFCallActionTypeHardPause)

  let group = need(
    need(@CallKit.CXSetGroupCallAction::alloc(), "alloc").init_with_call_uuid_call_uuid_to_group_with(
      uuid, None,
    ),
    "CXSetGroupCallAction",
  )
  assert_true(group.call_uuid_to_group_with() is None)
  group.set_call_uuid_to_group_with(Some(uuid))
  assert_eq(need(group.call_uuid_to_group_with(), "group").to_str(), uuid.to_str())
}

///|
test "CXTransaction collects actions" {
  let uuid = need(@Foundation.NSUUID::random(), "uuid")
  let end = need(
    need(@CallKit.CXEndCallAction::alloc(), "alloc")
    .as_cxcallaction()
    .init_with_call_uuid(uuid),
    "CXEndCallAction",
  )
  let tx = need(
    need(@CallKit.CXTransaction::alloc(), "alloc").init_with_action(
      end.as_cxaction(),
    ),
    "CXTransaction",
  )
  assert_eq(need(tx.actions(), "actions").len(), 1)
  assert_false(tx.is_complete())
  let muted = need(
    need(@CallKit.CXSetMutedCallAction::alloc(), "alloc").init_with_call_uuid_muted(
      uuid, false,
    ),
    "CXSetMutedCallAction",
  )
  tx.add_action(muted.as_cxaction())
  assert_eq(need(tx.actions(), "actions").len(), 2)
  assert_true(tx.uuid() is Some(_))
}

///|
test "CXStartCallAction NSSecureCoding round-trip" {
  let uuid = need(@Foundation.NSUUID::random(), "uuid")
  let start = need(
    need(@CallKit.CXStartCallAction::alloc(), "alloc").init_with_call_uuid_handle(
      uuid,
      handle(@CallKit.CXHandleTypePhoneNumber, "+15555550123"),
    ),
    "CXStartCallAction",
  )
  start.set_video(true)
  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      start.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive returned nil")
  }
  let obj = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      @CallKit.CXStartCallAction::class(),
      data,
    ) {
    Some(o) => o
    None => abort("unarchive returned nil")
  }
  let back : @CallKit.CXStartCallAction = need(
    @Objc2Runtime.cast(obj),
    "cast CXStartCallAction",
  )
  assert_eq(
    need(back.as_cxcallaction().call_uuid(), "callUUID").to_str(),
    uuid.to_str(),
  )
  assert_true(back.is_video())
  let h = need(back.handle(), "handle")
  assert_eq(h.type_(), @CallKit.CXHandleTypePhoneNumber)
  assert_eq(need(h.value(), "value").to_str(), "+15555550123")
}

///|
test "CallKit error domains and enum constants" {
  assert_eq(need(@CallKit.cx_error_domain(), "CXErrorDomain").to_str(), "com.apple.CallKit.error")
  assert_eq(
    need(@CallKit.cx_error_domain_incoming_call(), "incoming").to_str(),
    "com.apple.CallKit.error.incomingcall",
  )
  assert_eq(
    need(@CallKit.cx_error_domain_request_transaction(), "tx").to_str(),
    "com.apple.CallKit.error.requesttransaction",
  )
  assert_eq(@CallKit.CXHandleTypeGeneric, 1L)
  assert_eq(@CallKit.CXHandleTypeEmailAddress, 3L)
  assert_eq(@CallKit.CXCallEndedReasonDeclinedElsewhere, 5L)
  assert_eq(@CallKit.CXErrorCodeRequestTransactionErrorCallIsProtected, 8L)
  assert_eq(@CallKit.CXCallDirectoryEnabledStatusEnabled, 2L)
}