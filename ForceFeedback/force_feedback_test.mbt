///|
test "ForceFeedback: a null io_service_t is not a force-feedback device" {
  // FFIsForceFeedback(0) reports an error (FFERR_INVALIDPARAM / FFERR_NOINTERFACE).
  assert_true(@ForceFeedback.ff_is_force_feedback(0) != 0)
}
