///|
/// Needs entitlements / hardware to call; check the bindings link.
test "Hypervisor bindings typecheck" {
  let _ = @Hypervisor.hv_vm_get_max_vcpu_count
}
