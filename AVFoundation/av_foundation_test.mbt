///|
/// Black-box AVFoundation. No objc2 `src/tests`; player create plus mute flag.
// port-status: accepted

///|
test "AVPlayer new, mute toggle, and CMTime current_time" {
  let player = @AVFoundation.AVPlayer::new()
  assert_false(player.is_muted())
  player.set_muted(true)
  assert_true(player.is_muted())
  let now = player.current_time()
  assert_eq(now.value, 0L)
  assert_eq(now.epoch, 0L)
}

///|
test "AVAssetImageGenerator copy_cg_image_at_time_actual_time_error surfaces NSError" {
  let url = @Foundation.NSURL::file_path("/nonexistent/objc2-missing-video.mp4")
  let opts = @Foundation.NSDictionary::new()
  let asset = @AVFoundation.AVURLAsset::url_asset_with_url(url, options=opts)
  let gen = @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
    asset.as_avasset(),
  )
  gen.set_applies_preferred_track_transform(true)
  assert_true(gen.applies_preferred_track_transform())
  try
    gen.copy_cg_image_at_time_actual_time(@CoreMedia.CMTime::new(0L, 600))
  catch {
    @Objc2Runtime.Failed(err) => {
      let ns_err = @Foundation.NSError::from_object(err.as_object())
      assert_true(ns_err.code() != 0L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("expected Failed(NSError) for missing asset")
  }
}

///|
test "AVAsset load_values_for_keys_async loads composition tracks and surfaces AVURLAsset failure NSError" {
  @Objc2Runtime.run_async(() => {
    let comp = @AVFoundation.AVMutableComposition::composition()
    let comp_asset = comp.as_avasset()
    comp_asset.load_values_for_keys_async(["playable", "tracks"])
    let (tracks_status, tracks_err) = comp_asset.status_of_value_for_key_error(
      "tracks",
    )
    assert_eq(tracks_status, @AVFoundation.AVKeyValueStatusLoaded)
    assert_true(tracks_err is None)

    let url = @Foundation.NSURL::file_path(
      "/nonexistent/objc2-missing-async-asset.mp4",
    )
    let opts = @Foundation.NSDictionary::new()
    let missing = @AVFoundation.AVURLAsset::url_asset_with_url(
      url,
      options=opts,
    )
    let missing_asset = missing.as_avasset()
    missing_asset.load_values_for_keys_async(["playable", "tracks"])
    let (playable_status, playable_err) = missing_asset.status_of_value_for_key_error(
      "playable",
    )
    assert_eq(playable_status, @AVFoundation.AVKeyValueStatusFailed)
    match playable_err {
      None => abort("expected Some(NSError) from status_of_value_for_key_error")
      Some(ns_err) => {
        assert_true(ns_err.code() != 0L)
        assert_false(ns_err.domain_str().is_empty())
      }
    }
  })
}

///|
test "AVAssetImageGenerator generate_cg_image_async propagates background NSError via AsyncBox" {
  @Objc2Runtime.run_async(() => {
    let url = @Foundation.NSURL::file_path(
      "/nonexistent/objc2-missing-async-frame.mp4",
    )
    let opts = @Foundation.NSDictionary::new()
    let missing = @AVFoundation.AVURLAsset::url_asset_with_url(
      url,
      options=opts,
    )
    let gen = @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
      missing.as_avasset(),
    )
    try gen.generate_cg_image_async(@CoreMedia.CMTime::new(0L, 600)) catch {
      @Objc2Runtime.Failed(err) => {
        let ns_err = @Foundation.NSError::from_runtime(err)
        assert_true(ns_err.code() != 0L)
        assert_false(ns_err.domain_str().is_empty())
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed(NSError) for missing asset")
    }

    let empty_comp = @AVFoundation.AVMutableComposition::composition()
    let empty_gen = @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
      empty_comp.as_avasset(),
    )
    try
      empty_gen.generate_cg_image_async(@CoreMedia.CMTime::new(0L, 600))
    catch {
      @Objc2Runtime.Failed(err) =>
        assert_true(@Foundation.NSError::from_runtime(err).code() != 0L)
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed(NSError) for empty composition")
    }
  })
}

///|
test "AV-2: AVFrameSlot push_pixel_buffer, zero-copy IOSurface extraction, MainLoopWaker wake, and invalidate" {
  if @Objc2Runtime.target_os() is @Objc2Runtime.WatchOS {
    return
  }
  let slot = @AVFoundation.AVFrameSlot::new()
  assert_eq(slot.serial(), 0UL)
  assert_eq(slot.dropped_frames(), 0UL)
  assert_true(slot.take_latest_pixel_buffer() is None)
  assert_true(slot.take_latest_iosurface() is None)

  // Dynamic multi-image safe delegate creation
  let del = slot.make_sample_buffer_delegate()
  assert_true(del is Some(_))

  // Bind MainLoopWaker and verify zero-GIL wake delivery on frame push
  let wakes : Ref[Int32] = { val: 0, }
  let waker = @Objc2Runtime.MainLoopWaker::new(fn() { wakes.val += 1 })
  defer waker.close()
  slot.bind_waker(Some(waker))

  let surf1 = @IOSurface.IOSurface::create_bgra8(16, 16).unwrap()
  defer surf1.release()
  let pb1 = @CoreVideo.CVPixelBuffer::create_from_iosurface(surf1.raw()).unwrap()
  defer pb1.release()

  let s1 = slot.push_pixel_buffer(pb1.raw(), pts_sec=1.25)
  assert_eq(s1, 1UL)
  assert_eq(slot.serial(), 1UL)
  assert_true((slot.last_pts_sec() - 1.25).abs() < 1.0e-9)

  @Objc2Runtime.pump_main_run_loop_ms(20)
  assert_true(wakes.val >= 1)

  // take_if_newer_pixel_buffer + take_if_newer_iosurface
  let taken_pb = slot.take_if_newer_pixel_buffer(0UL).unwrap()
  assert_eq(slot.taken_serial(), 1UL)
  assert_true((slot.taken_pts_sec() - 1.25).abs() < 1.0e-9)
  taken_pb.release()
  assert_true(slot.take_if_newer_pixel_buffer(1UL) is None)

  let taken_surf = slot.take_if_newer_iosurface(0UL).unwrap()
  assert_eq(taken_surf.raw().width(), 16UL)
  assert_eq(taken_surf.raw().height(), 16UL)
  taken_surf.release()
  assert_true(slot.take_if_newer_iosurface(1UL) is None)

  // Push second frame supersedes first cleanly
  let surf2 = @IOSurface.IOSurface::create_bgra8(32, 24).unwrap()
  defer surf2.release()
  let pb2 = @CoreVideo.CVPixelBuffer::create_from_iosurface(surf2.raw()).unwrap()
  defer pb2.release()
  let s2 = slot.push_pixel_buffer(pb2.raw(), pts_sec=2.5)
  assert_eq(s2, 2UL)
  let taken_surf2 = slot.take_if_newer_iosurface(1UL).unwrap()
  assert_eq(taken_surf2.raw().width(), 32UL)
  assert_eq(taken_surf2.raw().height(), 24UL)
  taken_surf2.release()

  // Clear and invalidate
  slot.clear()
  assert_true(slot.take_latest_pixel_buffer() is None)
  slot.invalidate()
  assert_eq(slot.push_pixel_buffer(pb2.raw(), pts_sec=3.0), 0UL)
  assert_true(slot.make_sample_buffer_delegate() is None)
  ignore(del)
}

///|
test "AVCaptureDevice typed video/audio authorization_status helpers" {
  let _req_v : async () -> Bool raise @Objc2Runtime.CocoaError = () => {
    @AVFoundation.AVCaptureDevice::request_video_access_async()
  }
  let _req_a : async () -> Bool raise @Objc2Runtime.CocoaError = () => {
    @AVFoundation.AVCaptureDevice::request_audio_access_async()
  }
  let vs = @AVFoundation.AVCaptureDevice::video_authorization_status().to_raw()
  let as_ = @AVFoundation.AVCaptureDevice::audio_authorization_status().to_raw()
  assert_true(vs >= 0L && vs <= 3L)
  assert_true(as_ >= 0L && as_ <= 3L)
}
