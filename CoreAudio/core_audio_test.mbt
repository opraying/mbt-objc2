///|
/// Black-box CoreAudio. No objc2 `src/tests`. Host-time conversions,
/// FourCC enum values against the SDK headers, and the HAL property-info
/// calls whose out-params are scalar pointers (`Bytes`). The
/// `AudioObjectPropertyAddress *` family (`AudioObjectGetPropertyData`, …)
/// is still typed `CFType` (struct-pointer hole) and is not exercised.
/// Aggregate devices / IOProcs touch hardware and stay out.
// port-status: accepted

///|
fn fourcc(s : String) -> UInt32 {
  let mut v = 0U
  for c in s {
    v = (v << 8) | c.to_int().reinterpret_as_uint()
  }
  v
}

///|
test "host time nanos round-trip" {
  let host = @CoreAudio.audio_get_current_host_time()
  assert_true(host > 0UL)
  assert_true(@CoreAudio.audio_get_host_clock_frequency() > 0.0)
  assert_true(@CoreAudio.audio_get_host_clock_minimum_time_delta() >= 0)
  let nanos = @CoreAudio.audio_convert_host_time_to_nanos(host)
  assert_true(nanos > 0UL)
  let back = @CoreAudio.audio_convert_nanos_to_host_time(nanos)
  let delta = if back >= host { back - host } else { host - back }
  assert_true(delta <= 1UL)
  // One second of nanos converts to frequency host ticks.
  let one_s = @CoreAudio.audio_convert_nanos_to_host_time(1_000_000_000UL)
  let freq = @CoreAudio.audio_get_host_clock_frequency()
  let diff = one_s.to_double() - freq
  assert_true(diff < 2.0 && diff > -2.0)
  // Monotonic.
  assert_true(@CoreAudio.audio_get_current_host_time() >= host)
}

///|
test "AudioHardware FourCC constants match AudioHardwareBase.h" {
  assert_eq(@CoreAudio.kAudioObjectSystemObject, 1U)
  assert_eq(@CoreAudio.kAudioObjectUnknown, 0U)
  assert_eq(@CoreAudio.kAudioHardwareNoError, 0)
  assert_eq(@CoreAudio.kAudioObjectPropertyScopeGlobal, fourcc("glob"))
  assert_eq(@CoreAudio.kAudioObjectPropertyElementMain, 0U)
  assert_eq(@CoreAudio.kAudioObjectClassID, fourcc("aobj"))
  assert_eq(@CoreAudio.kAudioObjectPropertyClass, fourcc("clas"))
  assert_eq(@CoreAudio.kAudioObjectPropertyName, fourcc("lnam"))
  assert_eq(@CoreAudio.kAudioDeviceClassID, fourcc("adev"))
  assert_eq(@CoreAudio.kAudioDevicePropertyNominalSampleRate, fourcc("nsrt"))
  assert_eq(@CoreAudio.kAudioHardwarePropertyDevices, fourcc("dev#"))
  assert_eq(
    @CoreAudio.kAudioHardwarePropertyDefaultOutputDevice,
    fourcc("dOut"),
  )
  assert_eq(
    @CoreAudio.kAudioHardwareUnknownPropertyError,
    fourcc("who?").reinterpret_as_int(),
  )
  assert_eq(
    @CoreAudio.kAudioHardwareBadObjectError,
    fourcc("!obj").reinterpret_as_int(),
  )
}

///|
test "AudioHardwareGetPropertyInfo(kAudioHardwarePropertyDevices) size is a list of AudioObjectID" {
  let (size, writable) = @CoreAudio.audio_hardware_get_property_info(
    @CoreAudio.kAudioHardwarePropertyDevices,
  )
  let n = size.to_uint64().reinterpret_as_int64()
  // 0xffffffff sentinel was overwritten with n * sizeof(AudioObjectID).
  assert_true(n != 0xffffffffL)
  assert_eq(n % 4L, 0L)
  // The device list is read-only.
  assert_false(writable)
}

///|
test "AudioDeviceGetPropertyInfo on kAudioObjectUnknown fails" {
  // A failing OSStatus raises StatusError; the _status form keeps the code.
  let (status, _size, _writable) = @CoreAudio.audio_device_get_property_info_status(
    @CoreAudio.kAudioObjectUnknown, 0U, false, @CoreAudio.kAudioDevicePropertyNominalSampleRate,
  )
  assert_true(status != @CoreAudio.kAudioHardwareNoError)
  let raised = try {
    @CoreAudio.audio_device_get_property_info(
      @CoreAudio.kAudioObjectUnknown, 0U, false, @CoreAudio.kAudioDevicePropertyNominalSampleRate,
    )
    |> ignore
    None
  } catch {
    e => Some(e)
  }
  match raised {
    Some(@Objc2Runtime.StatusError(@Objc2Runtime.OSStatus, c)) => {
      assert_eq(c, status)
      inspect(
        raised.unwrap().to_string().has_prefix("OSStatus \{status}"),
        content="true",
      )
    }
    _ => abort("expected StatusError")
  }
}

///|
test "OC-08: AudioObjectPropertyAddress and on_audio_property_changed Subscription" {
  let addr = @CoreAudio.AudioObjectPropertyAddress::new(
    @CoreAudio.K_AUDIO_HARDWARE_PROPERTY_DEFAULT_OUTPUT_DEVICE,
  )
  assert_eq(
    addr.selector,
    @CoreAudio.K_AUDIO_HARDWARE_PROPERTY_DEFAULT_OUTPUT_DEVICE,
  )
  assert_eq(@CoreAudio.K_AUDIO_OBJECT_SYSTEM_OBJECT, 1U)
  assert_eq(
    @CoreAudio.K_AUDIO_HARDWARE_PROPERTY_DEFAULT_INPUT_DEVICE,
    fourcc("dIn "),
  )
  assert_eq(@CoreAudio.K_AUDIO_HARDWARE_PROPERTY_DEVICES, fourcc("dev#"))
  assert_true(addr.to_string().contains("AudioObjectPropertyAddress"))

  let sub = @CoreAudio.on_audio_property_changed(
    @CoreAudio.K_AUDIO_OBJECT_SYSTEM_OBJECT,
    addr,
    fn(_addrs) { () },
  )
  if @Objc2Runtime.target_os() is MacOS {
    assert_true(sub.is_active())
  }
  sub.cancel()
  sub.cancel()
  assert_false(sub.is_active())

  let main_sub = @CoreAudio.on_audio_property_changed(
    @CoreAudio.K_AUDIO_OBJECT_SYSTEM_OBJECT,
    addr,
    fn(_addrs) { () },
    on_main=true,
  )
  if @Objc2Runtime.target_os() is MacOS {
    assert_true(main_sub.is_active())
  }
  main_sub.cancel()
  assert_false(main_sub.is_active())
}

///|
test "CoreAudio typed device enumeration and property queries" {
  let ids = @CoreAudio.audio_device_ids()
  // Even on headless runners ids may be empty, but queries on existing devices must succeed cleanly.
  for id in ids {
    assert_true(id != @CoreAudio.kAudioObjectUnknown)
    let _ = @CoreAudio.audio_device_name(id)
    let _ = @CoreAudio.audio_device_uid(id)
    let _ = @CoreAudio.audio_device_transport_type(id)
    assert_true(@CoreAudio.audio_device_channel_count(id, input=true) >= 0)
    assert_true(@CoreAudio.audio_device_channel_count(id, input=false) >= 0)
    let _ = @CoreAudio.audio_device_can_be_default(id, input=true)
    let _ = @CoreAudio.audio_device_can_be_default(id, input=false)
  }
  // Invalid device ID must fail cleanly without crashing.
  assert_eq(@CoreAudio.audio_device_name(@CoreAudio.kAudioObjectUnknown), None)
  assert_eq(@CoreAudio.audio_device_uid(@CoreAudio.kAudioObjectUnknown), None)
  assert_eq(
    @CoreAudio.audio_device_channel_count(
      @CoreAudio.kAudioObjectUnknown,
      input=true,
    ),
    0,
  )
  assert_false(
    @CoreAudio.audio_device_can_be_default(
      @CoreAudio.kAudioObjectUnknown,
      input=false,
    ),
  )
  let _ = @CoreAudio.audio_default_input_device()
  let _ = @CoreAudio.audio_default_output_device()
}

///|
test "CoreAudio coalesced async property write handles rapid bursts safely" {
  let addr = @CoreAudio.AudioObjectPropertyAddress::new(
    @CoreAudio.kAudioDevicePropertyVolumeScalar,
    scope=@CoreAudio.kAudioObjectPropertyScopeInput,
    element=1U,
  )
  for i in 0..<64 {
    @CoreAudio.audio_set_property_u32_async(
      @CoreAudio.kAudioObjectUnknown,
      addr,
      i.reinterpret_as_uint(),
    )
  }
}
