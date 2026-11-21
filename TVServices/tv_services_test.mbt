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
  let obj = need(@Foundation.NSObject::new(), "NSObject")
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
  assert_eq(@TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k().bits(), 2L)
}

///|
test "TVTopShelfSectionedItem, actions, image URLs, collection, sectioned content" {
  guard on_tvos() else { return }
  let item = need(
    need(@TVServices.TVTopShelfSectionedItem::alloc(), "alloc").init_with_identifier(
      ns("episode-1"),
    ),
    "initWithIdentifier:",
  )
  let base = item.as_tvtopshelfitem()
  assert_eq(need(base.identifier(), "identifier").to_str(), "episode-1")
  item.as_tvtopshelfobject().set_title(Some(ns("Pilot")))
  assert_eq(need(item.as_tvtopshelfobject().title(), "title").to_str(), "Pilot")
  item.set_image_shape(@TVServices.TVTopShelfSectionedItemImageShapeHDTV)
  assert_eq(item.image_shape(), @TVServices.TVTopShelfSectionedItemImageShapeHDTV)
  item.set_playback_progress(0.25)
  assert_eq(item.playback_progress(), 0.25)

  let play = need(
    need(@TVServices.TVTopShelfAction::alloc(), "alloc").init_with_url(url("moonapp://play/1")),
    "TVTopShelfAction",
  )
  base.set_play_action(Some(play))
  base.set_display_action(
    need(@TVServices.TVTopShelfAction::alloc(), "alloc").init_with_url(url("moonapp://show/1")),
  )
  assert_eq(
    need(need(need(base.play_action(), "playAction").url(), "url").absolute_string(), "abs").to_str(),
    "moonapp://play/1",
  )
  assert_eq(
    need(need(need(base.display_action(), "displayAction").url(), "url").absolute_string(), "abs").to_str(),
    "moonapp://show/1",
  )
  base.set_image_url_for_traits(
    image_url=url("https://example.com/1x.png"),
    traits=@TVServices.TVTopShelfItemImageTraits::screen_scale1x(),
  )
  base.set_image_url_for_traits(
    image_url=url("https://example.com/2x.png"),
    traits=@TVServices.TVTopShelfItemImageTraits::screen_scale2x(),
  )
  assert_eq(
    need(
      need(base.image_url_for_traits(@TVServices.TVTopShelfItemImageTraits::screen_scale2x()), "2x").absolute_string(),
      "abs",
    ).to_str(),
    "https://example.com/2x.png",
  )
  assert_eq(
    need(
      need(base.image_url_for_traits(@TVServices.TVTopShelfItemImageTraits::screen_scale1x()), "1x").absolute_string(),
      "abs",
    ).to_str(),
    "https://example.com/1x.png",
  )

  let items = @Foundation.NSArrayOf::from_array([item.as_tvtopshelfitem()])
  let section = need(
    need(@TVServices.TVTopShelfItemCollection::alloc(), "alloc").init_with_items(items),
    "TVTopShelfItemCollection",
  )
  section.as_tvtopshelfobject().set_title(Some(ns("Season 1")))
  assert_eq(need(section.items(), "items").len(), 1)
  let content = need(
    need(@TVServices.TVTopShelfSectionedContent::alloc(), "alloc").init_with_sections(
      need(@Foundation.NSArray::from_objects([section.as_nsobject()]), "sections"),
    ),
    "TVTopShelfSectionedContent",
  )
  let sections = need(content.sections(), "sections")
  assert_eq(sections.len(), 1L)
  let s0 = @TVServices.TVTopShelfItemCollection::from_object(need(sections.get(0L), "s0").as_object())
  assert_eq(need(s0.as_tvtopshelfobject().title(), "section title").to_str(), "Season 1")
  let first = @TVServices.TVTopShelfSectionedItem::from_object(
    need(need(s0.items(), "items").get(0), "item0").as_object(),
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
  let item = need(
    need(@TVServices.TVTopShelfCarouselItem::alloc(), "alloc").init_with_identifier(
      ns("movie-42"),
    ),
    "initWithIdentifier:",
  )
  item.set_context_title(Some(ns("Featured")))
  item.set_summary(Some(ns("A language for the cloud and edge.")))
  item.set_genre(Some(ns("Documentary")))
  item.set_duration(5400.0)
  item.set_media_options(
    @TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k() |
    @TVServices.TVTopShelfCarouselItemMediaOptions::audio_dolby_atmos(),
  )
  let attr = need(
    need(@TVServices.TVTopShelfNamedAttribute::alloc(), "alloc").init_with_name_values(
      ns("Starring"),
      @Foundation.NSArrayOf::from_array([ns("Ada"), ns("Grace")]),
    ),
    "TVTopShelfNamedAttribute",
  )
  assert_eq(need(attr.name(), "name").to_str(), "Starring")
  assert_eq(need(attr.values(), "values").len(), 2)
  item.set_named_attributes(@Foundation.NSArrayOf::from_array([attr]))

  assert_eq(need(item.context_title(), "contextTitle").to_str(), "Featured")
  assert_eq(need(item.summary(), "summary").to_str(), "A language for the cloud and edge.")
  assert_eq(need(item.genre(), "genre").to_str(), "Documentary")
  assert_eq(item.duration(), 5400.0)
  assert_eq(
    item.media_options(),
    @TVServices.TVTopShelfCarouselItemMediaOptions::video_resolution4_k() |
    @TVServices.TVTopShelfCarouselItemMediaOptions::audio_dolby_atmos(),
  )
  assert_eq(need(item.named_attributes(), "namedAttributes").len(), 1)

  let content = need(
    need(@TVServices.TVTopShelfCarouselContent::alloc(), "alloc").init_with_style_items(
      @TVServices.TVTopShelfCarouselContentStyleDetails,
      @Foundation.NSArrayOf::from_array([item]),
    ),
    "TVTopShelfCarouselContent",
  )
  assert_eq(content.style(), @TVServices.TVTopShelfCarouselContentStyleDetails)
  assert_eq(need(content.items(), "items").len(), 1)
}

///|
test "TVContentIdentifier / TVContentItem and TVAppProfileDescriptor" {
  guard on_tvos() else { return }
  let show = need(
    need(@TVServices.TVContentIdentifier::alloc(), "alloc").init_with_identifier_container(
      ns("show"),
    ),
    "show id",
  )
  let ep = need(
    need(@TVServices.TVContentIdentifier::alloc(), "alloc").init_with_identifier_container(
      ns("ep-1"),
      container=show,
    ),
    "episode id",
  )
  assert_eq(need(ep.identifier(), "identifier").to_str(), "ep-1")
  assert_eq(need(need(ep.container(), "container").identifier(), "container id").to_str(), "show")
  assert_true(show.container() is None)

  let content = need(
    need(@TVServices.TVContentItem::alloc(), "alloc").init_with_content_identifier(ep),
    "TVContentItem",
  )
  content.set_title(Some(ns("Episode 1")))
  content.set_image_shape(@TVServices.TVContentItemImageShapeWide)
  content.set_duration(@Foundation.NSNumber::number_with_double(1800.0))
  content.set_badge_count(@Foundation.NSNumber::number_with_long_long(3L))
  assert_eq(need(content.title(), "title").to_str(), "Episode 1")
  assert_eq(content.image_shape(), @TVServices.TVContentItemImageShapeWide)
  assert_eq(need(content.duration(), "duration").double_value(), 1800.0)
  assert_eq(need(content.badge_count(), "badgeCount").long_long_value(), 3L)

  let profile = need(
    need(@TVServices.TVAppProfileDescriptor::alloc(), "alloc").init_with_name(ns("Kids")),
    "TVAppProfileDescriptor",
  )
  assert_eq(need(profile.name(), "name").to_str(), "Kids")
  profile.set_name(ns("Adults"))
  assert_eq(need(profile.name(), "name").to_str(), "Adults")
}