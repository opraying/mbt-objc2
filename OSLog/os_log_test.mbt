///|
/// Black-box OSLog. No objc2 `src/tests` (the handwritten lib.rs has no
/// `#[test]`). Current-process store, positions, archive-URL error path,
/// enumerator options / predicate validation, and the header enums.
/// Nothing can write a log line from MoonBit (`os_log` is a variadic macro:
/// Cannot), so entries are checked by predicate, not by content. On macOS
/// `-entriesEnumerator...` for the current-process store returns nil with
/// no error (same from plain Objective-C); on the iOS Simulator it works.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "OSLogStore is NSObject subclass" {
  assert_true(
    @OSLog.OSLogStore::is_subclass_of_class(@Foundation.NSObject::class_cls()),
  )
  assert_true(
    @OSLog.OSLogStore::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"entriesEnumeratorAndReturnError:"),
    ),
  )
  assert_false(
    @OSLog.OSLogStore::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"objc2DefinitelyMissing:"),
    ),
  )
}

///|
test "OSLogStore current process position" {
  let store = need(@OSLog.OSLogStore::store_with_scope_error(1L), "OSLogStore")
  ignore(
    need(store.position_with_time_interval_since_end(1.0), "OSLogPosition"),
  )
}

///|
fn current_store() -> @OSLog.OSLogStore raise @Objc2Runtime.CocoaError {
  need(
    @OSLog.OSLogStore::store_with_scope_error(
      @OSLog.OSLogStoreCurrentProcessIdentifier,
    ),
    "OSLogStore storeWithScope: current process",
  )
}

///|
fn predicate(format : String) -> @Foundation.NSPredicate {
  need(
    @Foundation.NSPredicate::predicate_with_format_argument_array(
      @Foundation.NSString::of(format),
      None,
    ),
    "NSPredicate " + format,
  )
}

///|
test "OSLogStore storeWithURL: rejects a missing log archive" {
  let url = need(@Foundation.NSURL::file_path("/tmp/objc2-no-such.logarchive"), "url")
  try @OSLog.OSLogStore::store_with_url_error(url) catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), "OSLogErrorDomain")
      assert_eq(e.code(), 1L)
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("storeWithURL: accepted a missing archive")
  }
}

///|
test "OSLogStore positions from date, end, and boot" {
  let store = current_store()
  let now = need(@Foundation.NSDate::new(), "NSDate")
  let p1 = need(store.position_with_date(now), "positionWithDate:")
  let p2 = need(store.position_with_time_interval_since_end(-5.0), "sinceEnd")
  let p3 = need(store.position_with_time_interval_since_latest_boot(0.0), "sinceBoot")
  let cls = need(@OSLog.OSLogPosition::static_class(), "OSLogPosition class")
  assert_true(p1.as_nsobject().is_kind_of_class(cls))
  assert_true(p2.as_nsobject().is_kind_of_class(cls))
  assert_true(p3.as_nsobject().is_kind_of_class(cls))
  assert_true(p1.as_object() != p2.as_object())
}

///|
test "OSLogStore enumerator options and predicate validation" {
  let store = current_store()
  let supported = (try store.entries_enumerator_and_return_error() catch {
    _ => None
  })
    is Some(_)
  // A key OSLog does not know is always rejected.
  let rejected = try
    store.entries_enumerator_with_options_position_predicate_error(
      @Objc2Runtime.Bitflags::new(0L),
      None,
      Some(predicate("bogusKey == 1")),
    )
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(rejected)
  let pos = store.position_with_time_interval_since_end(-60.0)
  let filtered = try
    store.entries_enumerator_with_options_position_predicate_error(
      @OSLog.OSLogEnumeratorOptions::reverse(),
      pos,
      Some(predicate("subsystem == 'dev.objc2.oslog.none'")),
    )
  catch {
    _ => None
  }
  match filtered {
    Some(e) => {
      assert_true(supported)
      // Nothing logs under that subsystem, so the filter leaves no entries.
      match e.as_nsenumerator().all_objects() {
        Some(all) => assert_eq(all.count(), 0UL)
        None => ()
      }
    }
    _ => assert_false(supported)
  }
}

///|
test "OSLog enum values match the headers" {
  assert_eq(@OSLog.OSLogStoreSystem, 0L)
  assert_eq(@OSLog.OSLogStoreCurrentProcessIdentifier, 1L)
  assert_eq(@OSLog.OSLogEnumeratorOptions::reverse().bits(), 1L)
  assert_eq(@OSLog.OSLogEntryLogLevelFault, 5L)
  assert_eq(@OSLog.OSLogEntrySignpostTypeEvent, 3L)
  assert_eq(@OSLog.OSLogEntryStoreCategoryLongTerm30, 8L)
  assert_eq(@OSLog.OSLogMessageComponentArgumentCategoryUInt64, 5L)
}