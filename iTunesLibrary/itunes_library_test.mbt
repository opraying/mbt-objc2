///|
/// Black-box iTunesLibrary (macOS only). Stays `smoke`: every real object
/// comes from `+[ITLibrary libraryWithAPIVersion:error:]`, which needs the
/// Media & Apple Music (TCC) grant and the `com.apple.AMPLibraryAgent`
/// launchd agent in the user's GUI (Aqua) session. On this machine the test
/// runner lives in the launchd `Background` session and AMPLibraryAgent is
/// disabled, so the call fails with NSCocoaErrorDomain 4099 (XPC lookup of
/// `com.apple.amp.library.framework`) before TCC is even asked. The live
/// test below does a full library round-trip when the call succeeds and
/// skips with the error otherwise. Bare `ITLibArtwork` / `ITLibMediaEntity`
/// instances are framework-vended and crash when read, so only
/// `ITLibAlbum` / `ITLibArtist` defaults, the property-key strings, and
/// enum values are checked offline. Other platforms return early.
// port-status: smoke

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
  let album = need(@iTunesLibrary.ITLibAlbum::new(), "ITLibAlbum")
  assert_true(album.title() is None)
  assert_true(album.artist() is None)
  assert_true(album.persistent_id() is None)
  assert_eq(album.disc_count(), 0UL)
  assert_eq(album.track_count(), 0UL)
  assert_false(album.is_compilation())
  let artist = need(@iTunesLibrary.ITLibArtist::new(), "ITLibArtist")
  assert_true(artist.name() is None)
  assert_true(artist.persistent_id() is None)
}

///|
test "ITLibMediaItem property keys" {
  guard @iTunesLibrary.ITLibAlbum::static_class() is Some(_) else { return }
  let s = fn(o : @Foundation.NSString?, what : String) { need(o, what).to_str() }
  assert_eq(
    s(@iTunesLibrary.it_lib_media_entity_property_persistent_id(), "PersistentID"),
    "PersistentID",
  )
  assert_eq(s(@iTunesLibrary.it_lib_media_item_property_album_title(), "AlbumTitle"), "AlbumTitle")
  assert_eq(s(@iTunesLibrary.it_lib_media_item_property_artist_name(), "Artist"), "Artist")
  assert_eq(s(@iTunesLibrary.it_lib_media_item_property_video_is_hd(), "VideoIsHD"), "VideoIsHD")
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
  let lib = try
    @iTunesLibrary.ITLibrary::library_with_api_version_error(
      @Foundation.NSString::of("1.0"),
    )
  catch {
    @Objc2Runtime.Failed(_) as e => {
      println(
        "skip: ITLibrary unavailable (\{e.domain()} \{e.code()}: \{e.message()}). Grant Media & Apple Music to the app that runs the tests (System Settings > Privacy & Security > Media & Apple Music) and run from a GUI session.",
      )
      return
    }
    e => fail("unexpected \{e}")
  } noraise {
    Some(lib) => lib
    None => fail("libraryWithAPIVersion: nil without error")
  }
  assert_eq(lib.api_major_version(), 1UL)
  assert_true(need(lib.application_version(), "applicationVersion").to_str().length() > 0)
  let items = need(lib.all_media_items(), "allMediaItems")
  let playlists = need(lib.all_playlists(), "allPlaylists")
  // Every library has the primary (Library) playlist.
  let mut primary = false
  for i in 0..<playlists.len() {
    let pl : @iTunesLibrary.ITLibPlaylist = need(playlists.get(i), "playlist")
    assert_true(need(pl.name(), "playlist name").to_str().length() > 0)
    assert_true(pl.as_itlibmediaentity().persistent_id() is Some(_))
    if pl.is_primary() {
      primary = true
    }
  }
  assert_true(primary)
  if items.len() > 0 {
    let item = @iTunesLibrary.ITLibMediaItem::from_object(need(items.get(0), "item").as_object())
    let entity = item.as_itlibmediaentity()
    let pid = need(entity.persistent_id(), "persistentID")
    // valueForProperty: agrees with the typed getter.
    let via_kvc = need(
      entity.value_for_property(
        need(@iTunesLibrary.it_lib_media_entity_property_persistent_id(), "PersistentID"),
      ),
      "valueForProperty",
    )
    assert_true(via_kvc.is_equal(pid.as_nsobject()))
    assert_true(item.media_kind().0 >= 0UL)
  }
}