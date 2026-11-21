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
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "SWCollaborationOption title identifier" {
  guard platform_has(["SWCollaborationOption"]) else { return }
  let title = ns(b"Anyone")
  let ident = ns(b"objc2.option")
  let opt = need(
    @SharedWithYouCore.SWCollaborationOption::option_with_title_identifier(
      title,
      ident,
    ),
    "SWCollaborationOption",
  )
  let got_title = need(opt.title(), "title")
  let got_id = need(opt.identifier(), "identifier")
  assert_true(got_title.is_equal(title))
  assert_true(got_id.is_equal(ident))
  opt.set_selected(true)
  assert_true(opt.is_selected())
}

///|
fn sample_options() -> @SharedWithYouCore.SWCollaborationShareOptions {
  let edit = need(
    @SharedWithYouCore.SWCollaborationOption::option_with_title_identifier(
      ns(b"Can make changes"),
      ns(b"perm.edit"),
    ),
    "edit option",
  )
  let view = need(
    @SharedWithYouCore.SWCollaborationOption::option_with_title_identifier(
      ns(b"View only"),
      ns(b"perm.view"),
    ),
    "view option",
  )
  edit.set_subtitle(ns(b"Everyone can edit"))
  view.set_required_options_identifiers(@Foundation.NSArrayOf::from_array([ns(b"perm.edit")]))
  let picker = need(
    @SharedWithYouCore.SWCollaborationOptionsPickerGroup::options_group_with_identifier_options(
      ns(b"group.perm"),
      @Foundation.NSArrayOf::from_array([edit, view]),
    ),
    "picker group",
  )
  picker.set_title(ns(b"Permissions"))
  picker.set_footer(ns(b"Pick one"))
  need(
    @SharedWithYouCore.SWCollaborationShareOptions::share_options_with_options_groups_summary(
      @Foundation.NSArrayOf::from_array([picker]),
      ns(b"Anyone with the link can edit"),
    ),
    "share options",
  )
}

///|
test "SWCollaborationOptionsGroup, picker group, and share options" {
  guard platform_has(["SWCollaborationOption","SWCollaborationOptionsPickerGroup","SWCollaborationShareOptions"]) else { return }
  let opts = sample_options()
  assert_eq(need(opts.summary(), "summary").to_str(), "Anyone with the link can edit")
  let groups = need(opts.options_groups(), "optionsGroups")
  assert_eq(groups.count(), 1UL)
  let group : @SharedWithYouCore.SWCollaborationOptionsGroup = need(groups.get_as(0), "group 0")
  assert_eq(need(group.identifier(), "identifier").to_str(), "group.perm")
  assert_eq(need(group.title(), "title").to_str(), "Permissions")
  assert_eq(need(group.footer(), "footer").to_str(), "Pick one")
  let options = need(group.options(), "options")
  assert_eq(options.count(), 2UL)
  let edit : @SharedWithYouCore.SWCollaborationOption = need(options.get_as(0), "option 0")
  assert_eq(need(edit.subtitle(), "subtitle").to_str(), "Everyone can edit")
  let view : @SharedWithYouCore.SWCollaborationOption = need(options.get_as(1), "option 1")
  assert_eq(need(view.required_options_identifiers(), "required").count(), 1UL)
  let picker = @SharedWithYouCore.SWCollaborationOptionsPickerGroup::from_object(group.as_object())
  picker.set_selected_option_identifier(ns(b"perm.view"))
  assert_eq(
    need(picker.selected_option_identifier(), "selectedOptionIdentifier").to_str(),
    "perm.view",
  )
}

///|
test "SWCollaborationMetadata properties and secure-coding round-trip" {
  guard platform_has(["SWCollaborationMetadata","SWCollaborationOption"]) else { return }
  let meta = need(
    need(@SharedWithYouCore.SWCollaborationMetadata::alloc(), "alloc").init_with_local_identifier(
      ns(b"doc-42"),
    ),
    "initWithLocalIdentifier:",
  )
  let local_id : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(meta.local_identifier(), "localIdentifier")),
    "cast localIdentifier",
  )
  assert_eq(local_id.to_str(), "doc-42")
  meta.set_title(Some(ns(b"Trip plan")))
  meta.set_initiator_handle(Some(ns(b"ada@example.com")))
  let name = need(@Foundation.NSPersonNameComponents::new(), "name components")
  name.set_given_name(Some(ns(b"Ada")))
  meta.set_initiator_name_components(Some(name))
  meta.set_default_share_options(Some(sample_options()))
  assert_eq(need(meta.title(), "title").to_str(), "Trip plan")
  assert_eq(
    need(need(meta.initiator_name_components(), "name").given_name(), "given").to_str(),
    "Ada",
  )
  let data = need(
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      meta.as_nsobject(),
      true,
    ),
    "archive SWCollaborationMetadata",
  )
  let back = @SharedWithYouCore.SWCollaborationMetadata::from_object(
    need(
      @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(
        @SharedWithYouCore.SWCollaborationMetadata::class(),
        data,
      ),
      "unarchive SWCollaborationMetadata",
    ).as_object(),
  )
  assert_eq(need(back.title(), "decoded title").to_str(), "Trip plan")
  assert_eq(need(back.initiator_handle(), "decoded handle").to_str(), "ada@example.com")
  let decoded_local : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(back.local_identifier(), "decoded localIdentifier")),
    "cast",
  )
  assert_eq(decoded_local.to_str(), "doc-42")
  let decoded_opts = need(back.default_share_options(), "decoded share options")
  assert_eq(
    need(decoded_opts.summary(), "decoded summary").to_str(),
    "Anyone with the link can edit",
  )
}

///|
test "SWPersonIdentity, SWPerson, coordinator, and constants" {
  guard platform_has(["SWPersonIdentity","SWPerson","SWCollaborationCoordinator"]) else { return }
  // A root hash is a 32-byte digest; shorter data is rejected (nil).
  let digest = Bytes::make(32, b'\xAB')
  let hash = need(@Foundation.NSData::from_bytes(digest), "hash")
  let identity = need(
    need(@SharedWithYouCore.SWPersonIdentity::alloc(), "alloc").init_with_root_hash(hash),
    "initWithRootHash:",
  )
  assert_eq(need(identity.root_hash(), "rootHash").to_bytes(), digest)
  let person = need(
    need(@SharedWithYouCore.SWPerson::alloc(), "alloc").init_with_handle_identity_display_name_thumbnail_image_data(
      Some(ns(b"ada@example.com")),
      Some(identity),
      ns(b"Ada"),
      None,
    ),
    "SWPerson",
  )
  assert_true(person.as_nsobject().is_kind_of_class(@SharedWithYouCore.SWPerson::class()))
  let a = need(@SharedWithYouCore.SWCollaborationCoordinator::shared_coordinator(), "shared")
  let b = need(@SharedWithYouCore.SWCollaborationCoordinator::shared_coordinator(), "shared again")
  assert_true(a.as_object() == b.as_object())
  assert_true(@SharedWithYouCore.shared_with_you_core_version_number() > 0.0)
  assert_eq(
    need(@SharedWithYouCore.ut_collaboration_options_type_identifier(), "UTI").to_str(),
    // The runtime value (same from plain Objective-C).
    "UTCollaborationOptionsType",
  )
}