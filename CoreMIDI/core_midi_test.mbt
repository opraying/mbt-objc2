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
  @Foundation.NSData::from_bytes(b)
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
  let info = @CoreMIDI.MIDI2DeviceInfo::alloc().init_with_manufacturer_id(
      (0x12, 0x34, 0x56),
      family=7,
      model_number=9,
      revision_level=(1, 2, 3, 0xFF),
    )
  assert_eq(info.manufacturer_id(), (0x12, 0x34, 0x56))
  assert_eq(info.family(), 7)
  assert_eq(info.model_number(), 9)
  assert_eq(info.revision_level(), (1, 2, 3, 0xFF))
}

///|
test "MIDICIProfile and MIDICIProfileState" {
  let id_bytes = b"\x7e\x00\x01\x02\x03"
  let profile = @CoreMIDI.MIDICIProfile::alloc().init_with_data_name(
      data(id_bytes),
      ns("General MIDI 2"),
    )
  assert_eq(profile.name(), "General MIDI 2")
  assert_eq(profile.profile_id().to_bytes(), id_bytes)

  let other = @CoreMIDI.MIDICIProfile::alloc().init_with_data_name(
      data(b"\x7e\x00\x01\x02\x04"),
      ns("Other"),
    )
  let state = @CoreMIDI.MIDICIProfileState::alloc().init_with_channel(
      5,
      enabled_profiles=@Foundation.NSArrayOf::from_array([profile]),
      disabled_profiles=@Foundation.NSArrayOf::from_array([other, profile]),
    )
  assert_eq(state.midi_channel(), 5)
  assert_eq(state.enabled_profiles().count(), 1UL)
  assert_eq(state.disabled_profiles().count(), 2UL)
  let first : @CoreMIDI.MIDICIProfile = need(
    @Objc2Runtime.cast(
      need(state.enabled_profiles().object_at_index(0UL), "[0]"),
    ),
    "cast MIDICIProfile",
  )
  assert_eq(first.name(), "General MIDI 2")
}

///|
test "MIDICIDeviceInfo NSData fields round-trip" {
  let info = @CoreMIDI.MIDICIDeviceInfo::alloc().init_with_destination(
      42,
      manufacturer=data(b"\x00\x21\x09"),
      family=data(b"\x01\x02"),
      model=data(b"\x03\x04"),
      revision=data(b"\x05\x06\x07\x08"),
    )
  assert_eq(info.midi_destination(), 42)
  assert_eq(info.manufacturer_id().to_bytes(), b"\x00\x21\x09")
  assert_eq(info.family().to_bytes(), b"\x01\x02")
  assert_eq(info.model_number().to_bytes(), b"\x03\x04")
  assert_eq(
    info.revision_level().to_bytes(),
    b"\x05\x06\x07\x08",
  )
}

///|
test "MIDIUMPMutableFunctionBlock fields" {
  // The iOS Simulator returns nil from this initializer natively (checked
  // with a plain ObjC probe); macOS builds the object.
  guard @CoreMIDI.MIDIUMPMutableFunctionBlock::alloc().init_with_name(
      ns("Synth"),
      direction=3, // kMIDIUMPFunctionBlockDirectionBidirectional
      first_group=2,
      total_groups_spanned=4,
      max_sys_ex8_streams=1,
      midi1_info=0,
      ui_hint=3,
      is_enabled=true,
    )
    is Some(block) else {
    // Only the iOS Simulator should land here, and there network MIDI works.
    assert_true(
      @CoreMIDI.MIDINetworkHost::host_with_name_address(
        ns("x"),
        ns("192.0.2.1"),
        port=5004UL,
      )
      is Some(_),
    )
    return
  }
  let fb = block.as_midiumpfunctionblock()
  assert_eq(fb.name(), "Synth")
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
  guard @CoreMIDI.MIDINetworkHost::host_with_name_address(
      ns("Studio"),
      ns("192.0.2.10"),
      port=5004UL,
    )
    is Some(host) else {
    return
  }
  assert_eq(host.name(), "Studio")
  assert_eq(host.address(), "192.0.2.10")
  assert_eq(host.port(), 5004UL)
  let same = @CoreMIDI.MIDINetworkHost::host_with_name_address(
      ns("Other name"),
      ns("192.0.2.10"),
      port=5004UL,
    )
  let different = @CoreMIDI.MIDINetworkHost::host_with_name_address(
      ns("Studio"),
      ns("192.0.2.11"),
      port=5004UL,
    )
  assert_true(host.has_same_address_as(need(same, "same")))
  assert_false(host.has_same_address_as(need(different, "different")))
  let conn = @CoreMIDI.MIDINetworkConnection::connection_with_host(host)
  assert_eq(conn.host().name(), "Studio")
}

///|
test "CoreMIDI string constants" {
  assert_eq(
    need(@CoreMIDI.midi_network_bonjour_service_type(), "MIDINetworkBonjourServiceType"),
    "_apple-midi._udp",
  )
  match @CoreMIDI.k_midi_property_name() {
    Some(cf) => assert_eq(@CoreFoundation.cfstring_to_string(cf), "name")
    None => abort("kMIDIPropertyName")
  }
}