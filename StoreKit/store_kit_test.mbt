///|
/// Black-box StoreKit. No objc2 `src/tests`. Offline original-StoreKit
/// value objects: `SKMutablePayment` fields (incl. an `SKPaymentDiscount`),
/// `SKProductsRequest` / `SKReceiptRefreshRequest` configuration (never
/// started: no network), the default payment queue's empty transaction list,
/// `SKCloudServiceController` status read (no prompt), constants and receipt
/// property keys, and on ios-sim `SKOverlayAppConfiguration` / `SKOverlay`.
/// Store UI is not presented. No `/* skip */` in the emit.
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
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "SKMutablePayment product identifier" {
  let pay = need(@StoreKit.SKMutablePayment::new(), "SKMutablePayment")
  let pid = ns(b"com.objc2.product")
  pay.set_product_identifier(pid)
  let got = need(pay.product_identifier(), "productIdentifier")
  assert_true(got.is_equal(pid))
  pay.set_quantity(3L)
  assert_eq(pay.quantity(), 3L)
}

///|
test "SKMutablePayment username, request data, ask-to-buy, discount" {
  let pay = need(@StoreKit.SKMutablePayment::new(), "SKMutablePayment")
  pay.set_product_identifier(ns(b"com.objc2.sub.monthly"))
  pay.set_application_username(Some(ns(b"hashed-user-42")))
  pay.set_request_data(@Foundation.NSData::from_bytes(b"\x00\x01\x02"))
  pay.set_simulates_ask_to_buy_in_sandbox(true)

  let nonce = need(
    @Foundation.NSUUID::from_string("3B241101-E2BB-4255-8CAF-4136C566A962"),
    "NSUUID",
  )
  let discount = need(
    need(@StoreKit.SKPaymentDiscount::alloc(), "alloc").init_with_identifier_key_identifier_nonce_signature_timestamp(
      ns(b"intro-offer"),
      ns(b"KEY123"),
      nonce,
      ns(b"c2lnbmF0dXJl"),
      need(@Foundation.NSNumber::new_i64(1700000000000L), "timestamp"),
    ),
    "SKPaymentDiscount",
  )
  assert_eq(need(discount.identifier(), "identifier").to_str(), "intro-offer")
  assert_eq(need(discount.key_identifier(), "keyIdentifier").to_str(), "KEY123")
  assert_eq(
    need(discount.nonce(), "nonce").to_str(),
    "3B241101-E2BB-4255-8CAF-4136C566A962",
  )
  assert_eq(need(discount.signature(), "signature").to_str(), "c2lnbmF0dXJl")
  assert_eq(need(discount.timestamp(), "timestamp").as_i64(), 1700000000000L)
  pay.set_payment_discount(Some(discount))

  // Read back through the immutable SKPayment view.
  let base = pay.as_skpayment()
  assert_eq(need(base.product_identifier(), "productIdentifier").to_str(), "com.objc2.sub.monthly")
  assert_eq(need(base.application_username(), "applicationUsername").to_str(), "hashed-user-42")
  assert_eq(need(base.request_data(), "requestData").to_bytes(), b"\x00\x01\x02")
  assert_true(base.simulates_ask_to_buy_in_sandbox())
  assert_eq(base.quantity(), 1L)
  assert_eq(
    need(need(base.payment_discount(), "paymentDiscount").identifier(), "id").to_str(),
    "intro-offer",
  )
  pay.set_payment_discount(None)
  assert_true(pay.payment_discount() is None)
}

///|
test "SKProductsRequest and SKReceiptRefreshRequest configuration" {
  let ids = @Foundation.NSSetOf::from_array([
    ns(b"com.objc2.a"),
    ns(b"com.objc2.b"),
  ])
  let req = need(
    need(@StoreKit.SKProductsRequest::alloc(), "alloc").init_with_product_identifiers(ids),
    "initWithProductIdentifiers:",
  )
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  req.set_delegate(Some(@StoreKit.SKProductsRequestDelegate::from_object(delegate.as_object())))
  assert_true(need(req.delegate(), "delegate").as_object() == delegate.as_object())
  req.set_delegate(None)
  assert_true(req.delegate() is None)
  let _ : @StoreKit.SKRequest = req.as_skrequest()

  let expired = need(@StoreKit.sk_receipt_property_is_expired(), "SKReceiptPropertyIsExpired")
  assert_eq(expired.to_str(), "expired")
  assert_eq(need(@StoreKit.sk_receipt_property_is_revoked(), "revoked").to_str(), "revoked")
  assert_eq(need(@StoreKit.sk_receipt_property_is_volume_purchase(), "vpp").to_str(), "vpp")
  let props = @Foundation.NSDictionary::of_pairs([
    (expired, need(@Foundation.NSNumber::new_bool(true), "YES")),
  ])
  let refresh = need(
    need(@StoreKit.SKReceiptRefreshRequest::alloc(), "alloc").init_with_receipt_properties(
      Some(props),
    ),
    "initWithReceiptProperties:",
  )
  let back = need(refresh.receipt_properties(), "receiptProperties")
  assert_eq(back.len(), 1)
  assert_true(
    @Foundation.NSNumber::from_object(
      need(back.get(expired), "expired").as_object(),
    ).as_bool(),
  )
}

///|
test "SKPaymentQueue default queue and cloud service status" {
  let queue = need(@StoreKit.SKPaymentQueue::default_queue(), "defaultQueue")
  let again = need(@StoreKit.SKPaymentQueue::default_queue(), "defaultQueue again")
  assert_true(queue.as_nsobject().is_equal(again.as_nsobject()))
  // No observer, nothing bought from a test binary.
  assert_eq(need(queue.transactions(), "transactions").len(), 0)
  let status = @StoreKit.SKCloudServiceController::authorization_status()
  assert_true(
    status.0 >= @StoreKit.SKCloudServiceAuthorizationStatusNotDetermined &&
    status.0 <= @StoreKit.SKCloudServiceAuthorizationStatusAuthorized,
  )
}

///|
test "StoreKit constants" {
  assert_eq(need(@StoreKit.sk_error_domain(), "SKErrorDomain").to_str(), "SKErrorDomain")
  assert_eq(@StoreKit.sk_download_time_remaining_unknown(), -1.0)
  assert_eq(@StoreKit.SKErrorPaymentCancelled, 2L)
  assert_eq(@StoreKit.SKErrorUnsupportedPlatform, 19L)
  assert_eq(@StoreKit.SKPaymentTransactionStateDeferred, 4L)
  assert_eq(@StoreKit.SKProductPeriodUnitYear, 3UL)
  assert_eq(@StoreKit.SKCloudServiceCapability::add_to_cloud_music_library().bits(), 256L)
  assert_eq(@StoreKit.SKANErrorImpressionTooShort, 11L)
}

///|
test "SKOverlayAppConfiguration and SKOverlay (iOS)" {
  guard !on_macos() else { return }
  // App Store overlays are an iOS / visionOS API (tvOS answers empty
  // configurations, watchOS has no SKOverlay classes).
  guard @Objc2Runtime.target_os() is (IOS | VisionOS) else {
    println("skip: SKOverlay unavailable on this platform")
    return
  }
  let conf = need(
    need(@StoreKit.SKOverlayAppConfiguration::alloc(), "alloc").init_with_app_identifier_position(
      ns(b"284882215"),
      @StoreKit.SKOverlayPositionBottomRaised,
    ),
    "initWithAppIdentifier:position:",
  )
  assert_eq(need(conf.app_identifier(), "appIdentifier").to_str(), "284882215")
  assert_eq(conf.position(), 1L)
  conf.set_position(@StoreKit.SKOverlayPositionBottom)
  assert_eq(conf.position(), 0L)
  conf.set_campaign_token(Some(ns(b"spring")))
  conf.set_provider_token(Some(ns(b"prov")))
  conf.set_user_dismissible(false)
  assert_eq(need(conf.campaign_token(), "campaignToken").to_str(), "spring")
  assert_eq(need(conf.provider_token(), "providerToken").to_str(), "prov")
  assert_false(conf.user_dismissible())
  conf.set_additional_value_for_key(Some(ns(b"v1").as_nsobject()), ns(b"k1"))
  assert_eq(
    @Foundation.NSString::from_object(
      need(conf.additional_value_for_key(ns(b"k1")), "additionalValue").as_object(),
    ).to_str(),
    "v1",
  )

  let overlay = need(
    need(@StoreKit.SKOverlay::alloc(), "alloc").init_with_configuration(
      conf.as_skoverlayconfiguration(),
    ),
    "initWithConfiguration:",
  )
  let back = @StoreKit.SKOverlayAppConfiguration::from_object(
    need(overlay.configuration(), "configuration").as_object(),
  )
  assert_eq(need(back.app_identifier(), "appIdentifier").to_str(), "284882215")
}