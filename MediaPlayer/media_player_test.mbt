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
  let center = need(
    @MediaPlayer.MPNowPlayingInfoCenter::default_center(),
    "defaultCenter",
  )
  match @MediaPlayer.MPNowPlayingInfoCenter::description() {
    None => abort("description")
    Some(s) => assert_true(s.length() > 0UL)
  }
  // playbackState is macOS / Catalyst only.
  if center.as_nsobject().responds_to_selector(@Objc2Runtime.sel_register(b"setPlaybackState:")) {
    center.set_playback_state(@MediaPlayer.MPNowPlayingPlaybackStatePaused)
    assert_eq(center.playback_state(), @MediaPlayer.MPNowPlayingPlaybackStatePaused)
  }
}

///|
test "MPNowPlayingInfoCenter nowPlayingInfo round-trip" {
  let center = need(
    @MediaPlayer.MPNowPlayingInfoCenter::default_center(),
    "defaultCenter",
  )
  let title_key = need(@MediaPlayer.mp_media_item_property_title(), "title key")
  let artist_key = need(@MediaPlayer.mp_media_item_property_artist(), "artist key")
  let duration_key = need(
    @MediaPlayer.mp_media_item_property_playback_duration(),
    "duration key",
  )
  let rate_key = need(
    @MediaPlayer.mp_now_playing_info_property_playback_rate(),
    "rate key",
  )
  let info = @Foundation.NSDictionary::of_pairs([
    (title_key, ns("Moonlight Sonata").as_nsobject()),
    (artist_key, ns("Beethoven").as_nsobject()),
    (duration_key, need(@Foundation.NSNumber::new_f64(321.5), "dur").as_nsobject()),
    (rate_key, need(@Foundation.NSNumber::new_f64(1.0), "rate").as_nsobject()),
  ])
  center.set_now_playing_info(Some(info))
  let back = need(center.now_playing_info(), "nowPlayingInfo")
  let title : @Foundation.NSString = need(back.get_as(title_key), "title")
  assert_eq(title.to_str(), "Moonlight Sonata")
  let artist : @Foundation.NSString = need(back.get_as(artist_key), "artist")
  assert_eq(artist.to_str(), "Beethoven")
  let dur : @Foundation.NSNumber = need(back.get_as(duration_key), "duration")
  assert_eq(dur.as_f64(), 321.5)
  center.set_now_playing_info(None)
  assert_true(center.now_playing_info() is None)
}

///|
test "MPRemoteCommandCenter command configuration round-trip" {
  let cc = need(
    @MediaPlayer.MPRemoteCommandCenter::shared_command_center(),
    "sharedCommandCenter",
  )
  let skip = need(cc.skip_forward_command(), "skipForwardCommand")
  skip.set_preferred_intervals(
    @Foundation.NSArrayOf::from_array([
      need(@Foundation.NSNumber::new_f64(15.0), "15"),
      need(@Foundation.NSNumber::new_f64(30.0), "30"),
    ]),
  )
  let intervals = need(skip.preferred_intervals(), "preferredIntervals")
  assert_eq(intervals.len(), 2)
  let second : @Foundation.NSNumber = need(intervals.get_as(1), "interval[1]")
  assert_eq(second.as_f64(), 30.0)

  let rating = need(cc.rating_command(), "ratingCommand")
  rating.set_minimum_rating(1.0)
  rating.set_maximum_rating(5.0)
  assert_eq(rating.minimum_rating(), 1.0)
  assert_eq(rating.maximum_rating(), 5.0)

  let rate = need(cc.change_playback_rate_command(), "changePlaybackRateCommand")
  rate.set_supported_playback_rates(
    @Foundation.NSArrayOf::from_array([
      need(@Foundation.NSNumber::new_f64(0.5), "0.5"),
      need(@Foundation.NSNumber::new_f64(1.0), "1"),
      need(@Foundation.NSNumber::new_f64(2.0), "2"),
    ]),
  )
  assert_eq(need(rate.supported_playback_rates(), "rates").len(), 3)

  let play = need(cc.play_command(), "playCommand")
  play.set_enabled(false)
  assert_false(play.is_enabled())
  play.set_enabled(true)
  assert_true(play.is_enabled())
  // The upcast reaches the same command object.
  skip.as_mpremotecommand().set_enabled(false)
  assert_false(need(cc.skip_forward_command(), "skip").as_mpremotecommand().is_enabled())
  skip.as_mpremotecommand().set_enabled(true)
}

///|
test "MPNowPlayingInfoLanguageOption and group" {
  let characteristic = need(
    @MediaPlayer.mp_language_option_characteristic_is_main_program_content(),
    "characteristic",
  )
  let english = need(
    need(@MediaPlayer.MPNowPlayingInfoLanguageOption::alloc(), "alloc").init_with_type_language_tag_characteristics_display_name_identifier(
      @MediaPlayer.MPNowPlayingInfoLanguageOptionTypeAudible,
      ns("en"),
      Some(@Foundation.NSArrayOf::from_array([characteristic])),
      ns("English"),
      ns("audio-en"),
    ),
    "language option",
  )
  assert_eq(english.language_option_type(), @MediaPlayer.MPNowPlayingInfoLanguageOptionTypeAudible)
  assert_eq(need(english.language_tag(), "tag").to_str(), "en")
  assert_eq(need(english.display_name(), "displayName").to_str(), "English")
  assert_eq(need(english.identifier(), "identifier").to_str(), "audio-en")
  assert_eq(need(english.language_option_characteristics(), "chars").len(), 1)
  assert_false(english.is_automatic_legible_language_option())

  let group = need(
    need(@MediaPlayer.MPNowPlayingInfoLanguageOptionGroup::alloc(), "alloc").init_with_language_options_default_language_option_allow_empty_selection(
      @Foundation.NSArrayOf::from_array([english]),
      Some(english),
      true,
    ),
    "group",
  )
  assert_eq(need(group.language_options(), "options").len(), 1)
  assert_true(group.allow_empty_selection())
  assert_eq(
    need(need(group.default_language_option(), "default").identifier(), "id").to_str(),
    "audio-en",
  )
}

///|
test "MPMediaPropertyPredicate keeps property, value, and comparison" {
  let title_key = need(@MediaPlayer.mp_media_item_property_title(), "title key")
  let pred = need(
    @MediaPlayer.MPMediaPropertyPredicate::predicate_with_value_for_property_comparison_type(
      Some(ns("Sonata").as_nsobject()),
      title_key,
      @MediaPlayer.MPMediaPredicateComparisonContains,
    ),
    "predicate",
  )
  assert_eq(need(pred.property(), "property").to_str(), title_key.to_str())
  let v : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(pred.value(), "value")),
    "cast value",
  )
  assert_eq(v.to_str(), "Sonata")
  assert_eq(pred.comparison_type(), @MediaPlayer.MPMediaPredicateComparisonContains)
  let eq = need(
    @MediaPlayer.MPMediaPropertyPredicate::predicate_with_value_for_property(
      Some(need(@Foundation.NSNumber::number_with_unsigned_long_long(@MediaPlayer.MPMediaType::music().bits().reinterpret_as_uint64()), "music").as_nsobject()),
      need(@MediaPlayer.mp_media_item_property_media_type(), "media type"),
    ),
    "eq predicate",
  )
  assert_eq(eq.comparison_type(), @MediaPlayer.MPMediaPredicateComparisonEqualTo)
}

///|
test "MediaPlayer constants match headers" {
  assert_eq(need(@MediaPlayer.mp_media_item_property_title(), "title").to_str(), "title")
  assert_eq(need(@MediaPlayer.mp_media_item_property_artist(), "artist").to_str(), "artist")
  assert_eq(
    need(@MediaPlayer.mp_now_playing_info_property_playback_rate(), "rate").to_str(),
    "MPNowPlayingInfoPropertyPlaybackRate",
  )
  assert_eq(@MediaPlayer.MPMediaType::any_audio().bits(), 0xFFL)
  assert_eq(@MediaPlayer.MPMediaType::any_video().bits(), 0xFF00L)
  assert_eq(@MediaPlayer.MPNowPlayingPlaybackStateInterrupted, 4UL)
  assert_eq(@MediaPlayer.MPNowPlayingInfoMediaTypeVideo, 2UL)
}