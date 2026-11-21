///|
/// Black-box ContactsUI. No objc2 `src/tests`. Offline configuration of the
/// pickers and the contact view controller without presenting any UI and
/// without touching the user's contact store (no TCC prompt):
/// macOS `CNContactPicker` displayed keys / delegate, `CNContactViewController`
/// contact round-trip on both platforms, and on ios-sim
/// (`./scripts/objc2-build.sh test --target ios-sim ContactsUI`) the
/// `CNContactPickerViewController` keys + predicates and the iOS-only
/// `CNContactViewController` flags. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn keys() -> @Foundation.NSArrayOf[@Foundation.NSString] {
  @Foundation.NSArrayOf::from_array([
    need(@Contacts.cn_contact_given_name_key(), "CNContactGivenNameKey"),
    need(@Contacts.cn_contact_family_name_key(), "CNContactFamilyNameKey"),
  ])
}

///|
fn sample_contact() -> @Contacts.CNContact {
  let c = need(@Contacts.CNMutableContact::new(), "CNMutableContact")
  c.set_given_name(@Foundation.NSString::of("Ada"))
  c.set_family_name(@Foundation.NSString::of("Lovelace"))
  c.as_cncontact()
}

///|
/// `NSAppleScript` is a macOS-only Foundation class. Several ContactsUI
/// classes resolve on both platforms but are only live on one of them.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
fn key_at(arr : @Foundation.NSArray, i : Int64) -> String {
  @Foundation.NSString::from_object(need(arr.get(i), "key").as_object()).to_str()
}

///|
test "CNContactPicker displayed keys and delegate (macOS)" {
  guard on_macos() else { return }
  let picker = need(@ContactsUI.CNContactPicker::new(), "CNContactPicker")
  picker.set_displayed_keys(keys())
  let back = need(picker.displayed_keys(), "displayedKeys")
  assert_eq(back.len(), 2)
  assert_eq(key_at(back.as_nsarray(), 0L), "givenName")
  assert_eq(key_at(back.as_nsarray(), 1L), "familyName")
  assert_true(picker.delegate() is None)
  let delegate = need(@Foundation.NSObject::new(), "delegate")
  picker.set_delegate(Some(@ContactsUI.CNContactPickerDelegate::from_object(delegate.as_object())))
  assert_true(need(picker.delegate(), "delegate back").as_object() == delegate.as_object())
  picker.set_delegate(None)
  assert_true(picker.delegate() is None)
}

///|
test "CNContactViewController contact round-trip" {
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  assert_true(
    @ContactsUI.CNContactViewController::descriptor_for_required_keys()
    is Some(_),
  )
  let vc = need(
    @ContactsUI.CNContactViewController::new_on_main(mtm),
    "CNContactViewController",
  )
  vc.set_contact(Some(sample_contact()))
  let got = need(vc.contact(), "contact")
  assert_eq(need(got.given_name(), "givenName").to_str(), "Ada")
  assert_eq(need(got.family_name(), "familyName").to_str(), "Lovelace")
}

///|
test "CNContactViewController iOS flags and message" {
  // `+viewControllerForNewContact:` and the flags are iOS-only.
  guard !on_macos() else { return }
  let vc = need(
    @ContactsUI.CNContactViewController::view_controller_for_unknown_contact(
      sample_contact(),
    ),
    "viewControllerForUnknownContact:",
  )
  vc.set_allows_editing(false)
  assert_false(vc.allows_editing())
  vc.set_allows_actions(false)
  assert_false(vc.allows_actions())
  vc.set_allows_actions(true)
  assert_true(vc.allows_actions())
  vc.set_alternate_name(Some(@Foundation.NSString::of("The Enchantress")))
  assert_eq(
    need(vc.alternate_name(), "alternateName").to_str(),
    "The Enchantress",
  )
  vc.set_message(Some(@Foundation.NSString::of("Met at the Analytical Society")))
  assert_eq(
    need(vc.message(), "message").to_str(),
    "Met at the Analytical Society",
  )
  vc.set_displayed_property_keys(Some(keys().as_nsarray()))
  assert_eq(need(vc.displayed_property_keys(), "displayedPropertyKeys").len(), 2L)
}

///|
test "CNContactPickerViewController keys and predicates (iOS)" {
  guard !on_macos() else { return }
  let mtm = need(@Objc2Runtime.MainThreadMarker::obtain(), "main thread")
  let picker = need(
    @ContactsUI.CNContactPickerViewController::new_on_main(mtm),
    "CNContactPickerViewController",
  )
  assert_true(picker.predicate_for_enabling_contact() is None)
  picker.set_displayed_property_keys(Some(keys()))
  let back = need(picker.displayed_property_keys(), "displayedPropertyKeys")
  assert_eq(key_at(back.as_nsarray(), 1L), "familyName")
  let enabling = need(
    @Foundation.NSPredicate::predicate_with_format_argument_array(
      @Foundation.NSString::of("emailAddresses.@count > 0"),
      None,
    ),
    "NSPredicate",
  )
  picker.set_predicate_for_enabling_contact(Some(enabling))
  assert_eq(
    need(
      need(picker.predicate_for_enabling_contact(), "predicate").predicate_format(),
      "predicateFormat",
    ).to_str(),
    "emailAddresses.@count > 0",
  )
  picker.set_predicate_for_selection_of_contact(
    @Foundation.NSPredicate::predicate_with_value(false),
  )
  assert_eq(
    need(
      need(picker.predicate_for_selection_of_contact(), "selection").predicate_format(),
      "predicateFormat",
    ).to_str(),
    "FALSEPREDICATE",
  )
}