///|
/// Black-box MediaPlayer. No objc2 `src/tests` (lib.rs only). Offline and
/// prompt-free: now-playing info dictionary round-trip, remote command
/// center command configuration, language options / groups, media property
/// predicates, and constants. The media library (`MPMediaQuery.items`,
/// `MPMediaLibrary`) is never touched: it triggers a TCC prompt on iOS.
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
test "MPNowPlayingInfoCenter default" {
  let center = @MediaPlayer.MPNowPlayingInfoCenter::default_center()
  match @MediaPlayer.MPNowPlayingInfoCenter::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0)
  }
  // playbackState is macOS / Catalyst only.
  if center
    .as_nsobject()
    .responds_to_selector(@Objc2Runtime.sel_register(b"setPlaybackState:")) {
    center.set_playback_state(@MediaPlayer.MPNowPlayingPlaybackStatePaused)
    assert_eq(
      center.playback_state(),
      @MediaPlayer.MPNowPlayingPlaybackStatePaused,
    )
  }
}

///|
test "MPNowPlayingInfoCenter nowPlayingInfo round-trip" {
  let center = @MediaPlayer.MPNowPlayingInfoCenter::default_center()
  let title_key = ns(
    need(@MediaPlayer.mp_media_item_property_title(), "title key"),
  )
  let artist_key = ns(
    need(@MediaPlayer.mp_media_item_property_artist(), "artist key"),
  )
  let duration_key = ns(
    need(
      @MediaPlayer.mp_media_item_property_playback_duration(),
      "duration key",
    ),
  )
  let rate_key = ns(
    need(@MediaPlayer.mp_now_playing_info_property_playback_rate(), "rate key"),
  )
  let info = @Foundation.NSDictionary::of_pairs([
    (title_key, ns("Moonlight Sonata").as_nsobject()),
    (artist_key, ns("Beethoven").as_nsobject()),
    (duration_key, @Foundation.NSNumber::new_f64(321.5).as_nsobject()),
    (rate_key, @Foundation.NSNumber::new_f64(1.0).as_nsobject()),
  ])
  center.set_now_playing_info(Some(info))
  let back = need(center.now_playing_info(), "nowPlayingInfo")
  let title : @Foundation.NSString = need(back.get_as(title_key), "title")
  assert_eq(title.to_string(), "Moonlight Sonata")
  let artist : @Foundation.NSString = need(back.get_as(artist_key), "artist")
  assert_eq(artist.to_string(), "Beethoven")
  let dur : @Foundation.NSNumber = need(back.get_as(duration_key), "duration")
  assert_eq(dur.as_f64(), 321.5)
  center.set_now_playing_info(None)
  assert_true(center.now_playing_info() is None)
}

///|
test "MPRemoteCommandCenter command configuration round-trip" {
  let cc = @MediaPlayer.MPRemoteCommandCenter::shared_command_center()
  let skip = cc.skip_forward_command()
  skip.set_preferred_intervals(
    @Foundation.NSArrayOf::from_array([
      @Foundation.NSNumber::new_f64(15.0),
      @Foundation.NSNumber::new_f64(30.0),
    ]),
  )
  let intervals = skip.preferred_intervals()
  assert_eq(intervals.len(), 2)
  let second : @Foundation.NSNumber = need(intervals.get_as(1), "interval[1]")
  assert_eq(second.as_f64(), 30.0)

  let rating = cc.rating_command()
  rating.set_minimum_rating(1.0)
  rating.set_maximum_rating(5.0)
  assert_eq(rating.minimum_rating(), 1.0)
  assert_eq(rating.maximum_rating(), 5.0)

  let rate = cc.change_playback_rate_command()
  rate.set_supported_playback_rates(
    @Foundation.NSArrayOf::from_array([
      @Foundation.NSNumber::new_f64(0.5),
      @Foundation.NSNumber::new_f64(1.0),
      @Foundation.NSNumber::new_f64(2.0),
    ]),
  )
  assert_eq(rate.supported_playback_rates().len(), 3)

  let play = cc.play_command()
  play.set_enabled(false)
  assert_false(play.is_enabled())
  play.set_enabled(true)
  assert_true(play.is_enabled())
  // The upcast reaches the same command object.
  skip.as_mpremotecommand().set_enabled(false)
  assert_false(cc.skip_forward_command().as_mpremotecommand().is_enabled())
  skip.as_mpremotecommand().set_enabled(true)
}

///|
test "MPNowPlayingInfoLanguageOption and group" {
  let characteristic = need(
    @MediaPlayer.mp_language_option_characteristic_is_main_program_content(),
    "characteristic",
  )
  let english = @MediaPlayer.MPNowPlayingInfoLanguageOption::alloc().init_with_type(
    @MediaPlayer.MPNowPlayingInfoLanguageOptionTypeAudible,
    language_tag=ns("en"),
    characteristics=Some(
      @Foundation.NSArrayOf::from_array([ns(characteristic)]),
    ),
    display_name=ns("English"),
    identifier=ns("audio-en"),
  )
  assert_eq(
    english.language_option_type(),
    @MediaPlayer.MPNowPlayingInfoLanguageOptionTypeAudible,
  )
  assert_eq(need(english.language_tag(), "tag"), "en")
  assert_eq(need(english.display_name(), "displayName"), "English")
  assert_eq(need(english.identifier(), "identifier"), "audio-en")
  assert_eq(need(english.language_option_characteristics(), "chars").len(), 1)
  assert_false(english.is_automatic_legible_language_option())

  let group = @MediaPlayer.MPNowPlayingInfoLanguageOptionGroup::alloc().init_with_language_options(
    @Foundation.NSArrayOf::from_array([english]),
    default_language_option=Some(english),
    allow_empty_selection=true,
  )
  assert_eq(group.language_options().len(), 1)
  assert_true(group.allow_empty_selection())
  assert_eq(
    need(need(group.default_language_option(), "default").identifier(), "id"),
    "audio-en",
  )
}

///|
test "MPMediaPropertyPredicate keeps property, value, and comparison" {
  let title_key = need(@MediaPlayer.mp_media_item_property_title(), "title key")
  let pred = @MediaPlayer.MPMediaPropertyPredicate::predicate_with_value_for_property_comparison_type(
    Some(ns("Sonata").as_nsobject()),
    title_key,
    @MediaPlayer.MPMediaPredicateComparisonContains,
  )
  assert_eq(pred.property(), title_key)
  let v : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(pred.value(), "value")),
    "cast value",
  )
  assert_eq(v.to_string(), "Sonata")
  assert_eq(
    pred.comparison_type(),
    @MediaPlayer.MPMediaPredicateComparisonContains,
  )
  let eq = @MediaPlayer.MPMediaPropertyPredicate::predicate_with_value(
    Some(
      @Foundation.NSNumber::number_with_unsigned_long_long(
        @MediaPlayer.MPMediaType::music().bits().reinterpret_as_uint64(),
      ).as_nsobject(),
    ),
    for_property=need(
      @MediaPlayer.mp_media_item_property_media_type(),
      "media type",
    ),
  )
  assert_eq(
    eq.comparison_type(),
    @MediaPlayer.MPMediaPredicateComparisonEqualTo,
  )
}

///|
test "MediaPlayer constants match headers" {
  assert_eq(need(@MediaPlayer.mp_media_item_property_title(), "title"), "title")
  assert_eq(
    need(@MediaPlayer.mp_media_item_property_artist(), "artist"),
    "artist",
  )
  assert_eq(
    need(@MediaPlayer.mp_now_playing_info_property_playback_rate(), "rate"),
    "MPNowPlayingInfoPropertyPlaybackRate",
  )
  assert_eq(@MediaPlayer.MPMediaType::any_audio().bits(), 0xFFL)
  assert_eq(@MediaPlayer.MPMediaType::any_video().bits(), 0xFF00L)
  assert_eq(@MediaPlayer.MPNowPlayingPlaybackStateInterrupted, 4UL)
  assert_eq(@MediaPlayer.MPNowPlayingInfoMediaTypeVideo, 2UL)
}
