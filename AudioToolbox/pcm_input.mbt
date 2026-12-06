///|
/// - **Overlay**: raii-async
///
/// Zero-GIL low-latency float32 interleaved PCM audio capture stream
/// (`AudioUnit` + lock-free SPSC ring buffer) usable across macOS (AUHAL) and
/// iOS / tvOS / visionOS / Mac Catalyst (`RemoteIO`).

///|
priv type RawPcmInputStream

///|
/// Low-latency float32 interleaved PCM audio capture stream backed by a
/// lock-free single-producer single-consumer (SPSC) ring buffer and an Apple
/// input `AudioUnit` (`HALOutput` on macOS, `RemoteIO` on iOS/tvOS/visionOS).
///
/// The CoreAudio input callback runs on the real-time I/O thread without ever
/// acquiring `objc2_gil` or touching the MoonBit heap.
pub struct PcmInputStream {
  priv raw : RawPcmInputStream
}

///|
#borrow(h)
extern "C" fn objc2_pcm_in_is_null(h : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(h)
extern "C" fn objc2_assume_pcm_in(h : NullableObject) -> RawPcmInputStream = "objc2_assume_object"

///|
#borrow(out_status)
extern "C" fn objc2_pcm_in_create_ffi(
  sample_rate : Double,
  channels : Int32,
  frames_per_buffer : Int32,
  ring_capacity_frames : Int32,
  offline : Bool,
  out_status : FixedArray[Int32],
) -> NullableObject = "objc2_pcm_in_create"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_start_ffi(raw : RawPcmInputStream) -> Int32 = "objc2_pcm_in_start"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_suspend_ffi(raw : RawPcmInputStream) -> Int32 = "objc2_pcm_in_suspend"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_resume_ffi(raw : RawPcmInputStream) -> Int32 = "objc2_pcm_in_resume"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_close_ffi(raw : RawPcmInputStream) -> Unit = "objc2_pcm_in_close"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_clear_buffer_ffi(raw : RawPcmInputStream) -> Unit = "objc2_pcm_in_clear_buffer"

///|
#borrow(raw, dst)
extern "C" fn objc2_pcm_in_pull_f32_samples_ffi(
  raw : RawPcmInputStream,
  dst : FixedArray[Float],
  max_frames : Int32,
) -> Int32 = "objc2_pcm_in_pull_f32_samples"

///|
#borrow(raw, samples)
extern "C" fn objc2_pcm_in_push_offline_f32_ffi(
  raw : RawPcmInputStream,
  samples : FixedArray[Float],
  frame_count : Int32,
) -> Int32 = "objc2_pcm_in_push_offline_f32"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_sample_rate_ffi(raw : RawPcmInputStream) -> Double = "objc2_pcm_in_sample_rate"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_channels_ffi(raw : RawPcmInputStream) -> Int32 = "objc2_pcm_in_channels"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_frames_per_buffer_ffi(
  raw : RawPcmInputStream,
) -> Int32 = "objc2_pcm_in_frames_per_buffer"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_ring_capacity_frames_ffi(
  raw : RawPcmInputStream,
) -> Int32 = "objc2_pcm_in_ring_capacity_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_available_frames_ffi(
  raw : RawPcmInputStream,
) -> Int32 = "objc2_pcm_in_available_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_frames_captured_ffi(
  raw : RawPcmInputStream,
) -> UInt64 = "objc2_pcm_in_frames_captured"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_overrun_frames_ffi(
  raw : RawPcmInputStream,
) -> UInt64 = "objc2_pcm_in_overrun_frames"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_interruption_count_ffi(
  raw : RawPcmInputStream,
) -> UInt64 = "objc2_pcm_in_interruption_count"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_media_reset_count_ffi(
  raw : RawPcmInputStream,
) -> UInt64 = "objc2_pcm_in_media_reset_count"

///|
#borrow(raw)
extern "C" fn objc2_pcm_in_state_ffi(raw : RawPcmInputStream) -> Int32 = "objc2_pcm_in_state"

///|
/// Open a float32 interleaved PCM audio capture stream (hardware or offline).
///
/// - When `offline = false` (default), opens the platform's hardware input
///   `AudioUnit` (`HALOutput` on macOS, `RemoteIO` on iOS/tvOS/visionOS/Mac
///   Catalyst; raises `unimpErr (-4)` on watchOS). On iOS, configure
///   `AVAudioSession` with `Record` or `PlayAndRecord` via
///   `configure_audio_session` before starting capture.
/// - When `offline = true`, opens a deterministic ring-buffer-only capture
///   stream testable via `push_offline_f32` without microphone permissions.
pub fn PcmInputStream::open(
  sample_rate~ : Double = 48000.0,
  channels~ : Int32 = 1,
  frames_per_buffer~ : Int32 = 256,
  ring_capacity_frames~ : Int32 = 0,
  offline~ : Bool = false,
) -> PcmInputStream raise @Objc2Runtime.StatusError {
  let out_status : FixedArray[Int32] = [0]
  let raw = objc2_pcm_in_create_ffi(
    sample_rate, channels, frames_per_buffer, ring_capacity_frames, offline, out_status,
  )
  if objc2_pcm_in_is_null(raw) {
    let code = if out_status[0] != 0 { out_status[0] } else { -50 }
    @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, code)
    abort("unreachable")
  } else {
    { raw: objc2_assume_pcm_in(raw), }
  }
}

///|
/// Start hardware or offline audio capture (`AudioOutputUnitStart`).
pub fn PcmInputStream::start(
  self : PcmInputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_in_start_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Suspend audio capture (`AudioOutputUnitStop`) while retaining queued frames.
pub fn PcmInputStream::suspend(
  self : PcmInputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_in_suspend_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Resume audio capture after `suspend()`.
pub fn PcmInputStream::resume_(
  self : PcmInputStream,
) -> Unit raise @Objc2Runtime.StatusError {
  let st = objc2_pcm_in_resume_ffi(self.raw)
  @Objc2Runtime.check_status(@Objc2Runtime.StatusKind::OSStatus, st)
}

///|
/// Stop and dispose the underlying input `AudioUnit`. Idempotent.
pub fn PcmInputStream::close(self : PcmInputStream) -> Unit {
  objc2_pcm_in_close_ffi(self.raw)
}

///|
/// Discard all unread captured frames currently buffered in the ring.
pub fn PcmInputStream::clear_buffer(self : PcmInputStream) -> Unit {
  objc2_pcm_in_clear_buffer_ffi(self.raw)
}

///|
/// Pull up to `max_frames` captured interleaved float32 frames into `dst`
/// without blocking. Clamped strictly to `dst.length() / channels`.
pub fn PcmInputStream::pull_f32_samples(
  self : PcmInputStream,
  dst : FixedArray[Float],
  max_frames? : Int32,
) -> Int32 {
  let ch = self.channels()
  if ch <= 0 {
    return 0
  }
  let cap = dst.length() / ch
  let req = match max_frames {
    Some(n) => if n < cap { n } else { cap }
    None => cap
  }
  if req <= 0 {
    return 0
  }
  objc2_pcm_in_pull_f32_samples_ffi(self.raw, dst, req)
}

///|
/// Inject interleaved float32 frames into an offline (or non-running) input
/// stream for deterministic testing without microphone hardware/permissions.
pub fn PcmInputStream::push_offline_f32(
  self : PcmInputStream,
  samples : FixedArray[Float],
  frame_count? : Int32,
) -> Int32 {
  let ch = self.channels()
  if ch <= 0 {
    return 0
  }
  let cap = samples.length() / ch
  let req = match frame_count {
    Some(n) => if n < cap { n } else { cap }
    None => cap
  }
  if req <= 0 {
    return 0
  }
  objc2_pcm_in_push_offline_f32_ffi(self.raw, samples, req)
}

///|
/// Configured capture sample rate in Hz.
pub fn PcmInputStream::sample_rate(self : PcmInputStream) -> Double {
  objc2_pcm_in_sample_rate_ffi(self.raw)
}

///|
/// Configured channel count (`1` for mono, `2` for stereo, etc.).
pub fn PcmInputStream::channels(self : PcmInputStream) -> Int32 {
  objc2_pcm_in_channels_ffi(self.raw)
}

///|
/// Configured frames per audio render quantum.
pub fn PcmInputStream::frames_per_buffer(self : PcmInputStream) -> Int32 {
  objc2_pcm_in_frames_per_buffer_ffi(self.raw)
}

///|
/// Power-of-two capacity of the internal SPSC ring buffer in frames.
pub fn PcmInputStream::ring_capacity_frames(self : PcmInputStream) -> Int32 {
  objc2_pcm_in_ring_capacity_frames_ffi(self.raw)
}

///|
/// Number of captured frames currently available to read via `pull_f32_samples`.
pub fn PcmInputStream::available_frames(self : PcmInputStream) -> Int32 {
  objc2_pcm_in_available_frames_ffi(self.raw)
}

///|
/// Total frames written into the capture ring buffer since creation.
pub fn PcmInputStream::frames_captured(self : PcmInputStream) -> UInt64 {
  objc2_pcm_in_frames_captured_ffi(self.raw)
}

///|
/// Total frames dropped because the capture ring buffer was full.
pub fn PcmInputStream::overrun_frames(self : PcmInputStream) -> UInt64 {
  objc2_pcm_in_overrun_frames_ffi(self.raw)
}

///|
/// Number of `AVAudioSessionInterruptionNotification` (Began) events handled.
pub fn PcmInputStream::interruption_count(self : PcmInputStream) -> UInt64 {
  objc2_pcm_in_interruption_count_ffi(self.raw)
}

///|
/// Number of `AVAudioSessionMediaServicesWereResetNotification` rebuilds.
pub fn PcmInputStream::media_reset_count(self : PcmInputStream) -> UInt64 {
  objc2_pcm_in_media_reset_count_ffi(self.raw)
}

///|
/// Current lifecycle state (`Idle`, `Running`, `Suspended`, `Closed`).
pub fn PcmInputStream::state(self : PcmInputStream) -> PcmOutputState {
  match objc2_pcm_in_state_ffi(self.raw) {
    0 => Idle
    1 => Running
    2 => Suspended
    _ => Closed
  }
}

///|
/// `true` while the stream is actively capturing audio frames.
pub fn PcmInputStream::is_running(self : PcmInputStream) -> Bool {
  self.state() == Running
}
