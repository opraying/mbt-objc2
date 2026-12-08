///|
/// Needs entitlements / hardware to call; check the bindings link.
test "PCSC bindings typecheck" {
  let _ = @PCSC.s_card_cancel
}
