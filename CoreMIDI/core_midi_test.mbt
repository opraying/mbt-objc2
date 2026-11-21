///|
/// Black-box CoreMIDI. No objc2 `src/tests`. Offline value objects:
/// `MIDI2DeviceInfo` byte-array structs, `MIDICIProfile`,
/// `MIDICIDeviceInfo`, `MIDICIProfileState`, `MIDIUMPMutableFunctionBlock`,
/// `MIDINetworkHost` / `MIDINetworkConnection`, plus string constants and
/// the device / source counts. No client, port or endpoint is created: the
/// `MIDIObjectRef` family (`UInt32`) is mistyped as `CFType` by emit
/// (see report). Skip triage: `MIDIUMPCIProfile profileID` returns a union
/// (`MIDICIProfileID`), Cannot.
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
fn data(b : Bytes) -> @Foundation.NSData {
  need(@Foundation.NSData::from_bytes(b), "NSData")
}

///|
test "MIDIGetNumberOfDevices and sources" {
  assert_true(@CoreMIDI.midi_get_number_of_devices() >= 0UL)
  assert_true(@CoreMIDI.midi_get_number_of_sources() >= 0UL)
  assert_true(@CoreMIDI.midi_get_number_of_destinations() >= 0UL)
  assert_true(
    @CoreMIDI.MIDINetworkHost::is_subclass_of_class(
      @Objc2Runtime.class_get(b"NSObject"),
    ),
  )
  assert_false(
    @CoreMIDI.MIDINetworkHost::is_subclass_of_class(
      @Objc2Runtime.class_get(b"NSString"),
    ),
  )
}

///|
test "MIDI2DeviceInfo byte-array structs round-trip ({?=[3C]} / {?=[4C]})" {
  let info = need(
    need(@CoreMIDI.MIDI2DeviceInfo::alloc(), "alloc").init_with_manufacturer_id_family_model_number_revision_level(
      (0x12, 0x34, 0x56),
      7,
      9,
      (1, 2, 3, 0xFF),
    ),
    "MIDI2DeviceInfo init",
  )
  assert_eq(info.manufacturer_id(), (0x12, 0x34, 0x56))
  assert_eq(info.family(), 7)
  assert_eq(info.model_number(), 9)
  assert_eq(info.revision_level(), (1, 2, 3, 0xFF))
}

///|
test "MIDICIProfile and MIDICIProfileState" {
  let id_bytes = b"\x7e\x00\x01\x02\x03"
  let profile = need(
    need(@CoreMIDI.MIDICIProfile::alloc(), "alloc").init_with_data_name(
      data(id_bytes),
      ns("General MIDI 2"),
    ),
    "initWithData:name:",
  )
  assert_eq(need(profile.name(), "name").to_str(), "General MIDI 2")
  assert_eq(need(profile.profile_id(), "profileID").to_bytes(), id_bytes)

  let other = need(
    need(@CoreMIDI.MIDICIProfile::alloc(), "alloc").init_with_data_name(
      data(b"\x7e\x00\x01\x02\x04"),
      ns("Other"),
    ),
    "other profile",
  )
  let state = need(
    need(@CoreMIDI.MIDICIProfileState::alloc(), "alloc").init_with_channel_enabled_profiles_disabled_profiles(
      5,
      @Foundation.NSArrayOf::from_array([profile]),
      @Foundation.NSArrayOf::from_array([other, profile]),
    ),
    "MIDICIProfileState",
  )
  assert_eq(state.midi_channel(), 5)
  assert_eq(need(state.enabled_profiles(), "enabled").count(), 1UL)
  assert_eq(need(state.disabled_profiles(), "disabled").count(), 2UL)
  let first : @CoreMIDI.MIDICIProfile = need(
    @Objc2Runtime.cast(
      need(need(state.enabled_profiles(), "enabled").object_at_index(0UL), "[0]"),
    ),
    "cast MIDICIProfile",
  )
  assert_eq(need(first.name(), "name").to_str(), "General MIDI 2")
}

///|
test "MIDICIDeviceInfo NSData fields round-trip" {
  let info = need(
    need(@CoreMIDI.MIDICIDeviceInfo::alloc(), "alloc").init_with_destination_manufacturer_family_model_revision(
      42,
      data(b"\x00\x21\x09"),
      data(b"\x01\x02"),
      data(b"\x03\x04"),
      data(b"\x05\x06\x07\x08"),
    ),
    "MIDICIDeviceInfo",
  )
  assert_eq(info.midi_destination(), 42)
  assert_eq(need(info.manufacturer_id(), "manufacturerID").to_bytes(), b"\x00\x21\x09")
  assert_eq(need(info.family(), "family").to_bytes(), b"\x01\x02")
  assert_eq(need(info.model_number(), "modelNumber").to_bytes(), b"\x03\x04")
  assert_eq(
    need(info.revision_level(), "revisionLevel").to_bytes(),
    b"\x05\x06\x07\x08",
  )
}

///|
test "MIDIUMPMutableFunctionBlock fields" {
  // The iOS Simulator returns nil from this initializer natively (checked
  // with a plain ObjC probe); macOS builds the object.
  guard need(@CoreMIDI.MIDIUMPMutableFunctionBlock::alloc(), "alloc").init_with_name_direction_first_group_total_groups_spanned_max_sys_ex8_streams_midi1_info_ui_hint_is_enabled(
      ns("Synth"),
      3, // kMIDIUMPFunctionBlockDirectionBidirectional
      2,
      4,
      1,
      0,
      3,
      true,
    )
    is Some(block) else {
    // Only the iOS Simulator should land here, and there network MIDI works.
    assert_true(
      @CoreMIDI.MIDINetworkHost::host_with_name_address_port(
        ns("x"),
        ns("192.0.2.1"),
        5004UL,
      )
      is Some(_),
    )
    return
  }
  let fb = block.as_midiumpfunctionblock()
  assert_eq(need(fb.name(), "name").to_str(), "Synth")
  assert_eq(fb.direction(), 3)
  assert_eq(fb.first_group(), 2)
  assert_eq(fb.total_groups_spanned(), 4)
  assert_eq(fb.max_sys_ex8_streams(), 1)
  assert_eq(fb.ui_hint(), 3)
  assert_true(fb.is_enabled())
  assert_true(block.ump_endpoint() is None)
}

///|
test "MIDINetworkHost and MIDINetworkConnection" {
  // Network MIDI is gone on current macOS: the factory returns nil natively
  // (checked with a plain ObjC probe); the iOS Simulator builds the host.
  guard @CoreMIDI.MIDINetworkHost::host_with_name_address_port(
      ns("Studio"),
      ns("192.0.2.10"),
      5004UL,
    )
    is Some(host) else {
    return
  }
  assert_eq(need(host.name(), "name").to_str(), "Studio")
  assert_eq(need(host.address(), "address").to_str(), "192.0.2.10")
  assert_eq(host.port(), 5004UL)
  let same = need(
    @CoreMIDI.MIDINetworkHost::host_with_name_address_port(
      ns("Other name"),
      ns("192.0.2.10"),
      5004UL,
    ),
    "same host",
  )
  let different = need(
    @CoreMIDI.MIDINetworkHost::host_with_name_address_port(
      ns("Studio"),
      ns("192.0.2.11"),
      5004UL,
    ),
    "different host",
  )
  assert_true(host.has_same_address_as(same))
  assert_false(host.has_same_address_as(different))
  let conn = need(
    @CoreMIDI.MIDINetworkConnection::connection_with_host(host),
    "connectionWithHost:",
  )
  assert_eq(need(need(conn.host(), "host").name(), "name").to_str(), "Studio")
}

///|
test "CoreMIDI string constants" {
  assert_eq(
    need(@CoreMIDI.midi_network_bonjour_service_type(), "MIDINetworkBonjourServiceType").to_str(),
    "_apple-midi._udp",
  )
  match @CoreMIDI.k_midi_property_name() {
    Some(cf) => assert_eq(@CoreFoundation.cfstring_to_string(cf), "name")
    None => abort("kMIDIPropertyName")
  }
}