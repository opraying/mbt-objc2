///|
/// Black-box AudioToolbox. No objc2 `src/tests`. Offline round-trips:
/// `AUParameterTree` factory (create / lookup / value), Apple's `AUDelay`
/// effect instantiated in-process through `AUAudioUnit` + `AudioComponent*`,
/// and a `MusicSequence` (tracks, tempo, beats/seconds, SMF data round-trip).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn f64_le(b : Bytes) -> Double {
  let mut bits = 0UL
  for i = 7; i >= 0; i = i - 1 {
    bits = (bits << 8) | b[i].to_uint64()
  }
  bits.reinterpret_as_double()
}

///|
fn rw_flags() -> @Objc2Runtime.Bitflags[@AudioToolbox.AudioUnitParameterOptions] {
  @AudioToolbox.AudioUnitParameterOptions::flag_is_readable() |
  @AudioToolbox.AudioUnitParameterOptions::flag_is_writable()
}

///|
fn make_param(
  id : String,
  name : String,
  address : UInt64,
) -> @AudioToolbox.AUParameter {
  @AudioToolbox.AUParameterTree::create_parameter_with_identifier(
    @Foundation.NSString::of(id),
    name=@Foundation.NSString::of(name),
    address~,
    min=0.0,
    max=10.0,
    unit=@AudioToolbox.kAudioUnitParameterUnit_Seconds,
    flags=rw_flags(),
  )
}

///|
test "AUAudioUnit is NSObject subclass" {
  assert_true(
    @AudioToolbox.AUAudioUnit::is_subclass_of_class(
      @Objc2Runtime.class_get(b"NSObject"),
    ),
  )
}

///|
test "AUParameterTree createTreeWithChildren empty" {
  let tree = @AudioToolbox.AUParameterTree::create_tree_with_children(
    @Foundation.NSArrayOf::from_array(
      ([] : Array[@AudioToolbox.AUParameterNode]),
    ),
  )
  let params = tree.as_auparametergroup().all_parameters()
  assert_eq(params.len(), 0)
}

///|
test "AUParameterTree parameters, groups, lookup and value round-trip" {
  let delay = make_param("delay", "Delay Time", 7UL)
  assert_eq(delay.as_auparameternode().identifier(), "delay")
  assert_eq(delay.as_auparameternode().display_name(), "Delay Time")
  assert_eq(delay.address(), 7UL)
  assert_eq(delay.min_value(), 0.0)
  assert_eq(delay.max_value(), 10.0)
  assert_eq(delay.unit(), @AudioToolbox.kAudioUnitParameterUnit_Seconds)
  assert_eq(delay.flags(), rw_flags())

  let feedback = make_param("feedback", "Feedback", 8UL)
  let group = @AudioToolbox.AUParameterTree::create_group_with_identifier(
    @Foundation.NSString::of("fx"),
    name=@Foundation.NSString::of("Effect"),
    children=@Foundation.NSArrayOf::from_array([feedback.as_auparameternode()]),
  )
  let tree = @AudioToolbox.AUParameterTree::create_tree_with_children(
    @Foundation.NSArrayOf::from_array([
      delay.as_auparameternode(),
      group.as_auparameternode(),
    ]),
  )
  let all = tree.as_auparametergroup().all_parameters()
  assert_eq(all.len(), 2)
  assert_eq(tree.as_auparametergroup().children().len(), 2)
  // keyPath reflects group nesting.
  assert_eq(delay.as_auparameternode().key_path(), "delay")
  assert_eq(feedback.as_auparameternode().key_path(), "fx.feedback")
  let found = need(tree.parameter_with_address(8UL), "parameterWithAddress:")
  assert_true(found.as_object() == feedback.as_object())
  assert_true(tree.parameter_with_address(99UL) is None)

  delay.set_value(2.5)
  assert_eq(delay.value(), 2.5)
  assert_eq(need(tree.parameter_with_address(7UL), "lookup").value(), 2.5)
}

///|
test "AUGraphNodeInfo returns the node's AudioUnit slot and description" {
  let graph = @AudioToolbox.new_au_graph()
  let desc = (
    @AudioToolbox.kAudioUnitType_Effect, @AudioToolbox.kAudioUnitSubType_Delay, @AudioToolbox.kAudioUnitManufacturer_Apple,
    0U, 0U,
  )
  let node = @AudioToolbox.au_graph_add_node(graph, desc)
  let count = Ref(0U)
  @AudioToolbox.au_graph_get_node_count(graph, count)
  assert_eq(count.val, 1)
  // Struct out + AudioUnit * out in one call; the unit is NULL until opened.
  let (_, (ty, sub, manu, _, _)) = @AudioToolbox.au_graph_node_info(graph, node)
  assert_eq(ty, @AudioToolbox.kAudioUnitType_Effect)
  assert_eq(sub, @AudioToolbox.kAudioUnitSubType_Delay)
  assert_eq(manu, @AudioToolbox.kAudioUnitManufacturer_Apple)
  @AudioToolbox.dispose_au_graph(graph)
}

///|
test "AUAudioUnit instantiates Apple AUDelay in-process" {
  let au = @AudioToolbox.AUAudioUnit::alloc().init_with_component_description(
    (
      @AudioToolbox.kAudioUnitType_Effect, @AudioToolbox.kAudioUnitSubType_Delay,
      @AudioToolbox.kAudioUnitManufacturer_Apple, 0, 0,
    ),
  )
  let (ty, sub, manu, _, _) = au.component_description()
  assert_eq(ty, @AudioToolbox.kAudioUnitType_Effect)
  assert_eq(sub, @AudioToolbox.kAudioUnitSubType_Delay)
  assert_eq(manu, @AudioToolbox.kAudioUnitManufacturer_Apple)
  assert_eq(au.component_description().1, sub)
  assert_true(need(au.component_name(), "componentName").contains("AUDelay"))
  assert_eq(need(au.manufacturer_name(), "manufacturerName"), "Apple")

  // C AudioComponent API on the same component.
  let comp = au.component()
  let name_cf = need(
    @AudioToolbox.audio_component_copy_name(comp),
    "AudioComponentCopyName",
  )
  let name : @Foundation.NSString = need(
    @Objc2Runtime.bridge_from_cf(name_cf.raw()),
    "AudioComponentCopyName",
  )
  assert_true(name.to_string().contains("AUDelay"))
  name_cf.release()
  let ver = @AudioToolbox.audio_component_get_version(comp)
  assert_eq(ver, au.component_version())

  // Parameter tree bridged from the v2 unit.
  let tree = need(au.parameter_tree(), "parameterTree")
  let mix = need(
    tree.parameter_with_id(
      @AudioToolbox.kDelayParam_WetDryMix,
      scope=@AudioToolbox.kAudioUnitScope_Global,
      element=0,
    ),
    "WetDryMix",
  )
  assert_eq(mix.min_value(), 0.0)
  assert_eq(mix.max_value(), 100.0)
  // The bridged tree only weakly references the unit: keep `au` alive below.
  assert_eq(mix.value(), 50.0)
  mix.set_value(25.0)
  assert_eq(mix.value(), 25.0)
  assert_true(tree.as_auparametergroup().all_parameters().len() >= 2)
  assert_true(
    need(au.parameter_tree(), "parameterTree").as_object() == tree.as_object(),
  )
}

///|
test "MusicSequence tracks, tempo, and Standard MIDI File round-trip" {
  let seq = @AudioToolbox.new_music_sequence()
  assert_true(@AudioToolbox.adopt_musicsequence(seq) is Some(_))
  let count = Ref(0U)
  @AudioToolbox.music_sequence_get_track_count(seq, count)
  assert_eq(count.val, 0)
  let t1 = @AudioToolbox.music_sequence_new_track(seq)
  let t2 = @AudioToolbox.music_sequence_new_track(seq)
  assert_true(@AudioToolbox.adopt_musictrack(t1) is Some(_))
  @AudioToolbox.music_sequence_get_track_count(seq, count)
  assert_eq(count.val, 2)
  let idx = @AudioToolbox.music_sequence_get_track_index(seq, t2)
  assert_eq(idx, 1)
  assert_true(@AudioToolbox.music_sequence_get_ind_track(seq, 0) == t1)
  assert_true(@AudioToolbox.music_track_get_sequence(t1) == seq)

  let ty = @AudioToolbox.music_sequence_get_sequence_type(seq)
  assert_eq(ty, @AudioToolbox.kMusicSequenceType_Beats)

  // 120 BPM: 4 beats == 2 seconds.
  let tempo = @AudioToolbox.music_sequence_get_tempo_track(seq)
  @AudioToolbox.music_track_new_extended_tempo_event(tempo, 0.0, 120.0)
  let secs = Bytes::make(8, b'\x00')
  @AudioToolbox.music_sequence_get_seconds_for_beats(seq, 4.0, secs)
  assert_eq(f64_le(secs), 2.0)
  let beats = Bytes::make(8, b'\x00')
  @AudioToolbox.music_sequence_get_beats_for_seconds(seq, 3.0, beats)
  assert_eq(f64_le(beats), 6.0)

  // Write SMF data, check the header, and load it into a fresh sequence.
  let data_cf = need(
    @AudioToolbox.music_sequence_file_create_data(
      seq,
      @AudioToolbox.kMusicSequenceFile_MIDIType,
      @Objc2Runtime.Bitflags::new(0L),
      480,
    ),
    "SMF data",
  )
  let data : @Foundation.NSData = need(
    @Objc2Runtime.bridge_from_cf(data_cf.raw()),
    "SMF data",
  )
  let bytes = data.to_bytes()
  assert_true(bytes.length() > 14)
  assert_eq(bytes[0:4].to_owned(), b"MThd")
  let seq2 = @AudioToolbox.new_music_sequence()
  @AudioToolbox.music_sequence_file_load_data(
    seq2,
    data_cf.raw(),
    @AudioToolbox.kMusicSequenceFile_MIDIType,
    @Objc2Runtime.Bitflags::new(0L),
  )
  data_cf.release()
  let secs2 = Bytes::make(8, b'\x00')
  @AudioToolbox.music_sequence_get_seconds_for_beats(seq2, 4.0, secs2)
  assert_eq(f64_le(secs2), 2.0)
  @AudioToolbox.dispose_music_sequence(seq2)
  @AudioToolbox.dispose_music_sequence(seq)
}

///|
fn push_f32_le(buf : Array[Byte], v : Double) -> Unit {
  let bits = Float::from_double(v).reinterpret_as_uint()
  buf.push((bits & 0xFFU).to_byte())
  buf.push(((bits >> 8) & 0xFFU).to_byte())
  buf.push(((bits >> 16) & 0xFFU).to_byte())
  buf.push(((bits >> 24) & 0xFFU).to_byte())
}

///|
test "Wave 21: PcmOutputStream offline SPSC ring buffer, wrap-around, underrun, and sample clock" {
  let stream = @AudioToolbox.PcmOutputStream::new_offline(
    sample_rate=48000.0,
    channels=2,
    frames_per_buffer=128,
    ring_capacity_frames=300,
  )
  // Rounded up to power of 2 >= 300 -> 512
  assert_eq(stream.sample_rate(), 48000.0)
  assert_eq(stream.channels(), 2)
  assert_eq(stream.frames_per_buffer(), 128)
  assert_eq(stream.ring_capacity_frames(), 512)
  assert_eq(stream.buffered_frames(), 0)
  assert_eq(stream.available_write_frames(), 512)
  assert_eq(stream.frames_rendered(), 0UL)
  assert_eq(stream.current_time_seconds(), 0.0)
  assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Idle)
  assert_false(stream.is_running())

  stream.start()
  assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Running)
  assert_true(stream.is_running())

  // Push 400 stereo frames via FixedArray[Float]
  let src : FixedArray[Float] = FixedArray::makei(400 * 2, fn(i) {
    let frame = i / 2
    let ch = i % 2
    Float::from_double(
      (frame + 1).to_double() * (if ch == 0 { 0.001 } else { -0.001 }),
    )
  })
  assert_eq(stream.push_f32_samples(src), 400)
  assert_eq(stream.buffered_frames(), 400)
  assert_eq(stream.available_write_frames(), 112)

  // Attempting to push 200 more frames clamps to remaining 112 frames
  assert_eq(stream.push_f32_samples(src, frame_count=200), 112)
  assert_eq(stream.buffered_frames(), 512)
  assert_eq(stream.available_write_frames(), 0)

  // Drain 300 frames, leaving 212 in ring, then push 300 frames across ring wrap-around
  let out1 : FixedArray[Float] = FixedArray::make(
    300 * 2,
    Float::from_double(0.0),
  )
  assert_eq(stream.render_offline_f32(out1), 300)
  assert_eq(stream.frames_rendered(), 300UL)
  assert_eq(stream.underrun_frames(), 0UL)
  assert_true((out1[0].to_double() - 0.001).abs() < 1.0e-5)
  assert_true((out1[1].to_double() + 0.001).abs() < 1.0e-5)
  assert_true((out1[299 * 2].to_double() - 0.3).abs() < 1.0e-4)

  // Push 200 frames wrapping past index 512 -> 0
  let src2 : FixedArray[Float] = FixedArray::makei(200 * 2, fn(i) {
    Float::from_double((i + 1).to_double() * 0.25)
  })
  assert_eq(stream.push_f32_samples(src2), 200)
  assert_eq(stream.buffered_frames(), 412)

  // Drain remaining 212 + 200 = 412, plus 88 underrun frames in one 500-frame pull
  let out2 : FixedArray[Float] = FixedArray::make(
    500 * 2,
    Float::from_double(99.0),
  )
  let pulled = stream.render_offline_f32(out2)
  assert_eq(pulled, 412)
  assert_eq(stream.buffered_frames(), 0)
  assert_eq(stream.frames_rendered(), 800UL)
  assert_eq(stream.underrun_frames(), 88UL)
  assert_true((stream.current_time_seconds() - 800.0 / 48000.0).abs() < 1.0e-9)
  // Verify wrapped samples at offset 212 and zero-filled underrun tail at offset 412..499
  assert_true((out2[212 * 2].to_double() - 0.25).abs() < 1.0e-5)
  assert_eq(out2[412 * 2].to_double(), 0.0)
  assert_eq(out2[499 * 2 + 1].to_double(), 0.0)

  // push_f32_bytes with unaligned byte offset = 1
  let raw_bytes_arr : Array[Byte] = [b'\xAA']
  push_f32_le(raw_bytes_arr, 0.5)
  push_f32_le(raw_bytes_arr, -0.5)
  push_f32_le(raw_bytes_arr, 0.75)
  push_f32_le(raw_bytes_arr, -0.75)
  let raw_bytes = Bytes::from_array(raw_bytes_arr[:])
  assert_eq(stream.push_f32_bytes(raw_bytes, offset=1), 2)
  let out3 : FixedArray[Float] = FixedArray::make(4, Float::from_double(0.0))
  assert_eq(stream.render_offline_f32(out3), 2)
  assert_true((out3[0].to_double() - 0.5).abs() < 1.0e-6)
  assert_true((out3[1].to_double() + 0.5).abs() < 1.0e-6)
  assert_true((out3[2].to_double() - 0.75).abs() < 1.0e-6)
  assert_true((out3[3].to_double() + 0.75).abs() < 1.0e-6)

  // Suspend / resume / clear_buffer / close lifecycle
  stream.suspend()
  assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Suspended)
  assert_eq(stream.push_f32_samples(src, frame_count=10), 10)
  stream.clear_buffer()
  assert_eq(stream.buffered_frames(), 0)
  stream.resume_()
  assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Running)
  stream.close()
  assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Closed)
  assert_eq(stream.push_f32_samples(src, frame_count=10), 0)
  stream.close() // idempotent
}

///|
test "Wave 21: PcmOutputStream live AudioUnit lifecycle (macOS/iOS)" {
  let live_res : Result[
    @AudioToolbox.PcmOutputStream,
    @Objc2Runtime.StatusError,
  ] = Ok(
    @AudioToolbox.PcmOutputStream::new(
      sample_rate=48000.0,
      channels=2,
      frames_per_buffer=256,
    ),
  ) catch {
    e => Err(e)
  }
  match live_res {
    Ok(stream) => {
      assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Idle)
      let silence : FixedArray[Float] = FixedArray::make(
        256 * 2,
        Float::from_double(0.0),
      )
      assert_eq(stream.push_f32_samples(silence), 256)
      stream.start()
      assert_true(stream.is_running())
      assert_true(stream.output_latency_seconds() >= 0.0)
      stream.suspend()
      assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Suspended)
      stream.resume_()
      assert_true(stream.is_running())
      stream.close()
      assert_eq(stream.state(), @AudioToolbox.PcmOutputState::Closed)
    }
    Err(_) => ()
  }
}

///|
test "IOS-P1-1: AVAudioSession configure/deactivate and stream interruption counters" {
  // On macOS/Catalyst/watchOS these succeed as no-ops; on iOS/tvOS/visionOS
  // Simulator they exercise AVAudioSession setCategory:mode:options:error:
  // and setActive:error:.
  let cfg_res : Result[Unit, @Objc2Runtime.StatusError] = Ok(
    @AudioToolbox.configure_audio_session(
      category=@AudioToolbox.AudioSessionCategory::Playback,
      mode=@AudioToolbox.AudioSessionMode::Default,
      mix_with_others=true,
      allow_bluetooth=true,
      default_to_speaker=true,
      active=true,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(cfg_res is Ok(_))
  let stream = @AudioToolbox.PcmOutputStream::new_offline(
    sample_rate=48000.0,
    channels=2,
    frames_per_buffer=256,
  )
  assert_eq(stream.interruption_count(), 0UL)
  assert_eq(stream.media_reset_count(), 0UL)
  stream.close()
  let deact_res : Result[Unit, @Objc2Runtime.StatusError] = Ok(
    @AudioToolbox.deactivate_audio_session(notify_others=true),
  ) catch {
    e => Err(e)
  }
  assert_true(deact_res is Ok(_))
}

///|
test "AV-1: PcmInputStream offline SPSC ring buffer, overrun accounting, bounds clamp, and lifecycle" {
  // Invalid parameter rejection
  let bad = Ok(
    @AudioToolbox.PcmInputStream::open(sample_rate=0.0, offline=true),
  ) catch {
    e => Err(e)
  }
  assert_true(bad is Err(_))

  let inp = @AudioToolbox.PcmInputStream::open(
    sample_rate=48000.0,
    channels=2,
    frames_per_buffer=64,
    ring_capacity_frames=128,
    offline=true,
  )
  assert_eq(inp.sample_rate(), 48000.0)
  assert_eq(inp.channels(), 2)
  assert_eq(inp.frames_per_buffer(), 64)
  assert_eq(inp.ring_capacity_frames(), 128)
  assert_eq(inp.state(), @AudioToolbox.PcmOutputState::Idle)
  assert_eq(inp.interruption_count(), 0UL)
  assert_eq(inp.media_reset_count(), 0UL)

  inp.start()
  assert_true(inp.is_running())

  // Push 160 stereo frames into a 128-frame ring -> 128 captured, 32 overrun
  let src = FixedArray::makei(160 * 2, fn(i) {
    Float::from_double((i % 256).to_double() * 0.01)
  })
  assert_eq(inp.push_offline_f32(src), 128)
  assert_eq(inp.available_frames(), 128)
  assert_eq(inp.frames_captured(), 128UL)
  assert_eq(inp.overrun_frames(), 32UL)

  // Pull 80 frames with wrap-around test; verify bounds clamp on smaller dst
  let small_dst = FixedArray::make(10 * 2, Float::from_double(0.0))
  assert_eq(inp.pull_f32_samples(small_dst, max_frames=999), 10)
  assert_true((small_dst[0].to_double() - 0.0).abs() < 1.0e-5)
  assert_true((small_dst[1].to_double() - 0.01).abs() < 1.0e-5)
  assert_eq(inp.available_frames(), 118)

  // Push 10 more frames to wrap around the ring boundary
  let tail = FixedArray::make(10 * 2, Float::from_double(0.75))
  assert_eq(inp.push_offline_f32(tail), 10)
  assert_eq(inp.available_frames(), 128)
  assert_eq(inp.frames_captured(), 138UL)

  // Drain all 128 frames and verify wrapped tail samples
  let full_dst = FixedArray::make(128 * 2, Float::from_double(0.0))
  assert_eq(inp.pull_f32_samples(full_dst), 128)
  assert_eq(inp.available_frames(), 0)
  assert_true((full_dst[118 * 2].to_double() - 0.75).abs() < 1.0e-5)
  assert_true((full_dst[127 * 2 + 1].to_double() - 0.75).abs() < 1.0e-5)

  // Suspend / clear_buffer / resume / close lifecycle + GC finalizer safety
  inp.suspend()
  assert_eq(inp.state(), @AudioToolbox.PcmOutputState::Suspended)
  assert_eq(inp.push_offline_f32(tail), 10)
  inp.clear_buffer()
  assert_eq(inp.available_frames(), 0)
  inp.resume_()
  assert_true(inp.is_running())
  inp.close()
  assert_eq(inp.state(), @AudioToolbox.PcmOutputState::Closed)
  assert_eq(inp.pull_f32_samples(full_dst), 0)
  inp.close()

  // Unclosed offline streams dropped to GC finalizer under ASan/TSan
  for _ in 0..<16 {
    let ephem = @AudioToolbox.PcmInputStream::open(
      sample_rate=44100.0,
      channels=1,
      frames_per_buffer=64,
      offline=true,
    )
    ephem.start()
    ignore(
      ephem.push_offline_f32(FixedArray::make(32, Float::from_double(0.5))),
    )
  }
}
