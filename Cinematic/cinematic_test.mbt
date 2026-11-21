///|
/// Black-box Cinematic. Spec: `tests/mutable_copying.rs` (`CNBoundsPrediction`
/// copy & mutableCopy) plus `CNDetection`, `CNDecision`, and
/// `CNAssetSpatialAudioInfo` / `CNObjectTracker` class methods.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CNBoundsPrediction confidence, normalizedBounds, copy, and mutableCopy (mutable_copying.rs)" {
  let obj = need(@Cinematic.CNBoundsPrediction::new(), "CNBoundsPrediction::new")
  obj.set_confidence(42.0)
  assert_eq(obj.confidence(), 42.0)

  let bounds = @CoreFoundation.CGRect::new(0.125, 0.25, 0.5, 0.75)
  obj.set_normalized_bounds(bounds)
  assert_eq(obj.normalized_bounds(), bounds)

  let cls = need(
    @Cinematic.CNBoundsPrediction::static_class(),
    "CNBoundsPrediction::static_class",
  )

  let obj_copy = need(obj.as_nsobject().copy(), "obj.copy")
  assert_true(obj_copy.is_kind_of_class(cls))
  let copy_pred : @Cinematic.CNBoundsPrediction = need(
    @Objc2Runtime.cast(obj_copy),
    "cast copy_pred",
  )
  assert_eq(copy_pred.confidence(), 42.0)
  assert_eq(copy_pred.normalized_bounds(), bounds)

  let obj_mcopy = need(obj.as_nsobject().mutable_copy(), "obj.mutable_copy")
  assert_true(obj_mcopy.is_kind_of_class(cls))
  let mcopy_pred : @Cinematic.CNBoundsPrediction = need(
    @Objc2Runtime.cast(obj_mcopy),
    "cast mcopy_pred",
  )
  assert_eq(mcopy_pred.confidence(), 42.0)

  // The copies are distinct objects (upstream `!ptr::eq`): mutating one
  // leaves the other untouched.
  copy_pred.set_confidence(7.0)
  mcopy_pred.set_confidence(9.0)
  assert_eq(obj.confidence(), 42.0)
  assert_eq(copy_pred.confidence(), 7.0)
  assert_eq(mcopy_pred.confidence(), 9.0)
}

///|
test "CNDetection, CNDecision, and capability class methods" {
  let det_alloc = need(@Cinematic.CNDetection::alloc(), "CNDetection::alloc")
  // CMTimeFlags: 1 = kCMTimeFlags_Valid; CNDetectionTypeHumanFace = 1
  let det = need(
    det_alloc.init_with_time_detection_type_normalized_rect_focus_disparity(
      @CoreMedia.CMTime::new(120L, 60),
      1L,
      @CoreFoundation.CGRect::new(0.1, 0.2, 0.3, 0.4),
      2.5,
    ),
    "init CNDetection",
  )
  let t = det.time()
  assert_eq(t, @CoreMedia.CMTime::new(120L, 60))
  assert_true(t.flags.contains(@CoreMedia.CMTimeFlags::valid()))
  assert_eq(det.detection_type(), 1L)
  assert_eq(det.normalized_rect(), @CoreFoundation.CGRect::new(0.1, 0.2, 0.3, 0.4))
  assert_eq(det.focus_disparity(), 2.5)

  let label = need(
    @Cinematic.CNDetection::accessibility_label_for_detection_type(1L),
    "accessibility_label_for_detection_type",
  )
  assert_true(label.length() > 0UL)

  let dec_alloc = need(@Cinematic.CNDecision::alloc(), "CNDecision::alloc")
  let dec = need(
    dec_alloc.init_with_time_detection_id_strong(
      @CoreMedia.CMTime::new(240L, 60),
      7L,
      true,
    ),
    "init CNDecision",
  )
  let dt = dec.time()
  assert_eq(dt.value, 240L)
  assert_eq(dt.timescale, 60)
  assert_eq(dec.detection_id(), 7L)
  assert_true(dec.is_strong_decision())
  assert_true(dec.is_user_decision())
  assert_false(dec.is_group_decision())

  ignore(@Cinematic.CNAssetSpatialAudioInfo::is_supported())
  ignore(@Cinematic.CNObjectTracker::is_supported())
}
///|
test "CNFixedDetectionTrack, CNCustomDetectionTrack, and detection lookup by time" {
  let fixed = need(
    need(@Cinematic.CNFixedDetectionTrack::alloc(), "alloc").init_with_focus_disparity(
      1.5,
    ),
    "initWithFocusDisparity:",
  )
  assert_eq(fixed.focus_disparity(), 1.5)
  let fixed_track = fixed.as_cndetectiontrack()
  assert_eq(fixed_track.detection_type(), @Cinematic.CNDetectionTypeFixedFocus)
  assert_true(fixed_track.is_user_created())

  let make = fn(value : Int64, x : Double) {
    need(
      need(@Cinematic.CNDetection::alloc(), "alloc").init_with_time_detection_type_normalized_rect_focus_disparity(
        @CoreMedia.CMTime::new(value, 600),
        @Cinematic.CNDetectionTypeHumanFace,
        @CoreFoundation.CGRect::new(x, 0.25, 0.2, 0.2),
        0.5,
      ),
      "init CNDetection",
    )
  }
  let d0 = make(0L, 0.1)
  let d1 = make(600L, 0.4)
  let d2 = make(1200L, 0.7)
  let custom = need(
    need(@Cinematic.CNCustomDetectionTrack::alloc(), "alloc").init_with_detections_smooth(
      @Foundation.NSArrayOf::from_array([d0, d1, d2]),
      false,
    ),
    "initWithDetections:smooth:",
  )
  assert_eq(need(custom.all_detections(), "allDetections").count(), 3UL)
  let track = custom.as_cndetectiontrack()
  // 1.1 s at timescale 600 is nearest to the 1 s detection.
  let near = need(track.detection_nearest_time(@CoreMedia.CMTime::new(660L, 600)), "nearest")
  assert_eq(near.time(), @CoreMedia.CMTime::new(600L, 600))
  assert_eq(near.normalized_rect().origin.x, 0.4)
  let before = need(
    track.detection_at_or_before_time(@CoreMedia.CMTime::new(1199L, 600)),
    "at_or_before",
  )
  assert_eq(before.time().value, 600L)
  let fixed_from_detection = need(
    need(@Cinematic.CNFixedDetectionTrack::alloc(), "alloc").init_with_original_detection(
      d2,
    ),
    "initWithOriginalDetection:",
  )
  assert_eq(
    need(fixed_from_detection.original_detection(), "originalDetection").time().value,
    1200L,
  )
}

///|
test "CNDetection ID validity and Cinematic enum values" {
  // Valid IDs are non-negative; -1 is the "no ID" sentinel.
  assert_true(@Cinematic.CNDetection::is_valid_detection_id(0L))
  assert_true(@Cinematic.CNDetection::is_valid_detection_id(1L))
  assert_false(@Cinematic.CNDetection::is_valid_detection_id(-1L))
  assert_true(@Cinematic.CNDetection::is_valid_detection_group_id(0L))
  assert_false(@Cinematic.CNDetection::is_valid_detection_group_id(-1L))
  let fresh = need(
    need(@Cinematic.CNDetection::alloc(), "alloc").init_with_time_detection_type_normalized_rect_focus_disparity(
      @CoreMedia.CMTime::new(0L, 600),
      @Cinematic.CNDetectionTypeCatHead,
      @CoreFoundation.CGRect::new(0.0, 0.0, 1.0, 1.0),
      0.0,
    ),
    "init",
  )
  // Not added to a script yet: no valid ID.
  assert_false(@Cinematic.CNDetection::is_valid_detection_id(fresh.detection_id()))
  assert_eq(@Cinematic.CNDetectionTypeHumanFace, 1L)
  assert_eq(@Cinematic.CNDetectionTypeCatHead, 9L)
  assert_eq(@Cinematic.CNDetectionTypeAutoFocus, 100L)
  assert_eq(@Cinematic.CNDetectionTypeCustom, 102L)
  assert_eq(@Cinematic.CNRenderingQualityExportHigh, 3L)
  assert_eq(@Cinematic.CNCinematicErrorCodeCancelled, 7L)
}