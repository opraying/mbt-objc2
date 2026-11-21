///|
/// Black-box ARKit. No objc2 `src/tests` (lib.rs only). ARKit has no
/// device sensors on macOS or the iOS Simulator, so tests stay offline:
/// `ARAnchor` transform / name round-trip, `NSCopying`, configuration
/// property round-trips, enum constants against `ARKit/*.h`, and the
/// `ARErrorDomain` / skeleton joint name constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "ARAnchor is NSObject subclass" {
  assert_true(@ARKit.ar_anchor_is_nsobject_subclass())
  assert_true(@ARKit.ARAnchor::static_class() is Some(_))
}

///|
test "ARAnchor initWithName:transform: round-trips name and simd_float4x4" {
  let anchor = need(
    need(@ARKit.ARAnchor::alloc(), "alloc").init_with_name_transform(
      @Foundation.NSString::of("table"),
      (
        1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.5, -1.25, 2.0,
        1.0,
      ),
    ),
    "init_with_name_transform",
  )
  assert_eq(need(anchor.name(), "name").to_str(), "table")
  let t = anchor.transform()
  assert_eq(t, (
    1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.5, -1.25, 2.0, 1.0,
  ))
  assert_eq(t.0, 1.0)
  assert_eq(t.5, 1.0)
  assert_eq(t.10, 1.0)
  assert_eq(t.12, 0.5)
  assert_eq(t.13, -1.25)
  assert_eq(t.14, 2.0)
  assert_eq(t.15, 1.0)
  // columns[3].x / columns[3].y / columns[1].x
  assert_eq(anchor.transform().12, 0.5)
  assert_eq(anchor.transform().13, -1.25)
  assert_eq(anchor.transform().4, 0.0)
  let id = need(anchor.identifier(), "identifier")
  assert_eq(id.to_str().length(), 36)

  // NSCopying keeps identifier, name and transform. visionOS's ARAnchor
  // copy drops the name, so the copy checks run on iOS only.
  if @Objc2Runtime.target_os() is VisionOS {
    println("skip: ARAnchor copy keeps no name on visionOS")
    return
  }
  let copied : @ARKit.ARAnchor = need(
    @Objc2Runtime.cast(need(anchor.as_nsobject().copy(), "copy")),
    "cast ARAnchor",
  )
  assert_eq(need(copied.identifier(), "copy.identifier").to_str(), id.to_str())
  assert_eq(need(copied.name(), "copy.name").to_str(), "table")
  assert_eq(copied.transform().14, 2.0) // columns[3].z

  // Two fresh anchors get distinct identifiers.
  let other = need(
    need(@ARKit.ARAnchor::alloc(), "alloc").init_with_transform((
      1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0,
    )),
    "init_with_transform",
  )
  assert_true(other.name() is None)
  assert_true(need(other.identifier(), "other.identifier").to_str() != id.to_str())
}

///|
test "ARAnchor NSSecureCoding round-trip" {
  let anchor = need(
    need(@ARKit.ARAnchor::alloc(), "alloc").init_with_name_transform(
      @Foundation.NSString::of("lamp"),
      (
        0.0, 1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 3.0, 4.0, 5.0,
        1.0,
      ),
    ),
    "init_with_name_transform",
  )
  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      anchor.as_nsobject(),
      true,
    ) {
    Some(d) => d
    None => abort("archive returned nil")
  }
  assert_true(data.length() > 0UL)
  let obj = match
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
      @ARKit.ARAnchor::class(),
      data,
    ) {
    Some(o) => o
    None => abort("unarchive returned nil")
  }
  let back : @ARKit.ARAnchor = need(@Objc2Runtime.cast(obj), "cast ARAnchor")
  assert_eq(need(back.name(), "name").to_str(), "lamp")
  assert_eq(
    need(back.identifier(), "identifier").to_str(),
    need(anchor.identifier(), "identifier").to_str(),
  )
  let t = back.transform()
  assert_eq(t.1, 1.0)
  assert_eq(t.4, -1.0)
  assert_eq(t.12, 3.0)
  assert_eq(t.13, 4.0)
  assert_eq(t.14, 5.0)
}

///|
test "ARWorldTrackingConfiguration property round-trip" {
  // macOS ships ARAnchor but not the iOS configuration classes.
  if @ARKit.ARWorldTrackingConfiguration::static_class() is None {
    return
  }
  let config = need(
    @ARKit.ARWorldTrackingConfiguration::new(),
    "ARWorldTrackingConfiguration::new",
  )
  config.set_plane_detection(
    @ARKit.ARPlaneDetection::horizontal() | @ARKit.ARPlaneDetection::vertical(),
  )
  assert_eq(config.plane_detection().bits(), 3L)
  config.set_environment_texturing(@ARKit.AREnvironmentTexturingManual)
  assert_eq(config.environment_texturing(), @ARKit.AREnvironmentTexturingManual)
  config.set_maximum_number_of_tracked_images(4L)
  assert_eq(config.maximum_number_of_tracked_images(), 4L)
  config.set_auto_focus_enabled(false)
  assert_false(config.is_auto_focus_enabled())
  config.set_auto_focus_enabled(true)
  assert_true(config.is_auto_focus_enabled())

  let base = config.as_arconfiguration()
  base.set_world_alignment(@ARKit.ARWorldAlignmentCamera)
  assert_eq(base.world_alignment(), @ARKit.ARWorldAlignmentCamera)
  base.set_light_estimation_enabled(false)
  assert_false(base.is_light_estimation_enabled())
  base.set_provides_audio_data(true)
  assert_true(base.provides_audio_data())

  // No camera on macOS / the Simulator: world tracking is unsupported, and
  // the class method must not crash.
  let _ = @ARKit.ARWorldTrackingConfiguration::is_supported()
}

///|
test "ARKit enum constants match ARKit headers" {
  assert_eq(@ARKit.ARTrackingStateNormal, 2L)
  assert_eq(@ARKit.ARTrackingStateReasonRelocalizing, 4L)
  assert_eq(@ARKit.ARFrameSemantics::person_segmentation_with_depth().bits(), 3L)
  assert_eq(@ARKit.ARFrameSemantics::scene_depth().bits(), 8L)
  assert_eq(@ARKit.ARSceneReconstruction::mesh_with_classification().bits(), 3L)
  assert_eq(@ARKit.ARSessionRunOptions::reset_scene_reconstruction().bits(), 8L)
  assert_eq(@ARKit.ARErrorCodeUnsupportedConfiguration, 100L)
  assert_eq(@ARKit.ARErrorCodeCameraUnauthorized, 103L)
}

///|
test "ARErrorDomain and skeleton joint name constants" {
  assert_eq(
    need(@ARKit.ar_error_domain(), "ARErrorDomain").to_str(),
    "com.apple.arkit.error",
  )
  assert_eq(need(@ARKit.ar_skeleton_joint_name_root(), "root").to_str(), "root")
}