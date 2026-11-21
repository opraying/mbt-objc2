///|
/// Black-box AVFAudio. Offline format, PCM buffer, channel layout, and audio
/// engine node graph construction without starting hardware audio output.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "AVAudioEngine new" {
  let engine = need(@AVFAudio.AVAudioEngine::new(), "AVAudioEngine")
  assert_false(engine.is_running())
}

///|
test "AVAudioEnvironmentNode listener position round-trip" {
  let node = need(
    @AVFAudio.AVAudioEnvironmentNode::new(),
    "AVAudioEnvironmentNode",
  )
  node.set_listener_position((1.0, 2.0, 3.0))
  assert_eq(node.listener_position(), (1.0, 2.0, 3.0))
  let (x, y, z) = node.listener_position()
  assert_true(x == 1.0)
  assert_true(y == 2.0)
  assert_true(z == 3.0)
}

///|
test "AVAudioFormat standard 48kHz stereo float properties and equality" {
  let raw = need(@AVFAudio.AVAudioFormat::alloc(), "AVAudioFormat alloc")
  let fmt = need(
    raw.init_standard_format_with_sample_rate_channels(48000.0, 2),
    "init_standard_format_with_sample_rate_channels",
  )
  assert_eq(fmt.sample_rate(), 48000.0)
  assert_eq(fmt.channel_count(), 2)
  assert_true(fmt.is_standard())
  assert_eq(fmt.common_format(), @AVFAudio.AVAudioPCMFormatFloat32)
  assert_false(fmt.is_interleaved())

  let fmt2 = need(
    @AVFAudio.AVAudioFormat::standard_with_sample_rate(48000.0, 2),
    "AVAudioFormat::standard_with_sample_rate",
  )
  assert_true(fmt.is_equal(fmt2.as_nsobject()))

  let mono_44k = need(
    @AVFAudio.AVAudioFormat::with_common_format(
      @AVFAudio.AVAudioPCMFormatInt16,
      44100.0,
      1,
      interleaved=true,
    ),
    "AVAudioFormat::with_common_format",
  )
  assert_false(mono_44k.is_standard())
  assert_eq(mono_44k.common_format(), @AVFAudio.AVAudioPCMFormatInt16)
  assert_eq(mono_44k.sample_rate(), 44100.0)
  assert_eq(mono_44k.channel_count(), 1)
  assert_true(mono_44k.is_interleaved())
  assert_false(fmt.is_equal(mono_44k.as_nsobject()))
}

///|
test "AVAudioChannelLayout stereo layout tag and format integration" {
  // kAudioChannelLayoutTag_Stereo = (101 << 16) | 2 = 6619138
  let stereo_tag = (101U << 16) | 2U
  let layout = need(
    @AVFAudio.AVAudioChannelLayout::with_tag(stereo_tag),
    "AVAudioChannelLayout::with_tag",
  )
  assert_eq(layout.layout_tag(), stereo_tag)
  assert_eq(layout.channel_count(), 2)

  let fmt = need(
    @AVFAudio.AVAudioFormat::standard_with_layout(48000.0, layout),
    "AVAudioFormat::standard_with_layout",
  )
  assert_eq(fmt.channel_count(), 2)
  assert_eq(fmt.sample_rate(), 48000.0)
  let roundtrip_layout = need(fmt.channel_layout(), "fmt.channel_layout")
  assert_true(layout.is_equal(roundtrip_layout.as_nsobject()))
}

///|
test "AVAudioPCMBuffer allocation and frame_length round-trip" {
  let fmt = need(
    @AVFAudio.AVAudioFormat::standard_with_sample_rate(48000.0, 2),
    "stereo 48kHz format",
  )
  let raw_buf = need(
    @AVFAudio.AVAudioPCMBuffer::alloc(),
    "AVAudioPCMBuffer alloc",
  )
  let buf = need(
    raw_buf.init_with_pcm_format(fmt, frame_capacity=1024),
    "init_with_pcm_format_frame_capacity",
  )
  assert_eq(buf.frame_capacity(), 1024)
  assert_eq(buf.frame_length(), 0)
  buf.set_frame_length(512)
  assert_eq(buf.frame_capacity(), 1024)
  assert_eq(buf.frame_length(), 512)
  assert_true(buf.stride() >= 1UL)

  let buf2 = need(
    @AVFAudio.AVAudioPCMBuffer::with_capacity(fmt, 256),
    "AVAudioPCMBuffer::with_capacity",
  )
  assert_eq(buf2.frame_capacity(), 256)
}

///|
test "AVAudioEngine offline attach, connect, and detach AVAudioPlayerNode" {
  let engine = need(@AVFAudio.AVAudioEngine::new(), "AVAudioEngine")
  let player = need(@AVFAudio.AVAudioPlayerNode::new(), "AVAudioPlayerNode")
  let mixer = need(@AVFAudio.AVAudioMixerNode::new(), "AVAudioMixerNode")
  let fmt = need(
    @AVFAudio.AVAudioFormat::standard_with_sample_rate(48000.0, 2),
    "stereo 48kHz format",
  )

  assert_false(player.is_playing())
  engine.attach_node(player.as_avaudionode())
  engine.attach_node(mixer.as_avaudionode())

  let attached = need(engine.attached_nodes(), "attached_nodes")
  assert_true(attached.count() >= 2UL)
  assert_true(attached.contains_object(player.as_avaudionode()))
  assert_true(attached.contains_object(mixer.as_avaudionode()))

  engine.connect_to_format(
    player.as_avaudionode(),
    mixer.as_avaudionode(),
    format=fmt,
  )
  let points = need(
    engine.output_connection_points_for_node(
      player.as_avaudionode(),
      output_bus=0UL,
    ),
    "output_connection_points",
  )
  assert_eq(points.count(), 1UL)

  engine.detach_node(player.as_avaudionode())
  let attached_after = need(engine.attached_nodes(), "attached_nodes after")
  assert_false(attached_after.contains_object(player.as_avaudionode()))
  assert_false(engine.is_running())
}

///|
test "AVAudioPCMBuffer floatChannelData: one writable pointer per channel" {
  let fmt = need(
    need(@AVFAudio.AVAudioFormat::alloc(), "alloc").init_standard_format_with_sample_rate_channels(
      44100.0, 2,
    ),
    "format",
  )
  let buf = need(
    need(@AVFAudio.AVAudioPCMBuffer::alloc(), "alloc").init_with_pcm_format(
      fmt,
      frame_capacity=16,
    ),
    "buffer",
  )
  buf.set_frame_length(16)
  let chans = buf.float_channel_data()
  assert_false(@Objc2Runtime.ptr_is_null(chans))
  let left = @Objc2Runtime.ptr_read_ptr(chans, 0L)
  let right = @Objc2Runtime.ptr_read_ptr(chans, 1L)
  assert_false(@Objc2Runtime.ptr_is_null(left))
  assert_false(left == right)
  // Write one float32 sample (1.0 = 0x3F800000 LE) and read it back.
  @Objc2Runtime.ptr_write_bytes(left, b"\x00\x00\x80\x3f")
  assert_eq(@Objc2Runtime.ptr_read_bytes(left, 4), b"\x00\x00\x80\x3f")
  // Standard formats are float: no int16 channel data.
  assert_true(@Objc2Runtime.ptr_is_null(buf.int16_channel_data()))
}