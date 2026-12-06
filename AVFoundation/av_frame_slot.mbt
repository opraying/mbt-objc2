///|
/// - **Overlay**: raii-async
///
/// Zero-GIL atomic latest-frame `CVPixelBuffer` / `IOSurface` slot
/// (`AVFrameSlot`) backed by a dynamically registered
/// `AVCaptureVideoDataOutputSampleBufferDelegate` for macOS, iOS, iPadOS,
/// Mac Catalyst, and visionOS camera/video pipelines.

///|
/// Zero-GIL atomic latest-frame video container backed by a native
/// `AVCaptureVideoDataOutputSampleBufferDelegate`.
///
/// `AVCaptureVideoDataOutput` delivers `CMSampleBuffer` frames on a serial GCD
/// queue directly in C/ObjC without ever acquiring `objc2_gil` or touching the
/// MoonBit heap. Attach an optional `@Objc2Runtime.MainLoopWaker` via
/// `bind_waker` to wake the main loop on each arriving frame, then consume
/// either a `+1` `CFRetained[CVPixelBuffer]` or its zero-copy backing
/// `CFRetained[IOSurface]` for direct `CALayer.contents` / `MTLTexture` upload.
pub type AVFrameSlot

///|
extern "C" fn objc2_av_frame_slot_create() -> AVFrameSlot = "objc2_av_frame_slot_create"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_serial(slot : AVFrameSlot) -> UInt64 = "objc2_av_frame_slot_serial"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_dropped_frames(slot : AVFrameSlot) -> UInt64 = "objc2_av_frame_slot_dropped_frames"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_last_pts_sec(slot : AVFrameSlot) -> Double = "objc2_av_frame_slot_last_pts_sec"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_taken_serial(slot : AVFrameSlot) -> UInt64 = "objc2_av_frame_slot_taken_serial"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_taken_pts(slot : AVFrameSlot) -> Double = "objc2_av_frame_slot_taken_pts"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_clear(slot : AVFrameSlot) -> Unit = "objc2_av_frame_slot_clear"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_invalidate(slot : AVFrameSlot) -> Unit = "objc2_av_frame_slot_invalidate"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_bind_waker(
  slot : AVFrameSlot,
  raw_waker : @Objc2Runtime.Ptr,
) -> Unit = "objc2_av_frame_slot_bind_waker"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_push_pixel_buffer(
  slot : AVFrameSlot,
  pb : @CoreVideo.CVPixelBuffer,
  pts_sec : Double,
) -> UInt64 = "objc2_av_frame_slot_push_pixel_buffer"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_take_pixel_buffer(
  slot : AVFrameSlot,
  last_serial : UInt64,
  only_if_newer : Int32,
) -> @CoreVideo.CVPixelBuffer = "objc2_av_frame_slot_take_pixel_buffer"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_take_iosurface(
  slot : AVFrameSlot,
  last_serial : UInt64,
  only_if_newer : Int32,
) -> @IOSurface.IOSurface = "objc2_av_frame_slot_take_iosurface"

///|
#borrow(slot)
extern "C" fn objc2_av_frame_slot_make_delegate(
  slot : AVFrameSlot,
) -> @Objc2Runtime.NullableObject = "objc2_av_frame_slot_make_delegate"

///|
/// Create an empty zero-GIL `AVFrameSlot`.
pub fn AVFrameSlot::new() -> AVFrameSlot {
  objc2_av_frame_slot_create()
}

///|
/// Lock-free monotonic sequence number of the latest stored frame (`0UL`
/// before the first frame arrives).
pub fn AVFrameSlot::serial(self : AVFrameSlot) -> UInt64 {
  objc2_av_frame_slot_serial(self)
}

///|
/// Lock-free counter of frames reported via
/// `captureOutput:didDropSampleBuffer:fromConnection:`.
pub fn AVFrameSlot::dropped_frames(self : AVFrameSlot) -> UInt64 {
  objc2_av_frame_slot_dropped_frames(self)
}

///|
/// Presentation timestamp in seconds of the most recently stored frame.
pub fn AVFrameSlot::last_pts_sec(self : AVFrameSlot) -> Double {
  objc2_av_frame_slot_last_pts_sec(self)
}

///|
/// Sequence number of the frame returned by the most recent successful
/// `take_*` call on `self`.
pub fn AVFrameSlot::taken_serial(self : AVFrameSlot) -> UInt64 {
  objc2_av_frame_slot_taken_serial(self)
}

///|
/// Presentation timestamp in seconds of the frame returned by the most recent
/// successful `take_*` call on `self`.
pub fn AVFrameSlot::taken_pts_sec(self : AVFrameSlot) -> Double {
  objc2_av_frame_slot_taken_pts(self)
}

///|
/// Release any currently stored frame without invalidating future frame
/// deliveries.
pub fn AVFrameSlot::clear(self : AVFrameSlot) -> Unit {
  objc2_av_frame_slot_clear(self)
}

///|
/// Permanently stop accepting new frames, detach any bound `MainLoopWaker`,
/// and release any retained frame buffer. Idempotent.
pub fn AVFrameSlot::invalidate(self : AVFrameSlot) -> Unit {
  objc2_av_frame_slot_invalidate(self)
}

///|
/// Bind (or clear with `None`) an optional `@Objc2Runtime.MainLoopWaker`
/// signalled lock-free from the GCD capture callback whenever a new frame is
/// stored, avoiding main-thread polling.
pub fn AVFrameSlot::bind_waker(
  self : AVFrameSlot,
  waker : @Objc2Runtime.MainLoopWaker?,
) -> Unit {
  let raw = match waker {
    Some(w) => w.raw_handle()
    None => @Objc2Runtime.Ptr::null()
  }
  objc2_av_frame_slot_bind_waker(self, raw)
}

///|
/// Create a dynamically registered `AVCaptureVideoDataOutputSampleBufferDelegate`
/// bound to `self` that can be passed directly to
/// `AVCaptureVideoDataOutput::set_sample_buffer_delegate`.
pub fn AVFrameSlot::make_sample_buffer_delegate(
  self : AVFrameSlot,
) -> AVCaptureVideoDataOutputSampleBufferDelegate? {
  AVCaptureVideoDataOutputSampleBufferDelegate::adopt(
    objc2_av_frame_slot_make_delegate(self),
  )
}

///|
/// Push a `CVPixelBuffer` directly into `self` (retaining it, waking any bound
/// `MainLoopWaker`, and returning the new monotonic `serial`, or `0UL` if
/// invalidated). Useful for deterministic tests and manual frame injection.
pub fn AVFrameSlot::push_pixel_buffer(
  self : AVFrameSlot,
  pixel_buffer : @CoreVideo.CVPixelBuffer,
  pts_sec~ : Double = 0.0,
) -> UInt64 {
  objc2_av_frame_slot_push_pixel_buffer(self, pixel_buffer, pts_sec)
}

///|
/// Retain and return (`+1` `CFRetained`) the latest `CVPixelBuffer`, or `None`
/// if no frame is currently stored.
pub fn AVFrameSlot::take_latest_pixel_buffer(
  self : AVFrameSlot,
) -> @Objc2Runtime.CFRetained[@CoreVideo.CVPixelBuffer]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_av_frame_slot_take_pixel_buffer(self, 0UL, 0),
  )
}

///|
/// Retain and return (`+1` `CFRetained`) the latest `CVPixelBuffer` only when
/// `serial() != last_serial` (and `serial() != 0UL`).
pub fn AVFrameSlot::take_if_newer_pixel_buffer(
  self : AVFrameSlot,
  last_serial : UInt64,
) -> @Objc2Runtime.CFRetained[@CoreVideo.CVPixelBuffer]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_av_frame_slot_take_pixel_buffer(self, last_serial, 1),
  )
}

///|
/// Extract and retain (`+1` `CFRetained`) the zero-copy backing `IOSurface` of
/// the latest stored `CVPixelBuffer`, or `None` if empty or non-IOSurface.
pub fn AVFrameSlot::take_latest_iosurface(
  self : AVFrameSlot,
) -> @Objc2Runtime.CFRetained[@IOSurface.IOSurface]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_av_frame_slot_take_iosurface(self, 0UL, 0),
  )
}

///|
/// Extract and retain (`+1` `CFRetained`) the zero-copy backing `IOSurface` of
/// the latest stored `CVPixelBuffer` only when `serial() != last_serial`.
pub fn AVFrameSlot::take_if_newer_iosurface(
  self : AVFrameSlot,
  last_serial : UInt64,
) -> @Objc2Runtime.CFRetained[@IOSurface.IOSurface]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_av_frame_slot_take_iosurface(self, last_serial, 1),
  )
}
