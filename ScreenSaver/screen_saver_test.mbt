///|
/// Black-box ScreenSaver. No objc2 `src/tests` (thin `lib.rs`).
/// `ScreenSaverDefaults` per-module defaults (write / read / remove), a
/// `ScreenSaverView` built off-screen with `initWithFrame:isPreview:`
/// (preview flag, animation interval, start / stop), and class-level
/// `backingStoreType` / `performGammaFade`. `SSRandom*` are
/// `static inline` in the header (not exported symbols).
/// Skips: none in generate (NSZone / IMP are objc2 toml skips).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : Bytes) -> @Foundation.NSString {
  need(@Foundation.NSString::from_str(s), "NSString")
}

///|
test "ScreenSaverDefaults for module" {
  let defs = need(
    @ScreenSaver.ScreenSaverDefaults::defaults_for_module_with_name(
      ns(b"objc2.ScreenSaver.port"),
    ),
    "ScreenSaverDefaults",
  )
  let desc = need(defs.as_nsuserdefaults().as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}
///|
test "ScreenSaverDefaults write, read, remove" {
  let defs = need(
    @ScreenSaver.ScreenSaverDefaults::defaults_for_module_with_name(
      ns(b"objc2.ScreenSaver.port"),
    ),
    "ScreenSaverDefaults",
  )
  let ud = defs.as_nsuserdefaults()
  let key = ns(b"objc2.test.speed")
  ud.set_integer_for_key(7L, key)
  assert_eq(ud.integer_for_key(key), 7L)
  let skey = ns(b"objc2.test.name")
  ud.set_object_for_key(Some(ns(b"stars").as_nsobject()), skey)
  assert_eq(need(ud.string_for_key(skey), "string").to_str(), "stars")
  ud.remove_object_for_key(key)
  ud.remove_object_for_key(skey)
  assert_eq(ud.integer_for_key(key), 0L)
  assert_true(ud.string_for_key(skey) is None)
}

///|
test "ScreenSaverView preview and animation interval" {
  guard @Objc2Runtime.MainThreadMarker::obtain() is Some(mtm) else { return }
  let view = need(
    need(@ScreenSaver.ScreenSaverView::alloc_on_main(mtm), "alloc").init_with_frame_is_preview(
      @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0),
      true,
    ),
    "initWithFrame:isPreview:",
  )
  assert_true(view.is_preview())
  view.set_animation_time_interval(0.25)
  assert_eq(view.animation_time_interval(), 0.25)
  assert_true(!view.has_configure_sheet())
  assert_true(view.configure_sheet() is None)
  view.start_animation()
  assert_true(view.is_animating())
  view.stop_animation()
  assert_true(!view.is_animating())
  ignore(@ScreenSaver.ScreenSaverView::backing_store_type())
  ignore(@ScreenSaver.ScreenSaverView::perform_gamma_fade())
}