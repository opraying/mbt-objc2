///|
/// Black-box AccessoryAccess. No objc2 `src/tests`. Offline surface:
/// `AAUSBAccessoryManager.sharedManager` singleton, `AAUSBAccessoryMatchingCriteria`
/// construction from IOKit matching dictionaries, `AAErrorDomain`, and the
/// `AAErrorCode` / interface-matching enum values from the SDK headers.
/// Registering a listener presents UI (needs a Dock app) and is not exercised.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "AAUSBAccessoryManager sharedManager is a singleton" {
  let a = @AccessoryAccess.AAUSBAccessoryManager::shared_manager()
  let b = @AccessoryAccess.AAUSBAccessoryManager::shared_manager()
  assert_true(a.as_object() == b.as_object())
  let cls = need(
    @AccessoryAccess.AAUSBAccessoryManager::static_class(),
    "AAUSBAccessoryManager class",
  )
  assert_true(a.as_nsobject().is_kind_of_class(cls))
}

///|
test "AAUSBAccessoryMatchingCriteria validates IOKit matching dictionaries" {
  let vid = @Foundation.NSNumber::new_i64(0x05acL)
  let device = @Foundation.NSDictionary::of_pairs([
    (
      @Foundation.NSString::of("IOProviderClass"),
      @Foundation.NSString::of("IOUSBHostDevice").as_nsobject(),
    ),
    (@Foundation.NSString::of("idVendor"), vid.as_nsobject()),
  ])
  let crit = need(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteria::alloc().init_with_device_matching_dictionary(
      device,
    ),
    "initWithDeviceMatchingDictionary:",
  )
  let cls = need(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteria::static_class(),
    "criteria class",
  )
  assert_true(crit.as_nsobject().is_kind_of_class(cls))
  // Without IOProviderClass the initializer rejects the dictionary (nil).
  let no_provider = @Foundation.NSDictionary::of_pairs([
    (@Foundation.NSString::of("idVendor"), vid),
  ])
  assert_true(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteria::alloc().init_with_device_matching_dictionary(
      no_provider,
    )
    is None,
  )
  let iface = @Foundation.NSDictionary::of_pairs([
    (
      @Foundation.NSString::of("IOProviderClass"),
      @Foundation.NSString::of("IOUSBHostInterface").as_nsobject(),
    ),
    (
      @Foundation.NSString::of("bInterfaceClass"),
      @Foundation.NSNumber::new_i64(3L).as_nsobject(),
    ),
  ])
  let any = need(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteria::alloc().init_with_device_matching_dictionary_interface_matching_dictionaries(
      None,
      @Foundation.NSArray::of([iface]),
      interface_matching_option=@AccessoryAccess.AAUSBAccessoryMatchingCriteriaInterfaceMatchingOptionMatchAny,
    ),
    "interface criteria (MatchAny)",
  )
  let all = need(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteria::alloc().init_with_device_matching_dictionary_interface_matching_dictionaries(
      Some(device),
      @Foundation.NSArray::of([iface]),
      interface_matching_option=@AccessoryAccess.AAUSBAccessoryMatchingCriteriaInterfaceMatchingOptionMatchAll,
    ),
    "device + interface criteria (MatchAll)",
  )
  assert_true(any.as_nsobject().is_kind_of_class(cls))
  assert_true(all.as_nsobject().is_kind_of_class(cls))
  assert_true(any.as_object() != all.as_object())
}

///|
test "AAErrorDomain and enum values match AAError.h" {
  assert_eq(
    need(@AccessoryAccess.aa_error_domain(), "AAErrorDomain"),
    "AAErrorDomain",
  )
  assert_eq(@AccessoryAccess.AAErrorCodeInternal, 1L)
  assert_eq(@AccessoryAccess.AAErrorCodeAccessoryListenerAlreadyRegistered, 2L)
  assert_eq(@AccessoryAccess.AAErrorCodeAccessoryNotAccessible, 3L)
  assert_eq(@AccessoryAccess.AAErrorCodeInvalidAccessoryState, 4L)
  assert_eq(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteriaInterfaceMatchingOptionMatchAll,
    0L,
  )
  assert_eq(
    @AccessoryAccess.AAUSBAccessoryMatchingCriteriaInterfaceMatchingOptionMatchAny,
    1L,
  )
  let err = @Foundation.NSError::new(
    @AccessoryAccess.AAErrorCodeAccessoryNotAccessible,
    need(@AccessoryAccess.aa_error_domain(), "domain"),
  )
  assert_eq(err.domain_str(), "AAErrorDomain")
  assert_eq(err.code(), 3L)
}
