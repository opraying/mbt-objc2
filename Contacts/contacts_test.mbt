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
  let contact = @Contacts.CNMutableContact::new()
  contact.set_name_prefix("Dr.")
  contact.set_given_name("Ada")
  contact.set_middle_name("Augusta")
  contact.set_family_name("Lovelace")
  contact.set_organization_name("Analytical Engine Lab")
  contact.set_department_name("Mathematics")
  contact.set_job_title("Chief Programmer")

  let phone = need(
    @Contacts.CNPhoneNumber::phone_number_with_string_value(
      @Foundation.NSString::of("+44 20 7946 0999"),
    ),
    "CNPhoneNumber",
  )
  assert_eq(
    phone.string_value(),
    "+44 20 7946 0999",
  )
  let labeled_phone = @Contacts.CNLabeledValue::labeled_value_with_label(
      Some(@Foundation.NSString::of("_$!<Mobile>!$_")),
      value=phone.as_nsobject(),
    )
  contact.set_phone_numbers(@Foundation.NSArray::of([labeled_phone]))

  let email_val = @Foundation.NSString::of("ada@analytical.org")
  let labeled_email = @Contacts.CNLabeledValue::labeled_value_with_label(
      Some(@Foundation.NSString::of("_$!<Work>!$_")),
      value=email_val.as_nsobject(),
    )
  let relabeled_email = labeled_email.labeled_value_by_setting_label(
      Some(@Foundation.NSString::of("_$!<Home>!$_")),
    )
  assert_eq(
    need(relabeled_email.label(), "relabeled.label"),
    "_$!<Home>!$_",
  )
  contact.set_email_addresses(@Foundation.NSArray::of([labeled_email]))

  let addr = @Contacts.CNMutablePostalAddress::new()
  addr.set_street("10 St James's Square")
  addr.set_city("London")
  addr.set_postal_code("SW1Y 4LE")
  addr.set_country("United Kingdom")
  addr.set_iso_country_code("GB")

  assert_eq(addr.street(), "10 St James's Square")
  assert_eq(addr.city(), "London")
  assert_eq(addr.postal_code(), "SW1Y 4LE")
  assert_eq(addr.iso_country_code(), "GB")

  let formatted_addr = @Contacts.CNPostalAddressFormatter::string_from_postal_address_style(
      addr.as_cnpostaladdress(),
      0L,
    )
  assert_true(formatted_addr.contains("London"))

  let labeled_addr = @Contacts.CNLabeledValue::labeled_value_with_label(
      Some(@Foundation.NSString::of("_$!<Work>!$_")),
      value=addr.as_nsobject(),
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
  assert_true(full_name.contains("Ada"))
  assert_true(full_name.contains("Lovelace"))
}

///|
test "CNContactVCardSerialization round-trip (dataWithContacts and contactsWithData)" {
  let c = @Contacts.CNMutableContact::new()
  c.set_given_name("Grace")
  c.set_family_name("Hopper")
  c.set_organization_name("US Navy")

  let vcard_data = @Contacts.CNContactVCardSerialization::data_with_contacts(
    @Foundation.NSArrayOf::from_array([c.as_cncontact()]),
  )
  assert_true(vcard_data.length() > 20UL)

  let parsed = @Contacts.CNContactVCardSerialization::contacts_with_data(vcard_data)
  assert_eq(parsed.count(), 1UL)
  let first_obj = need(parsed.object_at_index(0UL), "parsed[0]")
  let first_contact : @Contacts.CNContact = need(
    @Objc2Runtime.cast(first_obj),
    "cast to CNContact",
  )
  assert_eq(first_contact.given_name(), "Grace")
  assert_eq(first_contact.family_name(), "Hopper")
  assert_eq(
    first_contact.organization_name(),
    "US Navy",
  )
}

///|
test "CNSocialProfile, CNInstantMessageAddress, CNContactRelation, CNMutableGroup, and predicates" {
  let sp_alloc = @Contacts.CNSocialProfile::alloc()
  let sp = sp_alloc.init_with_url_string(
      url_string=@Foundation.NSString::of("https://github.com/moonbitlang"),
      username=@Foundation.NSString::of("moonbitlang"),
      user_identifier=@Foundation.NSString::of("uid-1"),
      service=@Foundation.NSString::of("GitHub"),
    )
  assert_eq(
    sp.url_string(),
    "https://github.com/moonbitlang",
  )
  assert_eq(sp.username(), "moonbitlang")
  assert_eq(sp.user_identifier(), "uid-1")
  assert_eq(sp.service(), "GitHub")

  let im_alloc = @Contacts.CNInstantMessageAddress::alloc()
  let im = im_alloc.init_with_username(
      @Foundation.NSString::of("ada_l"),
      service=@Foundation.NSString::of("Jabber"),
    )
  assert_eq(im.username(), "ada_l")
  assert_eq(im.service(), "Jabber")

  let rel = @Contacts.CNContactRelation::contact_relation_with_name(
      @Foundation.NSString::of("Charles Babbage"),
    )
  assert_eq(rel.name(), "Charles Babbage")

  let grp = @Contacts.CNMutableGroup::new()
  grp.set_name("Compilers Team")
  assert_eq(grp.name(), "Compilers Team")
  assert_true(grp.as_cngroup().identifier().length() > 0)

  let pred = @Contacts.CNContact::predicate_for_contacts_matching_name(
      @Foundation.NSString::of("Ada Lovelace"),
    )
  // CNPredicate throws an ObjC exception on -predicateFormat, a non-null
  // result: calling it would abort, so only the predicate object is checked.
  ignore(pred)

  let status = @Contacts.CNContactStore::authorization_status_for_entity_type(0L)
  assert_true(status.0 >= 0L && status.0 <= 4L)
}