///|
/// Black-box AVFoundation. No objc2 `src/tests`; player create plus mute flag.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "AVPlayer new, mute toggle, and CMTime current_time" {
  let player = need(@AVFoundation.AVPlayer::new(), "AVPlayer")
  assert_false(player.is_muted())
  player.set_muted(true)
  assert_true(player.is_muted())
  let now = player.current_time()
  assert_eq(now.value, 0L)
  assert_eq(now.epoch, 0L)
}

///|
test "AVAssetImageGenerator copy_cg_image_at_time_actual_time_error surfaces NSError" {
  let url = need(
    @Foundation.NSURL::file_path("/nonexistent/objc2-missing-video.mp4"),
    "NSURL",
  )
  let opts = need(@Foundation.NSDictionary::new(), "NSDictionary")
  let asset = need(
    @AVFoundation.AVURLAsset::url_asset_with_url_options(url, Some(opts)),
    "AVURLAsset",
  )
  let gen = need(
    @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
      asset.as_avasset(),
    ),
    "AVAssetImageGenerator",
  )
  gen.set_applies_preferred_track_transform(true)
  assert_true(gen.applies_preferred_track_transform())
  try
    gen.copy_cg_image_at_time_actual_time_error(
      @CoreMedia.CMTime::new(0L, 600),
    )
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
    let comp = need(
      @AVFoundation.AVMutableComposition::composition(),
      "AVMutableComposition",
    )
    let comp_asset = comp.as_avasset()
    comp_asset.load_values_for_keys_async(["playable", "tracks"])
    let (tracks_status, tracks_err) = comp_asset.status_of_value_for_key_error(
      "tracks",
    )
    assert_eq(tracks_status, @AVFoundation.AVKeyValueStatusLoaded)
    assert_true(tracks_err is None)

    let url = need(
      @Foundation.NSURL::file_path("/nonexistent/objc2-missing-async-asset.mp4"),
      "NSURL",
    )
    let opts = need(@Foundation.NSDictionary::new(), "NSDictionary")
    let missing = need(
      @AVFoundation.AVURLAsset::url_asset_with_url_options(url, Some(opts)),
      "AVURLAsset",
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
    let url = need(
      @Foundation.NSURL::file_path("/nonexistent/objc2-missing-async-frame.mp4"),
      "NSURL",
    )
    let opts = need(@Foundation.NSDictionary::new(), "NSDictionary")
    let missing = need(
      @AVFoundation.AVURLAsset::url_asset_with_url_options(url, Some(opts)),
      "AVURLAsset",
    )
    let gen = need(
      @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
        missing.as_avasset(),
      ),
      "AVAssetImageGenerator",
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

    let empty_comp = need(
      @AVFoundation.AVMutableComposition::composition(),
      "AVMutableComposition",
    )
    let empty_gen = need(
      @AVFoundation.AVAssetImageGenerator::asset_image_generator_with_asset(
        empty_comp.as_avasset(),
      ),
      "AVAssetImageGenerator",
    )
    try empty_gen.generate_cg_image_async(
      @CoreMedia.CMTime::new(0L, 600),
    ) catch {
      @Objc2Runtime.Failed(err) =>
        assert_true(@Foundation.NSError::from_runtime(err).code() != 0L)
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected Failed(NSError) for empty composition")
    }
  })
}