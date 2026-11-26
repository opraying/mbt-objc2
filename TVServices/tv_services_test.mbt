///|
/// Black-box TVServices. No objc2 `src/tests` (lib.rs only). The Top Shelf
/// model (`TVTopShelfItem` / `TVTopShelfSectionedItem` /
/// `TVTopShelfCarouselItem` / `TVTopShelfAction` / `TVTopShelfNamedAttribute`
/// / `TVTopShelfItemCollection` / `TVTopShelfSectionedContent` /
/// `TVTopShelfInsetContent` / `TVTopShelfCarouselContent`), the legacy
/// `TVContentIdentifier` / `TVContentItem`, `TVAppProfileDescriptor`, and
/// the CGSize class getters round-trip in the tvOS Simulator. Other platforms
/// do not register the classes and the live tests return early. Subclasses
/// use the inherited `init_with_identifier` (typed as the subclass). No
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
fn url(s : String) -> @Foundation.NSURL {
  need(@Foundation.NSURL::url_with_string(ns(s)), s)
}

///|
fn on_tvos() -> Bool {
  @TVServices.TVTopShelfItem::static_class() is Some(_)
}

///|
test "TVServices Object wrap" {
  let obj = @Foundation.NSObject::new()
  let o : @TVServices.Object = obj.as_object()
  let back = @Foundation.NSObject::from_object(o)
  assert_true(obj.is_equal(back))
}

///|
test "TVServices enum values match the SDK headers" {
  assert_eq(@TVServices.TVTopShelfContentStyleInset, 1L)
  assert_eq(@TVServices.TVTopShelfContentStyleSectioned, 2L)
  assert_eq(@TVServices.TVTopShelfSectionedItemImageShapeSquare, 0L)
  assert_eq(@TVServices.TVTopShelfSectionedItemImageShapePoster, 1L)
  assert_eq(@TVServices.TVTopShelfSectionedItemImageShapeHDTV, 2L)
  assert_eq(@TVServices.TVTopShelfCarouselContentStyleActions, 0L)
  assert_eq(@TVServices.TVTopShelfCarouselContentStyleDetails, 1L)
  assert_eq(
    @TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k().bits(),
    2L,
  )
}

///|
test "TVTopShelfSectionedItem, actions, image URLs, collection, sectioned content" {
  guard on_tvos() else { return }
  let item = @TVServices.TVTopShelfSectionedItem::alloc().init_with_identifier(
    ns("episode-1"),
  )
  let base = item.as_tvtopshelfitem()
  assert_eq(base.identifier(), "episode-1")
  item.as_tvtopshelfobject().set_title(Some(ns("Pilot")))
  assert_eq(need(item.as_tvtopshelfobject().title(), "title"), "Pilot")
  item.set_image_shape(@TVServices.TVTopShelfSectionedItemImageShapeHDTV)
  assert_eq(
    item.image_shape(),
    @TVServices.TVTopShelfSectionedItemImageShapeHDTV,
  )
  item.set_playback_progress(0.25)
  assert_eq(item.playback_progress(), 0.25)

  let play = @TVServices.TVTopShelfAction::alloc().init_with_url(
    url("moonapp://play/1"),
  )
  base.set_play_action(Some(play))
  base.set_display_action(
    Some(
      @TVServices.TVTopShelfAction::alloc().init_with_url(
        url("moonapp://show/1"),
      ),
    ),
  )
  assert_eq(
    need(need(base.play_action(), "playAction").url().absolute_string(), "abs"),
    "moonapp://play/1",
  )
  assert_eq(
    need(
      need(base.display_action(), "displayAction").url().absolute_string(),
      "abs",
    ),
    "moonapp://show/1",
  )
  base.set_image_url(
    image_url=url("https://example.com/1x.png"),
    for_traits=@TVServices.TVTopShelfItemImageTraits::screen_scale1x(),
  )
  base.set_image_url(
    image_url=url("https://example.com/2x.png"),
    for_traits=@TVServices.TVTopShelfItemImageTraits::screen_scale2x(),
  )
  assert_eq(
    need(
      need(
        base.image_url_for_traits(
          @TVServices.TVTopShelfItemImageTraits::screen_scale2x(),
        ),
        "2x",
      ).absolute_string(),
      "abs",
    ),
    "https://example.com/2x.png",
  )
  assert_eq(
    need(
      need(
        base.image_url_for_traits(
          @TVServices.TVTopShelfItemImageTraits::screen_scale1x(),
        ),
        "1x",
      ).absolute_string(),
      "abs",
    ),
    "https://example.com/1x.png",
  )

  let items = @Foundation.NSArrayOf::from_array([item.as_tvtopshelfitem()])
  let section = @TVServices.TVTopShelfItemCollection::alloc().init_with_items(
    items,
  )
  section.as_tvtopshelfobject().set_title(Some(ns("Season 1")))
  assert_eq(section.items().len(), 1)
  let content = @TVServices.TVTopShelfSectionedContent::alloc().init_with_sections(
    @Foundation.NSArray::from_objects([section.as_nsobject()]),
  )
  let sections = content.sections()
  assert_eq(sections.len(), 1L)
  let s0 = @TVServices.TVTopShelfItemCollection::from_object(
    need(sections.get(0L), "s0").as_object(),
  )
  assert_eq(need(s0.as_tvtopshelfobject().title(), "section title"), "Season 1")
  let first = @TVServices.TVTopShelfSectionedItem::from_object(
    need(s0.items().get(0), "item0").as_object(),
  )
  assert_eq(first.playback_progress(), 0.25)
}

///|
test "TVTopShelf CGSize class getters" {
  guard on_tvos() else { return }
  let square = @TVServices.TVTopShelfSectionedContent::image_size_for_image_shape(
    @TVServices.TVTopShelfSectionedItemImageShapeSquare,
  )
  let poster = @TVServices.TVTopShelfSectionedContent::image_size_for_image_shape(
    @TVServices.TVTopShelfSectionedItemImageShapePoster,
  )
  let hdtv = @TVServices.TVTopShelfSectionedContent::image_size_for_image_shape(
    @TVServices.TVTopShelfSectionedItemImageShapeHDTV,
  )
  assert_true(square.width > 0.0 && square.width == square.height)
  assert_true(poster.width > 0.0 && poster.height > poster.width)
  assert_true(hdtv.height > 0.0 && hdtv.width > hdtv.height)
  let inset = @TVServices.TVTopShelfInsetContent::image_size()
  assert_true(inset.width > inset.height && inset.height > 0.0)
}

///|
test "TVTopShelfCarouselItem details, named attributes, carousel content" {
  guard on_tvos() else { return }
  let item = @TVServices.TVTopShelfCarouselItem::alloc().init_with_identifier(
    ns("movie-42"),
  )
  item.set_context_title(Some(ns("Featured")))
  item.set_summary(Some(ns("A language for the cloud and edge.")))
  item.set_genre(Some(ns("Documentary")))
  item.set_duration(5400.0)
  item.set_media_options(
    @TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k() |
    @TVServices.TVTopShelfCarouselItemMediaOptions::audio_dolby_atmos(),
  )
  let attr = @TVServices.TVTopShelfNamedAttribute::alloc().init_with_name(
    ns("Starring"),
    values=@Foundation.NSArrayOf::from_array([ns("Ada"), ns("Grace")]),
  )
  assert_eq(attr.name(), "Starring")
  assert_eq(attr.values().len(), 2)
  item.set_named_attributes(@Foundation.NSArrayOf::from_array([attr]))

  assert_eq(need(item.context_title(), "contextTitle"), "Featured")
  assert_eq(
    need(item.summary(), "summary"),
    "A language for the cloud and edge.",
  )
  assert_eq(need(item.genre(), "genre"), "Documentary")
  assert_eq(item.duration(), 5400.0)
  assert_eq(
    item.media_options(),
    @TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k() |
    @TVServices.TVTopShelfCarouselItemMediaOptions::audio_dolby_atmos(),
  )
  assert_eq(item.named_attributes().len(), 1)

  let content = @TVServices.TVTopShelfCarouselContent::alloc().init_with_style(
    @TVServices.TVTopShelfCarouselContentStyleDetails,
    items=@Foundation.NSArrayOf::from_array([item]),
  )
  assert_eq(content.style(), @TVServices.TVTopShelfCarouselContentStyleDetails)
  assert_eq(content.items().len(), 1)
}

///|
test "TVContentIdentifier / TVContentItem and TVAppProfileDescriptor" {
  guard on_tvos() else { return }
  let show = @TVServices.TVContentIdentifier::alloc().init_with_identifier(
    ns("show"),
  )
  let ep = @TVServices.TVContentIdentifier::alloc().init_with_identifier(
    ns("ep-1"),
    container=show,
  )
  assert_eq(ep.identifier(), "ep-1")
  assert_eq(need(ep.container(), "container").identifier(), "show")
  assert_true(show.container() is None)

  let content = @TVServices.TVContentItem::alloc().init_with_content_identifier(
    ep,
  )
  content.set_title(Some(ns("Episode 1")))
  content.set_image_shape(@TVServices.TVContentItemImageShapeWide)
  content.set_duration(Some(@Foundation.NSNumber::number_with_double(1800.0)))
  content.set_badge_count(Some(@Foundation.NSNumber::number_with_long_long(3L)))
  assert_eq(need(content.title(), "title"), "Episode 1")
  assert_eq(content.image_shape(), @TVServices.TVContentItemImageShapeWide)
  assert_eq(need(content.duration(), "duration").double_value(), 1800.0)
  assert_eq(need(content.badge_count(), "badgeCount").long_long_value(), 3L)

  let profile = @TVServices.TVAppProfileDescriptor::alloc().init_with_name(
    ns("Kids"),
  )
  assert_eq(profile.name(), "Kids")
  profile.set_name(ns("Adults"))
  assert_eq(profile.name(), "Adults")
}
