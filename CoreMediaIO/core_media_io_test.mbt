///|
/// Black-box CoreMediaIO. No objc2 `src/tests`. Offline Camera Extension
/// value objects: `CMIOExtensionPropertyAttributes` / `PropertyState`,
/// `CMIOExtensionScheduledOutput`, `CMIOExtensionStreamCustomClockConfiguration`
/// (CMTime arg + single-call tuple getter), provider / device / stream
/// property bags (typed setters vs `propertiesDictionary`), and
/// `CMIOExtensionDevice` / `CMIOExtensionStream` construction. Hardware
/// `CMIOObject*` C API is not exercised (camera access, and the
/// `CMIOObjectPropertyAddress *` argument is still typed `CFType`).
/// No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn num(n : Int64) -> @Foundation.NSNumber {
  need(@Foundation.NSNumber::new_i64(n), "NSNumber")
}

///|
fn as_num(o : @Foundation.NSObject?) -> Int64 {
  @Foundation.NSNumber::from_object(need(o, "number").as_object()).as_i64()
}

///|
fn uuid() -> @Foundation.NSUUID {
  need(
    @Foundation.NSUUID::from_string("E621E1F8-C36C-495A-93FC-0C247A3E6E5F"),
    "NSUUID",
  )
}

///|
test "CMIOExtensionClient class (init/new are NS_UNAVAILABLE)" {
  assert_true(@CoreMediaIO.CMIOExtensionClient::static_class() is Some(_))
  assert_true(@CoreMediaIO.CMIOExtensionClient::hash() != 0UL)
}

///|
test "CMIOExtensionPropertyAttributes and PropertyState round-trip" {
  let attrs = need(
    @CoreMediaIO.CMIOExtensionPropertyAttributes::property_attributes_with_min_value(
      Some(num(1L).as_nsobject()),
      max_value=Some(num(30L).as_nsobject()),
      valid_values=Some(@Foundation.NSArray::of([num(1L), num(15L), num(30L)])),
      read_only=false,
    ),
    "propertyAttributes",
  )
  assert_eq(as_num(attrs.min_value()), 1L)
  assert_eq(as_num(attrs.max_value()), 30L)
  assert_eq(need(attrs.valid_values(), "validValues").len(), 3)
  assert_false(attrs.is_read_only())

  let ro = need(
    @CoreMediaIO.CMIOExtensionPropertyAttributes::read_only_property_attribute(),
    "readOnlyPropertyAttribute",
  )
  assert_true(ro.is_read_only())
  assert_true(ro.min_value() is None)

  let state = need(
    @CoreMediaIO.CMIOExtensionPropertyState::property_state_with_value_attributes(
      value=num(15L).as_nsobject(),
      attributes=attrs,
    ),
    "propertyState",
  )
  assert_eq(as_num(state.value()), 15L)
  assert_eq(as_num(need(state.attributes(), "attributes").max_value()), 30L)

  let bare = need(
    @CoreMediaIO.CMIOExtensionPropertyState::property_state_with_value(None),
    "propertyStateWithValue:nil",
  )
  assert_true(bare.value() is None)
}

///|
test "CMIOExtensionScheduledOutput and custom clock configuration" {
  let out = need(
    @CoreMediaIO.CMIOExtensionScheduledOutput::scheduled_output_with_sequence_number(
      42UL,
      host_time_in_nanoseconds=123456789UL,
    ),
    "scheduledOutput",
  )
  assert_eq(out.sequence_number(), 42UL)
  assert_eq(out.host_time_in_nanoseconds(), 123456789UL)

  // CMTime { value: 1, timescale: 30, flags: kCMTimeFlags_Valid, epoch: 0 }
  let clock = need(
    @CoreMediaIO.CMIOExtensionStreamCustomClockConfiguration::custom_clock_configuration_with_clock_name(
      @Foundation.NSString::of("objc2-clock"),
      source_identifier=uuid(),
      get_time_call_minimum_interval=@CoreMedia.CMTime::new(1L, 30),
      number_of_events_for_rate_smoothing=12,
      number_of_averages_for_rate_smoothing=4,
    ),
    "customClockConfiguration",
  )
  assert_eq(need(clock.clock_name(), "clockName").to_str(), "objc2-clock")
  assert_eq(
    need(clock.source_identifier(), "sourceIdentifier").to_str(),
    "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
  )
  let interval = clock.get_time_call_minimum_interval()
  assert_eq(interval.value, 1L)
  assert_eq(interval.timescale, 30)
  assert_eq(interval.flags, @CoreMedia.CMTimeFlags::valid())
  assert_eq(interval.epoch, 0L)
  assert_eq(interval, @CoreMedia.CMTime::new(1L, 30))
  assert_eq(clock.number_of_events_for_rate_smoothing(), 12)
  assert_eq(clock.number_of_averages_for_rate_smoothing(), 4)
}

///|
test "CMIOExtension provider, device, stream property bags" {
  let empty : @Foundation.NSDictionaryOf[
    @Foundation.NSString,
    @CoreMediaIO.CMIOExtensionPropertyState,
  ] = @Foundation.NSDictionaryOf::empty()
  let provider = need(
    @CoreMediaIO.CMIOExtensionProviderProperties::provider_properties_with_dictionary(
      empty,
    ),
    "providerProperties",
  )
  provider.set_name(Some(@Foundation.NSString::of("objc2 provider")))
  provider.set_manufacturer(Some(@Foundation.NSString::of("objc2")))
  assert_eq(need(provider.name(), "name").to_str(), "objc2 provider")
  assert_eq(need(provider.manufacturer(), "manufacturer").to_str(), "objc2")
  let pdict = need(provider.properties_dictionary(), "propertiesDictionary")
  assert_eq(pdict.len(), 2)
  let name_key = need(
    @CoreMediaIO.cmio_extension_property_provider_name(),
    "CMIOExtensionPropertyProviderName",
  )
  assert_true(pdict.get(name_key) is Some(_))

  let device = need(
    @CoreMediaIO.CMIOExtensionDeviceProperties::device_properties_with_dictionary(
      empty,
    ),
    "deviceProperties",
  )
  device.set_model(Some(@Foundation.NSString::of("Virtual Cam 1")))
  device.set_suspended(Some(num(0L)))
  device.set_transport_type(Some(num(1987474550L))) // 'virt'
  assert_eq(need(device.model(), "model").to_str(), "Virtual Cam 1")
  assert_eq(need(device.suspended(), "suspended").as_i64(), 0L)
  assert_eq(need(device.transport_type(), "transportType").as_i64(), 1987474550L)
  device.set_model(None)
  assert_true(device.model() is None)

  let stream = need(
    @CoreMediaIO.CMIOExtensionStreamProperties::stream_properties_with_dictionary(
      empty,
    ),
    "streamProperties",
  )
  stream.set_active_format_index(Some(num(2L)))
  stream.set_sink_buffer_queue_size(Some(num(8L)))
  assert_eq(need(stream.active_format_index(), "activeFormatIndex").as_i64(), 2L)
  assert_eq(need(stream.sink_buffer_queue_size(), "queueSize").as_i64(), 8L)
  let idx_key = need(
    @CoreMediaIO.cmio_extension_property_stream_active_format_index(),
    "CMIOExtensionPropertyStreamActiveFormatIndex",
  )
  let state = @CoreMediaIO.CMIOExtensionPropertyState::from_object(
    need(
      need(stream.properties_dictionary(), "dict").get(idx_key),
      "activeFormatIndex state",
    ).as_object(),
  )
  assert_eq(as_num(state.value()), 2L)
}

///|
test "CMIOExtensionDevice and CMIOExtensionStream construction" {
  let source = need(@Foundation.NSObject::new(), "source")
  let device = need(
    @CoreMediaIO.CMIOExtensionDevice::device_with_localized_name(
      @Foundation.NSString::of("objc2 camera"),
      device_id=uuid(),
      legacy_device_id=Some(@Foundation.NSString::of("legacy-1")),
      source=@CoreMediaIO.CMIOExtensionDeviceSource::from_object(source.as_object()),
    ),
    "CMIOExtensionDevice",
  )
  assert_eq(need(device.localized_name(), "localizedName").to_str(), "objc2 camera")
  assert_eq(
    need(device.device_id(), "deviceID").to_str(),
    "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
  )
  assert_eq(need(device.legacy_device_id(), "legacyDeviceID").to_str(), "legacy-1")
  assert_eq(need(device.streams(), "streams").len(), 0)

  let stream = need(
    @CoreMediaIO.CMIOExtensionStream::stream_with_localized_name_stream_id_direction_clock_type_source(
      @Foundation.NSString::of("objc2 stream"),
      uuid(),
      @CoreMediaIO.CMIOExtensionStreamDirectionSource,
      @CoreMediaIO.CMIOExtensionStreamClockTypeHostTime,
      @CoreMediaIO.CMIOExtensionStreamSource::from_object(source.as_object()),
    ),
    "CMIOExtensionStream",
  )
  assert_eq(need(stream.localized_name(), "localizedName").to_str(), "objc2 stream")
  assert_eq(stream.direction(), @CoreMediaIO.CMIOExtensionStreamDirectionSource)
  assert_eq(stream.clock_type(), 0L)
  assert_true(stream.custom_clock_configuration() is None)
  device.add_stream(stream)
  assert_eq(need(device.streams(), "streams").len(), 1)
}