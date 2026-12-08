///|
/// Black-box CarPlay. No objc2 `src/tests`. CarPlay is iOS-only: on macOS
/// every class lookup is None and only the enum constants are checked; the
/// offline template / item round-trips run on the iOS Simulator
/// (`./scripts/objc2-build.sh test --target ios-sim CarPlay`). No
/// `CPTemplateApplicationScene` / interface controller is needed.
/// `NSStringFromCPManeuverType` & co. are iOS-only C functions: the bindings
/// resolve them at run time, so the macOS test binary links and gets `None`.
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
fn on_carplay() -> Bool {
  @CarPlay.CPListItem::static_class() is Some(_)
}

///|
test "CarPlay enum constants match the SDK headers" {
  assert_eq(@CarPlay.CPAlertActionStyleDefault, 0UL)
  assert_eq(@CarPlay.CPAlertActionStyleCancel, 1UL)
  assert_eq(@CarPlay.CPAlertActionStyleDestructive, 2UL)
  assert_eq(@CarPlay.CPListItemAccessoryTypeCloud, 2L)
  assert_eq(@CarPlay.CPTextButtonStyleConfirm, 2L)
  assert_eq(@CarPlay.CPTrafficSideRight, 0UL)
  assert_eq(@CarPlay.CPTrafficSideLeft, 1UL)
  assert_eq(@CarPlay.CPManeuverTypeStraightAhead, 3UL)
  assert_eq(@CarPlay.CPManeuverTypeUTurn, 4UL)
  assert_eq(@CarPlay.CPManeuverTypeArriveAtDestination, 12UL)
  // macOS (no UIKit) has no CarPlay.framework at all.
  if @UIKit.UIView::static_class() is None {
    assert_false(on_carplay())
  }
}

///|
test "CPListItem properties round-trip" {
  guard on_carplay() else { return }
  let item = @CarPlay.CPListItem::alloc().init_with_text(
    text=ns("Track 1"),
    detail_text=ns("Artist"),
  )
  assert_eq(need(item.text(), "text"), "Track 1")
  assert_eq(need(item.detail_text(), "detailText"), "Artist")
  item.set_text(ns("Track 2"))
  assert_eq(need(item.text(), "text"), "Track 2")
  item.set_detail_text(None)
  assert_true(item.detail_text() is None)
  item.set_playing(true)
  assert_true(item.is_playing())
  item.set_playback_progress(0.25)
  assert_eq(item.playback_progress(), 0.25)
  item.set_playing_indicator_location(
    @CarPlay.CPListItemPlayingIndicatorLocationTrailing,
  )
  assert_eq(
    item.playing_indicator_location(),
    @CarPlay.CPListItemPlayingIndicatorLocationTrailing,
  )
  item.set_accessory_type(@CarPlay.CPListItemAccessoryTypeCloud)
  assert_eq(item.accessory_type(), @CarPlay.CPListItemAccessoryTypeCloud)
  item.set_explicit_content(true)
  assert_true(item.is_explicit_content())
  item.set_user_info(Some(ns("payload").as_nsobject()))
  let info : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(item.user_info(), "userInfo")),
    "cast",
  )
  assert_eq(info.to_string(), "payload")
}

///|
test "CPListSection and CPListTemplate structure" {
  guard on_carplay() else { return }
  let a = @CarPlay.CPListItem::alloc().init_with_text(text=ns("A"))
  let b = @CarPlay.CPListItem::alloc().init_with_text(text=ns("B"))
  let section = @CarPlay.CPListSection::alloc().init_with_items_header(
    @Foundation.NSArrayOf::from_array([
      a.as_cpselectablelistitem().as_cplisttemplateitem(),
      b.as_cpselectablelistitem().as_cplisttemplateitem(),
    ]),
    header=ns("Header"),
    section_index_title=ns("H"),
  )
  assert_eq(need(section.header(), "header"), "Header")
  assert_eq(need(section.section_index_title(), "indexTitle"), "H")
  assert_eq(section.items().count(), 2UL)
  assert_eq(
    section.index_of_item(
      @CarPlay.CPListTemplateItem::from_object(b.as_object()),
    ),
    1UL,
  )
  let first : @CarPlay.CPListItem = need(
    @Objc2Runtime.cast(section.item_at_index(0UL)),
    "cast CPListItem",
  )
  assert_eq(need(first.text(), "text"), "A")

  let template = @CarPlay.CPListTemplate::alloc().init_with_title(
    Some(ns("Library")),
    sections=@Foundation.NSArrayOf::from_array([section]),
  )
  assert_eq(need(template.title(), "title"), "Library")
  assert_eq(template.section_count(), 1UL)
  assert_eq(template.item_count(), 2UL)
  let path = need(
    template.index_path_for_item(
      @CarPlay.CPListTemplateItem::from_object(b.as_object()),
    ),
    "indexPath",
  )
  assert_eq(path.length(), 2UL)
  assert_eq(path.index_at_position(0UL), 0UL)
  assert_eq(path.index_at_position(1UL), 1UL)
  assert_true(@CarPlay.CPListTemplate::maximum_item_count() > 0UL)
  assert_true(@CarPlay.CPListTemplate::maximum_section_count() > 0UL)
}

///|
test "CPInformationItem, CPTextButton, CPBarButton, CPAlertAction" {
  guard on_carplay() else { return }
  let info = @CarPlay.CPInformationItem::alloc().init_with_title(
    title=ns("Speed"),
    detail=ns("88 mph"),
  )
  assert_eq(need(info.title(), "title"), "Speed")
  assert_eq(need(info.detail(), "detail"), "88 mph")

  let noop = need(@Objc2Runtime.block_id(fn(_) { () }), "block")
  let text_button = @CarPlay.CPTextButton::alloc().init_with_title_raw(
    ns("Go"),
    text_style=@CarPlay.CPTextButtonStyleConfirm,
    handler=noop,
  )
  assert_eq(text_button.title(), "Go")
  assert_eq(text_button.text_style(), @CarPlay.CPTextButtonStyleConfirm)
  text_button.set_text_style(@CarPlay.CPTextButtonStyleCancel)
  assert_eq(text_button.text_style(), @CarPlay.CPTextButtonStyleCancel)

  let bar = @CarPlay.CPBarButton::alloc().init_with_title_raw(
    ns("Back"),
    handler=noop,
  )
  assert_eq(need(bar.title(), "title"), "Back")
  bar.set_enabled(false)
  assert_false(bar.is_enabled())
  bar.set_button_style(@CarPlay.CPBarButtonStyleRounded)
  assert_eq(bar.button_style(), @CarPlay.CPBarButtonStyleRounded)

  let action = @CarPlay.CPAlertAction::alloc().init_with_title_style_raw(
    ns("Delete"),
    @CarPlay.CPAlertActionStyleDestructive,
    handler=noop,
  )
  assert_eq(action.title(), "Delete")
  assert_eq(action.style(), @CarPlay.CPAlertActionStyleDestructive)
  assert_true(action.handler() is Some(_))
}

///|
test "NSStringFromCPManeuverType / NSStringFromCPTrafficSide" {
  if @CarPlay.ns_string_from_cp_maneuver_type_available() {
    let m = @CarPlay.ns_string_from_cp_maneuver_type(
      @CarPlay.CPManeuverTypeUTurn,
    )
    let t = @CarPlay.ns_string_from_cp_traffic_side(@CarPlay.CPTrafficSideLeft)
    assert_true(need(m, "maneuver").length() > 0)
    assert_true(need(t, "traffic side").length() > 0)
  } else {
    // macOS: no CarPlay symbol; the call raises CocoaError, not a link error.
    let r = Some(
      @CarPlay.ns_string_from_cp_maneuver_type(@CarPlay.CPManeuverTypeUTurn),
    ) catch {
      _ => None
    }
    assert_true(r is None)
  }
}
