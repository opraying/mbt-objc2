///|
/// Black-box IdentityLookup. No objc2 `src/tests`. Offline response value
/// objects (`ILMessageFilterQueryResponse`, `ILClassificationResponse`,
/// `ILMessageFilterCapabilitiesQueryResponse`), SDK enum values and the
/// error domain. No message-filter extension is hosted.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn num(n : Int64) -> @Foundation.NSNumber {
  @Foundation.NSNumber::number_with_integer(n)
}

///|
test "IdentityLookup constants match ILMessageFilterAction.h / ILClassificationActions.h" {
  assert_eq(@IdentityLookup.ILMessageFilterActionNone, 0L)
  assert_eq(@IdentityLookup.ILMessageFilterActionAllow, 1L)
  assert_eq(@IdentityLookup.ILMessageFilterActionJunk, 2L)
  assert_eq(@IdentityLookup.ILMessageFilterActionFilter, 2L)
  assert_eq(@IdentityLookup.ILMessageFilterActionPromotion, 3L)
  assert_eq(@IdentityLookup.ILMessageFilterActionTransaction, 4L)
  assert_eq(
    @IdentityLookup.ILMessageFilterSubActionTransactionalFinance,
    10001L,
  )
  assert_eq(@IdentityLookup.ILMessageFilterSubActionPromotionalOffers, 20001L)
  assert_eq(@IdentityLookup.ILClassificationActionReportJunkAndBlockSender, 3L)
  assert_eq(@IdentityLookup.ILMessageFilterErrorRedundantNetworkDeferral, 5L)
  assert_eq(
    need(
      @IdentityLookup.il_message_filter_error_domain(),
      "ILMessageFilterErrorDomain",
    ),
    "com.apple.IdentityLookup.error.messagefilter",
  )
}

///|
test "ILMessageFilterQueryResponse action and subAction" {
  let r = @IdentityLookup.ILMessageFilterQueryResponse::new()
  assert_eq(r.action(), @IdentityLookup.ILMessageFilterActionNone)
  r.set_action(@IdentityLookup.ILMessageFilterActionTransaction)
  assert_eq(r.action(), @IdentityLookup.ILMessageFilterActionTransaction)
  r.set_sub_action(@IdentityLookup.ILMessageFilterSubActionTransactionalOrders)
  assert_eq(
    r.sub_action(),
    @IdentityLookup.ILMessageFilterSubActionTransactionalOrders,
  )
}

///|
test "ILClassificationResponse action, userString, userInfo" {
  let resp = @IdentityLookup.ILClassificationResponse::alloc().init_with_classification_action(
    @IdentityLookup.ILClassificationActionReportJunk,
  )
  assert_eq(resp.action(), @IdentityLookup.ILClassificationActionReportJunk)
  assert_true(resp.user_string() is None)
  resp.set_user_string(Some(@Foundation.NSString::of("spam: lottery")))
  assert_eq(need(resp.user_string(), "userString"), "spam: lottery")
  let info = @Foundation.NSDictionary::dictionary_with_object(
    num(7L).as_nsobject(),
    for_key=@Foundation.NSString::of("score").as_nsobject(),
  )
  resp.set_user_info(Some(info))
  let back = need(resp.user_info(), "userInfo")
  assert_eq(back.count(), 1UL)
  let v = @Foundation.NSNumber::from_object(
    need(back.object_for_key(@Foundation.NSString::of("score")), "score").as_object(),
  )
  assert_eq(v.integer_value(), 7L)
}

///|
test "ILMessageFilterCapabilitiesQueryResponse sub-actions" {
  let caps = @IdentityLookup.ILMessageFilterCapabilitiesQueryResponse::new()
  caps.set_transactional_sub_actions(
    @Foundation.NSArrayOf::from_array([
      num(@IdentityLookup.ILMessageFilterSubActionTransactionalFinance),
      num(@IdentityLookup.ILMessageFilterSubActionTransactionalHealth),
    ]),
  )
  caps.set_promotional_sub_actions(
    @Foundation.NSArrayOf::from_array([
      num(@IdentityLookup.ILMessageFilterSubActionPromotionalCoupons),
    ]),
  )
  let tx = caps.transactional_sub_actions()
  assert_eq(tx.count(), 2UL)
  let second = @Foundation.NSNumber::from_object(
    need(tx.object_at_index(1UL), "[1]").as_object(),
  )
  assert_eq(second.integer_value(), 10004L)
  assert_eq(caps.promotional_sub_actions().count(), 1UL)
}
