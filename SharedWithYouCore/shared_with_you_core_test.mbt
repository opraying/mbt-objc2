///|
/// Black-box SharedWithYouCore. No objc2 `src/tests` (lib.rs only).
/// Offline collaboration model: options, option groups / picker groups,
/// share options, `SWCollaborationMetadata` (properties plus an
/// `NSSecureCoding` archive round-trip), person identities, the shared
/// coordinator, and the exported constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// macOS and iOS ship every class these tests use; tvOS, watchOS and
/// visionOS lack some. There a missing class skips the test.
fn platform_has(names : Array[String]) -> Bool {
  if @Objc2Runtime.target_os() is (MacOS | IOS | MacCatalyst) {
    return true
  }
  for n in names {
    if @Objc2Runtime.Class::lookup_str(n) is None {
      println("skip: \{n} unavailable on this platform")
      return false
    }
  }
  true
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_utf8(s), "NSString")
}

///|
test "SWCollaborationOption title identifier" {
  guard platform_has(["SWCollaborationOption"]) else { return }
  let title = ns(b"Anyone")
  let ident = ns(b"objc2.option")
  let opt = @SharedWithYouCore.SWCollaborationOption::option_with_title(
    title,
    identifier=ident,
  )
  let got_title = opt.title()
  let got_id = opt.identifier()
  assert_eq(got_title, "Anyone")
  assert_eq(got_id, "objc2.option")
  opt.set_selected(true)
  assert_true(opt.is_selected())
}

///|
fn sample_options() -> @SharedWithYouCore.SWCollaborationShareOptions {
  let edit = @SharedWithYouCore.SWCollaborationOption::option_with_title(
    ns(b"Can make changes"),
    identifier=ns(b"perm.edit"),
  )
  let view = @SharedWithYouCore.SWCollaborationOption::option_with_title(
    ns(b"View only"),
    identifier=ns(b"perm.view"),
  )
  edit.set_subtitle(ns(b"Everyone can edit"))
  view.set_required_options_identifiers(
    @Foundation.NSArrayOf::from_array([ns(b"perm.edit")]),
  )
  let picker = @SharedWithYouCore.SWCollaborationOptionsPickerGroup::options_group_with_identifier(
    ns(b"group.perm"),
    options=@Foundation.NSArrayOf::from_array([edit, view]),
  )
  picker.set_title(ns(b"Permissions"))
  picker.set_footer(ns(b"Pick one"))
  @SharedWithYouCore.SWCollaborationShareOptions::share_options_with_options_groups_summary(
    @Foundation.NSArrayOf::from_array([picker]),
    ns(b"Anyone with the link can edit"),
  )
}

///|
test "SWCollaborationOptionsGroup, picker group, and share options" {
  guard platform_has([
    "SWCollaborationOption", "SWCollaborationOptionsPickerGroup", "SWCollaborationShareOptions",
  ]) else {
    return
  }
  let opts = sample_options()
  assert_eq(opts.summary(), "Anyone with the link can edit")
  let groups = opts.options_groups()
  assert_eq(groups.count(), 1UL)
  let group : @SharedWithYouCore.SWCollaborationOptionsGroup = need(
    groups.get_as(0),
    "group 0",
  )
  assert_eq(group.identifier(), "group.perm")
  assert_eq(group.title(), "Permissions")
  assert_eq(group.footer(), "Pick one")
  let options = group.options()
  assert_eq(options.count(), 2UL)
  let edit : @SharedWithYouCore.SWCollaborationOption = need(
    options.get_as(0),
    "option 0",
  )
  assert_eq(edit.subtitle(), "Everyone can edit")
  let view : @SharedWithYouCore.SWCollaborationOption = need(
    options.get_as(1),
    "option 1",
  )
  assert_eq(view.required_options_identifiers().count(), 1UL)
  let picker = @SharedWithYouCore.SWCollaborationOptionsPickerGroup::from_object(
    group.as_object(),
  )
  picker.set_selected_option_identifier(ns(b"perm.view"))
  assert_eq(picker.selected_option_identifier(), "perm.view")
}

///|
test "SWCollaborationMetadata properties and secure-coding round-trip" {
  guard platform_has(["SWCollaborationMetadata", "SWCollaborationOption"]) else {
    return
  }
  let meta = @SharedWithYouCore.SWCollaborationMetadata::alloc().init_with_local_identifier(
    ns(b"doc-42"),
  )
  assert_eq(meta.local_identifier(), "doc-42")
  meta.set_title(Some(ns(b"Trip plan")))
  meta.set_initiator_handle(Some(ns(b"ada@example.com")))
  let name = @Foundation.NSPersonNameComponents::new()
  name.set_given_name(Some(ns(b"Ada")))
  meta.set_initiator_name_components(Some(name))
  meta.set_default_share_options(Some(sample_options()))
  assert_eq(need(meta.title(), "title"), "Trip plan")
  assert_eq(
    need(need(meta.initiator_name_components(), "name").given_name(), "given"),
    "Ada",
  )
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
    meta.as_nsobject(),
    true,
  )
  let back = @SharedWithYouCore.SWCollaborationMetadata::from_object(
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      @SharedWithYouCore.SWCollaborationMetadata::class(),
      from_data=data,
    ).as_object(),
  )
  assert_eq(need(back.title(), "decoded title"), "Trip plan")
  assert_eq(need(back.initiator_handle(), "decoded handle"), "ada@example.com")
  assert_eq(back.local_identifier(), "doc-42")
  let decoded_opts = need(back.default_share_options(), "decoded share options")
  assert_eq(decoded_opts.summary(), "Anyone with the link can edit")
}

///|
test "SWPersonIdentity, SWPerson, coordinator, and constants" {
  guard platform_has([
    "SWPersonIdentity", "SWPerson", "SWCollaborationCoordinator",
  ]) else {
    return
  }
  // A root hash is a 32-byte digest; shorter data is rejected (nil).
  let digest = Bytes::make(32, b'\xAB')
  let hash = @Foundation.NSData::from_bytes(digest)
  let identity = @SharedWithYouCore.SWPersonIdentity::alloc().init_with_root_hash(
    hash,
  )
  assert_eq(identity.root_hash().to_bytes(), digest)
  let person = @SharedWithYouCore.SWPerson::alloc().init_with_handle(
    Some(ns(b"ada@example.com")),
    identity=Some(identity),
    display_name=ns(b"Ada"),
  )
  assert_true(
    person.as_nsobject().is_kind_of_class(@SharedWithYouCore.SWPerson::class()),
  )
  let a = @SharedWithYouCore.SWCollaborationCoordinator::shared_coordinator()
  let b = @SharedWithYouCore.SWCollaborationCoordinator::shared_coordinator()
  assert_true(a.as_object() == b.as_object())
  assert_true(@SharedWithYouCore.shared_with_you_core_version_number() > 0.0)
  assert_eq(
    need(@SharedWithYouCore.ut_collaboration_options_type_identifier(), "UTI"),
    // The runtime value (same from plain Objective-C).
    "UTCollaborationOptionsType",
  )
}
