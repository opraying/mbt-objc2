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
  need(@Foundation.NSData::from_bytes(b), "NSData")
}

///|
fn partial_ip(addr : Bytes, mask : Bytes) -> @AVRouting.AVCustomRoutingPartialIP {
  let alloc = need(
    @AVRouting.AVCustomRoutingPartialIP::alloc(),
    "AVCustomRoutingPartialIP::alloc",
  )
  need(alloc.init_with_address_mask(data(addr), data(mask)), "initWithAddress:mask:")
}

///|
test "AVCustomRoutingPartialIP address and mask round-trip" {
  let ip = partial_ip(b"\xC0\xA8\x01\x00", b"\xFF\xFF\xFF\x00")
  assert_eq(need(ip.address(), "address").to_bytes(), b"\xC0\xA8\x01\x00")
  assert_eq(need(ip.mask(), "mask").to_bytes(), b"\xFF\xFF\xFF\x00")
}

///|
test "AVCustomRoutingActionItem type and override title round-trip" {
  let item = need(
    @AVRouting.AVCustomRoutingActionItem::new(),
    "AVCustomRoutingActionItem",
  )
  let ut = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(
      @Foundation.NSString::of("public.audio"),
    ),
    "UTType public.audio",
  )
  item.set_type(ut)
  item.set_override_title(Some(@Foundation.NSString::of("Play on Speaker")))
  assert_eq(
    need(need(item.type_(), "type").identifier(), "identifier").to_str(),
    "public.audio",
  )
  assert_eq(
    need(item.override_title(), "overrideTitle").to_str(),
    "Play on Speaker",
  )
  item.set_override_title(None)
  assert_true(item.override_title() is None)
}

///|
test "AVCustomRoutingController fresh state and delegate" {
  let ctl = need(
    @AVRouting.AVCustomRoutingController::new(),
    "AVCustomRoutingController",
  )
  // Outside a routing extension nothing is authorized or known. The
  // knownRouteIPs / customActionItems setters do not persist there either
  // (checked with a plain Objective-C probe on the Simulator).
  assert_eq(need(ctl.authorized_routes(), "authorizedRoutes").len(), 0)
  assert_true(ctl.delegate() is None)
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  ctl.set_delegate(Some(@AVRouting.AVCustomRoutingControllerDelegate::from_object(delegate.as_object())))
  assert_true(need(ctl.delegate(), "delegate back").as_object() == delegate.as_object())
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
    name.to_str(),
    "AVCustomRoutingControllerAuthorizedRoutesDidChangeNotification",
  )
  assert_true(@AVRouting.AVCustomDeviceRoute::static_class() is Some(_))
  assert_true(@AVRouting.AVCustomRoutingEvent::static_class() is Some(_))
}