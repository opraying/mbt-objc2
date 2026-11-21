///|
/// Black-box Social. No objc2 `src/tests` (lib.rs only). The social
/// services are retired (no accounts, `+requestForServiceType:...` returns
/// nil on current OSes) and `-performRequestWithHandler:` needs the
/// network, so tests cover what still works offline: service-type
/// constants and availability, the `SLRequest` factory contract, and
/// `SLComposeSheetConfigurationItem` (iOS share extensions) round-trips.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "SLRequest class" {
  let desc = need(@Social.SLRequest::description(), "description")
  assert_eq(desc.to_str(), "SLRequest")
}

///|
test "service type constants match SLServiceTypes.h" {
  assert_eq(need(@Social.sl_service_type_twitter(), "twitter").to_str(), "com.apple.social.twitter")
  assert_eq(need(@Social.sl_service_type_facebook(), "facebook").to_str(), "com.apple.social.facebook")
  assert_eq(need(@Social.sl_service_type_sina_weibo(), "weibo").to_str(), "com.apple.social.sinaweibo")
  assert_eq(
    need(@Social.sl_service_type_tencent_weibo(), "tencent").to_str(),
    "com.apple.social.tencentweibo",
  )
  assert_eq(need(@Social.sl_service_type_linked_in(), "linkedin").to_str(), "com.apple.social.linkedin")
  assert_eq(@Social.SLRequestMethodGET, 0L)
  assert_eq(@Social.SLRequestMethodPUT, 3L)
  assert_eq(@Social.SLComposeViewControllerResultDone, 1L)
}

///|
test "SLRequest factory keeps method / URL / parameters when a service exists" {
  let url = need(@Foundation.NSURL::parse("https://api.example.com/1.1/statuses"), "url")
  let key = @Foundation.NSString::of("status")
  let params = @Foundation.NSDictionary::of_pairs([(key, @Foundation.NSString::of("hello"))])
  match
    @Social.SLRequest::request_for_service_type_request_method_url_parameters(
      need(@Social.sl_service_type_twitter(), "twitter"),
      @Social.SLRequestMethodPOST,
      url,
      params,
    ) {
    // Retired service: no request object.
    None => ()
    Some(req) => {
      assert_eq(req.request_method(), @Social.SLRequestMethodPOST)
      assert_eq(need(req.url(), "url").absolute_str(), url.absolute_str())
      let p = need(req.parameters(), "parameters")
      let v : @Foundation.NSString = need(p.get_as(key), "status")
      assert_eq(v.to_str(), "hello")
    }
  }
}

///|
test "SLComposeViewController reports retired services unavailable" {
  if @Social.SLComposeViewController::static_class() is None {
    return
  }
  assert_false(
    @Social.SLComposeViewController::is_available_for_service_type(
      need(@Social.sl_service_type_sina_weibo(), "weibo"),
    ),
  )
}

///|
test "SLComposeSheetConfigurationItem title / value / pending round-trip (iOS)" {
  if @Social.SLComposeSheetConfigurationItem::static_class() is None {
    return
  }
  let item = need(@Social.SLComposeSheetConfigurationItem::new(), "item")
  item.set_title(@Foundation.NSString::of("Album"))
  assert_eq(need(item.title(), "title").to_str(), "Album")
  item.set_value(@Foundation.NSString::of("Holidays"))
  assert_eq(need(item.value(), "value").to_str(), "Holidays")
  item.set_value_pending(true)
  assert_true(item.value_pending())
  item.set_value_pending(false)
  assert_false(item.value_pending())
  assert_true(item.tap_handler() is None)
}