///|
/// Black-box TVMLKit. No objc2 `src/tests` (lib.rs only). tvOS-only (and
/// deprecated) framework; in the tvOS Simulator the host-side model objects
/// round-trip without launching a TVML app: `TVApplicationControllerContext`
/// (URL, storage id, PiP flag, launch options), `TVPlaybackCustomEventUserInfo`
/// (properties through the `TVPlaybackEventMarshaling` protocol view),
/// `TVInterfaceFactory` singleton, empty `TVMediaItem` / `TVPlaylist`
/// defaults, and enum values. `TVApplicationController` needs a window and
/// a JS app server, so it is not launched. Other platforms return early.
/// No `/* skip */`.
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
fn on_tvos() -> Bool {
  @TVMLKit.TVApplicationControllerContext::static_class() is Some(_)
}

///|
test "TVMLKit Object wrap" {
  let obj = need(@Foundation.NSObject::new(), "NSObject")
  let o : @TVMLKit.Object = obj.as_object()
  let back = @Foundation.NSObject::from_object(o)
  assert_true(obj.is_equal(back))
}

///|
test "TVMLKit enum values match the SDK headers" {
  assert_eq(@TVMLKit.TVPlaybackStatePlaying, 3L)
  assert_eq(@TVMLKit.TVPlaylistRepeatModeOne, 2L)
  assert_eq(@TVMLKit.TVPlaylistEndActionWaitForMoreItems, 2L)
  assert_eq(@TVMLKit.TVElementEventTypeHoldSelect, 3L)
  assert_eq(@TVMLKit.TVColorTypeLinearGradientLeftToRight, 3L)
  assert_eq(@TVMLKit.TVMLKitErrorFailedToLaunch, 3L)
}

///|
test "TVApplicationControllerContext round-trip" {
  guard on_tvos() else { return }
  let ctx = need(@TVMLKit.TVApplicationControllerContext::new(), "context")
  let js = need(@Foundation.NSURL::url_with_string(ns("https://example.com/app.js")), "url")
  ctx.set_java_script_application_url(js)
  ctx.set_storage_identifier(Some(ns("moon.storage")))
  ctx.set_supports_picture_in_picture_playback(true)
  let opts = need(
    @Foundation.NSDictionary::from_objects([ns("BASEURL").as_nsobject()], [
      ns("https://example.com/").as_nsobject(),
    ]),
    "options",
  )
  ctx.set_launch_options(opts)
  assert_eq(
    need(need(ctx.java_script_application_url(), "jsURL").absolute_string(), "abs").to_str(),
    "https://example.com/app.js",
  )
  assert_eq(need(ctx.storage_identifier(), "storageIdentifier").to_str(), "moon.storage")
  assert_true(ctx.supports_picture_in_picture_playback())
  let back = need(ctx.launch_options(), "launchOptions")
  assert_eq(back.len(), 1)
  assert_eq(
    @Foundation.NSString::from_object(need(back.get(ns("BASEURL")), "BASEURL").as_object()).to_str(),
    "https://example.com/",
  )
}

///|
test "TVPlaybackCustomEventUserInfo properties and return flag" {
  guard on_tvos() else { return }
  let props = need(
    @Foundation.NSDictionary::from_objects([ns("chapter").as_nsobject()], [
      ns("intro").as_nsobject(),
    ]),
    "properties",
  )
  let info = need(
    need(@TVMLKit.TVPlaybackCustomEventUserInfo::alloc(), "alloc").init_with_properties(
      Some(props),
      expects_return_value=true,
    ),
    "TVPlaybackCustomEventUserInfo",
  )
  assert_true(info.expects_return_value())
  info.set_expects_return_value(false)
  assert_false(info.expects_return_value())
  assert_true(info.return_value() is None)
  let got = need(info.as_tvplaybackeventmarshaling().properties(), "properties")
  assert_eq(
    @Foundation.NSString::from_object(need(got.get(ns("chapter")), "chapter").as_object()).to_str(),
    "intro",
  )
}

///|
test "TVInterfaceFactory singleton, TVMediaItem / TVPlaylist defaults" {
  guard on_tvos() else { return }
  let f1 = need(@TVMLKit.TVInterfaceFactory::shared_interface_factory(), "shared")
  let f2 = need(@TVMLKit.TVInterfaceFactory::shared_interface_factory(), "shared")
  assert_true(f1 == f2)
  assert_true(f1.extended_interface_creator() is None)
  let item = need(@TVMLKit.TVMediaItem::new(), "TVMediaItem")
  assert_true(item.title() is None)
  assert_true(item.url() is None)
  assert_false(item.contains_explicit_content())
  assert_eq(item.resume_time(), 0.0)
  let list = need(@TVMLKit.TVPlaylist::new(), "TVPlaylist")
  assert_eq(list.repeat_mode(), @TVMLKit.TVPlaylistRepeatModeNone)
  assert_eq(list.end_action(), @TVMLKit.TVPlaylistEndActionStop)
}