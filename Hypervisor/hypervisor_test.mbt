///|
test "Hypervisor: max vCPU count or a Hypervisor error" {
  let count : Ref[UInt32] = Ref(0)
  let rc = @Hypervisor.hv_vm_get_max_vcpu_count(count)
  if rc == 0 {
    assert_true(count.val > 0)
  } else {
    // Unentitled process / unsupported host: an hv_return_t error.
    assert_eq(count.val, 0)
  }
}
