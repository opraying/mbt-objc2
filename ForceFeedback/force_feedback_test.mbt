///|
/// Needs entitlements / hardware to call; check the bindings link.
test "ForceFeedback bindings typecheck" {
  let _ = @ForceFeedback.ff_create_device
}
