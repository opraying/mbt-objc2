///|
/// The ARKit C API (visionOS, macOS 26+) through its typed handles
/// (`ar_session_t` → `ARKitSession`, …). Where it is missing (iOS) the
/// calls raise.
test "ARKitSession / WorldTrackingProvider typed handles" {
  let session = @ARKit.ARKitSession::new() catch {
    _ => {
      assert_true(@Objc2Runtime.current_platform() != VisionOS)
      return
    }
  }
  let config = @ARKit.WorldTrackingConfiguration::new()
  let provider = @ARKit.WorldTrackingProvider::new(config)
  // No world tracking in a Simulator / on a Mac; the call itself must work.
  let _ = @ARKit.WorldTrackingProvider::is_supported()
  ignore(provider)
  session.stop()
}
