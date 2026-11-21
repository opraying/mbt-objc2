///|
/// Black-box PreferencePanes (macOS only). No objc2 `src/tests`.
/// `NSPreferencePane initWithBundle:` on the Foundation bundle (no nib is
/// loaded), default state, key-view / main-view round-trips, and the
/// `NSUnselect*` / help-menu / notification constants.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn pane() -> @PreferencePanes.NSPreferencePane {
  let bundle = need(
    @Foundation.NSBundle::bundle_with_identifier(
      @Foundation.NSString::of("com.apple.Foundation"),
    ),
    "Foundation bundle",
  )
  need(
    need(@PreferencePanes.NSPreferencePane::alloc(), "alloc").init_with_bundle(
      bundle,
    ),
    "initWithBundle:",
  )
}

///|
test "PreferencePanes constants" {
  assert_eq(@PreferencePanes.NSUnselectCancel, 0UL)
  assert_eq(@PreferencePanes.NSUnselectNow, 1UL)
  assert_eq(@PreferencePanes.NSUnselectLater, 2UL)
  assert_eq(
    need(@PreferencePanes.ns_pref_pane_help_menu_title_key(), "title key").to_str(),
    "title",
  )
  assert_eq(
    need(@PreferencePanes.ns_pref_pane_help_menu_info_p_list_key(), "plist key").to_str(),
    "NSPrefPaneHelpAnchors",
  )
  assert_eq(
    need(
      @PreferencePanes.ns_preference_pane_do_unselect_notification(),
      "do unselect",
    ).to_str(),
    "NSPreferencePaneDoUnselectNotification",
  )
}

///|
test "NSPreferencePane initWithBundle defaults" {
  let p = pane()
  assert_eq(
    need(need(p.bundle(), "bundle").bundle_identifier(), "bundleIdentifier").to_str(),
    "com.apple.Foundation",
  )
  // Default -mainNibName is "Main" when Info.plist has no NSMainNibFile.
  assert_eq(need(p.main_nib_name(), "mainNibName").to_str(), "Main")
  assert_false(p.is_selected())
  assert_eq(p.should_unselect(), @PreferencePanes.NSUnselectNow)
  assert_true(p.auto_save_text_fields())
  assert_true(p.main_view() is None)
}

///|
test "NSPreferencePane main view and key views round-trip" {
  let p = pane()
  let main = need(@AppKit.NSView::new(), "main view")
  let first = need(@AppKit.NSView::new(), "first view")
  let last = need(@AppKit.NSView::new(), "last view")
  p.set_main_view(main)
  p.set_initial_key_view(Some(first))
  p.set_first_key_view(Some(first))
  p.set_last_key_view(Some(last))
  assert_true(need(p.main_view(), "mainView").as_object() == main.as_object())
  assert_true(need(p.initial_key_view(), "initialKeyView").as_object() == first.as_object())
  assert_true(need(p.first_key_view(), "firstKeyView").as_object() == first.as_object())
  assert_true(need(p.last_key_view(), "lastKeyView").as_object() == last.as_object())
  p.set_last_key_view(None)
  assert_true(p.last_key_view() is None)
}