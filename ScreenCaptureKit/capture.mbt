///|
/// - **Overlay**: raii-async
///
/// Ergonomic, GC-safe ScreenCaptureKit single-frame display screenshot helpers.
/// Always retains captured `CGImage` frames into `CFRetained[CGImage]` before
/// leaving the completion block and delivers results on the main queue.

///|
/// Build an `SCStreamConfiguration` for single-frame display capture with the
/// requested pixel dimensions, cursor visibility, and resolution mode.
pub fn sc_display_capture_config(
  width : Int32,
  height : Int32,
  shows_cursor~ : Bool = true,
  best_resolution~ : Bool = true,
) -> SCStreamConfiguration raise @Objc2Runtime.CocoaError {
  let cfg = SCStreamConfiguration::new()
  if width > 0 {
    cfg.set_width(width.to_uint64())
  }
  if height > 0 {
    cfg.set_height(height.to_uint64())
  }
  cfg.set_shows_cursor(shows_cursor)
  if SCStreamConfiguration::set_capture_resolution_available() {
    cfg.set_capture_resolution(
      if best_resolution {
        SCCaptureResolutionType::best()
      } else {
        SCCaptureResolutionType::automatic()
      },
    )
  }
  cfg
}

///|
/// Build an `SCStreamConfiguration` for persistent zero-copy `IOSurface`
/// display streaming with 32-bpp `'BGRA'` pixels, bounded queue depth, and
/// target frame rate (`fps`).
pub fn sc_display_stream_config(
  width : Int32,
  height : Int32,
  fps~ : Double = 8.0,
  queue_depth~ : Int32 = 3,
  shows_cursor~ : Bool = true,
  best_resolution~ : Bool = true,
  pixel_format~ : UInt32 = @IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA,
) -> SCStreamConfiguration raise @Objc2Runtime.CocoaError {
  let cfg = sc_display_capture_config(
    width,
    height,
    shows_cursor~,
    best_resolution~,
  )
  cfg.set_pixel_format(pixel_format)
  let depth = if queue_depth < 1 {
    1
  } else if queue_depth > 8 {
    8
  } else {
    queue_depth
  }
  cfg.set_queue_depth(depth.to_int64())
  if fps > 0.0 {
    let clamped_fps = if fps < 0.25 {
      0.25
    } else if fps > 120.0 {
      120.0
    } else {
      fps
    }
    let scale = (clamped_fps * 1000.0).round().to_int()
    if scale > 0 {
      cfg.set_minimum_frame_interval(@CoreMedia.CMTime::new(1000L, scale))
    }
  }
  cfg
}

///|
fn sc_resolve_display_filter(
  content : SCShareableContent,
  display_id~ : UInt32,
  width~ : Int32,
  height~ : Int32,
  exclude_current_process~ : Bool,
  exclude_pids~ : ArrayView[Int32],
) -> (SCContentFilter, Int32, Int32)? raise @Objc2Runtime.CocoaError {
  let displays = content.displays()
  let disp_count = displays.len()
  let mut target : SCDisplay? = None
  if display_id != 0U {
    for i in 0..<disp_count {
      let d_opt : SCDisplay? = displays.get_as(i)
      match d_opt {
        Some(d) =>
          if d.display_id() == display_id {
            target = Some(d)
            break
          }
        None => ()
      }
    }
  }
  if target is None && disp_count > 0 {
    let first : SCDisplay? = displays.get_as(0)
    target = first
  }
  let disp = match target {
    Some(d) => d
    None => return None
  }
  let self_pid = if exclude_current_process {
    @Foundation.NSProcessInfo::process_info().process_identifier()
  } else {
    -1
  }
  let excluded : Array[SCRunningApplication] = []
  let apps = content.applications()
  let app_count = apps.len()
  for i in 0..<app_count {
    let app_opt : SCRunningApplication? = apps.get_as(i)
    match app_opt {
      Some(app) => {
        let pid = app.process_id()
        let mut skip = exclude_current_process && pid == self_pid
        if !skip {
          for ex in exclude_pids {
            if pid == ex {
              skip = true
              break
            }
          }
        }
        if skip {
          excluded.push(app)
        }
      }
      None => ()
    }
  }
  let excluded_ns = @Foundation.NSArrayOf::from_array(excluded[:])
  let empty_wins : @Foundation.NSArrayOf[SCWindow] = @Foundation.NSArrayOf::empty()
  let filter = SCContentFilter::alloc().init_with_display_excluding_applications(
    disp,
    excluded_ns,
    excepting_windows=empty_wins,
  )
  let mode_opt = @CoreGraphics.cg_display_copy_display_mode(disp.display_id()) catch {
    _ => None
  }
  let (native_w, native_h) = match mode_opt {
    Some(mode) =>
      mode.with_raw(fn(m) {
        let mw = @CoreGraphics.cg_display_mode_get_pixel_width(Some(m)).to_int() catch {
          _ => 0
        }
        let mh = @CoreGraphics.cg_display_mode_get_pixel_height(Some(m)).to_int() catch {
          _ => 0
        }
        (mw, mh)
      })
    None => (0, 0)
  }
  let out_w = if width > 0 {
    width
  } else if native_w > 0 {
    native_w
  } else {
    disp.width().to_int()
  }
  let out_h = if height > 0 {
    height
  } else if native_h > 0 {
    native_h
  } else {
    disp.height().to_int()
  }
  Some((filter, out_w, out_h))
}

///|
/// Capture a single display frame via ScreenCaptureKit (`SCShareableContent` +
/// `SCScreenshotManager`) and deliver a GC-managed `CFRetained[CGImage]?` on
/// the main queue.
///
/// - `display_id`: target `CGDirectDisplayID` (`0U` or unmatched falls back to
///   the first available display).
/// - `width` / `height`: desired output pixel dimensions (`<= 0` falls back to
///   the display's reported width/height).
/// - `exclude_current_process`: excludes windows owned by the current PID
///   (default `true`, useful for screen overlays and HUDs).
/// - `exclude_pids`: additional PIDs to exclude from the captured frame.
/// - `shows_cursor`: whether to include the system cursor (default `true`).
pub fn sc_capture_display_image(
  display_id~ : UInt32 = 0U,
  width~ : Int32 = 0,
  height~ : Int32 = 0,
  exclude_current_process~ : Bool = true,
  exclude_pids~ : ArrayView[Int32] = [],
  shows_cursor~ : Bool = true,
  completion : (
    @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]?,
    @Objc2Runtime.CocoaError?,
  ) -> Unit,
) -> Unit {
  let exclude_pids = exclude_pids.to_owned()
  let deliver = fn(
    img : @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]?,
    err : @Objc2Runtime.CocoaError?,
  ) {
    @Dispatch.DispatchQueue::async_main(fn() { completion(img, err) })
  }
  SCShareableContent::get_shareable_content_excluding_desktop_windows_on_screen_windows_only(
    false,
    true,
    fn(content_opt, err_opt) {
      match err_opt {
        Some(err) => {
          deliver(None, Some(err))
          return
        }
        None => ()
      }
      let content = match content_opt {
        Some(c) => c
        None => {
          deliver(None, None)
          return
        }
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
          None => {
            deliver(None, None)
            return
          }
          Some((filter, out_w, out_h)) => {
            let cfg = sc_display_capture_config(
              out_w,
              out_h,
              shows_cursor~,
              best_resolution=true,
            )
            SCScreenshotManager::capture_image_with_filter(
              filter,
              configuration=cfg,
              completion_handler=fn(raw_img, cap_err) {
                match cap_err {
                  Some(e) => deliver(None, Some(e))
                  None =>
                    match @Objc2Runtime.CFRetained::retain(raw_img) {
                      Some(retained) => deliver(Some(retained), None)
                      None => deliver(None, None)
                    }
                }
              },
            )
          }
        }
      } catch {
        err => deliver(None, Some(err))
      }
    },
  ) catch {
    err => deliver(None, Some(err))
  }
}

///|
/// Capture a single display frame directly as a zero-copy `'BGRA'`
/// `CFRetained[IOSurface]?` via `SCScreenshotManager::capture_sample_buffer_with_filter`
/// and deliver the result on the main queue.
pub fn sc_capture_display_iosurface(
  display_id~ : UInt32 = 0U,
  width~ : Int32 = 0,
  height~ : Int32 = 0,
  exclude_current_process~ : Bool = true,
  exclude_pids~ : ArrayView[Int32] = [],
  shows_cursor~ : Bool = true,
  completion : (
    @Objc2Runtime.CFRetained[@IOSurface.IOSurface]?,
    @Objc2Runtime.CocoaError?,
  ) -> Unit,
) -> Unit {
  let exclude_pids = exclude_pids.to_owned()
  let deliver = fn(
    surf : @Objc2Runtime.CFRetained[@IOSurface.IOSurface]?,
    err : @Objc2Runtime.CocoaError?,
  ) {
    @Dispatch.DispatchQueue::async_main(fn() { completion(surf, err) })
  }
  SCShareableContent::get_shareable_content_excluding_desktop_windows_on_screen_windows_only(
    false,
    true,
    fn(content_opt, err_opt) {
      match err_opt {
        Some(err) => {
          deliver(None, Some(err))
          return
        }
        None => ()
      }
      let content = match content_opt {
        Some(c) => c
        None => {
          deliver(None, None)
          return
        }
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
          None => {
            deliver(None, None)
            return
          }
          Some((filter, out_w, out_h)) => {
            let cfg = sc_display_capture_config(
              out_w,
              out_h,
              shows_cursor~,
              best_resolution=true,
            )
            cfg.set_pixel_format(@IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA)
            SCScreenshotManager::capture_sample_buffer_with_filter(
              filter,
              configuration=cfg,
              completion_handler=fn(sbuf, cap_err) {
                match cap_err {
                  Some(e) => deliver(None, Some(e))
                  None =>
                    match sc_sample_buffer_retain_iosurface(sbuf) {
                      Some(retained) => deliver(Some(retained), None)
                      None => deliver(None, None)
                    }
                }
              },
            )
          }
        }
      } catch {
        err => deliver(None, Some(err))
      }
    },
  ) catch {
    err => deliver(None, Some(err))
  }
}
