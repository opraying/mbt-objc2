///|
/// Black-box VideoSubscriberAccount. No objc2 `src/tests` (thin `lib.rs`).
/// Offline value objects only: `VSAccountMetadataRequest` (all request
/// knobs), `VSAccountApplicationProvider`, `VSSubscription`,
/// `VSAppleSubscription`, `VSUserAccount` init (throws without a bundle,
/// caught as None),
/// and the scheme / error-domain constants. `VSAccountManager` access
/// checks and `VSUserAccountManager` queries are not called (prompt /
/// entitlement).
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_utf8(s), "NSString")
}

///|
test "VSAccountMetadataRequest channel identifier" {
  let req = @VideoSubscriberAccount.VSAccountMetadataRequest::new()
  let ch = ns(b"objc2.channel")
  req.set_channel_identifier(Some(ch))
  let got = need(req.channel_identifier(), "channelIdentifier")
  assert_eq(got, "objc2.channel")
}
///|
test "VSAccountMetadataRequest knobs" {
  let req = @VideoSubscriberAccount.VSAccountMetadataRequest::new()
  req.set_supported_account_provider_identifiers(
    @Foundation.NSArrayOf::from_array([ns(b"prov.a"), ns(b"prov.b")]),
  )
  assert_eq(
    req.supported_account_provider_identifiers().count(),
    2UL,
  )
  req.set_verification_token(Some(ns(b"tok")))
  assert_eq(need(req.verification_token(), "token"), "tok")
  req.set_include_account_provider_identifier(true)
  assert_true(req.include_account_provider_identifier())
  req.set_include_authentication_expiration_date(true)
  assert_true(req.include_authentication_expiration_date())
  req.set_localized_video_title(Some(ns(b"Pilot")))
  assert_eq(need(req.localized_video_title(), "title"), "Pilot")
  req.set_interruption_allowed(true)
  assert_true(req.is_interruption_allowed())
  req.set_force_authentication(true)
  assert_true(req.force_authentication())
  let saml = need(
    @VideoSubscriberAccount.vs_account_provider_authentication_scheme_saml(),
    "SAML scheme",
  )
  req.set_supported_authentication_schemes(
    @Foundation.NSArrayOf::from_array([@Foundation.NSString::of(saml)]),
  )
  let schemes = req.supported_authentication_schemes()
  assert_eq(schemes.count(), 1UL)
  req.set_attribute_names(@Foundation.NSArrayOf::from_array([ns(b"uid")]))
  assert_eq(req.attribute_names().count(), 1UL)
}

///|
test "VSAccountApplicationProvider" {
  let p = @VideoSubscriberAccount.VSAccountApplicationProvider::alloc().init_with_localized_display_name(
      ns(b"Example TV"),
      identifier=ns(b"com.example.tv"),
    )
  assert_eq(p.localized_display_name(), "Example TV")
  assert_eq(p.identifier(), "com.example.tv")
  let req = @VideoSubscriberAccount.VSAccountMetadataRequest::new()
  req.set_application_account_providers(Some(@Foundation.NSArrayOf::from_array([p])))
  assert_eq(need(req.application_account_providers(), "providers").count(), 1UL)
}

///|
test "VSSubscription fields" {
  let sub = @VideoSubscriberAccount.VSSubscription::new()
  sub.set_access_level(@VideoSubscriberAccount.VSSubscriptionAccessLevelPaid)
  assert_eq(sub.access_level(), 2L)
  sub.set_tier_identifiers(@Foundation.NSArrayOf::from_array([ns(b"gold")]))
  assert_eq(need(sub.tier_identifiers(), "tiers").count(), 1UL)
  sub.set_billing_identifier(Some(ns(b"bill-1")))
  assert_eq(need(sub.billing_identifier(), "billing"), "bill-1")
  let when = @Foundation.NSDate::date_with_time_interval_since_reference_date(1.0e9)
  sub.set_expiration_date(when)
  assert_eq(
    need(sub.expiration_date(), "expirationDate").time_interval_since_reference_date(),
    1.0e9,
  )
}

///|
test "VSUserAccount and VSAppleSubscription" {
  guard @VideoSubscriberAccount.VSUserAccount::static_class() is Some(_) else {
    return
  }
  let apple = @VideoSubscriberAccount.VSAppleSubscription::alloc().init_with_customer_id(
      ns(b"cust-1"),
      product_codes=@Foundation.NSArrayOf::from_array([ns(b"p1"), ns(b"p2")]),
    )
  assert_eq(apple.customer_id(), "cust-1")
  assert_eq(apple.product_codes().count(), 2UL)
  // -[VSUserAccount initWithAccountType:updateURL:] throws
  // NSInternalInconsistencyException ("initialized without a bundle") in a
  // bare test executable; the OBJC2_TRY stub turns that into None instead
  // of unwinding through MoonBit.
  let url = need(@Foundation.NSURL::parse("https://example.com/account"), "url")
  let acct = @VideoSubscriberAccount.VSUserAccount::alloc().init_with_account_type(
    @VideoSubscriberAccount.VSUserAccountTypePaid,
    update_url=url,
  )
  assert_true(acct is None)
}

///|
test "VideoSubscriberAccount constants" {
  assert_eq(
    need(@VideoSubscriberAccount.vs_error_domain(), "VSErrorDomain"),
    "VSErrorDomain",
  )
  assert_eq(@VideoSubscriberAccount.VSAccountAccessStatusGranted, 3L)
  assert_eq(@VideoSubscriberAccount.VSErrorCodeUnsupported, 7L)
  ignore(
    need(
      @VideoSubscriberAccount.vs_account_provider_authentication_scheme_api(),
      "API scheme",
    ),
  )
}