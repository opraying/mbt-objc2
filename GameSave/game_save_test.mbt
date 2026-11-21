///|
/// Black-box GameSave. No objc2 `src/tests`. A test binary has no iCloud
/// container entitlement, so `+openDirectoryForContainerIdentifier:nil`
/// deterministically yields a directory in `GSSyncStateError` (invalid
/// container) with no URL; `-close` moves it to `GSSyncStateClosed`.
/// Plus the version-number symbol and `GSSyncState` values. Runs on macOS
/// 26+ and ios-sim. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "GSSyncedDirectory class" {
  assert_true(@GameSave.GSSyncedDirectory::hash() != 0UL)
  assert_true(@GameSave.GSSyncedDirectoryVersion::hash() != 0UL)
  assert_true(@GameSave.GSSyncedDirectoryState::static_class() is Some(_))
}

///|
test "GSSyncState values and GameSaveVersionNumber" {
  // GSSyncedDirectory.h
  assert_eq(@GameSave.GSSyncStateReady, 0L)
  assert_eq(@GameSave.GSSyncStateOffline, 1L)
  assert_eq(@GameSave.GSSyncStateLocal, 2L)
  assert_eq(@GameSave.GSSyncStateSyncing, 3L)
  assert_eq(@GameSave.GSSyncStateConflicted, 4L)
  assert_eq(@GameSave.GSSyncStateError, 5L)
  assert_eq(@GameSave.GSSyncStateClosed, 6L)
  assert_true(@GameSave.game_save_version_number() >= 1.0)
}

///|
test "openDirectoryForContainerIdentifier without entitlement, then close" {
  let dir = need(
    @GameSave.GSSyncedDirectory::open_directory_for_container_identifier(None),
    "openDirectoryForContainerIdentifier:",
  )
  let state = need(dir.directory_state(), "directoryState")
  assert_eq(state.state(), @GameSave.GSSyncStateError)
  assert_true(state.url() is None)
  // No conflicts outside the conflicted state (nil, or an empty array).
  match state.conflicted_versions() {
    None => ()
    Some(v) => assert_eq(v.len(), 0)
  }
  let err = need(state.error(), "error")
  assert_true(err.domain_str().length() > 0)
  assert_true(err.localized_description_str().length() > 0)

  dir.close()
  let closed = need(dir.directory_state(), "directoryState after close")
  assert_eq(closed.state(), @GameSave.GSSyncStateClosed)
}