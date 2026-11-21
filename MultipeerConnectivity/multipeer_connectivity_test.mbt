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
  need(
    need(@MultipeerConnectivity.MCPeerID::alloc(), "alloc").init_with_display_name(
      ns(name),
    ),
    "initWithDisplayName:",
  )
}

///|
test "MultipeerConnectivity constants" {
  assert_eq(@MultipeerConnectivity.MCEncryptionOptional, 0L)
  assert_eq(@MultipeerConnectivity.MCEncryptionRequired, 1L)
  assert_eq(@MultipeerConnectivity.MCEncryptionNone, 2L)
  assert_eq(@MultipeerConnectivity.MCErrorNotConnected, 1L)
  assert_eq(@MultipeerConnectivity.MCSessionStateConnected, 2L)
  assert_eq(@MultipeerConnectivity.MCSessionSendDataUnreliable, 1L)
  assert_eq(need(@MultipeerConnectivity.mc_error_domain(), "MCErrorDomain").to_str(), "MCSession")
}

///|
test "MCPeerID display name and NSSecureCoding round-trip" {
  let alice = peer("Alice")
  assert_eq(need(alice.display_name(), "displayName").to_str(), "Alice")
  // Two peers with the same name are still distinct identities.
  assert_false(alice.as_nsobject().is_equal(peer("Alice").as_nsobject()))
  let data = need(
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      alice.as_nsobject(),
      true,
    ),
    "archive MCPeerID",
  )
  let cls = need(@MultipeerConnectivity.MCPeerID::static_class(), "class")
  let back = @MultipeerConnectivity.MCPeerID::from_object(
    need(
      @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
        cls, data,
      ),
      "unarchive MCPeerID",
    ).as_object(),
  )
  assert_eq(need(back.display_name(), "displayName").to_str(), "Alice")
  assert_true(back.as_nsobject().is_equal(alice.as_nsobject()))
}

///|
test "MCSession configuration and sendData without connection" {
  let me = peer("Me")
  let session = need(
    need(@MultipeerConnectivity.MCSession::alloc(), "alloc").init_with_peer_security_identity_encryption_preference(
      me,
      None,
      @MultipeerConnectivity.MCEncryptionRequired,
    ),
    "MCSession",
  )
  assert_eq(need(need(session.my_peer_id(), "myPeerID").display_name(), "name").to_str(), "Me")
  assert_eq(session.encryption_preference(), @MultipeerConnectivity.MCEncryptionRequired)
  assert_eq(need(session.connected_peers(), "connectedPeers").count(), 0UL)
  assert_true(session.security_identity() is None)
  let payload = need(@Foundation.NSData::from_bytes(b"hi"), "NSData")
  try
    session.send_data_to_peers_with_mode_error(
      payload,
      @Foundation.NSArrayOf::from_array([peer("Stranger")]),
      @MultipeerConnectivity.MCSessionSendDataReliable,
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
  let adv = need(
    need(@MultipeerConnectivity.MCNearbyServiceAdvertiser::alloc(), "alloc").init_with_peer_discovery_info_service_type(
      me,
      Some(info),
      ns("objc2-test"),
    ),
    "advertiser",
  )
  assert_eq(need(adv.service_type(), "serviceType").to_str(), "objc2-test")
  assert_eq(need(adv.discovery_info(), "discoveryInfo").count(), 1UL)
  assert_true(need(adv.my_peer_id(), "myPeerID").as_object() == me.as_object())
  let browser = need(
    need(@MultipeerConnectivity.MCNearbyServiceBrowser::alloc(), "alloc").init_with_peer_service_type(
      me,
      ns("objc2-test"),
    ),
    "browser",
  )
  assert_eq(need(browser.service_type(), "serviceType").to_str(), "objc2-test")
  assert_true(browser.delegate() is None)
}