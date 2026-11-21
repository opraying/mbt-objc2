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
  need(@Foundation.NSDecimalNumber::decimal_number_with_string(Some(ns(s))), s)
}

///|
test "PKContact new" {
  let contact = need(@PassKit.PKContact::new(), "PKContact")
  match @PassKit.PKContact::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  contact.set_email_address(Some(ns("ada@example.com")))
  assert_eq(need(contact.email_address(), "email").to_str(), "ada@example.com")
  let name = need(@Foundation.NSPersonNameComponents::new(), "name")
  name.set_given_name(Some(ns("Ada")))
  contact.set_name(Some(name))
  assert_eq(
    need(need(contact.name(), "name").given_name(), "given").to_str(),
    "Ada",
  )
  contact.set_email_address(None)
  assert_true(contact.email_address() is None)
}

///|
test "PKPaymentSummaryItem, PKShippingMethod and recurring items" {
  let item = need(
    @PassKit.PKPaymentSummaryItem::summary_item_with_label_amount_type(
      ns("Tea"),
      dec("4.50"),
      @PassKit.PKPaymentSummaryItemTypePending,
    ),
    "PKPaymentSummaryItem",
  )
  assert_eq(need(item.label(), "label").to_str(), "Tea")
  assert_eq(need(item.amount(), "amount").double_value(), 4.5)
  assert_eq(item.type_(), @PassKit.PKPaymentSummaryItemTypePending)
  item.set_type(@PassKit.PKPaymentSummaryItemTypeFinal)
  item.set_amount(dec("5.25"))
  assert_eq(item.type_(), @PassKit.PKPaymentSummaryItemTypeFinal)
  assert_eq(need(item.amount(), "amount").double_value(), 5.25)

  let ship = need(
    @PassKit.PKShippingMethod::summary_item_with_label_amount(ns("Express"), dec("9.99")),
    "PKShippingMethod",
  )
  ship.set_identifier(Some(ns("express")))
  ship.set_detail(Some(ns("Next day")))
  assert_eq(need(ship.identifier(), "identifier").to_str(), "express")
  assert_eq(need(ship.detail(), "detail").to_str(), "Next day")
  assert_eq(need(ship.as_pkpaymentsummaryitem().label(), "label").to_str(), "Express")

  let sub = need(
    @PassKit.PKRecurringPaymentSummaryItem::summary_item_with_label_amount(ns("Monthly"), dec("3")),
    "PKRecurringPaymentSummaryItem",
  )
  sub.set_interval_count(2L)
  assert_eq(sub.interval_count(), 2L)
  let start = need(@Foundation.NSDate::date_with_time_interval_since1970(1.7e9), "date")
  sub.set_start_date(Some(start))
  assert_eq(need(sub.start_date(), "startDate").time_interval_since1970(), 1.7e9)
}

///|
test "PKPaymentRequest configuration round-trip" {
  let req = need(@PassKit.PKPaymentRequest::new(), "PKPaymentRequest")
  req.set_merchant_identifier(ns("merchant.com.example"))
  req.set_country_code(ns("US"))
  req.set_currency_code(ns("USD"))
  let visa = need(@PassKit.pk_payment_network_visa(), "PKPaymentNetworkVisa")
  let amex = need(@PassKit.pk_payment_network_amex(), "PKPaymentNetworkAmex")
  req.set_supported_networks(@Foundation.NSArrayOf::from_array([visa, amex]))
  req.set_merchant_capabilities(
    @PassKit.PKMerchantCapability::capability3_ds() | @PassKit.PKMerchantCapability::debit(),
  )
  req.set_shipping_type(@PassKit.PKShippingTypeStorePickup)
  req.set_supports_coupon_code(true)
  req.set_coupon_code(Some(ns("SAVE10")))
  req.set_merchant_category_code(5812)
  let total = need(
    @PassKit.PKPaymentSummaryItem::summary_item_with_label_amount(ns("Example Inc."), dec("12.00")),
    "total",
  )
  req.set_payment_summary_items(@Foundation.NSArrayOf::from_array([total]))

  assert_eq(need(req.merchant_identifier(), "merchantIdentifier").to_str(), "merchant.com.example")
  assert_eq(need(req.country_code(), "countryCode").to_str(), "US")
  assert_eq(need(req.currency_code(), "currencyCode").to_str(), "USD")
  assert_eq(need(req.supported_networks(), "networks").len(), 2)
  assert_eq(req.merchant_capabilities().bits(), 9L)
  assert_eq(req.shipping_type(), @PassKit.PKShippingTypeStorePickup)
  assert_true(req.supports_coupon_code())
  assert_eq(need(req.coupon_code(), "couponCode").to_str(), "SAVE10")
  assert_eq(req.merchant_category_code(), 5812)
  assert_eq(need(req.payment_summary_items(), "items").len(), 1)
  assert_eq(visa.to_str(), "Visa")
  // The platform knows at least the major networks.
  assert_true(need(@PassKit.PKPaymentRequest::available_networks(), "availableNetworks").len() > 0)
}

///|
test "PKPaymentRequest error factories use PKPaymentErrorDomain" {
  let domain = need(@PassKit.pk_payment_error_domain(), "PKPaymentErrorDomain")
  let err = need(
    @PassKit.PKPaymentRequest::payment_contact_invalid_error_with_contact_field_localized_description(
      need(@PassKit.pk_contact_field_email_address(), "email field"),
      Some(ns("bad email")),
    ),
    "contact invalid error",
  )
  assert_eq(err.domain_str(), domain.to_str())
  assert_eq(err.localized_description_str(), "bad email")
  let coupon = need(
    @PassKit.PKPaymentRequest::payment_coupon_code_expired_error_with_localized_description(None),
    "coupon error",
  )
  assert_eq(coupon.domain_str(), domain.to_str())
  assert_true(coupon.code() != err.code())
}

///|
test "PKPass rejects data that is not a signed pass" {
  try
    need(@PassKit.PKPass::alloc(), "alloc").init_with_data_error(
      need(@Foundation.NSData::from_bytes(b"not a pkpass archive"), "data"),
    )
  catch {
    @Objc2Runtime.Failed(_) as e =>
      assert_eq(
        e.domain(),
        need(@PassKit.pk_pass_kit_error_domain(), "PKPassKitErrorDomain").to_str(),
      )
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => fail("garbage accepted as PKPass")
    None => ()
  }
  assert_eq(@PassKit.PKPassTypeBarcode, 0UL)
}