///|
/// Black-box CoreTelephony. No objc2 `src/tests` (lib.rs only). Offline
/// round-trips that need no SIM / carrier: `CTCellularPlanProvisioningRequest`
/// and `CTCellularPlanProperties` / `CTCellularPlanLifecycleProperties`
/// setters + NSSecureCoding archive round-trip, `CTTelephonyNetworkInfo` /
/// `CTCellularData` / `CTCellularPlanProvisioning` on a device without
/// cellular (Simulator), radio-access-technology string constants. Classes a
/// platform lacks return early; macOS registers the plan classes but its
/// stubs reject keyed archives, so the archive step is iOS-only. No `/* skip */`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn archive_round_trip(
  obj : @Foundation.NSObject,
  cls : @Objc2Runtime.Class,
) -> @Objc2Runtime.Object raise @Objc2Runtime.CocoaError {
  let data = match
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      obj, true,
    ) {
    Some(d) => d
    None => abort("archive")
  }
  match @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(cls, data) {
    Some(o) => o.as_object()
    None => abort("unarchive: nil")
  }
}

///|
/// `NSAppleScript` is a macOS-only Foundation class.
fn on_macos() -> Bool {
  @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSAppleScript")) is Some(_)
}

///|
test "CTTelephonyNetworkInfo class" {
  // tvOS / watchOS have no CoreTelephony.
  guard @CoreTelephony.CTCarrier::static_class() is Some(_) else { return }
  let cls = @Objc2Runtime.class_get(b"CTTelephonyNetworkInfo")
  match @Objc2Runtime.adopt_class(cls) {
    None => abort("CTTelephonyNetworkInfo")
    Some(_) => ()
  }
}

///|
test "radio access technology constants" {
  guard @CoreTelephony.CTCellularPlanProvisioningRequest::static_class() is Some(_) else {
    return
  }
  let s = fn(o : @Foundation.NSString?, what : String) { need(o, what).to_str() }
  assert_eq(s(@CoreTelephony.ct_radio_access_technology_lte(), "LTE"), "CTRadioAccessTechnologyLTE")
  assert_eq(s(@CoreTelephony.ct_radio_access_technology_nr(), "NR"), "CTRadioAccessTechnologyNR")
  assert_eq(s(@CoreTelephony.ct_radio_access_technology_edge(), "Edge"), "CTRadioAccessTechnologyEdge")
  assert_eq(s(@CoreTelephony.ct_call_state_dialing(), "dialing"), "CTCallStateDialing")
  assert_eq(@CoreTelephony.kCTCellularDataRestrictedStateUnknown, 0UL)
  assert_eq(@CoreTelephony.kCTCellularDataNotRestricted, 2UL)
}

///|
test "CTCellularPlanProvisioningRequest fields and secure-coding round-trip" {
  guard @CoreTelephony.CTCellularPlanProvisioningRequest::static_class() is Some(cls) else {
    return
  }
  let req = need(@CoreTelephony.CTCellularPlanProvisioningRequest::new(), "request")
  assert_true(@CoreTelephony.CTCellularPlanProvisioningRequest::supports_secure_coding())
  req.set_address(@Foundation.NSString::of("smdp.example.com"))
  req.set_matching_id(Some(@Foundation.NSString::of("MATCH-1234")))
  req.set_oid(Some(@Foundation.NSString::of("1.2.3.4")))
  req.set_confirmation_code(Some(@Foundation.NSString::of("0000")))
  req.set_iccid(Some(@Foundation.NSString::of("8901000000000000001")))
  req.set_eid(Some(@Foundation.NSString::of("89049032000000000000000000000001")))
  assert_eq(need(req.address(), "address").to_str(), "smdp.example.com")
  assert_eq(need(req.matching_id(), "matchingID").to_str(), "MATCH-1234")
  assert_eq(need(req.oid(), "OID").to_str(), "1.2.3.4")
  assert_eq(need(req.confirmation_code(), "confirmationCode").to_str(), "0000")
  assert_eq(need(req.iccid(), "ICCID").to_str(), "8901000000000000001")

  // macOS registers the class (API_UNAVAILABLE there) but its -initWithCoder:
  // rejects the archive (NSCocoaErrorDomain 4865); archive on iOS only.
  guard !on_macos() else { return }
  let back = @CoreTelephony.CTCellularPlanProvisioningRequest::from_object(
    archive_round_trip(req.as_nsobject(), cls),
  )
  // isEqual: compares by value.
  assert_true(back == req)
  assert_eq(need(back.address(), "address").to_str(), "smdp.example.com")
  assert_eq(need(back.matching_id(), "matchingID").to_str(), "MATCH-1234")
  assert_eq(need(back.eid(), "EID").to_str(), "89049032000000000000000000000001")
  req.set_matching_id(None)
  assert_true(req.matching_id() is None)
}

///|
test "CTCellularPlanProperties and lifecycle round-trip" {
  guard @CoreTelephony.CTCellularPlanProperties::static_class() is Some(cls) else {
    return
  }
  let props = need(@CoreTelephony.CTCellularPlanProperties::new(), "properties")
  props.set_associated_iccid(Some(@Foundation.NSString::of("8901000000000000002")))
  props.set_sim_capability(@CoreTelephony.CTCellularPlanCapabilityDataOnly)
  props.set_supported_region_codes(
    @Foundation.NSArrayOf::from_array([
      @Foundation.NSString::of("US"),
      @Foundation.NSString::of("JP"),
    ]),
  )
  let life = need(@CoreTelephony.CTCellularPlanLifecycleProperties::new(), "lifecycle")
  let comps = need(@Foundation.NSDateComponents::new(), "NSDateComponents")
  comps.set_year(2030L)
  comps.set_month(6L)
  comps.set_day(15L)
  life.set_expiration_date(comps)
  props.set_lifecycle_properties(Some(life))

  assert_eq(need(props.associated_iccid(), "ICCID").to_str(), "8901000000000000002")
  assert_eq(props.sim_capability(), @CoreTelephony.CTCellularPlanCapabilityDataOnly)
  let regions = need(props.supported_region_codes(), "regions")
  assert_eq(regions.len(), 2)
  let exp = need(need(props.lifecycle_properties(), "lifecycle").expiration_date(), "expiration")
  assert_eq((exp.year(), exp.month(), exp.day()), (2030L, 6L, 15L))

  guard !on_macos() else { return }
  let back = @CoreTelephony.CTCellularPlanProperties::from_object(
    archive_round_trip(props.as_nsobject(), cls),
  )
  assert_eq(need(back.associated_iccid(), "ICCID").to_str(), "8901000000000000002")
  assert_eq(back.sim_capability(), @CoreTelephony.CTCellularPlanCapabilityDataOnly)
  assert_eq(need(back.supported_region_codes(), "regions").len(), 2)
}

///|
test "telephony state on a device without cellular" {
  guard @CoreTelephony.CTCellularPlanProvisioning::static_class() is Some(_) else {
    return
  }
  let info = need(@CoreTelephony.CTTelephonyNetworkInfo::new(), "CTTelephonyNetworkInfo")
  // No SIM: no data service, no current radio technology.
  assert_true(info.data_service_identifier() is None)
  match info.service_current_radio_access_technology() {
    None => ()
    Some(d) => assert_eq(d.len(), 0)
  }
  let prov = need(@CoreTelephony.CTCellularPlanProvisioning::new(), "provisioning")
  assert_false(prov.supports_embedded_sim())
  let data = need(@CoreTelephony.CTCellularData::new(), "CTCellularData")
  let st = data.restricted_state()
  assert_true(
    st == @CoreTelephony.kCTCellularDataRestrictedStateUnknown ||
    st == @CoreTelephony.kCTCellularDataRestricted ||
    st == @CoreTelephony.kCTCellularDataNotRestricted,
  )
}