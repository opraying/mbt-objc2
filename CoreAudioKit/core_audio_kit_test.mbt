///|
/// Black-box CoreAudioKit. No objc2 `src/tests` (thin `lib.rs`).
/// `AUAudioUnitViewConfiguration` value + NSSecureCoding round-trip,
/// `AUGenericViewController` / `AUViewController` creation on the main
/// thread, and display-flag constants. `AUGenericView` needs a live
/// `AudioUnit`: `AudioComponentFindNext` takes
/// `const AudioComponentDescription *` typed as `CFType` (struct pointer
/// argument hole), so no AU instance is built here (`new` without one
/// SIGSEGVs).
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
test "AUGenericView class description" {
  // AppKit view: macOS only.
  guard @CoreAudioKit.AUGenericView::static_class() is Some(_) else { return }
  let desc = need(@CoreAudioKit.AUGenericView::description(), "description")
  assert_true(desc.length() > 0UL)
}

///|
test "AUAudioUnitViewConfiguration width, height, controller" {
  let cfg = need(
    need(@CoreAudioKit.AUAudioUnitViewConfiguration::alloc(), "alloc").init_with_width(
      640.0,
      height=480.0,
      host_has_controller=true,
    ),
    "initWithWidth:height:hostHasController:",
  )
  assert_eq(cfg.width(), 640.0)
  assert_eq(cfg.height(), 480.0)
  assert_true(cfg.host_has_controller())
  let other = need(
    need(@CoreAudioKit.AUAudioUnitViewConfiguration::alloc(), "alloc").init_with_width(
      0.0,
      height=0.0,
      host_has_controller=false,
    ),
    "zero config",
  )
  assert_eq(other.width(), 0.0)
  assert_true(!other.host_has_controller())
}

///|
test "AUAudioUnitViewConfiguration NSSecureCoding round-trip" {
  let cfg = need(
    need(@CoreAudioKit.AUAudioUnitViewConfiguration::alloc(), "alloc").init_with_width(
      320.0,
      height=200.0,
      host_has_controller=true,
    ),
    "config",
  )
  let data = @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding(
      cfg.as_nsobject(),
      true,
    )
  let obj = @Foundation.NSKeyedUnarchiver::unarchived_object_of_class(
      @CoreAudioKit.AUAudioUnitViewConfiguration::class(),
      from_data=data,
    )
  let back : @CoreAudioKit.AUAudioUnitViewConfiguration = need(
    @Objc2Runtime.cast(obj),
    "cast",
  )
  assert_eq(back.width(), 320.0)
  assert_eq(back.height(), 200.0)
  assert_true(back.host_has_controller())
}

///|
test "AUGenericViewController and AUViewController on main thread" {
  guard @CoreAudioKit.AUGenericViewController::static_class() is Some(_) else {
    return
  }
  guard @Objc2Runtime.MainThreadMarker::obtain() is Some(mtm) else { return }
  let gvc = need(
    @CoreAudioKit.AUGenericViewController::new_on_main(mtm),
    "AUGenericViewController",
  )
  assert_true(gvc.au_audio_unit() is None)
  gvc.set_au_audio_unit(None)
  assert_true(gvc.au_audio_unit() is None)
  guard @CoreAudioKit.AUViewController::static_class() is Some(_) else {
    return
  }
  let vc = need(@CoreAudioKit.AUViewController::new_on_main(mtm), "AUViewController")
  assert_true(
    vc
    .as_nsviewcontroller()
    .as_nsobject()
    .is_kind_of_class(@CoreAudioKit.AUViewController::class()),
  )
}

///|
test "CoreAudioKit display flags" {
  assert_eq(@CoreAudioKit.AUGenericViewDisplayFlags::view_title_display_flag().bits(), 1L)
  assert_eq(@CoreAudioKit.AUGenericViewDisplayFlags::view_properties_display_flag().bits(), 2L)
  assert_eq(@CoreAudioKit.AUGenericViewDisplayFlags::view_parameters_display_flag().bits(), 4L)
}