///|
/// Black-box Contacts. Offline `CNMutableContact`, `CNLabeledValue`,
/// `CNPhoneNumber`, `CNMutablePostalAddress`, `CNContactFormatter`,
/// `CNPostalAddressFormatter`, `CNSocialProfile`, `CNInstantMessageAddress`,
/// `CNContactRelation`, `CNMutableGroup`, and `CNContactVCardSerialization`
/// round-trip.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CNMutableContact, CNLabeledValue, CNPhoneNumber, CNMutablePostalAddress, and formatters" {
  let contact = need(@Contacts.CNMutableContact::new(), "CNMutableContact")
  contact.set_name_prefix(@Foundation.NSString::of("Dr."))
  contact.set_given_name(@Foundation.NSString::of("Ada"))
  contact.set_middle_name(@Foundation.NSString::of("Augusta"))
  contact.set_family_name(@Foundation.NSString::of("Lovelace"))
  contact.set_organization_name(@Foundation.NSString::of("Analytical Engine Lab"))
  contact.set_department_name(@Foundation.NSString::of("Mathematics"))
  contact.set_job_title(@Foundation.NSString::of("Chief Programmer"))

  let phone = need(
    @Contacts.CNPhoneNumber::phone_number_with_string_value(
      @Foundation.NSString::of("+44 20 7946 0999"),
    ),
    "CNPhoneNumber",
  )
  assert_eq(
    need(phone.string_value(), "phone.string_value").to_str(),
    "+44 20 7946 0999",
  )
  let labeled_phone = need(
    @Contacts.CNLabeledValue::labeled_value_with_label_value(
      Some(@Foundation.NSString::of("_$!<Mobile>!$_")),
      phone.as_nsobject(),
    ),
    "labeled_phone",
  )
  contact.set_phone_numbers(@Foundation.NSArray::of([labeled_phone]))

  let email_val = @Foundation.NSString::of("ada@analytical.org")
  let labeled_email = need(
    @Contacts.CNLabeledValue::labeled_value_with_label_value(
      Some(@Foundation.NSString::of("_$!<Work>!$_")),
      email_val.as_nsobject(),
    ),
    "labeled_email",
  )
  let relabeled_email = need(
    labeled_email.labeled_value_by_setting_label(
      Some(@Foundation.NSString::of("_$!<Home>!$_")),
    ),
    "labeled_value_by_setting_label",
  )
  assert_eq(
    need(relabeled_email.label(), "relabeled.label").to_str(),
    "_$!<Home>!$_",
  )
  contact.set_email_addresses(@Foundation.NSArray::of([labeled_email]))

  let addr = need(
    @Contacts.CNMutablePostalAddress::new(),
    "CNMutablePostalAddress",
  )
  addr.set_street(@Foundation.NSString::of("10 St James's Square"))
  addr.set_city(@Foundation.NSString::of("London"))
  addr.set_postal_code(@Foundation.NSString::of("SW1Y 4LE"))
  addr.set_country(@Foundation.NSString::of("United Kingdom"))
  addr.set_iso_country_code(@Foundation.NSString::of("GB"))

  assert_eq(need(addr.street(), "street").to_str(), "10 St James's Square")
  assert_eq(need(addr.city(), "city").to_str(), "London")
  assert_eq(need(addr.postal_code(), "postal_code").to_str(), "SW1Y 4LE")
  assert_eq(need(addr.iso_country_code(), "iso_country_code").to_str(), "GB")

  let formatted_addr = need(
    @Contacts.CNPostalAddressFormatter::string_from_postal_address_style(
      addr.as_cnpostaladdress(),
      0L,
    ),
    "string_from_postal_address_style",
  )
  assert_true(formatted_addr.to_str().contains("London"))

  let labeled_addr = need(
    @Contacts.CNLabeledValue::labeled_value_with_label_value(
      Some(@Foundation.NSString::of("_$!<Work>!$_")),
      addr.as_nsobject(),
    ),
    "labeled_addr",
  )
  contact.set_postal_addresses(@Foundation.NSArray::of([labeled_addr]))

  // Format full name via CNContactFormatter
  let full_name = need(
    @Contacts.CNContactFormatter::string_from_contact_style(
      contact.as_cncontact(),
      0L,
    ),
    "CNContactFormatter::string_from_contact_style",
  )
  assert_true(full_name.to_str().contains("Ada"))
  assert_true(full_name.to_str().contains("Lovelace"))
}

///|
test "CNContactVCardSerialization round-trip (dataWithContacts and contactsWithData)" {
  let c = need(@Contacts.CNMutableContact::new(), "CNMutableContact")
  c.set_given_name(@Foundation.NSString::of("Grace"))
  c.set_family_name(@Foundation.NSString::of("Hopper"))
  c.set_organization_name(@Foundation.NSString::of("US Navy"))

  let vcard_data = match
    @Contacts.CNContactVCardSerialization::data_with_contacts_error(
      @Foundation.NSArrayOf::from_array([c.as_cncontact()]),
    ) {
    Some(d) => d
    None => abort("data_with_contacts_error returned nil")
  }
  assert_true(vcard_data.length() > 20UL)

  let parsed = match
    @Contacts.CNContactVCardSerialization::contacts_with_data_error(vcard_data) {
    Some(arr) => arr
    None => abort("contacts_with_data_error returned nil")
  }
  assert_eq(parsed.count(), 1UL)
  let first_obj = need(parsed.object_at_index(0UL), "parsed[0]")
  let first_contact : @Contacts.CNContact = need(
    @Objc2Runtime.cast(first_obj),
    "cast to CNContact",
  )
  assert_eq(need(first_contact.given_name(), "given_name").to_str(), "Grace")
  assert_eq(need(first_contact.family_name(), "family_name").to_str(), "Hopper")
  assert_eq(
    need(first_contact.organization_name(), "organization_name").to_str(),
    "US Navy",
  )
}

///|
test "CNSocialProfile, CNInstantMessageAddress, CNContactRelation, CNMutableGroup, and predicates" {
  let sp_alloc = need(
    @Contacts.CNSocialProfile::alloc(),
    "CNSocialProfile::alloc",
  )
  let sp = need(
    sp_alloc.init_with_url_string_username_user_identifier_service(
      Some(@Foundation.NSString::of("https://github.com/moonbitlang")),
      Some(@Foundation.NSString::of("moonbitlang")),
      Some(@Foundation.NSString::of("uid-1")),
      Some(@Foundation.NSString::of("GitHub")),
    ),
    "init CNSocialProfile",
  )
  assert_eq(
    need(sp.url_string(), "sp.url_string").to_str(),
    "https://github.com/moonbitlang",
  )
  assert_eq(need(sp.username(), "sp.username").to_str(), "moonbitlang")
  assert_eq(need(sp.user_identifier(), "sp.user_identifier").to_str(), "uid-1")
  assert_eq(need(sp.service(), "sp.service").to_str(), "GitHub")

  let im_alloc = need(
    @Contacts.CNInstantMessageAddress::alloc(),
    "CNInstantMessageAddress::alloc",
  )
  let im = need(
    im_alloc.init_with_username_service(
      @Foundation.NSString::of("ada_l"),
      @Foundation.NSString::of("Jabber"),
    ),
    "init CNInstantMessageAddress",
  )
  assert_eq(need(im.username(), "im.username").to_str(), "ada_l")
  assert_eq(need(im.service(), "im.service").to_str(), "Jabber")

  let rel = need(
    @Contacts.CNContactRelation::contact_relation_with_name(
      @Foundation.NSString::of("Charles Babbage"),
    ),
    "CNContactRelation",
  )
  assert_eq(need(rel.name(), "rel.name").to_str(), "Charles Babbage")

  let grp = need(@Contacts.CNMutableGroup::new(), "CNMutableGroup")
  grp.set_name(@Foundation.NSString::of("Compilers Team"))
  assert_eq(need(grp.name(), "grp.name").to_str(), "Compilers Team")
  assert_true(need(grp.as_cngroup().identifier(), "grp.identifier").length() > 0UL)

  let pred = need(
    @Contacts.CNContact::predicate_for_contacts_matching_name(
      @Foundation.NSString::of("Ada Lovelace"),
    ),
    "predicate_for_contacts_matching_name",
  )
  // CNPredicate throws an ObjC exception on -predicateFormat; OBJC2_TRY catches it cleanly into None
  assert_true(pred.predicate_format() is None)

  let status = @Contacts.CNContactStore::authorization_status_for_entity_type(0L)
  assert_true(status.0 >= 0L && status.0 <= 4L)
}