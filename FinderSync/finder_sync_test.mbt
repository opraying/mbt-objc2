///|
/// Black-box FinderSync. No objc2 `src/tests` (lib.rs only). Outside a
/// Finder Sync extension there is no `defaultController`, but a fresh
/// controller holds `directoryURLs`; and a bare `FIFinderSync`
/// principal object (optional hooks left to subclasses). `isExtensionEnabled`
/// is process-dependent; `showExtensionManagementInterface` opens System
/// Settings and is not called.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "FIFinderSyncController outside an extension" {
  ignore(@FinderSync.FIFinderSyncController::is_extension_enabled())
  // Only a Finder Sync extension process has a default controller.
  assert_true(@FinderSync.FIFinderSyncController::default_controller() is None)
  let c = need(@FinderSync.FIFinderSyncController::new(), "FIFinderSyncController::new")
  assert_true(
    @Foundation.NSObject::from_object(c.as_object()).is_kind_of_class(
      @FinderSync.FIFinderSyncController::class(),
    ),
  )
}

///|
test "FIFinderSyncController directoryURLs round-trip" {
  let c = need(@FinderSync.FIFinderSyncController::new(), "FIFinderSyncController::new")
  let tmp = need(@Foundation.NSURL::dir_path("/tmp/objc2-findersync"), "tmp url")
  let home = need(@Foundation.NSURL::dir_path("/Users/Shared"), "shared url")
  c.set_directory_urls(
    @Foundation.NSSetOf::from_array([tmp, home]),
  )
  let got = need(c.directory_urls(), "directoryURLs")
  assert_eq(got.count(), 2UL)
  assert_true(got.contains_object(tmp))
  assert_true(got.contains_object(home))
  c.set_directory_urls(@Foundation.NSSetOf::empty())
  assert_eq(need(c.directory_urls(), "directoryURLs empty").count(), 0UL)
}

///|
test "FIFinderSync base class and FIMenuKind values" {
  let sync = need(@FinderSync.FIFinderSync::new(), "FIFinderSync")
  assert_true(
    sync.as_nsobject().is_kind_of_class(@FinderSync.FIFinderSync::class()),
  )
  // The optional FIFinderSyncProtocol hooks are left to subclasses.
  assert_false(
    sync.as_nsobject().responds_to_selector(
      @Objc2Runtime.sel_register(b"beginObservingDirectoryAtURL:"),
    ),
  )
  assert_true(
    @FinderSync.FIFinderSync::is_subclass_of_class(@Foundation.NSObject::class_cls()),
  )
  assert_eq(@FinderSync.FIMenuKindContextualMenuForItems, 0UL)
  assert_eq(@FinderSync.FIMenuKindContextualMenuForContainer, 1UL)
  assert_eq(@FinderSync.FIMenuKindContextualMenuForSidebar, 2UL)
  assert_eq(@FinderSync.FIMenuKindToolbarItemMenu, 3UL)
}