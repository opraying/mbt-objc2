///|
test "vmnet: typed return codes keep their C values" {
  assert_eq(@vmnet.VmnetReturn::success().0, 1000)
  assert_eq(@vmnet.VmnetReturn::failure().0, 1001)
}

///|
test "vmnet: shared interface list call completes" {
  if @vmnet.vmnet_copy_shared_interface_list_available() {
    // Unentitled: nil or an empty list; entitled: an xpc array.
    let _ = Some(@vmnet.vmnet_copy_shared_interface_list()) catch { _ => None }
  }
}
