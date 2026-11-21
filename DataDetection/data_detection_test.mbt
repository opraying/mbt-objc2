///|
/// Black-box DataDetection. No objc2 `src/tests` (lib.rs only). `DDMatch`
/// has no public initializer (`-init` is `NS_UNAVAILABLE`); the public
/// Objective-C path that vends populated matches is pasteboard pattern
/// detection: `-[NSPasteboard detectValuesForPatterns:completionHandler:]`
/// (macOS 15.4+) and `-[UIPasteboard detectValuesForPatterns:...]` (iOS 15+)
/// return `NSArray<DDMatch*>` per `*DetectionPatternLink` / `PhoneNumber` /
/// `EmailAddress` / `MoneyAmount`. A private, uniquely named pasteboard is
/// used so the general pasteboard (and its paste prompt) is never touched.
/// Plus the class tree and the generated upcasts. No `/* skip */`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
let sample : String = "Docs at https://example.com/moonbit today. Call +1 (408) 555-0123 or mail ada@example.org. Costs $42.50."

///|
/// Detects `patterns` over `sample` on a private pasteboard and returns
/// pattern -> NSArray<DDMatch*>. macOS: NSPasteboard; iOS: UIPasteboard.
fn detect(patterns : Array[@Foundation.NSString]) -> @Foundation.NSDictionary {
  let set = @Foundation.NSSetOf::from_array(patterns)
  let mut out : @Foundation.NSDictionary? = None
  @Objc2Runtime.run_async(() => {
    let box = @Objc2Runtime.AsyncBox::new()
    match @AppKit.NSPasteboard::static_class() {
      Some(_) => {
        let pb = need(
          @AppKit.NSPasteboard::pasteboard_with_unique_name(),
          "NSPasteboard unique",
        )
        ignore(pb.clear_contents())
        assert_true(
          pb.set_string_for_type(
            @Foundation.NSString::of(sample),
            need(@AppKit.ns_pasteboard_type_string(), "NSPasteboardTypeString"),
          ),
        ) catch {
          _ => abort("set_string_for_type")
        }
        pb.detect_values_for_patterns_completion_handler_raw(set, box.block_id_error())
      }
      None => {
        let pb = need(
          @UIKit.UIPasteboard::pasteboard_with_unique_name(),
          "UIPasteboard unique",
        )
        pb.set_string(Some(@Foundation.NSString::of(sample)))
        pb.detect_values_for_patterns_completion_handler_raw(set, box.block_id_error())
      }
    }
    let result = need(
      @Objc2Runtime.with_timeout_ms(15000, () => box.wait_runloop_id_error()),
      "detectValuesForPatterns timed out",
    )
    match result {
      Some(o) => out = Some(@Foundation.NSDictionary::from_object(o))
      None => abort("detectValuesForPatterns: nil without error")
    }
  })
  need(out, "detect result")
}

///|
/// Pasteboard detection exists on macOS (NSPasteboard) and iOS
/// (UIPasteboard). tvOS registers UIPasteboard but vends no pasteboards
/// (API_UNAVAILABLE(tvos)); watchOS registers it without pasteboards
/// either. tvOS / watchOS skip.
fn has_pasteboard() -> Bool {
  if @Objc2Runtime.target_os() is (TvOS | WatchOS) {
    println("skip: no pasteboard detection on this platform")
    return false
  }
  if @AppKit.NSPasteboard::static_class() is Some(_) {
    return true
  }
  guard @UIKit.UIPasteboard::static_class() is Some(_) else { return false }
  match @UIKit.UIDevice::current_device() {
    Some(d) => d.user_interface_idiom() != @UIKit.UIUserInterfaceIdiomTV
    None => false
  }
}

///|
fn pattern(mac : @Foundation.NSString?, ios : @Foundation.NSString?) -> @Foundation.NSString {
  match @AppKit.NSPasteboard::static_class() {
    Some(_) => need(mac, "NSPasteboardDetectionPattern")
    None => need(ios, "UIPasteboardDetectionPattern")
  }
}

///|
fn matches(dict : @Foundation.NSDictionary, key : @Foundation.NSString) -> Array[@Objc2Runtime.Object] {
  let arr = @Foundation.NSArray::from_object(
    need(dict.get(key.as_nsobject()), "no value for \{key.to_str()}").as_object(),
  )
  let out = []
  for i in 0L..<arr.len() {
    out.push(need(arr.get(i), "match").as_object())
  }
  out
}

///|
test "pasteboard detection vends DDMatchLink, DDMatchPhoneNumber, DDMatchEmailAddress" {
  guard has_pasteboard() else { return }
  let link_p = pattern(
    @AppKit.ns_pasteboard_detection_pattern_link(),
    @UIKit.ui_pasteboard_detection_pattern_link(),
  )
  let phone_p = pattern(
    @AppKit.ns_pasteboard_detection_pattern_phone_number(),
    @UIKit.ui_pasteboard_detection_pattern_phone_number(),
  )
  let email_p = pattern(
    @AppKit.ns_pasteboard_detection_pattern_email_address(),
    @UIKit.ui_pasteboard_detection_pattern_email_address(),
  )
  let dict = detect([link_p, phone_p, email_p])

  let links = matches(dict, link_p)
  assert_true(links.length() >= 1)
  let link = @DataDetection.DDMatchLink::from_object(links[0])
  assert_true(
    @Objc2Runtime.object_is_kind_of(
      links[0],
      need(@DataDetection.DDMatchLink::static_class(), "DDMatchLink"),
    ),
  )
  let url = need(link.url(), "DDMatchLink.URL")
  assert_eq(need(url.absolute_string(), "absoluteString").to_str(), "https://example.com/moonbit")
  assert_eq(
    need(link.as_ddmatch().matched_string(), "matchedString").to_str(),
    "https://example.com/moonbit",
  )

  let phones = matches(dict, phone_p)
  assert_true(phones.length() >= 1)
  let phone = @DataDetection.DDMatchPhoneNumber::from_object(phones[0])
  let number = need(phone.phone_number(), "phoneNumber").to_str()
  assert_true(number.contains("408"))
  assert_true(number.contains("555"))
  assert_true(
    need(phone.as_ddmatch().matched_string(), "matchedString").to_str().contains("555-0123"),
  )

  let emails = matches(dict, email_p)
  assert_true(emails.length() >= 1)
  let email = @DataDetection.DDMatchEmailAddress::from_object(emails[0])
  assert_eq(need(email.email_address(), "emailAddress").to_str(), "ada@example.org")
}

///|
test "pasteboard detection vends DDMatchMoneyAmount" {
  guard has_pasteboard() else { return }
  let money_p = pattern(
    @AppKit.ns_pasteboard_detection_pattern_money_amount(),
    @UIKit.ui_pasteboard_detection_pattern_money_amount(),
  )
  let dict = detect([money_p])
  let amounts = matches(dict, money_p)
  assert_true(amounts.length() >= 1)
  let money = @DataDetection.DDMatchMoneyAmount::from_object(amounts[0])
  assert_eq(money.amount(), 42.5)
  assert_eq(need(money.currency(), "currency").to_str(), "USD")
}

///|
test "DDMatch subclasses are registered under DDMatch" {
  let root = need(@DataDetection.DDMatch::static_class(), "DDMatch")
  let subclasses : Array[(String, @Objc2Runtime.Class?)] = [
    ("DDMatchLink", @DataDetection.DDMatchLink::static_class()),
    ("DDMatchPhoneNumber", @DataDetection.DDMatchPhoneNumber::static_class()),
    ("DDMatchEmailAddress", @DataDetection.DDMatchEmailAddress::static_class()),
    ("DDMatchPostalAddress", @DataDetection.DDMatchPostalAddress::static_class()),
    ("DDMatchCalendarEvent", @DataDetection.DDMatchCalendarEvent::static_class()),
    (
      "DDMatchShipmentTrackingNumber",
      @DataDetection.DDMatchShipmentTrackingNumber::static_class(),
    ),
    ("DDMatchFlightNumber", @DataDetection.DDMatchFlightNumber::static_class()),
    ("DDMatchMoneyAmount", @DataDetection.DDMatchMoneyAmount::static_class()),
  ]
  for entry in subclasses {
    let (name, cls) = entry
    let cls = need(cls, name)
    assert_true(
      @Objc2Runtime.msg_send_bool_cls_class(
        cls,
        @Objc2Runtime.sel_register(b"isSubclassOfClass:"),
        root,
      ),
    )
  }
  assert_true(@DataDetection.DDMatchMoneyAmount::is_subclass_of_class(root))
  assert_false(
    @DataDetection.DDMatch::is_subclass_of_class(
      need(@DataDetection.DDMatchLink::static_class(), "DDMatchLink"),
    ),
  )
}