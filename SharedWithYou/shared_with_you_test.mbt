///|
/// Black-box SharedWithYou. No objc2 `src/tests`. Highlight center outside
/// an entitled app (empty highlights, lookup errors), and the attribution /
/// collaboration views' configurable state built on the main thread.
/// Highlights themselves only come from the system, so none are created.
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
test "SWHighlightCenter new" {
  let center = need(
    @SharedWithYou.SWHighlightCenter::new(),
    "SWHighlightCenter",
  )
  let _ = @SharedWithYou.SWHighlightCenter::is_system_collaboration_support_available()
  let desc = need(center.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
  assert_true(
    need(@SharedWithYou.SWHighlightCenter::highlight_collection_title(), "title").len() > 0L,
  )
  // An unentitled host sees no highlights.
  let hs = center.highlights()
  assert_true(hs is None || need(hs, "highlights").len() == 0)
  assert_true(center.delegate() is None)
}

///|
test "SWHighlightCenter rejects unknown collaboration identifiers" {
  let center = need(@SharedWithYou.SWHighlightCenter::new(), "SWHighlightCenter")
  try
    center.collaboration_highlight_for_identifier_error(
      @Foundation.NSString::of("objc2-no-such-collaboration"),
    )
  catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    Some(_) => fail("unexpected highlight")
    None => ()
  }
  assert_eq(@SharedWithYou.SWHighlightCenterErrorCodeInvalidURL, 2L)
  assert_eq(@SharedWithYou.SWHighlightCenterErrorCodeAccessDenied, 3L)
}

///|
test "SWAttributionView configuration round-trip" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let view = need(@SharedWithYou.SWAttributionView::new_on_main(mtm), "SWAttributionView")
  assert_true(view.highlight() is None)
  view.set_display_context(@SharedWithYou.SWAttributionViewDisplayContextDetail)
  view.set_horizontal_alignment(@SharedWithYou.SWAttributionViewHorizontalAlignmentTrailing)
  view.set_background_style(@SharedWithYou.SWAttributionViewBackgroundStyleMaterial)
  view.set_preferred_max_layout_width(240.0)
  view.set_menu_title_for_hide_action(Some(@Foundation.NSString::of("Hide")))
  assert_eq(view.display_context(), @SharedWithYou.SWAttributionViewDisplayContextDetail)
  assert_eq(view.horizontal_alignment(), @SharedWithYou.SWAttributionViewHorizontalAlignmentTrailing)
  assert_eq(view.background_style(), @SharedWithYou.SWAttributionViewBackgroundStyleMaterial)
  assert_eq(view.preferred_max_layout_width(), 240.0)
  assert_eq(need(view.menu_title_for_hide_action(), "menuTitle").to_str(), "Hide")
  // enablesMarquee is API_UNAVAILABLE(ios, macos): not emitted.
}

///|
test "SWCollaborationView without a share" {
  guard platform_has(["SWCollaborationView"]) else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let provider = need(@Foundation.NSItemProvider::new(), "NSItemProvider")
  let view = need(
    need(@SharedWithYou.SWCollaborationView::alloc_on_main(mtm), "alloc").init_with_item_provider(provider),
    "SWCollaborationView",
  )
  view.set_active_participant_count(3UL)
  view.set_pending_access_requests_count(1UL)
  view.set_shows_participant_count(true)
  // The active count comes from the share (0 without one); the pending
  // access-request badge is app-supplied and sticks.
  assert_eq(view.active_participant_count(), 0UL)
  assert_eq(view.pending_access_requests_count(), 1UL)
  view.set_shows_participant_count(false)
  assert_false(view.shows_participant_count())
  assert_true(view.delegate() is None)
}