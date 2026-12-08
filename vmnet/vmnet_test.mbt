///|
/// Needs entitlements / hardware to call; check the bindings link.
test "vmnet bindings typecheck" {
  let _ = @vmnet.vmnet_copy_shared_interface_list
}
