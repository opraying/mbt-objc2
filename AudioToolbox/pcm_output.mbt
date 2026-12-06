///|
/// - **Overlay**: raii-async
///
/// Low-latency float32 interleaved PCM audio output stream (`AudioUnit` +
/// lock-free SPSC ring buffer) usable across macOS and iOS as the Apple native
/// backend for `AudioContext`.

///|
/// `AVAudioSession` category used on iOS / tvOS / visionOS when configuring
/// hardware audio output via `configure_audio_session`.
#derive(Eq, Debug)
pub(all) enum AudioSessionCategory {
  Ambient
  SoloAmbient
  Playback
  Record
  PlayAndRecord
  MultiRoute
}

///|
pub extend AudioSessionCategory with Eq::{equal, not_equal}

///|
pub extend AudioSessionCategory with @debug.Debug::{to_repr}

///|
pub impl Show for AudioSessionCategory with fn output(self, logger) {
  let name = match self {
    Ambient => "Ambient"
    SoloAmbient => "SoloAmbient"
    Playback => "Playback"
    Record => "Record"
    PlayAndRecord => "PlayAndRecord"
    MultiRoute => "MultiRoute"
  }
  logger.write_string(name)
}

///|
pub extend AudioSessionCategory with Show::{output, to_string}

///|
/// `AVAudioSession` mode paired with `AudioSessionCategory`.
#derive(Eq, Debug)
pub(all) enum AudioSessionMode {
  Default
  VoiceChat
  VideoChat
  GameChat
  Measurement
  MoviePlayback
  VideoRecording
  SpokenAudio
}

///|
pub extend AudioSessionMode with Eq::{equal, not_equal}

///|
pub extend AudioSessionMode with @debug.Debug::{to_repr}

///|
pub impl Show for AudioSessionMode with fn output(self, logger) {
  let name = match self {
    Default => "Default"
    VoiceChat => "VoiceChat"
    VideoChat => "VideoChat"
    GameChat => "GameChat"
    Measurement => "Measurement"
    MoviePlayback => "MoviePlayback"
    VideoRecording => "VideoRecording"
    SpokenAudio => "SpokenAudio"
  }
  logger.write_string(name)
}

///|
pub extend AudioSessionMode with Show::{output, to_string}

///|
extern "C" fn objc2_pcm_audio_session_configure_ffi(
  category : Int32,
  mode : Int32,
  options_mask : Int32,
  activate : Int32,
) -> Int32 = "objc2_pcm_audio_session_configure"

///|
extern "C" fn objc2_pcm_audio_session_deactivate_ffi(
  notify_others : Int32,
) -> Int32 = "objc2_pcm_audio_session_deactivate"

///|
#borrow(raw)
extern "C" fn objc2_pcm_interruption_count_ffi(raw : RawPcmStream) -> UInt64 = "objc2_pcm_interruption_count"

///|
#borrow(raw)
extern "C" fn objc2_pcm_media_reset_count_ffi(raw : RawPcmStream) -> UInt64 = "objc2_pcm_media_reset_count"

///|
/// Configure and optionally activate the shared `AVAudioSession` on iOS, tvOS,
/// and visionOS (no-op returning `()` on macOS, Mac Catalyst, and watchOS).
///
/// Defaults to `Playback` + `Default` mode with `active = true` so hardware
/// `RemoteIO` streams continue playing regardless of the hardware Silent switch.
pub fn configure_audio_session(
  category~ : AudioSessionCategory = Playback,
  mode~ : AudioSessionMode = Default,
  mix_with_others~ : Bool = false,
  allow_bluetooth~ : Bool = false,
  default_to_speaker~ : Bool = false,
  duck_others~ : Bool = false,
  active~ : Bool = true,
) -> Unit raise @Objc2Runtime.StatusError {
  let cat_code = match category {
    Ambient => 0
    SoloAmbient => 1
    Playback => 2
    Record => 3
    PlayAndRecord => 4
    MultiRoute => 5
  }
  let mode_code = match mode {
    Default => 0
    VoiceChat => 1
    VideoChat => 2
    GameChat => 3
    Measurement => 4
    MoviePlayback => 5
    VideoRecording => 6
    SpokenAudio => 7
  }
  let mut mask = 0
  if mix_with_others {
    mask = mask | 1
  }
  if allow_bluetooth {
    mask = mask | 2
  }
  if default_to_speaker {
    mask = mask | 4
  }
  if duck_others {
    mask = mask | 8
  }
  let st = objc2_pcm_audio_session_configure_ffi(
    cat_code,
    mode_code,
    mask,
    if active {
      1
    } else {
      0
    },
  )
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Deactivate the shared `AVAudioSession` on iOS, tvOS, and visionOS (no-op on
/// macOS, Mac Catalyst, and watchOS).
pub fn deactivate_audio_session(
  notify_others~ : Bool = true,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_audio_session_deactivate_ffi(
    if notify_others {
      1
    } else {
      0
    },
  )
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Number of `AVAudioSessionInterruptionNotification` (Began) events handled by
/// this stream.
pub fn PcmOutputStream::interruption_count(self : PcmOutputStream) -> UInt64 {
  objc2_pcm_interruption_count_ffi(self.raw)
}

///|
/// Number of `AVAudioSessionMediaServicesWereResetNotification` rebuilds
/// handled by this stream.
pub fn PcmOutputStream::media_reset_count(self : PcmOutputStream) -> UInt64 {
  objc2_pcm_media_reset_count_ffi(self.raw)
}

///|
/// Lifecycle state of a `PcmOutputStream`.
#derive(Eq, Debug)
pub(all) enum PcmOutputState {
  Idle
  Running
  Suspended
  Closed
}

///|
pub extend PcmOutputState with Eq::{equal, not_equal}

///|
pub extend PcmOutputState with @debug.Debug::{to_repr}

///|
pub impl Show for PcmOutputState with fn output(self, logger) {
  let name = match self {
    Idle => "Idle"
    Running => "Running"
    Suspended => "Suspended"
    Closed => "Closed"
  }
  logger.write_string(name)
}

///|
pub extend PcmOutputState with Show::{output, to_string}

///|
priv type RawPcmStream

///|
/// Low-latency float32 interleaved PCM audio output stream backed by a
/// lock-free single-producer single-consumer (SPSC) ring buffer and an Apple
/// output `AudioUnit` (`DefaultOutput` on macOS, `RemoteIO` on iOS/tvOS/visionOS).
pub struct PcmOutputStream {
  priv raw : RawPcmStream
}

///|
#borrow(h)
extern "C" fn objc2_pcm_is_null(h : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(h)
extern "C" fn objc2_assume_pcm(h : NullableObject) -> RawPcmStream = "objc2_assume_object"

///|
#borrow(out_status)
extern "C" fn objc2_pcm_create_ffi(
  sample_rate : Double,
  channels : Int32,
  frames_per_buffer : Int32,
  ring_capacity_frames : Int32,
  offline : Bool,
  out_status : FixedArray[Int32],
) -> NullableObject = "objc2_pcm_create"

///|
#borrow(raw)
extern "C" fn objc2_pcm_start_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_start"

///|
#borrow(raw)
extern "C" fn objc2_pcm_suspend_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_suspend"

///|
#borrow(raw)
extern "C" fn objc2_pcm_resume_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_resume"

///|
#borrow(raw)
extern "C" fn objc2_pcm_close_ffi(raw : RawPcmStream) -> Unit = "objc2_pcm_close"

///|
#borrow(raw)
extern "C" fn objc2_pcm_clear_buffer_ffi(raw : RawPcmStream) -> Unit = "objc2_pcm_clear_buffer"

///|
#borrow(raw, samples)
extern "C" fn objc2_pcm_push_f32_samples_ffi(
  raw : RawPcmStream,
  samples : FixedArray[Float],
  frame_count : Int32,
) -> Int32 = "objc2_pcm_push_f32_samples"

///|
#borrow(raw, bytes)
extern "C" fn objc2_pcm_push_f32_bytes_ffi(
  raw : RawPcmStream,
  bytes : Bytes,
  offset : Int32,
  frame_count : Int32,
) -> Int32 = "objc2_pcm_push_f32_bytes"

///|
#borrow(raw, out)
extern "C" fn objc2_pcm_render_offline_f32_ffi(
  raw : RawPcmStream,
  out : FixedArray[Float],
  frame_count : Int32,
) -> Int32 = "objc2_pcm_render_offline_f32"

///|
#borrow(raw)
extern "C" fn objc2_pcm_sample_rate_ffi(raw : RawPcmStream) -> Double = "objc2_pcm_sample_rate"

///|
#borrow(raw)
extern "C" fn objc2_pcm_channels_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_channels"

///|
#borrow(raw)
extern "C" fn objc2_pcm_frames_per_buffer_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_frames_per_buffer"

///|
#borrow(raw)
extern "C" fn objc2_pcm_ring_capacity_frames_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_ring_capacity_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_buffered_frames_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_buffered_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_frames_rendered_ffi(raw : RawPcmStream) -> UInt64 = "objc2_pcm_frames_rendered"

///|
#borrow(raw)
extern "C" fn objc2_pcm_underrun_frames_ffi(raw : RawPcmStream) -> UInt64 = "objc2_pcm_underrun_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_output_latency_seconds_ffi(
  raw : RawPcmStream,
) -> Double = "objc2_pcm_output_latency_seconds"

///|
#borrow(raw)
extern "C" fn objc2_pcm_state_ffi(raw : RawPcmStream) -> Int32 = "objc2_pcm_state"

///|
fn open_pcm_stream(
  sample_rate : Double,
  channels : Int32,
  frames_per_buffer : Int32,
  ring_capacity_frames : Int32,
  offline : Bool,
) -> PcmOutputStream raise @Objc2Runtime.StatusError {
  let out_status : FixedArray[Int32] = [0]
  let raw = objc2_pcm_create_ffi(
    sample_rate, channels, frames_per_buffer, ring_capacity_frames, offline, out_status,
  )
  if objc2_pcm_is_null(raw) {
    let code = if out_status[0] != 0 { out_status[0] } else { -50 }
    @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, code)
    abort("unreachable")
  } else {
    { raw: objc2_assume_pcm(raw), }
  }
}

///|
/// Open a hardware-backed low-latency float32 interleaved PCM output stream.
///
/// `ring_capacity_frames` defaults to `0` (auto-sized power-of-two capacity of
/// at least `max(frames_per_buffer * 8, 2048)` frames).
pub fn PcmOutputStream::new(
  sample_rate~ : Double = 48000.0,
  channels~ : Int32 = 2,
  frames_per_buffer~ : Int32 = 256,
  ring_capacity_frames~ : Int32 = 0,
) -> PcmOutputStream raise @Objc2Runtime.StatusError {
  open_pcm_stream(
    sample_rate, channels, frames_per_buffer, ring_capacity_frames, false,
  )
}

///|
/// Open an offline (no hardware device) float32 interleaved PCM ring stream,
/// suitable for deterministic DSP testing or headless rendering via
/// `render_offline_f32`.
pub fn PcmOutputStream::new_offline(
  sample_rate~ : Double = 48000.0,
  channels~ : Int32 = 2,
  frames_per_buffer~ : Int32 = 256,
  ring_capacity_frames~ : Int32 = 0,
) -> PcmOutputStream raise @Objc2Runtime.StatusError {
  open_pcm_stream(
    sample_rate, channels, frames_per_buffer, ring_capacity_frames, true,
  )
}

///|
/// Start audio output rendering (`AudioOutputUnitStart`).
pub fn PcmOutputStream::start(
  self : PcmOutputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_start_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Suspend audio output rendering (`AudioOutputUnitStop`) while keeping the
/// stream and rendered frame clock intact.
pub fn PcmOutputStream::suspend(
  self : PcmOutputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_suspend_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Resume audio output rendering after `suspend()`.
pub fn PcmOutputStream::resume_(
  self : PcmOutputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_resume_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Stop and dispose the underlying `AudioUnit` and free the ring buffer.
/// Idempotent.
pub fn PcmOutputStream::close(self : PcmOutputStream) -> Unit {
  objc2_pcm_close_ffi(self.raw)
}

///|
/// Discard all queued unread frames when the stream is not actively `Running`.
pub fn PcmOutputStream::clear_buffer(self : PcmOutputStream) -> Unit {
  objc2_pcm_clear_buffer_ffi(self.raw)
}

///|
/// Push interleaved float32 PCM frames into the lock-free ring buffer without
/// blocking. Returns the number of frames actually written (`<= frame_count`).
pub fn PcmOutputStream::push_f32_samples(
  self : PcmOutputStream,
  samples : FixedArray[Float],
  frame_count? : Int32,
) -> Int32 {
  let ch = self.channels()
  if ch <= 0 {
    return 0
  }
  let max_frames = samples.length() / ch
  let want = match frame_count {
    Some(n) => if n < max_frames { n } else { max_frames }
    None => max_frames
  }
  if want <= 0 {
    return 0
  }
  objc2_pcm_push_f32_samples_ffi(self.raw, samples, want)
}

///|
/// Push little-endian float32 interleaved PCM frames from `bytes` starting at
/// byte `offset` into the lock-free ring buffer. Returns frames written.
pub fn PcmOutputStream::push_f32_bytes(
  self : PcmOutputStream,
  bytes : Bytes,
  offset~ : Int32 = 0,
  frame_count? : Int32,
) -> Int32 {
  let ch = self.channels()
  if ch <= 0 || offset < 0 || offset >= bytes.length() {
    return 0
  }
  let frame_bytes = ch * 4
  let max_frames = (bytes.length() - offset) / frame_bytes
  let want = match frame_count {
    Some(n) => if n < max_frames { n } else { max_frames }
    None => max_frames
  }
  if want <= 0 {
    return 0
  }
  objc2_pcm_push_f32_bytes_ffi(self.raw, bytes, offset, want)
}

///|
/// Pull up to `frame_count` interleaved float32 frames into `out` when running
/// an offline stream (or while suspended/idle), zero-filling any underrun and
/// advancing `frames_rendered()`. Returns the number of frames supplied by the
/// ring buffer (before silence fill).
pub fn PcmOutputStream::render_offline_f32(
  self : PcmOutputStream,
  out : FixedArray[Float],
  frame_count? : Int32,
) -> Int32 {
  let ch = self.channels()
  if ch <= 0 {
    return 0
  }
  let max_frames = out.length() / ch
  let want = match frame_count {
    Some(n) => if n < max_frames { n } else { max_frames }
    None => max_frames
  }
  if want <= 0 {
    return 0
  }
  objc2_pcm_render_offline_f32_ffi(self.raw, out, want)
}

///|
pub fn PcmOutputStream::sample_rate(self : PcmOutputStream) -> Double {
  objc2_pcm_sample_rate_ffi(self.raw)
}

///|
pub fn PcmOutputStream::channels(self : PcmOutputStream) -> Int32 {
  objc2_pcm_channels_ffi(self.raw)
}

///|
pub fn PcmOutputStream::frames_per_buffer(self : PcmOutputStream) -> Int32 {
  objc2_pcm_frames_per_buffer_ffi(self.raw)
}

///|
pub fn PcmOutputStream::ring_capacity_frames(self : PcmOutputStream) -> Int32 {
  objc2_pcm_ring_capacity_frames_ffi(self.raw)
}

///|
pub fn PcmOutputStream::buffered_frames(self : PcmOutputStream) -> Int32 {
  objc2_pcm_buffered_frames_ffi(self.raw)
}

///|
pub fn PcmOutputStream::available_write_frames(self : PcmOutputStream) -> Int32 {
  let cap = self.ring_capacity_frames()
  let used = self.buffered_frames()
  if cap > used {
    cap - used
  } else {
    0
  }
}

///|
/// Total frames rendered since stream creation (sample-accurate clock base).
pub fn PcmOutputStream::frames_rendered(self : PcmOutputStream) -> UInt64 {
  objc2_pcm_frames_rendered_ffi(self.raw)
}

///|
/// Total silence-filled frames due to ring underruns.
pub fn PcmOutputStream::underrun_frames(self : PcmOutputStream) -> UInt64 {
  objc2_pcm_underrun_frames_ffi(self.raw)
}

///|
/// Sample-accurate rendered stream time in seconds (`frames_rendered / sample_rate`).
pub fn PcmOutputStream::current_time_seconds(self : PcmOutputStream) -> Double {
  let sr = self.sample_rate()
  if sr <= 0.0 {
    0.0
  } else {
    self.frames_rendered().to_double() / sr
  }
}

///|
/// Reported hardware `AudioUnit` latency in seconds (`0.0` for offline streams).
pub fn PcmOutputStream::output_latency_seconds(
  self : PcmOutputStream,
) -> Double {
  objc2_pcm_output_latency_seconds_ffi(self.raw)
}

///|
/// Current lifecycle state of `self`.
pub fn PcmOutputStream::state(self : PcmOutputStream) -> PcmOutputState {
  match objc2_pcm_state_ffi(self.raw) {
    0 => Idle
    1 => Running
    2 => Suspended
    _ => Closed
  }
}

///|
pub fn PcmOutputStream::is_running(self : PcmOutputStream) -> Bool {
  self.state() is Running
}
