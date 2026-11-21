///|
/// Black-box PushToTalk. No objc2 `src/tests`. iOS-only: on macOS the
/// classes are not registered. Offline value objects
/// (`PTChannelDescriptor`, `PTParticipant`, `PTPushResult`), error domains,
/// and enum values. `PTChannelManager` needs the push-to-talk entitlement and
/// background mode and is never instantiated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "PushToTalk enum values match the SDK headers" {
  assert_eq(@PushToTalk.PTChannelJoinReasonChannelRestoration, 1L)
  assert_eq(@PushToTalk.PTChannelLeaveReasonSystemPolicy, 3L)
  assert_eq(@PushToTalk.PTChannelTransmitRequestSourceHandsfreeButton, 3L)
  assert_eq(@PushToTalk.PTServiceStatusUnavailable, 2L)
  assert_eq(@PushToTalk.PTTransmissionModeFullDuplex, 0L)
  assert_eq(@PushToTalk.PTTransmissionModeHalfDuplex, 1L)
  assert_eq(@PushToTalk.PTTransmissionModeListenOnly, 2L)
  assert_eq(@PushToTalk.PTInstantiationErrorMissingEntitlement, 4L)
  assert_eq(@PushToTalk.PTChannelErrorTransmissionNotAllowed, 9L)
}

///|
test "PTChannelDescriptor and PTParticipant initWithName:image: (iOS)" {
  if @PushToTalk.PTChannelDescriptor::static_class() is None {
    assert_true(@PushToTalk.PTParticipant::static_class() is None)
    return
  }
  let desc = need(
    need(@PushToTalk.PTChannelDescriptor::alloc(), "alloc").init_with_name_image(
      @Foundation.NSString::of("Ops channel"),
      None,
    ),
    "PTChannelDescriptor init",
  )
  assert_eq(need(desc.name(), "name").to_str(), "Ops channel")
  assert_true(desc.image() is None)
  let who = need(
    need(@PushToTalk.PTParticipant::alloc(), "alloc").init_with_name_image(
      @Foundation.NSString::of("Dispatcher"),
      None,
    ),
    "PTParticipant init",
  )
  assert_eq(need(who.name(), "name").to_str(), "Dispatcher")
  assert_true(who.image() is None)
}

///|
test "PTPushResult factories and error domains (iOS)" {
  if @PushToTalk.PTPushResult::static_class() is None {
    return
  }
  let leave = need(
    @PushToTalk.PTPushResult::leave_channel_push_result(),
    "leaveChannelPushResult",
  )
  let who = need(
    need(@PushToTalk.PTParticipant::alloc(), "alloc").init_with_name_image(
      @Foundation.NSString::of("Remote"),
      None,
    ),
    "PTParticipant init",
  )
  let active = need(
    @PushToTalk.PTPushResult::push_result_for_active_remote_participant(who),
    "pushResultForActiveRemoteParticipant:",
  )
  let cls = need(@PushToTalk.PTPushResult::static_class(), "PTPushResult class")
  assert_true(leave.as_nsobject().is_kind_of_class(cls))
  assert_true(active.as_nsobject().is_kind_of_class(cls))
  assert_eq(
    need(@PushToTalk.pt_instantiation_error_domain(), "PTInstantiationErrorDomain").to_str(),
    "com.apple.pushtotalk.instantiation",
  )
  assert_eq(
    need(@PushToTalk.pt_channel_error_domain(), "PTChannelErrorDomain").to_str(),
    "com.apple.pushtotalk.channel",
  )
}