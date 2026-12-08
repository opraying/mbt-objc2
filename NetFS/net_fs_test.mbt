///|
/// Needs entitlements / hardware to call; check the bindings link.
test "NetFS bindings typecheck" {
  let _ = @NetFS.net_fs_copy_url_for_remounting_volume
}
