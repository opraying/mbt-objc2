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
  let desc = @PushToTalk.PTChannelDescriptor::alloc().init_with_name(
    @Foundation.NSString::of("Ops channel"),
  )
  assert_eq(desc.name(), "Ops channel")
  assert_true(desc.image() is None)
  let who = @PushToTalk.PTParticipant::alloc().init_with_name(
    @Foundation.NSString::of("Dispatcher"),
  )
  assert_eq(who.name(), "Dispatcher")
  assert_true(who.image() is None)
}

///|
test "PTPushResult factories and error domains (iOS)" {
  if @PushToTalk.PTPushResult::static_class() is None {
    return
  }
  let leave = @PushToTalk.PTPushResult::leave_channel_push_result()
  let who = @PushToTalk.PTParticipant::alloc().init_with_name(
    @Foundation.NSString::of("Remote"),
  )
  let active = @PushToTalk.PTPushResult::push_result_for_active_remote_participant(
    who,
  )
  let cls = need(@PushToTalk.PTPushResult::static_class(), "PTPushResult class")
  assert_true(leave.as_nsobject().is_kind_of_class(cls))
  assert_true(active.as_nsobject().is_kind_of_class(cls))
  assert_eq(
    need(
      @PushToTalk.pt_instantiation_error_domain(),
      "PTInstantiationErrorDomain",
    ),
    "com.apple.pushtotalk.instantiation",
  )
  assert_eq(
    need(@PushToTalk.pt_channel_error_domain(), "PTChannelErrorDomain"),
    "com.apple.pushtotalk.channel",
  )
}
