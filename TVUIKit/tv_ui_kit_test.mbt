///|
/// Black-box TVUIKit. No objc2 `src/tests` (lib.rs only). tvOS-only
/// framework: in the tvOS Simulator the views and controllers are built on
/// the main thread (`*_on_main`) and their properties round-trip:
/// `TVDigitEntryViewController`, `TVCaptionButtonView`, `TVPosterView`,
/// `TVCardView`, `TVLockupView` (CGSize / NSDirectionalEdgeInsets struct
/// properties, header / footer views), `TVCollectionViewFullScreenLayout`
/// (UIEdgeInsets) and `TVCollectionViewFullScreenLayoutAttributes`. Other
/// platforms do not register the classes; live tests return early. No
/// `/* skip */`.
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
/// Main-thread marker when TVUIKit is present, else None (skip).
fn tv_mtm() -> @Objc2Runtime.MainThreadMarker? {
  guard @TVUIKit.TVDigitEntryViewController::static_class() is Some(_) else {
    return None
  }
  Some(@Objc2Runtime.MainThreadMarker::assert_main())
}

///|
test "using types" {
  let cls : @TVUIKit.Class = @Objc2Runtime.class_get(b"NSObject")
  ignore(cls)
}

///|
test "TVDigitEntryViewController configuration" {
  guard tv_mtm() is Some(mtm) else { return }
  let vc = need(@TVUIKit.TVDigitEntryViewController::new_on_main(mtm), "TVDigitEntryViewController")
  vc.set_number_of_digits(6UL)
  assert_eq(vc.number_of_digits(), 6UL)
  vc.set_secure_digit_entry(true)
  assert_true(vc.is_secure_digit_entry())
  vc.set_title_text(Some(ns("Enter PIN")))
  vc.set_prompt_text(Some(ns("Six digits")))
  assert_eq(need(vc.title_text(), "titleText").to_str(), "Enter PIN")
  assert_eq(need(vc.prompt_text(), "promptText").to_str(), "Six digits")
  vc.set_title_text(None)
  assert_true(vc.title_text() is None)
}

///|
test "TVCaptionButtonView, TVPosterView, TVCardView properties" {
  guard tv_mtm() is Some(mtm) else { return }
  let cap = need(@TVUIKit.TVCaptionButtonView::new_on_main(mtm), "TVCaptionButtonView")
  cap.set_content_text(Some(ns("Play")))
  cap.set_motion_direction(@TVUIKit.TVCaptionButtonViewMotionDirectionHorizontal)
  assert_eq(need(cap.content_text(), "contentText").to_str(), "Play")
  assert_eq(cap.motion_direction(), @TVUIKit.TVCaptionButtonViewMotionDirectionHorizontal)

  let poster = need(
    need(@TVUIKit.TVPosterView::alloc_on_main(mtm), "alloc").init_with_image(None),
    "TVPosterView",
  )
  poster.set_title(Some(ns("Moon")))
  poster.set_subtitle(Some(ns("2026")))
  assert_eq(need(poster.title(), "title").to_str(), "Moon")
  assert_eq(need(poster.subtitle(), "subtitle").to_str(), "2026")
  assert_true(poster.image() is None)

  let card = need(@TVUIKit.TVCardView::new_on_main(mtm), "TVCardView")
  let red = need(@UIKit.UIColor::red_color(), "red")
  card.set_card_background_color(Some(red))
  assert_true(need(card.card_background_color(), "cardBackgroundColor") == red)
}

///|
test "TVLockupView struct properties and header / footer" {
  guard tv_mtm() is Some(mtm) else { return }
  let lockup = need(@TVUIKit.TVLockupView::new_on_main(mtm), "TVLockupView")
  lockup.set_content_size(@CoreFoundation.CGSize::new(300.0, 200.0))
  assert_eq(lockup.content_size(), @CoreFoundation.CGSize::new(300.0, 200.0))
  assert_eq(lockup.content_size().width, 300.0)
  let increase = @UIKit.NSDirectionalEdgeInsets::{
    top: 1.0,
    leading: 2.0,
    bottom: 3.0,
    trailing: 4.0,
  }
  lockup.set_focus_size_increase(increase)
  assert_eq(lockup.focus_size_increase(), increase)
  assert_true(lockup.content_view() is Some(_))
  let header = need(@TVUIKit.TVLockupHeaderFooterView::new_on_main(mtm), "header")
  header.set_shows_only_when_ancestor_focused(true)
  assert_true(header.shows_only_when_ancestor_focused())
  assert_true(header.title_label() is Some(_))
  lockup.set_header_view(Some(header))
  assert_true(need(lockup.header_view(), "headerView") == header)
  lockup.set_footer_view(None)
  assert_true(lockup.footer_view() is None)
}

///|
test "TVCollectionViewFullScreenLayout and layout attributes" {
  guard tv_mtm() is Some(_) else { return }
  let layout = need(@TVUIKit.TVCollectionViewFullScreenLayout::new(), "layout")
  layout.set_interitem_spacing(24.0)
  layout.set_mask_amount(0.5)
  layout.set_corner_radius(12.0)
  layout.set_parallax_factor(0.75)
  layout.set_mask_inset(@UIKit.UIEdgeInsets::new(10.0, 20.0, 30.0, 40.0))
  assert_eq(layout.interitem_spacing(), 24.0)
  assert_eq(layout.mask_amount(), 0.5)
  assert_eq(layout.corner_radius(), 12.0)
  assert_eq(layout.parallax_factor(), 0.75)
  assert_eq(
    layout.mask_inset(),
    @UIKit.UIEdgeInsets::new(10.0, 20.0, 30.0, 40.0),
  )

  let path = need(@UIKit.ns_index_path_index_path_for_item_in_section(3L, 1L), "NSIndexPath")
  let attrs = need(
    @TVUIKit.TVCollectionViewFullScreenLayoutAttributes::layout_attributes_for_cell_with_index_path(path),
    "layoutAttributesForCellWithIndexPath:",
  )
  attrs.set_normalized_position(-0.5)
  attrs.set_mask_amount(0.25)
  attrs.set_corner_radius(8.0)
  attrs.set_parallax_offset(16.0)
  attrs.set_content_bleed(@UIKit.UIEdgeInsets::new(1.0, 2.0, 3.0, 4.0))
  assert_eq(attrs.normalized_position(), -0.5)
  assert_eq(attrs.mask_amount(), 0.25)
  assert_eq(attrs.corner_radius(), 8.0)
  assert_eq(attrs.parallax_offset(), 16.0)
  assert_eq(
    attrs.content_bleed(),
    @UIKit.UIEdgeInsets::new(1.0, 2.0, 3.0, 4.0),
  )
}