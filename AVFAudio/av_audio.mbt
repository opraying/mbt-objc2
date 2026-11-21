///|
/// Ergonomic constructors for `AVAudioFormat`, `AVAudioPCMBuffer`, and
/// `AVAudioChannelLayout`.

///|
/// Allocate and initialize a standard non-interleaved float32 `AVAudioFormat`
/// (`-[AVAudioFormat initStandardFormatWithSampleRate:channels:]`).
pub fn AVAudioFormat::standard_with_sample_rate(
  sample_rate : Double,
  channels : UInt,
) -> AVAudioFormat? {
  match AVAudioFormat::alloc() {
    Some(raw) =>
      raw.init_standard_format_with_sample_rate_channels(sample_rate, channels)
    None => None
  }
}

///|
/// Allocate and initialize a standard float32 `AVAudioFormat` with an explicit
/// `AVAudioChannelLayout`
/// (`-[AVAudioFormat initStandardFormatWithSampleRate:channelLayout:]`).
pub fn AVAudioFormat::standard_with_layout(
  sample_rate : Double,
  layout : AVAudioChannelLayout,
) -> AVAudioFormat? {
  match AVAudioFormat::alloc() {
    Some(raw) =>
      raw.init_standard_format_with_sample_rate_channel_layout(
        sample_rate,
        layout,
      )
    None => None
  }
}

///|
/// Allocate and initialize an `AVAudioFormat` with an explicit
/// `AVAudioCommonFormat`
/// (`-[AVAudioFormat initWithCommonFormat:sampleRate:channels:interleaved:]`).
pub fn AVAudioFormat::with_common_format(
  common_format : UInt64,
  sample_rate : Double,
  channels : UInt,
  interleaved? : Bool = false,
) -> AVAudioFormat? {
  match AVAudioFormat::alloc() {
    Some(raw) =>
      raw.init_with_common_format_sample_rate_channels_interleaved(
        common_format,
        sample_rate,
        channels,
        interleaved,
      )
    None => None
  }
}

///|
/// Allocate an `AVAudioPCMBuffer` for `format` with `frame_capacity` frames
/// (`-[AVAudioPCMBuffer initWithPCMFormat:frameCapacity:]`).
pub fn AVAudioPCMBuffer::with_capacity(
  format : AVAudioFormat,
  frame_capacity : UInt,
) -> AVAudioPCMBuffer? {
  match AVAudioPCMBuffer::alloc() {
    Some(raw) =>
      raw.init_with_pcm_format_frame_capacity(format, frame_capacity)
    None => None
  }
}

///|
/// Construct an `AVAudioChannelLayout` from a CoreAudio `AudioChannelLayoutTag`
/// (`+[AVAudioChannelLayout layoutWithLayoutTag:]`).
pub fn AVAudioChannelLayout::with_tag(
  layout_tag : UInt,
) -> AVAudioChannelLayout? {
  AVAudioChannelLayout::layout_with_layout_tag(layout_tag)
}
