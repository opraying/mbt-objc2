///|
/// Black-box SystemConfiguration. Upstream `tests/network_reachability.rs`:
/// `name` and the `(None, None, None)` half of
/// `optional_sockaddr_pair_reachability` are mapped. The sockaddr tests
/// (`local_network_reachability`, `any_to_local_sockaddr_pair_reachability`,
/// the localhost half of `optional_sockaddr_pair`) are blocked: the
/// `const struct sockaddr *` args of `SCNetworkReachabilityCreateWithAddress`
/// / `...AddressPair` are emitted as `CFType` (translator hole).
/// `dns_google` needs the network and is not mapped.
/// Also: `SCNetworkReachabilityGetFlags` (Bytes out-param) for localhost,
/// and on macOS the dynamic store (computer / local host name, global
/// IPv4 key), read-only `SCPreferences`, network interfaces.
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
fn ascii(s : String, nul : Bool) -> Bytes {
  let a : Array[Byte] = []
  for c in s {
    a.push(c.to_int().to_byte())
  }
  if nul {
    a.push(b'\x00')
  }
  Bytes::from_array(a)
}


///|
fn cfs(s : String) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFType] {
  need(@CoreFoundation.cf_string_from_utf8(ascii(s, false)), s)
}

///|
fn u32_le(b : Bytes) -> Int64 {
  b[0].to_int64() |
  (b[1].to_int64() << 8) |
  (b[2].to_int64() << 16) |
  (b[3].to_int64() << 24)
}

///|
fn reach_name(name : String) -> @SystemConfiguration.SCNetworkReachability? {
  @SystemConfiguration.adopt_scnetworkreachability(
    @SystemConfiguration.sc_network_reachability_create_with_name(
      @CoreFoundation.cf_null(),
      name,
    ),
  )
}

///|
fn release_reach(r : @SystemConfiguration.SCNetworkReachability) -> Unit {
  @CoreFoundation.cf_release_now(
    @SystemConfiguration.scnetworkreachability_as_cftype(r),
  )
}

///|
/// The dynamic store / preferences half is macOS API; on iOS the computer
/// name is not published, which gates it.
fn is_macos() -> Bool {
  match
    @SystemConfiguration.sc_dynamic_store_copy_computer_name(
        None,
        None, // CFStringEncoding out
      ) {
    None => false
    Some(_) => true
  }
}

///|
test "SCDynamicStoreCopyComputerName" {
  guard is_macos() else { return }
  // macOS: always set (System Settings > Sharing).
  assert_true(@SystemConfiguration.sc_dynamic_store_get_type_id() > 0UL)
  let name = need(
    @SystemConfiguration.sc_dynamic_store_copy_computer_name(
        None,
        None, // CFStringEncoding out
      ),
    "SCDynamicStoreCopyComputerName",
  )
  assert_true(@CoreFoundation.cfstring_length(name.raw()) > 0L)
}

///|
test "SCNetworkReachability create with name" {
  let target = need(reach_name("localhost"), "SCNetworkReachabilityCreateWithName")
  assert_eq(
    @CoreFoundation.cf_get_type_id(
      @SystemConfiguration.scnetworkreachability_as_cftype(target),
    ),
    @SystemConfiguration.sc_network_reachability_get_type_id(),
  )
  release_reach(target)
}

///|
/// Upstream `name`.
test "SCNetworkReachability name (upstream)" {
  assert_true(reach_name("") is None)
  for n in ["example.com", "something", "en0"] {
    release_reach(need(reach_name(n), n))
  }
}

///|
/// Upstream `optional_sockaddr_pair_reachability`, the all-NULL case.
test "SCNetworkReachability address pair (NULL, NULL)" {
  assert_true(
    @SystemConfiguration.adopt_scnetworkreachability(
      @SystemConfiguration.sc_network_reachability_create_with_address_pair(
        @CoreFoundation.cf_null(),
        None,
        None,
      ),
    )
    is None,
  )
}

///|
test "SCNetworkReachabilityGetFlags localhost is reachable" {
  let target = need(reach_name("localhost"), "localhost")
  let flags = Bytes::make(4, 0)
  assert_true(
    @SystemConfiguration.sc_network_reachability_get_flags(target, flags),
  )
  let f = u32_le(flags)
  assert_true(
    (
      f &
      @SystemConfiguration.SCNetworkReachabilityFlags::reachable()
        .bits()
    ) !=
      0L,
  )
  release_reach(target)
}

///|
test "SCDynamicStore local host name, IPv4 key" {
  guard is_macos() else { return }
  let store = need(
    @SystemConfiguration.adopt_scdynamicstore_retained(
      @SystemConfiguration.sc_dynamic_store_create(
        @CoreFoundation.cf_null(),
        cfs("objc2-test").raw(),
        @Objc2Runtime.Ptr::null(),
        @CoreFoundation.cf_null(),
      ),
    ),
    "SCDynamicStoreCreate",
  )
  match
    @SystemConfiguration.sc_dynamic_store_copy_local_host_name(Some(store.raw())) {
    None => ()
    Some(host) => {
      assert_true(@CoreFoundation.cfstring_length(host.raw()) > 0L)
    }
  }
  let key = need(
    @SystemConfiguration.sc_dynamic_store_key_create_network_global_entity(
        @CoreFoundation.cf_null(),
        need(@SystemConfiguration.k_sc_dynamic_store_domain_state(), "State:"),
        need(@SystemConfiguration.k_sc_ent_net_i_pv4(), "IPv4"),
      ),
    "SCDynamicStoreKeyCreateNetworkGlobalEntity",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(key.raw()), "State:/Network/Global/IPv4")
  // Value is absent when offline; only the call shape is checked.
  match
    @SystemConfiguration.sc_dynamic_store_copy_value(Some(store.raw()), key.raw()) {
    None => ()
    Some(_) => ()
  }
  store.release_now()
}

///|
test "SCPreferences read-only key list" {
  guard is_macos() else { return }
  let prefs = need(
    @SystemConfiguration.adopt_scpreferences_retained(
      @SystemConfiguration.sc_preferences_create(
        @CoreFoundation.cf_null(),
        cfs("objc2-test").raw(),
        None,
      ),
    ),
    "SCPreferencesCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(prefs.as_cftype()),
    @SystemConfiguration.sc_preferences_get_type_id(),
  )
  let keys = need(
    @SystemConfiguration.sc_preferences_copy_key_list(prefs.raw()),
    "SCPreferencesCopyKeyList",
  )
  let n = @CoreFoundation.cf_array_count(keys.raw())
  assert_true(n > 0L)
  let system = need(@SystemConfiguration.k_sc_pref_system(), "System")
  assert_eq(@CoreFoundation.cfstring_to_string(system), "System")
  assert_true(
    @CoreFoundation.cf_array_contains_value(
      keys.raw(),
      @CoreFoundation.CFRange::new(0L, n),
      system,
    ),
  )
  prefs.release_now()
}

///|
test "SCNetworkInterfaceCopyAll" {
  guard is_macos() else { return }
  let all = need(
    @SystemConfiguration.sc_network_interface_copy_all(),
    "SCNetworkInterfaceCopyAll",
  )
  let n = @CoreFoundation.cf_array_count(all.raw())
  assert_true(n > 0L)
  let first = need(@CoreFoundation.cf_array_get_value(all.raw(), 0L), "interface 0")
  assert_eq(
    @CoreFoundation.cf_get_type_id(first),
    @SystemConfiguration.sc_network_interface_get_type_id(),
  )
}

///|
test "SystemConfiguration constants" {
  assert_eq(@SystemConfiguration.SCNetworkReachabilityFlags::reachable().bits(), 2L)
  assert_eq(@SystemConfiguration.SCNetworkReachabilityFlags::is_local_address().bits(), 0x10000L)
  assert_eq(@SystemConfiguration.kSCStatusReachabilityUnknown, 4001U)
}
///|
/// `SCDynamicStoreCopyConsoleUser` is API_UNAVAILABLE(ios). The binding is
/// resolved at run time (Objc2Tools `weak_fns`), so this test links on
/// iOS too, where the call returns NULL instead of failing to link.
test "SCDynamicStoreCopyConsoleUser links on every platform" {
  let (raw_user, _uid, _gid) = @SystemConfiguration.sc_dynamic_store_copy_console_user(
    None,
  )
  let user = @CoreFoundation.adopt_cftype(raw_user)
  if @Objc2Runtime.symbol_available(b"SCDynamicStoreCopyConsoleUser") {
    assert_true(is_macos())
    match user {
      // No console session (headless CI): NULL is a valid answer.
      None => ()
      Some(name) => {
        assert_true(@CoreFoundation.cfstring_length(name) > 0L)
        @CoreFoundation.cf_release_now(name)
      }
    }
  } else {
    assert_true(user is None)
  }
}