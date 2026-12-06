///|
/// Black-box ScreenCaptureKit. No objc2 `src/tests`. Offline configuration
/// objects only: `SCStreamConfiguration` (scalars, CMTime, CGRect, presets),
/// `SCContentSharingPickerConfiguration`, `SCScreenshotConfiguration`, string
/// constants and enum values. `SCShareableContent` / `SCStream` need the
/// Screen Recording TCC grant and are never touched.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn fourcc(s : String) -> UInt32 {
  let mut v = 0U
  for c in s {
    v = (v << 8) | c.to_int().reinterpret_as_uint()
  }
  v
}

///|
test "SCStreamConfiguration video settings round-trip" {
  let cfg = @ScreenCaptureKit.SCStreamConfiguration::new()
  cfg.set_width(1280UL)
  cfg.set_height(720UL)
  assert_eq(cfg.width(), 1280UL)
  assert_eq(cfg.height(), 720UL)
  cfg.set_shows_cursor(false)
  assert_false(cfg.shows_cursor())
  cfg.set_pixel_format(fourcc("BGRA"))
  assert_eq(cfg.pixel_format(), 0x42475241)
  // 1/60 s, kCMTimeFlags_Valid
  let interval = @CoreMedia.CMTime::new(1L, 60)
  cfg.set_minimum_frame_interval(interval)
  let got = cfg.minimum_frame_interval()
  assert_eq(got, interval)
  assert_true(got.flags.contains(@CoreMedia.CMTimeFlags::valid()))
  let src = @CoreFoundation.CGRect::new(10.0, 20.0, 640.0, 360.0)
  cfg.set_source_rect(src)
  assert_eq(cfg.source_rect(), src)
  let dst = @CoreFoundation.CGRect::new(0.0, 0.0, 1280.0, 720.0)
  cfg.set_destination_rect(dst)
  assert_eq(cfg.destination_rect(), dst)
  cfg.set_queue_depth(5L)
  assert_eq(cfg.queue_depth(), 5L)
  cfg.set_scales_to_fit(true)
  assert_true(cfg.scales_to_fit())
  cfg.set_capture_resolution(@ScreenCaptureKit.SCCaptureResolutionBest)
  assert_eq(cfg.capture_resolution(), 1L)
  cfg.set_stream_name(Some(@Foundation.NSString::of("moonbit-capture")))
  assert_eq(need(cfg.stream_name(), "stream_name"), "moonbit-capture")
}

///|
test "SCStreamConfiguration audio settings and HDR preset" {
  let cfg = @ScreenCaptureKit.SCStreamConfiguration::new()
  assert_false(cfg.captures_audio())
  cfg.set_captures_audio(true)
  cfg.set_sample_rate(48000L)
  cfg.set_channel_count(2L)
  cfg.set_excludes_current_process_audio(true)
  assert_true(cfg.captures_audio())
  assert_eq(cfg.sample_rate(), 48000L)
  assert_eq(cfg.channel_count(), 2L)
  assert_true(cfg.excludes_current_process_audio())

  let hdr = @ScreenCaptureKit.SCStreamConfiguration::stream_configuration_with_preset(
    @ScreenCaptureKit.SCStreamConfigurationPresetCaptureHDRStreamLocalDisplay,
  )
  assert_eq(
    hdr.capture_dynamic_range(),
    @ScreenCaptureKit.SCCaptureDynamicRangeHDRLocalDisplay,
  )
  assert_eq(
    cfg.capture_dynamic_range(),
    @ScreenCaptureKit.SCCaptureDynamicRangeSDR,
  )
}

///|
test "SCContentSharingPickerConfiguration and SCScreenshotConfiguration" {
  let picker = @ScreenCaptureKit.SCContentSharingPickerConfiguration::new()
  let modes = @ScreenCaptureKit.SCContentSharingPickerMode::single_window() |
    @ScreenCaptureKit.SCContentSharingPickerMode::single_display()
  picker.set_allowed_picker_modes(modes)
  assert_eq(picker.allowed_picker_modes().bits(), 17L)
  picker.set_excluded_bundle_ids(
    @Foundation.NSArrayOf::from_array([
      @Foundation.NSString::of("com.example.secret"),
    ]),
  )
  assert_eq(picker.excluded_bundle_ids().count(), 1UL)
  picker.set_allows_changing_selected_content(false)
  assert_false(picker.allows_changing_selected_content())

  match @ScreenCaptureKit.SCScreenshotConfiguration::static_class() {
    None => () // macOS < 26
    Some(_) => {
      let shot = @ScreenCaptureKit.SCScreenshotConfiguration::new()
      shot.set_width(320L)
      shot.set_height(200L)
      let shot_rect = @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0)
      shot.set_source_rect(shot_rect)
      shot.set_dynamic_range(
        @ScreenCaptureKit.SCScreenshotDynamicRangeSDRAndHDR,
      )
      assert_eq(shot.width(), 320L)
      assert_eq(shot.height(), 200L)
      assert_eq(shot.source_rect(), shot_rect)
      assert_eq(shot.dynamic_range(), 2L)
      assert_true(
        @ScreenCaptureKit.SCScreenshotConfiguration::supported_content_types().count() >
        0UL,
      )
    }
  }
}

///|
test "ScreenCaptureKit constants" {
  assert_eq(
    need(@ScreenCaptureKit.sc_stream_error_domain(), "SCStreamErrorDomain"),
    "com.apple.ScreenCaptureKit.SCStreamErrorDomain",
  )
  assert_true(
    need(@ScreenCaptureKit.sc_stream_frame_info_status(), "status").length() > 0,
  )
  assert_eq(@ScreenCaptureKit.SCStreamErrorUserDeclined, -3801L)
  assert_eq(@ScreenCaptureKit.SCStreamErrorMissingBackgroundMode, -3824L)
  assert_eq(@ScreenCaptureKit.SCStreamOutputTypeMicrophone, 2L)
  assert_eq(@ScreenCaptureKit.SCFrameStatusStopped, 5L)
  assert_eq(
    @ScreenCaptureKit.SCContentSharingPickerMode::multiple_applications().bits(),
    8L,
  )
}

///|
test "sc_display_capture_config sets dimensions, cursor, and resolution" {
  let cfg = @ScreenCaptureKit.sc_display_capture_config(
    1920,
    1080,
    shows_cursor=true,
    best_resolution=true,
  )
  assert_eq(cfg.width(), 1920UL)
  assert_eq(cfg.height(), 1080UL)
  assert_true(cfg.shows_cursor())
  if @ScreenCaptureKit.SCStreamConfiguration::set_capture_resolution_available() {
    assert_eq(
      cfg.capture_resolution(),
      @ScreenCaptureKit.SCCaptureResolutionType::best(),
    )
  }
  let auto_cfg = @ScreenCaptureKit.sc_display_capture_config(
    0,
    -1,
    shows_cursor=false,
    best_resolution=false,
  )
  assert_false(auto_cfg.shows_cursor())
  if @ScreenCaptureKit.SCStreamConfiguration::set_capture_resolution_available() {
    assert_eq(
      auto_cfg.capture_resolution(),
      @ScreenCaptureKit.SCCaptureResolutionType::automatic(),
    )
  }
}

///|
test "sc_display_stream_config configures BGRA pixel format, queue depth, and frame interval" {
  let cfg = @ScreenCaptureKit.sc_display_stream_config(
    2560,
    1440,
    fps=8.0,
    queue_depth=3,
    shows_cursor=true,
    best_resolution=true,
  )
  assert_eq(cfg.width(), 2560UL)
  assert_eq(cfg.height(), 1440UL)
  assert_eq(cfg.pixel_format(), @IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA)
  assert_eq(cfg.queue_depth(), 3L)
  assert_true(cfg.shows_cursor())
  let interval = cfg.minimum_frame_interval()
  assert_true(interval.flags.contains(@CoreMedia.CMTimeFlags::valid()))
  assert_eq(interval.value, 1000L)
  assert_eq(interval.timescale, 8000)
}

///|
test "SCFrameSlot zero-copy IOSurface lifecycle, serial tracking, and retain balance" {
  let slot = @ScreenCaptureKit.SCFrameSlot::new()
  assert_eq(slot.serial(), 0UL)
  assert_false(slot.stopped())
  assert_eq(slot.stop_error_code(), 0L)
  assert_true(slot.take_latest() is None)
  assert_true(slot.take_if_newer(0UL) is None)

  // Output object implements SCStreamOutput and SCStreamDelegate selectors.
  let out = need(slot.make_stream_output(), "make_stream_output")
  let out_obj = @Foundation.NSObject::from_object(out.as_object())
  assert_true(
    out_obj.responds_to_selector(
      @Objc2Runtime.sel_register(b"stream:didOutputSampleBuffer:ofType:"),
    ),
  )
  assert_true(
    out_obj.responds_to_selector(
      @Objc2Runtime.sel_register(b"stream:didStopWithError:"),
    ),
  )

  let s1 = need(@IOSurface.IOSurface::create_bgra8(16, 8), "s1")
  let s2 = need(@IOSurface.IOSurface::create_bgra8(32, 16), "s2")
  let rc1_0 = s1.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })
  let rc2_0 = s2.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) })

  let ser1 = s1.with_raw(fn(r) { slot.push_iosurface(r, timestamp=1.25) })
  assert_eq(ser1, 1UL)
  assert_eq(slot.serial(), 1UL)
  assert_eq(s1.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }), rc1_0 + 1L)

  let (got_ser1, got_s1) = need(slot.take_latest(), "take_latest 1")
  assert_eq(got_ser1, 1UL)
  assert_true((slot.last_taken_timestamp() - 1.25).abs() < 1.0e-9)
  assert_eq(got_s1.with_raw(fn(r) { r.id() }), s1.with_raw(fn(r) { r.id() }))
  // No newer frame yet -> lock-free fast-path returns None.
  assert_true(slot.take_if_newer(got_ser1) is None)
  got_s1.release()

  // Overwriting slot releases s1 and retains s2.
  let ser2 = s2.with_raw(fn(r) { slot.push_iosurface(r, timestamp=2.5) })
  assert_eq(ser2, 2UL)
  assert_eq(s1.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }), rc1_0)
  assert_eq(s2.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }), rc2_0 + 1L)

  let (got_ser2, got_s2) = need(slot.take_if_newer(got_ser1), "take_if_newer 2")
  assert_eq(got_ser2, 2UL)
  assert_true((slot.last_taken_timestamp() - 2.5).abs() < 1.0e-9)
  assert_eq(got_s2.with_raw(fn(r) { r.id() }), s2.with_raw(fn(r) { r.id() }))
  got_s2.release()

  // clear() returns surface immediately while keeping slot active.
  slot.clear()
  assert_true(slot.take_latest() is None)
  assert_eq(s2.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }), rc2_0)

  let ser3 = s1.with_raw(fn(r) { slot.push_iosurface(r, timestamp=3.0) })
  assert_eq(ser3, 3UL)

  // invalidate() releases surface and rejects subsequent pushes.
  slot.invalidate()
  assert_eq(s1.with_raw(fn(r) { @Objc2Runtime.cf_retain_count(r) }), rc1_0)
  assert_true(slot.take_latest() is None)
  assert_eq(s2.with_raw(fn(r) { slot.push_iosurface(r, timestamp=4.0) }), 0UL)

  s1.release()
  s2.release()
}

///|
test "SCFrameSlot concurrent producer/consumer stress (TSan/ASan safe)" {
  let slot = @ScreenCaptureKit.SCFrameSlot::new()
  let surf_a = need(@IOSurface.IOSurface::create_bgra8(8, 8), "surf_a")
  let surf_b = need(@IOSurface.IOSurface::create_bgra8(8, 8), "surf_b")
  let id_a = surf_a.with_raw(fn(r) { r.id() })
  let id_b = surf_b.with_raw(fn(r) { r.id() })
  let q = @Dispatch.DispatchQueue::serial("com.opraying.objc2.test.scslot")
  let done = @Dispatch.DispatchSemaphore::new(value=0L)
  let wake = @Dispatch.DispatchSemaphore::new(value=0L)
  for batch in 0..<20 {
    let base = batch * 10
    q.exec_async(fn() {
      for k in 0..<10 {
        let i = base + k
        if i % 2 == 0 {
          ignore(
            surf_a.with_raw(fn(r) {
              slot.push_iosurface(r, timestamp=i.to_double())
            }),
          )
        } else {
          ignore(
            surf_b.with_raw(fn(r) {
              slot.push_iosurface(r, timestamp=i.to_double())
            }),
          )
        }
      }
      ignore(wake.signal())
      if batch == 19 {
        ignore(done.signal())
      }
    })
  }
  let mut last = 0UL
  let mut seen = 0
  while slot.serial() < 200UL {
    // wait_ms releases the MoonBit GIL so the serial GCD producer can run.
    ignore(wake.wait_ms(50L))
    match slot.take_if_newer(last) {
      Some((ser, got)) => {
        assert_true(ser > last)
        let id = got.with_raw(fn(r) { r.id() })
        assert_true(id == id_a || id == id_b)
        got.release()
        last = ser
        seen += 1
      }
      None => ()
    }
  }
  assert_true(done.wait_ms(5000L))
  match slot.take_latest() {
    Some((ser, got)) => {
      assert_eq(ser, 200UL)
      assert_eq(got.with_raw(fn(r) { r.id() }), id_b)
      got.release()
    }
    None => abort("expected final frame in slot")
  }
  assert_true(seen > 0)
  slot.invalidate()
  surf_a.release()
  surf_b.release()
}
