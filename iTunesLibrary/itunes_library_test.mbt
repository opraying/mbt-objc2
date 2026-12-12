///|
/// Black-box iTunesLibrary (macOS only). No upstream objc2 `src/tests`.
/// Live tests exercise `ITLibAlbum` / `ITLibArtist` instance allocation,
/// property defaults, `T::cast` round-trips, class hierarchy, selector
/// metadata, `ITLibMediaItemProperty*` extern symbol constants, enum values,
/// and `+[ITLibrary libraryWithAPIVersion:error:]` (which exercises a full
/// library round-trip when Media & Apple Music TCC + `AMPLibraryAgent` are
/// active, and validates structured `CocoaError` handling otherwise).
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "ITLibAlbum and ITLibArtist defaults are empty" {
  guard @iTunesLibrary.ITLibAlbum::static_class() is Some(_) else { return }
  let album = @iTunesLibrary.ITLibAlbum::new()
  assert_true(album.title() is None)
  assert_true(album.artist() is None)
  assert_true(album.persistent_id() is None)
  assert_eq(album.disc_count(), 0UL)
  assert_eq(album.disc_number(), 0UL)
  assert_eq(album.track_count(), 0UL)
  assert_eq(album.rating(), 0L)
  assert_false(album.is_compilation())
  assert_false(album.is_gapless())
  assert_false(album.is_rating_computed())
  assert_true(album.album_artist() is None)
  assert_true(album.sort_album_artist() is None)
  let artist = @iTunesLibrary.ITLibArtist::new()
  assert_true(artist.name() is None)
  assert_true(artist.sort_name() is None)
  assert_true(artist.persistent_id() is None)
  // T::cast round-trip via NSObject
  let album_obj = album.as_nsobject()
  assert_true(@iTunesLibrary.ITLibAlbum::cast(album_obj) is Some(_))
  assert_true(@iTunesLibrary.ITLibArtist::cast(album_obj) is None)
  let artist_obj = artist.as_nsobject()
  assert_true(@iTunesLibrary.ITLibArtist::cast(artist_obj) is Some(_))
  assert_true(@iTunesLibrary.ITLibAlbum::cast(artist_obj) is None)
}

///|
test "ITLibMediaItem property keys" {
  guard @iTunesLibrary.ITLibAlbum::static_class() is Some(_) else { return }
  let s = fn(o : String?, what : String) { need(o, what) }
  assert_eq(
    s(
      @iTunesLibrary.it_lib_media_entity_property_persistent_id(),
      "PersistentID",
    ),
    "PersistentID",
  )
  assert_eq(
    s(@iTunesLibrary.it_lib_media_item_property_album_title(), "AlbumTitle"),
    "AlbumTitle",
  )
  assert_eq(
    s(@iTunesLibrary.it_lib_media_item_property_artist_name(), "Artist"),
    "Artist",
  )
  assert_eq(
    s(@iTunesLibrary.it_lib_media_item_property_video_is_hd(), "VideoIsHD"),
    "VideoIsHD",
  )
}

///|
test "iTunesLibrary enum values match the SDK headers" {
  assert_eq(@iTunesLibrary.ITLibArtworkFormatPNG, 5UL)
  assert_eq(@iTunesLibrary.ITLibArtworkFormatPICT, 8UL)
  assert_eq(@iTunesLibrary.ITLibMediaItemMediaKindSong, 2UL)
  assert_eq(@iTunesLibrary.ITLibMediaItemMediaKindHomeVideo, 12UL)
  assert_eq(@iTunesLibrary.ITLibMediaItemMediaKindAlertTone, 21UL)
  assert_eq(@iTunesLibrary.ITLibMediaItemLyricsContentRatingClean, 2UL)
}

///|
test "iTunesLibrary class hierarchy and selector metadata" {
  guard @iTunesLibrary.ITLibrary::static_class() is Some(_) else { return }
  assert_true(@iTunesLibrary.ITLibMediaItem::static_class() is Some(_))
  assert_true(@iTunesLibrary.ITLibPlaylist::static_class() is Some(_))
  assert_true(@iTunesLibrary.ITLibArtwork::static_class() is Some(_))
  assert_true(
    @iTunesLibrary.ITLibMediaItem::is_subclass_of_class(
      @iTunesLibrary.ITLibMediaEntity::class(),
    ),
  )
  assert_true(
    @iTunesLibrary.ITLibPlaylist::is_subclass_of_class(
      @iTunesLibrary.ITLibMediaEntity::class(),
    ),
  )
  assert_true(
    @iTunesLibrary.ITLibrary::instances_respond_to_selector(
      @Objc2Runtime.sel_register(b"allMediaItems"),
    ),
  )
}

///|
/// Full round-trip once Media & Apple Music access works; otherwise skip.
test "ITLibrary library round-trip (needs Media & Apple Music access)" {
  guard @iTunesLibrary.ITLibrary::static_class() is Some(_) else { return }
  // Headless CI: the synchronous XPC call to AMPLibraryAgent never replies
  // (no GUI session to show the Media & Apple Music TCC prompt), so the
  // test binary hangs. Opt in with OBJC2_LIVE_MEDIA=1.
  if @env.get_env_var("CI") is Some(_) &&
    @env.get_env_var("OBJC2_LIVE_MEDIA") is None {
    println("skip: ITLibrary round-trip needs a GUI session (CI)")
    return
  }
  let lib = try
    @iTunesLibrary.ITLibrary::library_with_api_version("1.0")
  catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_true(e.domain().length() > 0)
      println(
        "skip: ITLibrary unavailable (\{e.domain()} \{e.code()}: \{e.message()}). Grant Media & Apple Music to the app that runs the tests (System Settings > Privacy & Security > Media & Apple Music) and run from a GUI session.",
      )
      return
    }
    e => fail("unexpected \{e}")
  } noraise {
    lib => lib
  }
  assert_eq(lib.api_major_version(), 1UL)
  assert_true(lib.application_version().length() > 0)
  let items = lib.all_media_items()
  let playlists = lib.all_playlists()
  // Every library has the primary (Library) playlist.
  let mut primary = false
  for i in 0..<playlists.len() {
    let pl : @iTunesLibrary.ITLibPlaylist = need(playlists.get(i), "playlist")
    assert_true(pl.name().length() > 0)
    ignore(pl.as_itlibmediaentity().persistent_id())
    if pl.is_primary() {
      primary = true
    }
  }
  assert_true(primary)
  if items.len() > 0 {
    let item = @iTunesLibrary.ITLibMediaItem::from_object(
      need(items.get(0), "item").as_object(),
    )
    let entity = item.as_itlibmediaentity()
    let pid = entity.persistent_id()
    // valueForProperty: agrees with the typed getter.
    let via_kvc = need(
      entity.value_for_property(
        need(
          @iTunesLibrary.it_lib_media_entity_property_persistent_id(),
          "PersistentID",
        ),
      ),
      "valueForProperty",
    )
    assert_true(via_kvc.is_equal(pid.as_nsobject()))
    assert_true(item.media_kind().0 >= 0UL)
  }
}
