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
  let center = @SharedWithYou.SWHighlightCenter::new()
  let _ = @SharedWithYou.SWHighlightCenter::is_system_collaboration_support_available()
  let desc = need(center.as_nsobject().description(), "description")
  assert_true(desc.length() > 0)
  assert_true(
    @SharedWithYou.SWHighlightCenter::highlight_collection_title().length() > 0,
  )
  // An unentitled host sees no highlights.
  assert_eq(center.highlights().len(), 0)
  assert_true(center.delegate() is None)
}

///|
test "SWHighlightCenter rejects unknown collaboration identifiers" {
  let center = @SharedWithYou.SWHighlightCenter::new()
  try
    ignore(
      center.collaboration_highlight_for_identifier(
        @Foundation.NSString::of("objc2-no-such-collaboration"),
      ),
    )
  catch {
    @Objc2Runtime.Failed(_) as e => assert_true(e.domain().length() > 0)
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("unexpected highlight")
  }
  assert_eq(@SharedWithYou.SWHighlightCenterErrorCodeInvalidURL, 2L)
  assert_eq(@SharedWithYou.SWHighlightCenterErrorCodeAccessDenied, 3L)
}

///|
test "SWAttributionView configuration round-trip" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let view = @SharedWithYou.SWAttributionView::new_on_main(mtm)
  assert_true(view.highlight() is None)
  view.set_display_context(@SharedWithYou.SWAttributionViewDisplayContextDetail)
  view.set_horizontal_alignment(
    @SharedWithYou.SWAttributionViewHorizontalAlignmentTrailing,
  )
  view.set_background_style(
    @SharedWithYou.SWAttributionViewBackgroundStyleMaterial,
  )
  view.set_preferred_max_layout_width(240.0)
  view.set_menu_title_for_hide_action(Some(@Foundation.NSString::of("Hide")))
  assert_eq(
    view.display_context(),
    @SharedWithYou.SWAttributionViewDisplayContextDetail,
  )
  assert_eq(
    view.horizontal_alignment(),
    @SharedWithYou.SWAttributionViewHorizontalAlignmentTrailing,
  )
  assert_eq(
    view.background_style(),
    @SharedWithYou.SWAttributionViewBackgroundStyleMaterial,
  )
  assert_eq(view.preferred_max_layout_width(), 240.0)
  assert_eq(need(view.menu_title_for_hide_action(), "menuTitle"), "Hide")
  // enablesMarquee is API_UNAVAILABLE(ios, macos): not emitted.
}

///|
test "SWCollaborationView without a share" {
  guard platform_has(["SWCollaborationView"]) else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let provider = @Foundation.NSItemProvider::new()
  let view = @SharedWithYou.SWCollaborationView::alloc_on_main(mtm).init_with_item_provider(
    provider,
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
