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
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "VSAccountMetadataRequest channel identifier" {
  let req = need(
    @VideoSubscriberAccount.VSAccountMetadataRequest::new(),
    "VSAccountMetadataRequest",
  )
  let ch = ns(b"objc2.channel")
  req.set_channel_identifier(Some(ch))
  let got = need(req.channel_identifier(), "channelIdentifier")
  assert_true(got.is_equal(ch))
}
///|
test "VSAccountMetadataRequest knobs" {
  let req = need(
    @VideoSubscriberAccount.VSAccountMetadataRequest::new(),
    "VSAccountMetadataRequest",
  )
  req.set_supported_account_provider_identifiers(
    @Foundation.NSArrayOf::from_array([ns(b"prov.a"), ns(b"prov.b")]),
  )
  assert_eq(
    need(req.supported_account_provider_identifiers(), "supported").count(),
    2UL,
  )
  req.set_verification_token(Some(ns(b"tok")))
  assert_eq(need(req.verification_token(), "token").to_str(), "tok")
  req.set_include_account_provider_identifier(true)
  assert_true(req.include_account_provider_identifier())
  req.set_include_authentication_expiration_date(true)
  assert_true(req.include_authentication_expiration_date())
  req.set_localized_video_title(Some(ns(b"Pilot")))
  assert_eq(need(req.localized_video_title(), "title").to_str(), "Pilot")
  req.set_interruption_allowed(true)
  assert_true(req.is_interruption_allowed())
  req.set_force_authentication(true)
  assert_true(req.force_authentication())
  let saml = need(
    @VideoSubscriberAccount.vs_account_provider_authentication_scheme_saml(),
    "SAML scheme",
  )
  req.set_supported_authentication_schemes(@Foundation.NSArrayOf::from_array([saml]))
  let schemes = need(req.supported_authentication_schemes(), "schemes")
  assert_eq(schemes.count(), 1UL)
  req.set_attribute_names(@Foundation.NSArrayOf::from_array([ns(b"uid")]))
  assert_eq(need(req.attribute_names(), "attributeNames").count(), 1UL)
}

///|
test "VSAccountApplicationProvider" {
  let p = need(
    need(
      @VideoSubscriberAccount.VSAccountApplicationProvider::alloc(),
      "alloc",
    ).init_with_localized_display_name_identifier(
      ns(b"Example TV"),
      ns(b"com.example.tv"),
    ),
    "initWithLocalizedDisplayName:identifier:",
  )
  assert_eq(need(p.localized_display_name(), "name").to_str(), "Example TV")
  assert_eq(need(p.identifier(), "identifier").to_str(), "com.example.tv")
  let req = need(
    @VideoSubscriberAccount.VSAccountMetadataRequest::new(),
    "request",
  )
  req.set_application_account_providers(Some(@Foundation.NSArrayOf::from_array([p])))
  assert_eq(need(req.application_account_providers(), "providers").count(), 1UL)
}

///|
test "VSSubscription fields" {
  let sub = need(@VideoSubscriberAccount.VSSubscription::new(), "VSSubscription")
  sub.set_access_level(@VideoSubscriberAccount.VSSubscriptionAccessLevelPaid)
  assert_eq(sub.access_level(), 2L)
  sub.set_tier_identifiers(@Foundation.NSArrayOf::from_array([ns(b"gold")]))
  assert_eq(need(sub.tier_identifiers(), "tiers").count(), 1UL)
  sub.set_billing_identifier(Some(ns(b"bill-1")))
  assert_eq(need(sub.billing_identifier(), "billing").to_str(), "bill-1")
  let when = need(
    @Foundation.NSDate::date_with_time_interval_since_reference_date(1.0e9),
    "date",
  )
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
  let apple = need(
    need(@VideoSubscriberAccount.VSAppleSubscription::alloc(), "alloc").init_with_customer_id_product_codes(
      ns(b"cust-1"),
      @Foundation.NSArrayOf::from_array([ns(b"p1"), ns(b"p2")]),
    ),
    "initWithCustomerID:productCodes:",
  )
  assert_eq(need(apple.customer_id(), "customerID").to_str(), "cust-1")
  assert_eq(need(apple.product_codes(), "productCodes").count(), 2UL)
  // -[VSUserAccount initWithAccountType:updateURL:] throws
  // NSInternalInconsistencyException ("initialized without a bundle") in a
  // bare test executable; the OBJC2_TRY stub turns that into None instead
  // of unwinding through MoonBit.
  let url = need(@Foundation.NSURL::parse("https://example.com/account"), "url")
  let acct = need(@VideoSubscriberAccount.VSUserAccount::alloc(), "alloc").init_with_account_type_update_url(
    @VideoSubscriberAccount.VSUserAccountTypePaid,
    Some(url),
  )
  assert_true(acct is None)
}

///|
test "VideoSubscriberAccount constants" {
  assert_eq(
    need(@VideoSubscriberAccount.vs_error_domain(), "VSErrorDomain").to_str(),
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