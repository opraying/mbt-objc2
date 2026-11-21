///|
/// Black-box FileProvider. No objc2 `src/tests` (thin `lib.rs`).
/// Offline value objects: `NSFileProviderItemVersion` content / metadata
/// versions, `NSFileProviderDomain` properties (never registered with
/// the system), `NSFileProviderKnownFolderLocation(s)`, and SDK enum /
/// string constants. `NSFileProviderManager` add / remove domain needs a
/// provider extension and is not called.
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn data(b : Bytes) -> @Foundation.NSData {
  need(@Foundation.NSData::from_bytes(b), "NSData")
}

///|
test "NSFileProviderItemVersion content and metadata versions" {
  let ver = need(
    need(@FileProvider.NSFileProviderItemVersion::alloc(), "alloc").init_with_content_version(
      data(b"c-1"),
      metadata_version=data(b"m-7"),
    ),
    "initWithContentVersion:metadataVersion:",
  )
  assert_eq(need(ver.content_version(), "contentVersion").to_bytes(), b"c-1")
  assert_eq(need(ver.metadata_version(), "metadataVersion").to_bytes(), b"m-7")
  // Class-level sentinel used before the first sync.
  match @FileProvider.NSFileProviderItemVersion::static_class() {
    None => abort("NSFileProviderItemVersion class")
    Some(_) => ()
  }
  let empty = need(
    @FileProvider.NSFileProviderItemVersion::new(),
    "NSFileProviderItemVersion new",
  )
  ignore(empty.content_version())
}

///|
test "NSFileProviderDomain properties" {
  let domain = need(
    need(@FileProvider.NSFileProviderDomain::alloc(), "alloc").init_with_identifier(
      ns("com.example.objc2.domain"),
      display_name=ns("Objc2 Test Domain"),
    ),
    "initWithIdentifier:displayName:",
  )
  let id : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(domain.identifier(), "identifier")),
    "cast identifier",
  )
  assert_eq(id.to_str(), "com.example.objc2.domain")
  assert_eq(need(domain.display_name(), "displayName").to_str(), "Objc2 Test Domain")
  assert_true(!domain.is_hidden())
  domain.set_hidden(true)
  assert_true(domain.is_hidden())
  assert_true(!domain.is_disconnected())
  let info = @Foundation.NSDictionary::of_pairs([(ns("k"), ns("v"))])
  domain.set_user_info(Some(info))
  let back = need(domain.user_info(), "userInfo")
  assert_eq(back.count(), 1UL)
  let v : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(back.get(ns("k").as_nsobject()), "v")),
    "cast v",
  )
  assert_eq(v.to_str(), "v")
}

///|
test "NSFileProviderDomain macOS-only knobs" {
  // testingModes / supportsSyncingTrash are macOS API; probe the selector.
  let domain = need(
    need(@FileProvider.NSFileProviderDomain::alloc(), "alloc").init_with_identifier(
      ns("com.example.objc2.knobs"),
      display_name=ns("Knobs"),
    ),
    "domain",
  )
  if domain.as_nsobject().responds_to_selector(
      @Objc2Runtime.sel_register(b"setTestingModes:"),
    ) {
    domain.set_testing_modes(
      @FileProvider.NSFileProviderDomainTestingModes::interactive(),
    )
    assert_eq(
      domain.testing_modes(),
      @FileProvider.NSFileProviderDomainTestingModes::interactive(),
    )
  }
  if domain.as_nsobject().responds_to_selector(
      @Objc2Runtime.sel_register(b"setSupportsSyncingTrash:"),
    ) {
    domain.set_supports_syncing_trash(true)
    assert_true(domain.supports_syncing_trash())
  }
}

///|
test "NSFileProviderKnownFolderLocations" {
  guard @FileProvider.NSFileProviderKnownFolderLocations::static_class()
    is Some(_) else {
    return
  }
  let root = need(
    @FileProvider.ns_file_provider_root_container_item_identifier(),
    "root id",
  )
  let desktop = need(
    need(@FileProvider.NSFileProviderKnownFolderLocation::alloc(), "alloc").init_with_parent_item_identifier(
      root,
      filename=ns("Desktop"),
    ),
    "desktop location",
  )
  let locs = need(
    @FileProvider.NSFileProviderKnownFolderLocations::new(),
    "NSFileProviderKnownFolderLocations",
  )
  assert_true(locs.desktop_location() is None)
  locs.set_desktop_location(Some(desktop))
  assert_true(
    need(locs.desktop_location(), "desktopLocation")
    .as_nsobject()
    .is_equal(desktop.as_nsobject()),
  )
  locs.set_should_create_binary_compatibility_symlink(true)
  assert_true(locs.should_create_binary_compatibility_symlink())
}

///|
test "FileProvider constants" {
  assert_eq(
    need(
      @FileProvider.ns_file_provider_root_container_item_identifier(),
      "root",
    ).to_str(),
    "NSFileProviderRootContainerItemIdentifier",
  )
  assert_eq(
    need(@FileProvider.ns_file_provider_error_domain(), "domain").to_str(),
    "NSFileProviderErrorDomain",
  )
  assert_eq(@FileProvider.NSFileProviderItemCapabilities::allows_all().bits(), 63L)
  assert_eq(
    @FileProvider.NSFileProviderItemCapabilities::allows_all(),
    @FileProvider.NSFileProviderItemCapabilities::allows_reading() |
    @FileProvider.NSFileProviderItemCapabilities::allows_writing() |
    @FileProvider.NSFileProviderItemCapabilities::allows_reparenting() |
    @FileProvider.NSFileProviderItemCapabilities::allows_renaming() |
    @FileProvider.NSFileProviderItemCapabilities::allows_trashing() |
    @FileProvider.NSFileProviderItemCapabilities::allows_deleting(),
  )
  assert_eq(@FileProvider.NSFileProviderErrorNoSuchItem, -1005L)
  assert_eq(@FileProvider.NSFileProviderTestingOperationTypeCollisionResolution, 7L)
}