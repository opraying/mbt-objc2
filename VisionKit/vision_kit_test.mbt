///|
/// Needs entitlements / hardware to call; check the bindings link.
test "VisionKit bindings typecheck" {
  let _ = @VisionKit.VNDocumentCameraViewController::is_supported
}
