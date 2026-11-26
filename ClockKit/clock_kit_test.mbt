///|
/// Black-box ClockKit. No objc2 `src/tests`. ClockKit is absent on macOS; on
/// iOS only `CLKWatchFaceLibrary` is available (complication templates and
/// providers are watchOS-only). macOS checks nothing binds; the iOS Simulator
/// checks the watch-face library object, its error domain, and the
/// non-file-URL rejection path of `addWatchFaceAtURL:completionHandler:`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "ClockKit enum values match CLKDefines.h / CLKWatchFaceLibrary.h" {
  assert_eq(@ClockKit.CLKComplicationFamilyModularSmall, 0L)
  assert_eq(@ClockKit.CLKComplicationFamilyCircularSmall, 4L)
  assert_eq(@ClockKit.CLKComplicationFamilyGraphicExtraLarge, 12L)
  assert_eq(@ClockKit.CLKGaugeProviderStyleFill, 1L)
  assert_eq(@ClockKit.CLKRelativeDateStyleNaturalFull, 5L)
  assert_eq(@ClockKit.CLKWatchFaceLibraryErrorCodeNotFileURL, 1L)
  assert_eq(@ClockKit.CLKWatchFaceLibraryErrorCodeInvalidFile, 2L)
  assert_eq(@ClockKit.CLKWatchFaceLibraryErrorCodePermissionDenied, 3L)
  assert_eq(@ClockKit.CLKWatchFaceLibraryErrorCodeFaceNotAvailable, 4L)
  assert_eq(@ClockKit.CLKWatchFaceLibraryErrorCodeNoURL, 5L)
}

///|
test "CLKWatchFaceLibrary availability and error domain" {
  match @ClockKit.CLKWatchFaceLibrary::static_class() {
    None => assert_true(@ClockKit.clk_watch_face_library_error_domain() is None)
    Some(cls) => {
      let lib = @ClockKit.CLKWatchFaceLibrary::new()
      assert_true(lib.as_nsobject().is_kind_of_class(cls))
      assert_eq(
        need(@ClockKit.clk_watch_face_library_error_domain(), "domain"),
        "CLKWatchFaceLibraryErrorDomain",
      )
      // A non-file URL is rejected through the completion handler.
      let done : Ref[Bool] = { val: false, }
      let code : Ref[Int64] = { val: -1L, }
      let handler = need(
        @Objc2Runtime.block_id(fn(err) {
          match err {
            Some(e) => code.val = @Foundation.NSError::from_object(e).code()
            None => code.val = 0L
          }
          done.val = true
        }),
        "block",
      )
      lib.add_watch_face_at_url_raw(
        need(
          @Foundation.NSURL::parse("https://example.com/face.watchface"),
          "url",
        ),
        handler,
      )
      for i = 0; i < 100 && !done.val; i = i + 1 {
        @Objc2Runtime.pump_main_run_loop_ms(50)
      }
      assert_true(done.val)
      assert_eq(code.val, @ClockKit.CLKWatchFaceLibraryErrorCodeNotFileURL)
    }
  }
}

///|
test "watchOS providers present in the iOS runtime round-trip" {
  // Declared API_UNAVAILABLE(ios) but shipped in the iOS ClockKit runtime;
  // absent on macOS.
  guard @ClockKit.CLKSimpleTextProvider::static_class() is Some(_) else {
    return
  }
  let text = @ClockKit.CLKSimpleTextProvider::text_provider_with_text_short_text(
    @Foundation.NSString::of("Wednesday"),
    short_text=@Foundation.NSString::of("Wed"),
  )
  assert_eq(text.text(), "Wednesday")
  assert_eq(need(text.short_text(), "shortText"), "Wed")
  text.set_text("Thursday")
  text.set_short_text(None)
  assert_eq(text.text(), "Thursday")
  assert_true(text.short_text() is None)
  text
  .as_clktextprovider()
  .set_accessibility_label(Some(@Foundation.NSString::of("Day")))
  assert_eq(
    need(text.as_clktextprovider().accessibility_label(), "label"),
    "Day",
  )

  let date = @Foundation.NSDate::date_with_time_interval_since1970(86400.0)
  let dtp = @ClockKit.CLKDateTextProvider::text_provider_with_date_units(
    date,
    calendar_units=@Foundation.NSCalendarUnit::day(),
  )
  assert_eq(dtp.calendar_units(), @Foundation.NSCalendarUnit::day())
  assert_eq(dtp.date().time_interval_since1970(), 86400.0)
  dtp.set_uppercase(true)
  assert_true(dtp.uppercase())

  let families = @Foundation.NSArrayOf::from_array([
    @Foundation.NSNumber::new_i64(@ClockKit.CLKComplicationFamilyModularSmall),
    @Foundation.NSNumber::new_i64(@ClockKit.CLKComplicationFamilyCircularSmall),
  ])
  let desc = @ClockKit.CLKComplicationDescriptor::alloc().init_with_identifier(
    @Foundation.NSString::of("steps"),
    display_name=@Foundation.NSString::of("Steps"),
    supported_families=families,
  )
  assert_eq(desc.identifier(), "steps")
  assert_eq(desc.display_name(), "Steps")
  assert_eq(desc.supported_families().len(), 2)
}
