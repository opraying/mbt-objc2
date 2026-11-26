///|
/// Black-box AVRouting. No objc2 `src/tests`. Offline
/// `AVCustomRoutingController` fresh state + delegate, `AVCustomRoutingPartialIP` address/mask round-trip,
/// `AVCustomRoutingActionItem` UTType + title, event-reason constants, and the
/// authorized-routes notification name. No `/* skip */` in the emit.
/// The API is `API_UNAVAILABLE(macos)` (classes still resolve there); the
/// same tests run on ios-sim.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn data(b : Bytes) -> @Foundation.NSData {
  @Foundation.NSData::from_bytes(b)
}

///|
fn partial_ip(
  addr : Bytes,
  mask : Bytes,
) -> @AVRouting.AVCustomRoutingPartialIP {
  let alloc = @AVRouting.AVCustomRoutingPartialIP::alloc()
  alloc.init_with_address(data(addr), mask=data(mask))
}

///|
test "AVCustomRoutingPartialIP address and mask round-trip" {
  let ip = partial_ip(b"\xC0\xA8\x01\x00", b"\xFF\xFF\xFF\x00")
  assert_eq(ip.address().to_bytes(), b"\xC0\xA8\x01\x00")
  assert_eq(ip.mask().to_bytes(), b"\xFF\xFF\xFF\x00")
}

///|
test "AVCustomRoutingActionItem type and override title round-trip" {
  let item = @AVRouting.AVCustomRoutingActionItem::new()
  let ut = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(
      @Foundation.NSString::of("public.audio"),
    ),
    "UTType public.audio",
  )
  item.set_type(ut)
  item.set_override_title(Some(@Foundation.NSString::of("Play on Speaker")))
  assert_eq(item.type_().identifier(), "public.audio")
  assert_eq(need(item.override_title(), "overrideTitle"), "Play on Speaker")
  item.set_override_title(None)
  assert_true(item.override_title() is None)
}

///|
test "AVCustomRoutingController fresh state and delegate" {
  let ctl = @AVRouting.AVCustomRoutingController::new()
  // Outside a routing extension nothing is authorized or known. The
  // knownRouteIPs / customActionItems setters do not persist there either
  // (checked with a plain Objective-C probe on the Simulator).
  assert_eq(ctl.authorized_routes().len(), 0)
  assert_true(ctl.delegate() is None)
  let delegate = @Foundation.NSObject::new()
  ctl.set_delegate(
    Some(
      @AVRouting.AVCustomRoutingControllerDelegate::from_object(
        delegate.as_object(),
      ),
    ),
  )
  assert_true(
    need(ctl.delegate(), "delegate back").as_object() == delegate.as_object(),
  )
  ctl.set_delegate(None)
  assert_true(ctl.delegate() is None)
}

///|
test "AVCustomRoutingEvent reasons and notification name" {
  // AVCustomRoutingEventReason (AVCustomRoutingEvent.h)
  assert_eq(@AVRouting.AVCustomRoutingEventReasonActivate, 0L)
  assert_eq(@AVRouting.AVCustomRoutingEventReasonDeactivate, 1L)
  assert_eq(@AVRouting.AVCustomRoutingEventReasonReactivate, 2L)
  let name = need(
    @AVRouting.av_custom_routing_controller_authorized_routes_did_change_notification(),
    "AVCustomRoutingControllerAuthorizedRoutesDidChangeNotification",
  )
  assert_eq(
    name, "AVCustomRoutingControllerAuthorizedRoutesDidChangeNotification",
  )
  assert_true(@AVRouting.AVCustomDeviceRoute::static_class() is Some(_))
  assert_true(@AVRouting.AVCustomRoutingEvent::static_class() is Some(_))
}
