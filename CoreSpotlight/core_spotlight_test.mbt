///|
/// Black-box CoreSpotlight. Spec: `tests/attribute_set.rs` (`CSLocalizedString`
/// copying/mutableCopying) plus `CSSearchableItemAttributeSet`,
/// `CSCustomAttributeKey`, `CSPerson`, `CSSearchableItem`, and async
/// `CSSearchableIndex` methods.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CSLocalizedString initWithLocalizedStrings, copy, and mutableCopy (attribute_set.rs)" {
  let en = @Foundation.NSString::of("en")
  let foo = @Foundation.NSString::of("foo")
  let dict = @Foundation.NSDictionary::of_pairs([(en, foo)])
  let raw = need(@CoreSpotlight.CSLocalizedString::alloc(), "CSLocalizedString::alloc")
  let obj = need(
    raw.init_with_localized_strings(dict),
    "init_with_localized_strings",
  )
  assert_eq(obj.as_nsstring().to_str(), "foo")
  let loc = need(obj.localized_string(), "localized_string")
  assert_eq(loc.to_str(), "foo")

  let copied = need(obj.as_nsstring().as_nsobject().copy(), "copy")
  let cs_cls = need(
    @CoreSpotlight.CSLocalizedString::static_class(),
    "CSLocalizedString::static_class",
  )
  assert_true(copied.is_kind_of_class(cs_cls))
  let copied_str : @Foundation.NSString = need(
    @Objc2Runtime.cast(copied),
    "cast copied to NSString",
  )
  assert_eq(copied_str.to_str(), "foo")

  let mcopy_obj = need(
    obj.as_nsstring().as_nsobject().mutable_copy(),
    "mutable_copy",
  )
  let mstr : @Foundation.NSMutableString = need(
    @Objc2Runtime.cast(mcopy_obj),
    "cast mutable_copy to NSMutableString",
  )
  mstr.append_string(@Foundation.NSString::of("bar"))
  assert_eq(mstr.as_nsstring().to_str(), "foobar")
}

///|
test "CSSearchableItemAttributeSet, CSCustomAttributeKey, CSPerson, and CSSearchableItem round-trip" {
  let ut = need(
    @UniformTypeIdentifiers.UTType::type_with_identifier(
      @Foundation.NSString::of("public.plain-text"),
    ),
    "UTType plain-text",
  )
  let attr_alloc = need(
    @CoreSpotlight.CSSearchableItemAttributeSet::alloc(),
    "CSSearchableItemAttributeSet::alloc",
  )
  let attrs = need(
    attr_alloc.init_with_content_type(ut),
    "init_with_content_type",
  )
  attrs.set_title(Some(@Foundation.NSString::of("MoonBit CoreSpotlight Document")))
  attrs.set_content_description(
    Some(@Foundation.NSString::of("Full-text searchable description")),
  )
  attrs.set_display_name(Some(@Foundation.NSString::of("spotlight.txt")))
  let kw1 = @Foundation.NSString::of("moonbit")
  let kw2 = @Foundation.NSString::of("objc2")
  attrs.set_keywords(Some(@Foundation.NSArrayOf::from_array([kw1, kw2])))

  assert_eq(need(attrs.title(), "title").to_str(), "MoonBit CoreSpotlight Document")
  assert_eq(
    need(attrs.content_description(), "content_description").to_str(),
    "Full-text searchable description",
  )
  assert_eq(need(attrs.display_name(), "display_name").to_str(), "spotlight.txt")
  assert_eq(need(attrs.keywords(), "keywords").count(), 2UL)

  // Custom attribute key round-trip
  let key_alloc = need(
    @CoreSpotlight.CSCustomAttributeKey::alloc(),
    "CSCustomAttributeKey::alloc",
  )
  let custom_key = need(
    key_alloc.init_with_key_name_searchable_searchable_by_default_unique_multi_valued(
      @Foundation.NSString::of("com_objc2_custom_tag"),
      true,
      false,
      true,
      false,
    ),
    "init custom key",
  )
  assert_eq(need(custom_key.key_name(), "key_name").to_str(), "com_objc2_custom_tag")
  assert_true(custom_key.is_searchable())
  assert_false(custom_key.is_searchable_by_default())
  assert_true(custom_key.is_unique())
  assert_false(custom_key.is_multi_valued())

  let custom_val = @Foundation.NSString::of("custom-value-42")
  attrs.set_value_for_custom_key(Some(custom_val.as_nsobject()), custom_key)
  let got_custom = need(
    attrs.value_for_custom_key(custom_key),
    "value_for_custom_key",
  )
  let got_custom_str : @Foundation.NSString = need(
    @Objc2Runtime.cast(got_custom),
    "cast custom value to NSString",
  )
  assert_eq(got_custom_str.to_str(), "custom-value-42")

  // CSPerson round-trip
  let person_alloc = need(@CoreSpotlight.CSPerson::alloc(), "CSPerson::alloc")
  let handle = @Foundation.NSString::of("ada@example.com")
  let person = need(
    person_alloc.init_with_display_name_handles_handle_identifier(
      Some(@Foundation.NSString::of("Ada Lovelace")),
      @Foundation.NSArrayOf::from_array([handle]),
      @Foundation.NSString::of("emailAddresses"),
    ),
    "init CSPerson",
  )
  assert_eq(need(person.display_name(), "person.display_name").to_str(), "Ada Lovelace")
  assert_eq(need(person.handles(), "person.handles").count(), 1UL)
  assert_eq(
    need(person.handle_identifier(), "person.handle_identifier").to_str(),
    "emailAddresses",
  )

  // CSSearchableItem with domain & attributeSet
  let item_alloc = need(
    @CoreSpotlight.CSSearchableItem::alloc(),
    "CSSearchableItem::alloc",
  )
  let item = need(
    item_alloc.init_with_unique_identifier_domain_identifier_attribute_set(
      Some(@Foundation.NSString::of("objc2-item-1")),
      Some(@Foundation.NSString::of("org.moonbit.objc2")),
      attrs,
    ),
    "init CSSearchableItem",
  )
  assert_eq(need(item.unique_identifier(), "unique_identifier").to_str(), "objc2-item-1")
  assert_eq(
    need(item.domain_identifier(), "domain_identifier").to_str(),
    "org.moonbit.objc2",
  )
  let item_attrs = need(item.attribute_set(), "item.attribute_set")
  assert_eq(
    need(item_attrs.title(), "item_attrs.title").to_str(),
    "MoonBit CoreSpotlight Document",
  )
  ignore(@CoreSpotlight.CSSearchableIndex::is_indexing_available())
}

///|
test "CSSearchableIndex fetch_last_client_state_async" {
  @Objc2Runtime.run_async(() => {
    let idx_alloc = need(
      @CoreSpotlight.CSSearchableIndex::alloc(),
      "CSSearchableIndex::alloc",
    )
    let idx = need(
      idx_alloc.init_with_name(@Foundation.NSString::of("objc2-test-index")),
      "init_with_name",
    )
    try idx.fetch_last_client_state_async() catch {
      @Objc2Runtime.Failed(raw_err) => {
        let err = @Foundation.NSError::from_runtime(raw_err)
        assert_true(err.domain_str().length() > 0)
      }
      e => fail("unexpected \{e}")
    } noraise {
      Some(state) => assert_true(state.length() >= 0UL)
      None => ()
    }
  })
}