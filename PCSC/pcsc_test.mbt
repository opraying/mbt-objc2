///|
test "PCSC: establish, validate and release a context" {
  let ctx : Ref[Int32] = Ref(0)
  let rc = @PCSC.s_card_establish_context(
    @PCSC.SCARD_SCOPE_SYSTEM.to_uint(),
    @Objc2Runtime.null_ptr(),
    @Objc2Runtime.null_ptr(),
    ctx,
  )
  if rc.to_int64() == @PCSC.SCARD_S_SUCCESS {
    assert_eq(
      @PCSC.s_card_is_valid_context(ctx.val).to_int64(),
      @PCSC.SCARD_S_SUCCESS,
    )
    assert_eq(
      @PCSC.s_card_release_context(ctx.val).to_int64(),
      @PCSC.SCARD_S_SUCCESS,
    )
  } else {
    // No smart-card service on this host: a PC/SC error code, not a crash.
    assert_true(rc != 0)
  }
}
