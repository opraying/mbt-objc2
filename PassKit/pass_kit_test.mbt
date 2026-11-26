///|
/// Black-box PassKit. No objc2 `src/tests`. Offline value objects only (no
/// Wallet UI, no pass library mutation): `PKPaymentRequest`, summary items /
/// shipping methods with `NSDecimalNumber`, `PKContact`, payment error
/// factories, and `PKPass` rejecting invalid data.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn dec(s : String) -> @Foundation.NSDecimalNumber {
  @Foundation.NSDecimalNumber::decimal_number_with_string(number_value=ns(s))
}

///|
test "PKContact new" {
  let contact = @PassKit.PKContact::new()
  match @PassKit.PKContact::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0)
  }
  contact.set_email_address(Some(ns("ada@example.com")))
  assert_eq(need(contact.email_address(), "email"), "ada@example.com")
  let name = @Foundation.NSPersonNameComponents::new()
  name.set_given_name(Some(ns("Ada")))
  contact.set_name(Some(name))
  assert_eq(need(need(contact.name(), "name").given_name(), "given"), "Ada")
  contact.set_email_address(None)
  assert_true(contact.email_address() is None)
}

///|
test "PKPaymentSummaryItem, PKShippingMethod and recurring items" {
  let item = @PassKit.PKPaymentSummaryItem::summary_item_with_label_amount_type(
    ns("Tea"),
    dec("4.50"),
    @PassKit.PKPaymentSummaryItemTypePending,
  )
  assert_eq(item.label(), "Tea")
  assert_eq(item.amount().double_value(), 4.5)
  assert_eq(item.type_(), @PassKit.PKPaymentSummaryItemTypePending)
  item.set_type(@PassKit.PKPaymentSummaryItemTypeFinal)
  item.set_amount(dec("5.25"))
  assert_eq(item.type_(), @PassKit.PKPaymentSummaryItemTypeFinal)
  assert_eq(item.amount().double_value(), 5.25)

  let ship = @PassKit.PKShippingMethod::summary_item_with_label(
    ns("Express"),
    amount=dec("9.99"),
  )
  ship.set_identifier(Some(ns("express")))
  ship.set_detail(Some(ns("Next day")))
  assert_eq(need(ship.identifier(), "identifier"), "express")
  assert_eq(need(ship.detail(), "detail"), "Next day")
  assert_eq(ship.as_pkpaymentsummaryitem().label(), "Express")

  let sub = @PassKit.PKRecurringPaymentSummaryItem::summary_item_with_label(
    ns("Monthly"),
    amount=dec("3"),
  )
  sub.set_interval_count(2L)
  assert_eq(sub.interval_count(), 2L)
  let start = @Foundation.NSDate::date_with_time_interval_since1970(1.7e9)
  sub.set_start_date(Some(start))
  assert_eq(
    need(sub.start_date(), "startDate").time_interval_since1970(),
    1.7e9,
  )
}

///|
test "PKPaymentRequest configuration round-trip" {
  let req = @PassKit.PKPaymentRequest::new()
  req.set_merchant_identifier(ns("merchant.com.example"))
  req.set_country_code(ns("US"))
  req.set_currency_code(ns("USD"))
  let visa = need(@PassKit.pk_payment_network_visa(), "PKPaymentNetworkVisa")
  let amex = need(@PassKit.pk_payment_network_amex(), "PKPaymentNetworkAmex")
  req.set_supported_networks(
    @Foundation.NSArrayOf::from_array([ns(visa), ns(amex)]),
  )
  req.set_merchant_capabilities(
    @PassKit.PKMerchantCapability::capability3_ds() |
    @PassKit.PKMerchantCapability::debit(),
  )
  req.set_shipping_type(@PassKit.PKShippingTypeStorePickup)
  req.set_supports_coupon_code(true)
  req.set_coupon_code(Some(ns("SAVE10")))
  req.set_merchant_category_code(5812)
  let total = @PassKit.PKPaymentSummaryItem::summary_item_with_label(
    ns("Example Inc."),
    amount=dec("12.00"),
  )
  req.set_payment_summary_items(@Foundation.NSArrayOf::from_array([total]))

  assert_eq(req.merchant_identifier(), "merchant.com.example")
  assert_eq(req.country_code(), "US")
  assert_eq(req.currency_code(), "USD")
  assert_eq(req.supported_networks().len(), 2)
  assert_eq(req.merchant_capabilities().bits(), 9L)
  assert_eq(req.shipping_type(), @PassKit.PKShippingTypeStorePickup)
  assert_true(req.supports_coupon_code())
  assert_eq(need(req.coupon_code(), "couponCode"), "SAVE10")
  assert_eq(req.merchant_category_code(), 5812)
  assert_eq(req.payment_summary_items().len(), 1)
  assert_eq(visa, "Visa")
  // The platform knows at least the major networks.
  assert_true(@PassKit.PKPaymentRequest::available_networks().len() > 0)
}

///|
test "PKPaymentRequest error factories use PKPaymentErrorDomain" {
  let domain = need(@PassKit.pk_payment_error_domain(), "PKPaymentErrorDomain")
  let err = @PassKit.PKPaymentRequest::payment_contact_invalid_error_with_contact_field(
    need(@PassKit.pk_contact_field_email_address(), "email field"),
    localized_description=ns("bad email"),
  )
  assert_eq(err.domain_str(), domain)
  assert_eq(err.localized_description_str(), "bad email")
  let coupon = @PassKit.PKPaymentRequest::payment_coupon_code_expired_error_with_localized_description(
    None,
  )
  assert_eq(coupon.domain_str(), domain)
  assert_true(coupon.code() != err.code())
}

///|
test "PKPass rejects data that is not a signed pass" {
  try
    ignore(
      @PassKit.PKPass::alloc().init_with_data(
        @Foundation.NSData::from_bytes(b"not a pkpass archive"),
      ),
    )
  catch {
    @Objc2Runtime.Failed(_) as e =>
      assert_eq(
        e.domain(),
        need(@PassKit.pk_pass_kit_error_domain(), "PKPassKitErrorDomain"),
      )
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("garbage accepted as PKPass")
  }
  assert_eq(@PassKit.PKPassTypeBarcode, 0UL)
}
