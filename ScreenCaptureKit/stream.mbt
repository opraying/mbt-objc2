///|
/// - **Overlay**: raii-async
///
/// Zero-GIL atomic latest-frame `IOSurface` slot (`SCFrameSlot`) and persistent
/// ScreenCaptureKit display stream (`SCDisplayStream`) for low-latency,
/// zero-copy screen capture directly into `CALayer.contents` or `MTLTexture`.

///|
/// Zero-GIL atomic latest-frame `IOSurface` container backed by a native
/// `SCStreamOutput` / `SCStreamDelegate` receiver.
///
/// ScreenCaptureKit delivers `CMSampleBuffer` frames on a serial GCD video
/// queue directly into C/ObjC without ever acquiring `objc2_gil`. Consumers
/// check `serial()` lock-free and take a retained `IOSurface` zero-copy.
pub type SCFrameSlot

///|
extern "C" fn objc2_sc_frame_slot_create() -> SCFrameSlot = "objc2_sc_frame_slot_create"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_serial(slot : SCFrameSlot) -> UInt64 = "objc2_sc_frame_slot_serial"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_stopped(slot : SCFrameSlot) -> Int32 = "objc2_sc_frame_slot_stopped"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_stop_error_code(slot : SCFrameSlot) -> Int64 = "objc2_sc_frame_slot_stop_error_code"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_taken_serial(slot : SCFrameSlot) -> UInt64 = "objc2_sc_frame_slot_taken_serial"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_taken_pts(slot : SCFrameSlot) -> Double = "objc2_sc_frame_slot_taken_pts"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_clear(slot : SCFrameSlot) -> Unit = "objc2_sc_frame_slot_clear"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_invalidate(slot : SCFrameSlot) -> Unit = "objc2_sc_frame_slot_invalidate"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_push_iosurface(
  slot : SCFrameSlot,
  surface : @IOSurface.IOSurface,
  pts_sec : Double,
) -> UInt64 = "objc2_sc_frame_slot_push_iosurface"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_take_latest(
  slot : SCFrameSlot,
) -> @IOSurface.IOSurface = "objc2_sc_frame_slot_take_latest"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_take_if_newer(
  slot : SCFrameSlot,
  last_serial : UInt64,
) -> @IOSurface.IOSurface = "objc2_sc_frame_slot_take_if_newer"

///|
#borrow(slot)
extern "C" fn objc2_sc_frame_slot_make_output(
  slot : SCFrameSlot,
) -> @Objc2Runtime.NullableObject = "objc2_sc_frame_slot_make_output"

///|
extern "C" fn objc2_sc_sample_buffer_retain_iosurface(
  sample_buffer : @CoreMedia.CMSampleBuffer,
) -> @IOSurface.IOSurface = "objc2_sc_sample_buffer_retain_iosurface"

///|
/// Extract and retain (`+1` `CFRetained`) the backing `IOSurface` of a video
/// `CMSampleBuffer` (zero pixel copies). Returns `None` if the sample buffer
/// is invalid or has no `IOSurface`-backed `CVPixelBuffer`.
pub fn sc_sample_buffer_retain_iosurface(
  sample_buffer : @CoreMedia.CMSampleBuffer,
) -> @Objc2Runtime.CFRetained[@IOSurface.IOSurface]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_sc_sample_buffer_retain_iosurface(sample_buffer),
  )
}

///|
/// Create an empty zero-GIL `SCFrameSlot`.
pub fn SCFrameSlot::new() -> SCFrameSlot {
  objc2_sc_frame_slot_create()
}

///|
/// Lock-free monotonic sequence number of the latest stored frame (`0UL`
/// before the first frame arrives).
pub fn SCFrameSlot::serial(self : SCFrameSlot) -> UInt64 {
  objc2_sc_frame_slot_serial(self)
}

///|
/// Return `true` if the attached `SCStream` reported `stream:didStopWithError:`.
pub fn SCFrameSlot::stopped(self : SCFrameSlot) -> Bool {
  objc2_sc_frame_slot_stopped(self) != 0
}

///|
/// Return the `NSError.code` recorded by `stream:didStopWithError:` (`0L` if
/// none).
pub fn SCFrameSlot::stop_error_code(self : SCFrameSlot) -> Int64 {
  objc2_sc_frame_slot_stop_error_code(self)
}

///|
/// Presentation timestamp in seconds of the frame returned by the most recent
/// successful `take_latest()` or `take_if_newer()` call on `self`.
pub fn SCFrameSlot::last_taken_timestamp(self : SCFrameSlot) -> Double {
  objc2_sc_frame_slot_taken_pts(self)
}

///|
/// Release any currently buffered `IOSurface` back to the producer pool while
/// keeping `self` active for subsequent frames.
pub fn SCFrameSlot::clear(self : SCFrameSlot) -> Unit {
  objc2_sc_frame_slot_clear(self)
}

///|
/// Permanently deactivate `self` and release any buffered `IOSurface`. Future
/// producer callbacks become no-ops.
pub fn SCFrameSlot::invalidate(self : SCFrameSlot) -> Unit {
  objc2_sc_frame_slot_invalidate(self)
}

///|
/// Store `surface` into `self` with optional presentation `timestamp` (seconds)
/// and return the new monotonic frame serial (`0UL` if `surface` is null or
/// `self` was invalidated). Useful for custom producers and offline tests.
pub fn SCFrameSlot::push_iosurface(
  self : SCFrameSlot,
  surface : @IOSurface.IOSurface,
  timestamp~ : Double = 0.0,
) -> UInt64 {
  objc2_sc_frame_slot_push_iosurface(self, surface, timestamp)
}

///|
/// Retain and return the latest `(serial, CFRetained[IOSurface])` stored in
/// `self`, or `None` if no frame is available yet.
pub fn SCFrameSlot::take_latest(
  self : SCFrameSlot,
) -> (UInt64, @Objc2Runtime.CFRetained[@IOSurface.IOSurface])? {
  match @Objc2Runtime.CFRetained::adopt(objc2_sc_frame_slot_take_latest(self)) {
    Some(surf) => Some((objc2_sc_frame_slot_taken_serial(self), surf))
    None => None
  }
}

///|
/// Fast-path poll: checks `serial() > last_serial` lock-free first and only
/// locks/retains the backing `IOSurface` when a genuinely newer frame arrived.
pub fn SCFrameSlot::take_if_newer(
  self : SCFrameSlot,
  last_serial : UInt64,
) -> (UInt64, @Objc2Runtime.CFRetained[@IOSurface.IOSurface])? {
  match
    @Objc2Runtime.CFRetained::adopt(
      objc2_sc_frame_slot_take_if_newer(self, last_serial),
    ) {
    Some(surf) => Some((objc2_sc_frame_slot_taken_serial(self), surf))
    None => None
  }
}

///|
/// Create a native zero-GIL ObjC `SCStreamOutput` object bound to `self` for
/// `SCStream::add_stream_output`. The same object also conforms to
/// `SCStreamDelegate` (`stream:didStopWithError:`).
pub fn SCFrameSlot::make_stream_output(self : SCFrameSlot) -> SCStreamOutput? {
  SCStreamOutput::adopt(objc2_sc_frame_slot_make_output(self))
}

///|
/// Create a native zero-GIL ObjC `SCStreamDelegate` object bound to `self`
/// for `SCStream::init_with_filter`.
pub fn SCFrameSlot::make_stream_delegate(
  self : SCFrameSlot,
) -> SCStreamDelegate? {
  SCStreamDelegate::adopt(objc2_sc_frame_slot_make_output(self))
}

///|
/// Persistent ScreenCaptureKit display stream feeding zero-copy `IOSurface`
/// frames directly into a zero-GIL `SCFrameSlot`.
///
/// Call `stop()` when finished to detach the output, stop ScreenCaptureKit,
/// and release buffered surfaces immediately.
pub struct SCDisplayStream {
  priv slot : SCFrameSlot
  priv mut stream : SCStream?
  priv mut output : SCStreamOutput?
  priv mut running : Bool
  priv mut closed : Bool
}

///|
/// Start a persistent zero-copy ScreenCaptureKit display stream into a
/// zero-GIL `SCFrameSlot`.
///
/// Returns the `SCDisplayStream` handle immediately; `SCShareableContent`
/// lookup and `SCStream::start_capture` proceed asynchronously, and `on_ready`
/// (if provided) is always invoked on the main queue. Calling `stop()` before
/// startup completes safely cancels the stream without leaking it.
pub fn SCDisplayStream::start(
  display_id~ : UInt32 = 0U,
  width~ : Int32 = 0,
  height~ : Int32 = 0,
  fps~ : Double = 8.0,
  queue_depth~ : Int32 = 3,
  exclude_current_process~ : Bool = true,
  exclude_pids~ : ArrayView[Int32] = [],
  shows_cursor~ : Bool = true,
  best_resolution~ : Bool = true,
  on_ready~ : ((@Objc2Runtime.CocoaError?) -> Unit)? = None,
) -> SCDisplayStream {
  let slot = SCFrameSlot::new()
  let handle : SCDisplayStream = {
    slot,
    stream: None,
    output: None,
    running: false,
    closed: false,
  }
  let exclude_pids = exclude_pids.to_owned()
  let notify_ready = fn(err : @Objc2Runtime.CocoaError?) {
    match on_ready {
      Some(cb) =>
        @Dispatch.DispatchQueue::async_main(fn() {
          if !handle.closed {
            cb(err)
          }
        })
      None => ()
    }
  }
  SCShareableContent::get_shareable_content_excluding_desktop_windows_on_screen_windows_only(
    false,
    true,
    fn(content_opt, err_opt) {
      match err_opt {
        Some(err) => {
          notify_ready(Some(err))
          return
        }
        None => ()
      }
      let content = match content_opt {
        Some(c) => c
        None => {
          notify_ready(None)
          return
        }
      }
      @Dispatch.DispatchQueue::async_main(fn() {
        if handle.closed {
          return
        }
        try {
          match
            sc_resolve_display_filter(
              content,
              display_id~,
              width~,
              height~,
              exclude_current_process~,
              exclude_pids=exclude_pids[:],
            ) {
            None => notify_ready(None)
            Some((filter, out_w, out_h)) => {
              let cfg = sc_display_stream_config(
                out_w,
                out_h,
                fps~,
                queue_depth~,
                shows_cursor~,
                best_resolution~,
              )
              let output = match slot.make_stream_output() {
                Some(o) => o
                None => {
                  notify_ready(None)
                  return
                }
              }
              let delegate = SCStreamDelegate::from_object(output.as_object())
              let stream = SCStream::alloc().init_with_filter(
                filter,
                configuration=cfg,
                delegate~,
              )
              let queue = @Dispatch.DispatchQueue::serial(
                "com.opraying.objc2.sc.video",
              )
              stream.add_stream_output(
                output,
                type_=SCStreamOutputType::screen(),
                sample_handler_queue=queue,
              )
              handle.stream = Some(stream)
              handle.output = Some(output)
              stream.start_capture(fn(start_err) {
                @Dispatch.DispatchQueue::async_main(fn() {
                  if handle.closed {
                    return
                  }
                  match start_err {
                    Some(e) => {
                      handle.running = false
                      notify_ready(Some(e))
                    }
                    None => {
                      handle.running = true
                      notify_ready(None)
                    }
                  }
                })
              })
            }
          }
        } catch {
          err => notify_ready(Some(err))
        }
      })
    },
  ) catch {
    err => notify_ready(Some(err))
  }
  handle
}

///|
/// Return the underlying zero-GIL `SCFrameSlot` fed by `self`.
pub fn SCDisplayStream::slot(self : SCDisplayStream) -> SCFrameSlot {
  self.slot
}

///|
/// Lock-free monotonic frame serial from the underlying `SCFrameSlot`.
pub fn SCDisplayStream::serial(self : SCDisplayStream) -> UInt64 {
  self.slot.serial()
}

///|
/// Zero-copy latest `(serial, CFRetained[IOSurface])`, or `None` before the
/// first frame arrives or after `stop()`.
pub fn SCDisplayStream::take_latest(
  self : SCDisplayStream,
) -> (UInt64, @Objc2Runtime.CFRetained[@IOSurface.IOSurface])? {
  if self.closed {
    return None
  }
  self.slot.take_latest()
}

///|
/// Lock-free checked zero-copy poll returning `(serial, CFRetained[IOSurface])`
/// only when `serial > last_serial`.
pub fn SCDisplayStream::take_if_newer(
  self : SCDisplayStream,
  last_serial : UInt64,
) -> (UInt64, @Objc2Runtime.CFRetained[@IOSurface.IOSurface])? {
  if self.closed {
    return None
  }
  self.slot.take_if_newer(last_serial)
}

///|
/// Return `true` when `SCStream::start_capture` has succeeded and the stream
/// has neither been stopped nor errored out.
pub fn SCDisplayStream::is_running(self : SCDisplayStream) -> Bool {
  self.running && !self.closed && !self.slot.stopped()
}

///|
/// Return `true` if `stop()` was called or ScreenCaptureKit stopped the stream
/// with an error.
pub fn SCDisplayStream::is_stopped(self : SCDisplayStream) -> Bool {
  self.closed || self.slot.stopped()
}

///|
/// Stop the stream, detach its zero-GIL output, and release any buffered
/// `IOSurface` immediately. Safe to call multiple times or before startup
/// finishes.
pub fn SCDisplayStream::stop(self : SCDisplayStream) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  self.running = false
  self.slot.invalidate()
  match (self.stream, self.output) {
    (Some(s), Some(o)) =>
      s.remove_stream_output(o, type_=SCStreamOutputType::screen()) catch {
        _ => ()
      }
    _ => ()
  }
  match self.stream {
    Some(s) => s.stop_capture(fn(_err) { () }) catch { _ => () }
    None => ()
  }
  self.stream = None
  self.output = None
}
