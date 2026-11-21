///|
/// Black-box EventKitUI. No objc2 `src/tests`. iOS / Catalyst / visionOS
/// only: on macOS the classes are absent. On the iOS Simulator the view
/// controllers are built on the main thread and their properties round-trip
/// with an `EKEventStore` / `EKEvent` (no calendar access is requested, so
/// no TCC prompt). Nothing is presented.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn event_kit_ui_present() -> Bool {
  @EventKitUI.EKEventViewController::static_class() is Some(_)
}

///|
test "EventKitUI enum values match the SDK headers" {
  assert_eq(@EventKitUI.EKEventEditViewActionCanceled, 0L)
  assert_eq(@EventKitUI.EKEventEditViewActionSaved, 1L)
  assert_eq(@EventKitUI.EKEventEditViewActionDeleted, 2L)
  assert_eq(@EventKitUI.EKEventEditViewActionCancelled, @EventKitUI.EKEventEditViewActionCanceled)
  assert_eq(@EventKitUI.EKEventViewActionDone, 0L)
  assert_eq(@EventKitUI.EKEventViewActionResponded, 1L)
  assert_eq(@EventKitUI.EKEventViewActionDeleted, 2L)
  assert_eq(@EventKitUI.EKCalendarChooserSelectionStyleMultiple, 1L)
  assert_eq(@EventKitUI.EKCalendarChooserDisplayWritableCalendarsOnly, 1L)
}

///|
test "EventKitUI classes resolve only where the framework ships" {
  if event_kit_ui_present() {
    assert_true(@EventKitUI.EKEventEditViewController::static_class() is Some(_))
    assert_true(@EventKitUI.EKCalendarChooser::static_class() is Some(_))
  } else {
    assert_true(@EventKitUI.EKEventEditViewController::static_class() is None)
    assert_true(@EventKitUI.EKCalendarChooser::static_class() is None)
  }
}

///|
test "EKEventViewController and EKEventEditViewController properties round-trip" {
  guard event_kit_ui_present() else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let store = need(@EventKit.EKEventStore::new(), "EKEventStore")
  let event = need(@EventKit.EKEvent::event_with_event_store(store), "EKEvent")
  event.as_ekcalendaritem().set_title(@Foundation.NSString::of("Standup"))

  let viewer = need(@EventKitUI.EKEventViewController::new_on_main(mtm), "EKEventViewController")
  assert_true(viewer.event() is None)
  viewer.set_event(event)
  assert_true(need(viewer.event(), "event").as_object() == event.as_object())
  viewer.set_allows_editing(true)
  assert_true(viewer.allows_editing())
  viewer.set_allows_editing(false)
  assert_false(viewer.allows_editing())
  viewer.set_allows_calendar_preview(true)
  assert_true(viewer.allows_calendar_preview())
  assert_true(viewer.delegate() is None)

  let editor = need(
    @EventKitUI.EKEventEditViewController::new_on_main(mtm),
    "EKEventEditViewController",
  )
  editor.set_event_store(store)
  assert_true(need(editor.event_store(), "eventStore").as_object() == store.as_object())
  editor.set_event(Some(event))
  assert_eq(
    need(need(editor.event(), "event").as_ekcalendaritem().title(), "title").to_str(),
    "Standup",
  )
  assert_true(editor.edit_view_delegate() is None)
}

///|
test "EKCalendarChooser selection style and buttons round-trip" {
  guard event_kit_ui_present() else { return }
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let store = need(@EventKit.EKEventStore::new(), "EKEventStore")
  let chooser = @EventKitUI.EKCalendarChooser::from_object(
    need(
      need(@EventKitUI.EKCalendarChooser::alloc_on_main(mtm), "alloc").init_with_selection_style_display_style_event_store(
        @EventKitUI.EKCalendarChooserSelectionStyleMultiple,
        @EventKitUI.EKCalendarChooserDisplayWritableCalendarsOnly,
        store,
      ),
      "initWithSelectionStyle:displayStyle:eventStore:",
    ).as_object(),
  )
  assert_eq(chooser.selection_style(), @EventKitUI.EKCalendarChooserSelectionStyleMultiple)
  chooser.set_shows_done_button(true)
  chooser.set_shows_cancel_button(false)
  assert_true(chooser.shows_done_button())
  assert_false(chooser.shows_cancel_button())
}
