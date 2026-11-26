///|
/// Black-box MultipeerConnectivity. No objc2 `src/tests`. Offline objects
/// only — nothing advertises, browses or connects (no local-network
/// prompt): `MCPeerID` display name + NSSecureCoding round-trip,
/// `MCSession` configuration and `sendData:` to an unconnected peer
/// failing with `MCErrorNotConnected`, and unstarted advertiser / browser.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn peer(name : String) -> @MultipeerConnectivity.MCPeerID {
  @MultipeerConnectivity.MCPeerID::alloc().init_with_display_name(ns(name))
}

///|
test "MultipeerConnectivity constants" {
  assert_eq(@MultipeerConnectivity.MCEncryptionOptional, 0L)
  assert_eq(@MultipeerConnectivity.MCEncryptionRequired, 1L)
  assert_eq(@MultipeerConnectivity.MCEncryptionNone, 2L)
  assert_eq(@MultipeerConnectivity.MCErrorNotConnected, 1L)
  assert_eq(@MultipeerConnectivity.MCSessionStateConnected, 2L)
  assert_eq(@MultipeerConnectivity.MCSessionSendDataUnreliable, 1L)
  assert_eq(@MultipeerConnectivity.mc_error_domain(), Some("MCSession"))
}

///|
test "MCPeerID display name and NSSecureCoding round-trip" {
  let alice = peer("Alice")
  assert_eq(alice.display_name(), "Alice")
  // Two peers with the same name are still distinct identities.
  assert_false(alice.as_nsobject().is_equal(peer("Alice").as_nsobject()))
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
    alice.as_nsobject(),
    true,
  )
  let cls = need(@MultipeerConnectivity.MCPeerID::static_class(), "class")
  let back = @MultipeerConnectivity.MCPeerID::from_object(
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      cls,
      from_data=data,
    ).as_object(),
  )
  assert_eq(back.display_name(), "Alice")
  assert_true(back.as_nsobject().is_equal(alice.as_nsobject()))
}

///|
test "MCSession configuration and sendData without connection" {
  let me = peer("Me")
  let session = @MultipeerConnectivity.MCSession::alloc().init_with_peer_security_identity(
    me,
    None,
    encryption_preference=@MultipeerConnectivity.MCEncryptionRequired,
  )
  assert_eq(session.my_peer_id().display_name(), "Me")
  assert_eq(
    session.encryption_preference(),
    @MultipeerConnectivity.MCEncryptionRequired,
  )
  assert_eq(session.connected_peers().count(), 0UL)
  assert_true(session.security_identity() is None)
  let payload = @Foundation.NSData::from_bytes(b"hi")
  try
    session.send_data(
      payload,
      to_peers=@Foundation.NSArrayOf::from_array([peer("Stranger")]),
      with_mode=@MultipeerConnectivity.MCSessionSendDataReliable,
    )
  catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), "MCSession")
      assert_eq(e.code(), @MultipeerConnectivity.MCErrorNotConnected)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("sending to an unconnected peer must fail")
  }
}

///|
test "MCNearbyServiceAdvertiser / Browser configuration (not started)" {
  let me = peer("Host")
  let info = @Foundation.NSDictionaryOf::from_pairs([(ns("k"), ns("v"))])
  let adv = @MultipeerConnectivity.MCNearbyServiceAdvertiser::alloc().init_with_peer(
    me,
    discovery_info=Some(info),
    service_type=ns("objc2-test"),
  )
  assert_eq(adv.service_type(), "objc2-test")
  assert_eq(need(adv.discovery_info(), "discoveryInfo").count(), 1UL)
  assert_true(adv.my_peer_id().as_object() == me.as_object())
  let browser = @MultipeerConnectivity.MCNearbyServiceBrowser::alloc().init_with_peer(
    me,
    service_type=ns("objc2-test"),
  )
  assert_eq(browser.service_type(), "objc2-test")
  assert_true(browser.delegate() is None)
}
