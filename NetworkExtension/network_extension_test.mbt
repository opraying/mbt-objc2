///|
/// Black-box NetworkExtension. No objc2 `src/tests`. Offline configuration
/// value objects: tunnel network settings (`NEIPv4Settings`, `NEIPv4Route`,
/// `NEIPv6Settings`, `NEDNSSettings`, `NEPacketTunnelNetworkSettings`),
/// `NEProxySettings` / `NEProxyServer`, `NEVPNProtocolIKEv2`, and on-demand
/// rules. Nothing loads or saves preferences, connects, or prompts.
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
fn strs(arr : @Foundation.NSArrayOf[@Foundation.NSString]?) -> Array[String] {
  let arr = arr.map(fn(a) { a.as_nsarray() })
  let arr = need(arr, "NSArray")
  let out = []
  for i in 0UL..<arr.count() {
    let s : @Foundation.NSString = need(
      @Objc2Runtime.cast(need(arr.object_at_index(i), "item")),
      "cast NSString",
    )
    out.push(s.to_str())
  }
  out
}

///|
test "NEIPv4Settings, NEIPv4Route, NEIPv6Settings" {
  let v4 = need(
    need(@NetworkExtension.NEIPv4Settings::alloc(), "alloc").init_with_addresses(
      @Foundation.NSArrayOf::from_array([ns("10.8.0.2")]),
      subnet_masks=@Foundation.NSArrayOf::from_array([ns("255.255.255.0")]),
    ),
    "NEIPv4Settings",
  )
  assert_eq(strs(v4.addresses()), ["10.8.0.2"])
  assert_eq(strs(v4.subnet_masks()), ["255.255.255.0"])
  v4.set_router(Some(ns("10.8.0.1")))
  assert_eq(need(v4.router(), "router").to_str(), "10.8.0.1")

  let route = need(
    need(@NetworkExtension.NEIPv4Route::alloc(), "alloc").init_with_destination_address(
      ns("192.168.0.0"),
      subnet_mask=ns("255.255.0.0"),
    ),
    "NEIPv4Route",
  )
  route.set_gateway_address(Some(ns("10.8.0.1")))
  assert_eq(need(route.destination_address(), "dest").to_str(), "192.168.0.0")
  assert_eq(need(route.destination_subnet_mask(), "mask").to_str(), "255.255.0.0")
  assert_eq(need(route.gateway_address(), "gw").to_str(), "10.8.0.1")
  let default_route = need(@NetworkExtension.NEIPv4Route::default_route(), "default")
  assert_eq(need(default_route.destination_address(), "dest").to_str(), "0.0.0.0")
  assert_eq(need(default_route.destination_subnet_mask(), "mask").to_str(), "0.0.0.0")
  v4.set_included_routes(Some(@Foundation.NSArrayOf::from_array([route])))
  v4.set_excluded_routes(Some(@Foundation.NSArrayOf::from_array([default_route])))
  assert_eq(need(v4.included_routes(), "included").count(), 1UL)
  assert_eq(need(v4.excluded_routes(), "excluded").count(), 1UL)

  let v6 = need(
    need(@NetworkExtension.NEIPv6Settings::alloc(), "alloc").init_with_addresses(
      @Foundation.NSArrayOf::from_array([ns("fd00::2")]),
      network_prefix_lengths=@Foundation.NSArrayOf::from_array([need(@Foundation.NSNumber::new_i64(64L), "64")]),
    ),
    "NEIPv6Settings",
  )
  assert_eq(strs(v6.addresses()), ["fd00::2"])
  let prefix : @Foundation.NSNumber = need(
    @Objc2Runtime.cast(
      need(need(v6.network_prefix_lengths(), "prefixes").object_at_index(0UL), "p0"),
    ),
    "cast NSNumber",
  )
  assert_eq(prefix.as_i64(), 64L)
}

///|
test "NEDNSSettings and NEPacketTunnelNetworkSettings compose" {
  let dns = need(
    need(@NetworkExtension.NEDNSSettings::alloc(), "alloc").init_with_servers(
      @Foundation.NSArrayOf::from_array([ns("1.1.1.1"), ns("9.9.9.9")]),
    ),
    "NEDNSSettings",
  )
  assert_eq(strs(dns.servers()), ["1.1.1.1", "9.9.9.9"])
  assert_eq(dns.dns_protocol(), @NetworkExtension.NEDNSProtocolCleartext)
  dns.set_search_domains(Some(@Foundation.NSArrayOf::from_array([ns("corp.example")])))
  dns.set_match_domains(Some(@Foundation.NSArrayOf::from_array([ns("")])))
  dns.set_domain_name(Some(ns("corp.example")))
  dns.set_match_domains_no_search(true)
  assert_eq(strs(dns.search_domains()), ["corp.example"])
  assert_eq(strs(dns.match_domains()), [""])
  assert_eq(need(dns.domain_name(), "domain").to_str(), "corp.example")
  assert_true(dns.match_domains_no_search())

  let settings = need(
    need(@NetworkExtension.NEPacketTunnelNetworkSettings::alloc(), "alloc").as_netunnelnetworksettings().init_with_tunnel_remote_address(
      ns("203.0.113.7"),
    ),
    "NETunnelNetworkSettings",
  )
  assert_eq(need(settings.tunnel_remote_address(), "remote").to_str(), "203.0.113.7")
  settings.set_dns_settings(Some(dns))
  assert_eq(strs(need(settings.dns_settings(), "dns").servers()), ["1.1.1.1", "9.9.9.9"])
  let packet : @NetworkExtension.NEPacketTunnelNetworkSettings = need(
    @Objc2Runtime.cast(settings.as_nsobject()),
    "cast NEPacketTunnelNetworkSettings",
  )
  packet.set_mtu(@Foundation.NSNumber::new_i64(1400L))
  assert_eq(need(packet.mtu(), "mtu").as_i64(), 1400L)
  // +settingsWithAutomaticAddressing is API_UNAVAILABLE everywhere.
  packet.set_i_pv4_settings(
    need(@NetworkExtension.NEIPv4Settings::alloc(), "alloc").init_with_addresses(
      @Foundation.NSArrayOf::from_array([@Foundation.NSString::of("10.0.0.2")]),
      subnet_masks=@Foundation.NSArrayOf::from_array([@Foundation.NSString::of("255.255.255.0")]),
    ),
  )
  assert_true(packet.i_pv4_settings() is Some(_))
  assert_true(packet.i_pv6_settings() is None)
}

///|
test "NEProxySettings with NEProxyServer" {
  let server = need(
    need(@NetworkExtension.NEProxyServer::alloc(), "alloc").init_with_address(
      ns("proxy.example"),
      port=3128L,
    ),
    "NEProxyServer",
  )
  server.set_authentication_required(true)
  server.set_username(Some(ns("ada")))
  assert_eq(need(server.address(), "address").to_str(), "proxy.example")
  assert_eq(server.port(), 3128L)
  assert_true(server.authentication_required())
  assert_eq(need(server.username(), "username").to_str(), "ada")

  let proxy = need(@NetworkExtension.NEProxySettings::new(), "NEProxySettings")
  assert_false(proxy.http_enabled())
  proxy.set_http_enabled(true)
  proxy.set_http_server(Some(server))
  proxy.set_exclude_simple_hostnames(true)
  proxy.set_exception_list(Some(@Foundation.NSArrayOf::from_array([ns("*.local")])))
  assert_true(proxy.http_enabled())
  assert_eq(need(need(proxy.http_server(), "http_server").address(), "addr").to_str(), "proxy.example")
  assert_true(proxy.exclude_simple_hostnames())
  assert_eq(strs(proxy.exception_list()), ["*.local"])
  proxy.set_proxy_auto_configuration_java_script(
    Some(ns("function FindProxyForURL(u, h) { return \"DIRECT\"; }")),
  )
  assert_true(
    need(proxy.proxy_auto_configuration_java_script(), "pac").to_str().contains("DIRECT"),
  )
}

///|
test "NEVPNProtocolIKEv2 configuration and on-demand rules" {
  let ike = need(@NetworkExtension.NEVPNProtocolIKEv2::new(), "NEVPNProtocolIKEv2")
  let base = ike.as_nevpnprotocol()
  base.set_server_address(Some(ns("vpn.example")))
  base.set_username(Some(ns("ada")))
  base.set_disconnect_on_sleep(true)
  assert_eq(need(base.server_address(), "server").to_str(), "vpn.example")
  assert_eq(need(base.username(), "user").to_str(), "ada")
  assert_true(base.disconnect_on_sleep())
  ike.set_dead_peer_detection_rate(@NetworkExtension.NEVPNIKEv2DeadPeerDetectionRateHigh)
  ike.set_certificate_type(@NetworkExtension.NEVPNIKEv2CertificateTypeECDSA256)
  ike.set_server_certificate_common_name(Some(ns("vpn.example")))
  ike.set_enable_pfs(true)
  ike.set_mtu(1280UL)
  assert_eq(ike.dead_peer_detection_rate(), 3L)
  assert_eq(ike.certificate_type(), 2L)
  assert_eq(need(ike.server_certificate_common_name(), "cn").to_str(), "vpn.example")
  assert_true(ike.enable_pfs())
  assert_eq(ike.mtu(), 1280UL)
  assert_true(ike.ike_security_association_parameters() is Some(_))

  let rule = need(@NetworkExtension.NEOnDemandRuleConnect::new(), "NEOnDemandRuleConnect")
  let r = rule.as_neondemandrule()
  assert_eq(r.action(), @NetworkExtension.NEOnDemandRuleActionConnect)
  r.set_interface_type_match(@NetworkExtension.NEOnDemandRuleInterfaceTypeWiFi)
  r.set_ssid_match(Some(@Foundation.NSArrayOf::from_array([ns("CafeWiFi")])))
  assert_eq(r.interface_type_match(), 2L)
  assert_eq(strs(r.ssid_match()), ["CafeWiFi"])

  let eval_rule = need(
    need(@NetworkExtension.NEEvaluateConnectionRule::alloc(), "alloc").init_with_match_domains(
      @Foundation.NSArrayOf::from_array([ns("intranet.example")]),
      and_action=@NetworkExtension.NEEvaluateConnectionRuleActionNeverConnect,
    ),
    "NEEvaluateConnectionRule",
  )
  assert_eq(eval_rule.action(), 2L)
  assert_eq(strs(eval_rule.match_domains()), ["intranet.example"])
}

///|
test "NetworkExtension enum values match the SDK headers" {
  assert_eq(@NetworkExtension.NEVPNStatusInvalid, 0L)
  assert_eq(@NetworkExtension.NEVPNStatusDisconnecting, 5L)
  assert_eq(@NetworkExtension.NEOnDemandRuleActionIgnore, 4L)
  assert_eq(@NetworkExtension.NEDNSProtocolHTTPS, 3L)
  assert_eq(@NetworkExtension.NEVPNIKEv2CertificateTypeRSAPSS, 6L)
}