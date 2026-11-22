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
  @CallKit.CXHandle::alloc().init_with_type(
      type_,
      value=@Foundation.NSString::of(value),
    )
}

///|
test "CXHandle type, value, and isEqualToHandle:" {
  let a = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550100")
  assert_eq(a.type_(), @CallKit.CXHandleTypePhoneNumber)
  assert_eq(a.value(), "+15555550100")
  let same = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550100")
  let other_type = handle(@CallKit.CXHandleTypeEmailAddress, "+15555550100")
  let other_value = handle(@CallKit.CXHandleTypePhoneNumber, "+15555550199")
  assert_true(a.is_equal_to_handle(same))
  assert_false(a.is_equal_to_handle(other_type))
  assert_false(a.is_equal_to_handle(other_value))
}

///|
test "CXCallUpdate property round-trip" {
  let update = @CallKit.CXCallUpdate::new()
  assert_true(update.remote_handle() is None)
  update.set_remote_handle(Some(handle(@CallKit.CXHandleTypeGeneric, "alice")))
  assert_eq(
    need(update.remote_handle(), "remoteHandle").value(),
    "alice",
  )
  update.set_localized_caller_name(Some(@Foundation.NSString::of("Alice")))
  assert_eq(need(update.localized_caller_name(), "name"), "Alice")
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
  let config = @CallKit.CXProviderConfiguration::new()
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
  let uuid = @Foundation.NSUUID::random()
  let start = @CallKit.CXStartCallAction::alloc().init_with_call_uuid(
      uuid,
      handle=handle(@CallKit.CXHandleTypeEmailAddress, "bob@example.com"),
    )
  assert_eq(
    start.as_cxcallaction().call_uuid().to_str(),
    uuid.to_str(),
  )
  assert_eq(
    start.handle().value(),
    "bob@example.com",
  )
  start.set_video(true)
  assert_true(start.is_video())
  start.set_contact_identifier(Some(@Foundation.NSString::of("contact-1")))
  assert_eq(need(start.contact_identifier(), "contactIdentifier"), "contact-1")
  let base = start.as_cxaction()
  assert_false(base.is_complete())
  ignore(base.uuid())

  let held = @CallKit.CXSetHeldCallAction::alloc().init_with_call_uuid(
      uuid,
      on_hold=true,
    )
  assert_true(held.is_on_hold())
  held.set_on_hold(false)
  assert_false(held.is_on_hold())

  let muted = @CallKit.CXSetMutedCallAction::alloc().init_with_call_uuid(
      uuid,
      muted=true,
    )
  assert_true(muted.is_muted())

  let dtmf = @CallKit.CXPlayDTMFCallAction::alloc().init_with_call_uuid(
      uuid,
      digits=@Foundation.NSString::of("123#"),
      type_=@CallKit.CXPlayDTMFCallActionTypeSoftPause,
    )
  assert_eq(dtmf.digits(), "123#")
  assert_eq(dtmf.type_(), @CallKit.CXPlayDTMFCallActionTypeSoftPause)
  dtmf.set_type(@CallKit.CXPlayDTMFCallActionTypeHardPause)
  assert_eq(dtmf.type_(), @CallKit.CXPlayDTMFCallActionTypeHardPause)

  let group = @CallKit.CXSetGroupCallAction::alloc().init_with_call_uuid(
      uuid,
    )
  assert_true(group.call_uuid_to_group_with() is None)
  group.set_call_uuid_to_group_with(Some(uuid))
  assert_eq(need(group.call_uuid_to_group_with(), "group").to_str(), uuid.to_str())
}

///|
test "CXTransaction collects actions" {
  let uuid = @Foundation.NSUUID::random()
  let end = @CallKit.CXEndCallAction::alloc()
    .as_cxcallaction()
    .init_with_call_uuid(uuid)
  let tx = @CallKit.CXTransaction::alloc().init_with_action(
      end.as_cxaction(),
    )
  assert_eq(tx.actions().len(), 1)
  assert_false(tx.is_complete())
  let muted = @CallKit.CXSetMutedCallAction::alloc().init_with_call_uuid(
      uuid,
      muted=false,
    )
  tx.add_action(muted.as_cxaction())
  assert_eq(tx.actions().len(), 2)
  ignore(tx.uuid())
}

///|
test "CXStartCallAction NSSecureCoding round-trip" {
  let uuid = @Foundation.NSUUID::random()
  let start = @CallKit.CXStartCallAction::alloc().init_with_call_uuid(
      uuid,
      handle=handle(@CallKit.CXHandleTypePhoneNumber, "+15555550123"),
    )
  start.set_video(true)
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
      start.as_nsobject(),
      true,
    )
  let obj = @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      @CallKit.CXStartCallAction::class(),
      from_data=data,
    )
  let back : @CallKit.CXStartCallAction = need(
    @Objc2Runtime.cast(obj),
    "cast CXStartCallAction",
  )
  assert_eq(
    back.as_cxcallaction().call_uuid().to_str(),
    uuid.to_str(),
  )
  assert_true(back.is_video())
  let h = back.handle()
  assert_eq(h.type_(), @CallKit.CXHandleTypePhoneNumber)
  assert_eq(h.value(), "+15555550123")
}

///|
test "CallKit error domains and enum constants" {
  assert_eq(need(@CallKit.cx_error_domain(), "CXErrorDomain"), "com.apple.CallKit.error")
  assert_eq(
    need(@CallKit.cx_error_domain_incoming_call(), "incoming"),
    "com.apple.CallKit.error.incomingcall",
  )
  assert_eq(
    need(@CallKit.cx_error_domain_request_transaction(), "tx"),
    "com.apple.CallKit.error.requesttransaction",
  )
  assert_eq(@CallKit.CXHandleTypeGeneric, 1L)
  assert_eq(@CallKit.CXHandleTypeEmailAddress, 3L)
  assert_eq(@CallKit.CXCallEndedReasonDeclinedElsewhere, 5L)
  assert_eq(@CallKit.CXErrorCodeRequestTransactionErrorCallIsProtected, 8L)
  assert_eq(@CallKit.CXCallDirectoryEnabledStatusEnabled, 2L)
}