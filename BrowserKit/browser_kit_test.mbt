///|
/// Black-box BrowserKit. No objc2 `src/tests`. iOS-only framework (absent on
/// macOS): on macOS the tests check that the classes and `extern` constants
/// resolve to nothing; on the iOS Simulator they round-trip the offline
/// browser-data value objects (`BEBrowserDataBookmark`, reading list, history,
/// extension, export options / metadata) and the exchange constants.
/// Import / export managers need a browser entitlement and UI; not exercised.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn browser_kit_present() -> Bool {
  @BrowserKit.BEBrowserDataBookmark::static_class() is Some(_)
}

///|
test "BrowserKit enum values match the SDK headers" {
  assert_eq(@BrowserKit.BEEligibilityContextWebBrowser, 0L)
  assert_eq(@BrowserKit.BEBrowserDataDataExchangeErrorUnknown, 0L)
  assert_eq(@BrowserKit.BEBrowserDataDataExchangeErrorExport, 1L)
  assert_eq(@BrowserKit.BEBrowserDataDataExchangeErrorImport, 2L)
  assert_eq(@BrowserKit.BEExportDataTypes::none().bits(), 0L)
  assert_eq(@BrowserKit.BEExportDataTypes::bookmarks().bits(), 1L)
  assert_eq(@BrowserKit.BEExportDataTypes::reading_list().bits(), 2L)
  assert_eq(@BrowserKit.BEExportDataTypes::history().bits(), 4L)
  assert_eq(@BrowserKit.BEExportDataTypes::extensions().bits(), 8L)
}

///|
test "BrowserKit availability: classes and constants resolve together" {
  let domain = @BrowserKit.be_browser_data_exchange_error_domain()
  if browser_kit_present() {
    assert_eq(
      need(domain, "BEBrowserDataExchangeErrorDomain").to_str(),
      "com.apple.BrowserKit.BrowserDataExchangeError",
    )
    assert_true(@BrowserKit.BEExportOptions::static_class() is Some(_))
    assert_true(@BrowserKit.BEBrowserDataImportManager::static_class() is Some(_))
  } else {
    // macOS: the framework does not exist, so nothing binds.
    assert_true(domain is None)
    assert_true(@BrowserKit.BEExportOptions::static_class() is None)
  }
}

///|
test "BEBrowserDataBookmark and BEBrowserDataReadingListItem round-trip" {
  guard browser_kit_present() else { return }
  let url = need(@Foundation.NSURL::parse("https://example.com/a"), "url")
  let folder = need(
    need(@BrowserKit.BEBrowserDataBookmark::alloc(), "alloc").init_as_folder(
      true,
      title=@Foundation.NSString::of("Favorites"),
      identifier=@Foundation.NSString::of("f1"),
    ),
    "folder",
  )
  assert_true(folder.is_folder())
  assert_true(folder.url() is None)
  assert_true(folder.parent_identifier() is None)
  let mark = need(
    need(@BrowserKit.BEBrowserDataBookmark::alloc(), "alloc").init_as_folder(
      false,
      title=@Foundation.NSString::of("Example"),
      identifier=@Foundation.NSString::of("b1"),
      url=url,
      parent_identifier=@Foundation.NSString::of("f1"),
    ),
    "bookmark",
  )
  assert_false(mark.is_folder())
  assert_eq(need(mark.title(), "title").to_str(), "Example")
  assert_eq(need(mark.identifier(), "identifier").to_str(), "b1")
  assert_eq(need(mark.parent_identifier(), "parent").to_str(), "f1")
  assert_eq(
    need(need(mark.url(), "url").absolute_string(), "abs").to_str(),
    "https://example.com/a",
  )

  let date = need(@Foundation.NSDate::date_with_time_interval_since1970(1.0e9), "date")
  let item = need(
    need(@BrowserKit.BEBrowserDataReadingListItem::alloc(), "alloc").init_with_title(
      @Foundation.NSString::of("Later"),
      url=url,
      date_of_last_visit=date,
    ),
    "reading list item",
  )
  assert_eq(need(item.title(), "title").to_str(), "Later")
  assert_eq(
    need(item.date_of_last_visit(), "date").time_interval_since1970(),
    1.0e9,
  )
}

///|
test "BEBrowserDataHistoryVisit and BEBrowserDataExtension round-trip" {
  guard browser_kit_present() else { return }
  let url = need(@Foundation.NSURL::parse("https://example.com/start"), "url")
  let dest = need(@Foundation.NSURL::parse("https://example.com/end"), "dest")
  let date = need(@Foundation.NSDate::date_with_time_interval_since1970(1.5e9), "date")
  let visit = need(
    need(@BrowserKit.BEBrowserDataHistoryVisit::alloc(), "alloc").init_with_url(
      url,
      date_of_last_visit=date,
      title=Some(@Foundation.NSString::of("Start")),
      loaded_successfully=true,
      http_get=false,
      redirect_source_url=None,
      redirect_source_date_of_visit=None,
      redirect_destination_url=Some(dest),
      redirect_destination_date_of_visit=Some(date),
      visit_count=42UL,
    ),
    "history visit",
  )
  assert_eq(need(visit.title(), "title").to_str(), "Start")
  assert_true(visit.loaded_successfully())
  assert_false(visit.http_get())
  assert_eq(visit.visit_count(), 42UL)
  assert_true(visit.redirect_source_url() is None)
  assert_eq(
    need(need(visit.redirect_destination_url(), "dest").absolute_string(), "abs").to_str(),
    "https://example.com/end",
  )
  assert_eq(need(visit.date_of_last_visit(), "date").time_interval_since1970(), 1.5e9)

  let ext = need(
    need(@BrowserKit.BEBrowserDataExtension::alloc(), "alloc").init_with_display_name(
      @Foundation.NSString::of("Blocker"),
      developer_name=@Foundation.NSString::of("Acme"),
      identifier=@Foundation.NSString::of("com.acme.blocker"),
      store_identifier=@Foundation.NSString::of("123456"),
    ),
    "extension",
  )
  assert_eq(need(ext.display_name(), "displayName").to_str(), "Blocker")
  assert_eq(need(ext.developer_name(), "developerName").to_str(), "Acme")
  assert_eq(need(ext.identifier(), "identifier").to_str(), "com.acme.blocker")
  assert_eq(need(ext.store_identifier(), "storeIdentifier").to_str(), "123456")
}

///|
test "BEExportOptions and BEExportMetadata round-trip" {
  guard browser_kit_present() else { return }
  let types = @BrowserKit.BEExportDataTypes::bookmarks() |
    @BrowserKit.BEExportDataTypes::history()
  let opts = need(
    need(@BrowserKit.BEExportOptions::alloc(), "alloc").init_with_export_to_files(
      true,
      data_types=types,
    ),
    "BEExportOptions",
  )
  assert_true(opts.export_to_files())
  assert_eq(opts.data_types().bits(), 5L)
  let meta = need(
    need(@BrowserKit.BEExportMetadata::alloc(), "alloc").init_with_support_for_export_to_files(
      false,
      bookmarks_count=3L,
      reading_list_count=4L,
      history_count=5L,
      extensions_count=6L,
    ),
    "BEExportMetadata",
  )
  assert_false(meta.support_export_to_files())
  assert_eq(meta.bookmarks_count(), 3L)
  assert_eq(meta.reading_list_count(), 4L)
  assert_eq(meta.history_count(), 5L)
  assert_eq(meta.extensions_count(), 6L)
}