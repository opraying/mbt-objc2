///|
/// Black-box AppKit language-side floor: using types, sharedApplication,
/// NSObject, and NSColor class methods. Does not call NSApplicationMain
/// or open windows. Skip: NSApp static (toml), dump of every selector.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NSApplication sharedApplication" {
  let app = need(@AppKit.ns_app(), "NSApp")
  let same = need(@AppKit.NSApplication::shared_application(), "sharedApplication")
  assert_true(app == same)
  assert_true(
    app.as_nsobject().is_kind_of_class(@AppKit.NSApplication::class()),
  )
}

///|
test "NSColor class colors" {
  let red = need(@AppKit.NSColor::red_color(), "redColor")
  let black = need(@AppKit.NSColor::black_color(), "blackColor")
  assert_true(red.alpha_component() == 1.0)
  assert_true(red.as_nsobject().is_equal(red.as_nsobject()))
  assert_false(red.as_nsobject().is_equal(black.as_nsobject()))
  let custom = need(
    @AppKit.NSColor::color_with_srgb_red_green_blue_alpha(1.0, 0.0, 0.0, 0.5),
    "sRGB",
  )
  assert_true(custom.alpha_component() == 0.5)
}

///|
test "NSFont system_font_of_size and NSView hierarchy with tuple frame" {
  let font = need(@AppKit.NSFont::system_font_of_size(14.0), "systemFont")
  assert_eq(font.point_size(), 14.0)

  let root = need(@AppKit.NSView::with_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0)),
    "root",
  )
  let child = need(@AppKit.NSView::with_frame(@CoreFoundation.CGRect::new(10.0, 20.0, 80.0, 40.0)),
    "child",
  )
  root.add_subview(child)
  assert_eq(child.frame(), @CoreFoundation.CGRect::new(10.0, 20.0, 80.0, 40.0))
  assert_eq(child.frame().max_x(), 90.0)
  let subs = need(root.subviews(), "subviews")
  assert_eq(subs.len(), 1)
  let first : @AppKit.NSView = need(subs.get_as(0), "first subview")
  assert_true(first == child)
}

///|
test "headless NSWindow buffered_rect, NSApplicationDelegate, and RunLoop pump" {
  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable()
  let win = need(
    @AppKit.NSWindow::buffered_rect(
      @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
      style,
    ),
    "window",
  )
  assert_false(win.is_released_when_closed())
  win.set_title(@Foundation.NSString::of("objc2 Headless Window"))
  assert_eq(need(win.title(), "title").to_str(), "objc2 Headless Window")
  let content = need(win.content_view(), "contentView")
  assert_eq(content.frame().size, @CoreFoundation.CGSize::new(400.0, 300.0))

  let launched = Ref(0)
  let del = need(
    @AppKit.app_delegate(
      on_did_finish_launching=fn(_) { launched.val = launched.val + 1 },
      should_terminate_after_last_window_closed=fn(_) { true },
    ),
    "delegate",
  )
  let app = need(@AppKit.ns_app(), "NSApp")
  app.set_delegate(Some(@AppKit.NSApplicationDelegate::from_object(del.as_object())))
  @Objc2Runtime.msg_send_void_id(
    del.as_object(),
    @Objc2Runtime.sel_register(b"applicationDidFinishLaunching:"),
    @Objc2Runtime.object_or_none(None),
  )
  assert_eq(launched.val, 1)
  assert_true(
    @Objc2Runtime.msg_send_bool_id(
      del.as_object(),
      @Objc2Runtime.sel_register(
        b"applicationShouldTerminateAfterLastWindowClosed:",
      ),
      app.as_object(),
    ),
  )
  @AppKit.pump_main_run_loop_once()
  @Objc2Runtime.msg_send_void_id(
    app.as_object(),
    @Objc2Runtime.sel_register(b"setDelegate:"),
    @Objc2Runtime.object_or_none(None),
  )
}


///|
test "NSTextField::label, NSImage::from_named, and NSEvent type constants" {
  // Ensure sharedApplication is initialized for system named images
  ignore(need(@AppKit.ns_app(), "NSApp"))

  let label = need(@AppKit.NSTextField::label("Hello AppKit"), "NSTextField::label")
  assert_false(label.is_editable())
  let val = need(label.as_nscontrol().string_value(), "stringValue")
  assert_eq(val.to_str(), "Hello AppKit")

  let icon = need(
    @AppKit.NSImage::from_named("NSApplicationIcon"),
    "NSApplicationIcon",
  )
  let icon_size = icon.size()
  assert_true(icon_size.width > 0.0)
  assert_true(icon_size.height > 0.0)

  assert_eq(@AppKit.NS_EVENT_TYPE_LEFT_MOUSE_DOWN, 1UL)
  assert_eq(@AppKit.NS_EVENT_TYPE_KEY_DOWN, 10UL)
  assert_eq(@AppKit.NS_EVENT_TYPE_KEY_UP, 11UL)
  assert_eq(
    @AppKit.ns_event_mask_from_type(@AppKit.NS_EVENT_TYPE_KEY_DOWN),
    1024UL,
  )
  assert_eq(@AppKit.NS_IMAGE_RESIZING_MODE_STRETCH, 1L)
  assert_eq(@AppKit.NS_TEXT_ALIGNMENT_CENTER, 2L)
}


///|
test "NSButton creation, title, checkbox state, and NSAlert buttons" {
  ignore(need(@AppKit.ns_app(), "NSApp"))

  let btn = need(@AppKit.NSButton::new(), "NSButton::new")
  btn.set_title(@Foundation.NSString::of("Submit"))
  assert_eq(need(btn.title(), "btn.title").to_str(), "Submit")

  let target = need(@Foundation.NSObject::new(), "target")
  let action = @Objc2Runtime.sel_register(b"performClick:")
  let checkbox = need(
    @AppKit.NSButton::checkbox_with_title_target_action(
      @Foundation.NSString::of("Enable Logs"),
      Some(target),
      Some(action),
    ),
    "checkbox",
  )
  assert_eq(need(checkbox.title(), "checkbox.title").to_str(), "Enable Logs")
  assert_eq(checkbox.state(), 0L)
  checkbox.set_state(1L)
  assert_eq(checkbox.state(), 1L)

  let alert = need(@AppKit.NSAlert::new(), "NSAlert::new")
  alert.set_message_text(@Foundation.NSString::of("Confirm Action"))
  alert.set_informative_text(@Foundation.NSString::of("Proceed with operation?"))
  assert_eq(need(alert.message_text(), "messageText").to_str(), "Confirm Action")
  let ok_btn = need(
    alert.add_button_with_title(@Foundation.NSString::of("OK")),
    "OK button",
  )
  assert_eq(need(ok_btn.title(), "ok_btn.title").to_str(), "OK")
  let buttons = need(alert.buttons(), "alert.buttons")
  assert_eq(buttons.len(), 1)
}

///|
test "NSScreen mainScreen positive dimensions and backing scale" {
  ignore(need(@AppKit.ns_app(), "NSApp"))
  let screen = need(@AppKit.NSScreen::main_screen(), "NSScreen::main_screen")
  let { width: w, height: h } = screen.frame().size
  assert_true(w > 0.0)
  assert_true(h > 0.0)
  let { width: vw, height: vh } = screen.visible_frame().size
  assert_true(vw > 0.0 && vw <= w)
  assert_true(vh > 0.0 && vh <= h)
  assert_true(screen.backing_scale_factor() >= 1.0)
}

///|
test "NSPasteboard generalPasteboard read-only inspection" {
  let pb = need(
    @AppKit.NSPasteboard::general_pasteboard(),
    "generalPasteboard",
  )
  assert_true(pb.as_nsobject().is_kind_of_class(@AppKit.NSPasteboard::class()))
  assert_true(pb.change_count() >= 0L)
  let name = need(pb.name(), "pasteboard name")
  assert_true(@Foundation.NSString::from_object(name.as_object()).to_str().length() > 0)
}

///|
test "NSMenu and NSMenuItem hierarchy, separator, and lookup" {
  let menu_raw = need(@AppKit.NSMenu::alloc(), "NSMenu::alloc")
  let menu = need(
    menu_raw.init_with_title(@Foundation.NSString::of("File")),
    "NSMenu::init_with_title",
  )
  assert_eq(need(menu.title(), "menu.title").to_str(), "File")
  assert_eq(menu.number_of_items(), 0L)

  let open_sel = @Objc2Runtime.sel_register(b"openDocument:")
  let item1 = need(
    menu.add_item_with_title_action_key_equivalent(
      @Foundation.NSString::of("Open"),
      Some(open_sel),
      @Foundation.NSString::of("o"),
    ),
    "Open item",
  )
  item1.set_tag(101L)

  let sep = need(@AppKit.NSMenuItem::separator_item(), "separatorItem")
  assert_true(sep.is_separator_item())
  menu.add_item(sep)

  let item2_raw = need(@AppKit.NSMenuItem::alloc(), "NSMenuItem::alloc")
  let quit_sel = @Objc2Runtime.sel_register(b"terminate:")
  let item2 = need(
    item2_raw.init_with_title_action_key_equivalent(
      @Foundation.NSString::of("Quit"),
      Some(quit_sel),
      @Foundation.NSString::of("q"),
    ),
    "Quit item",
  )
  menu.add_item(item2)

  assert_eq(menu.number_of_items(), 3L)
  assert_eq(menu.index_of_item_with_title(@Foundation.NSString::of("Quit")), 2L)
  let found = need(menu.item_with_tag(101L), "item_with_tag(101)")
  assert_eq(need(found.title(), "found.title").to_str(), "Open")
  assert_eq(need(found.key_equivalent(), "keyEquivalent").to_str(), "o")
}

///|
test "NSWorkspace sharedWorkspace inspection" {
  let ws = need(
    @AppKit.NSWorkspace::shared_workspace(),
    "NSWorkspace::shared_workspace",
  )
  let same = need(
    @AppKit.NSWorkspace::shared_workspace(),
    "NSWorkspace::shared_workspace second call",
  )
  assert_true(ws == same)
  assert_true(ws.as_nsobject().is_kind_of_class(@AppKit.NSWorkspace::class()))
  let apps = need(ws.running_applications(), "runningApplications")
  assert_true(apps.len() > 0)
}

///|
test "MainThreadMarker synchronous UI covers and background thread obtain None" {
  @AppKit.with_main_thread_ui((mtm) => {
    let app = @AppKit.NSApplication::shared_on_main(mtm)
    let expected = need(@AppKit.ns_app(), "ns_app")
    assert_true(app == expected)

    let ctrl = need(
      @AppKit.NSControl::with_frame_on_main(
        mtm,
        @CoreFoundation.CGRect::new(5.0, 10.0, 120.0, 28.0),
      ),
      "NSControl::with_frame_on_main",
    )
    assert_eq(
      ctrl.as_nsview().frame(),
      @CoreFoundation.CGRect::new(5.0, 10.0, 120.0, 28.0),
    )

    let lbl = need(
      @AppKit.NSTextField::label_on_main(mtm, "Main Thread Label"),
      "NSTextField::label_on_main",
    )
    assert_eq(
      need(lbl.as_nscontrol().string_value(), "label stringValue").to_str(),
      "Main Thread Label",
    )

    let btn = need(@AppKit.NSButton::new_on_main(mtm), "NSButton::new_on_main")
    btn.set_title(@Foundation.NSString::of("Apply"))
    assert_eq(need(btn.title(), "btn title").to_str(), "Apply")

    let alert = need(@AppKit.NSAlert::new_on_main(mtm), "NSAlert::new_on_main")
    alert.set_message_text(@Foundation.NSString::of("MTM Verified"))
    assert_eq(need(alert.message_text(), "alert message").to_str(), "MTM Verified")
  })

  // Verify MainThreadMarker::obtain() returns None on a background NSOperationQueue
  let bg_queue = need(@Foundation.NSOperationQueue::new(), "NSOperationQueue")
  let saw_none_off_main = Ref(false)
  let check_blk = need(
    @Objc2Runtime.block_void(() => {
      saw_none_off_main.val = @Objc2Runtime.MainThreadMarker::obtain() is None
    }),
    "check_blk",
  )
  bg_queue.add_operation_with_block_raw(check_blk)
  bg_queue.wait_until_all_operations_are_finished()
  assert_true(saw_none_off_main.val)
}

///|
test "run_async_with_runloop + with_main_thread_ui_async offscreen NSWindow hierarchy and NSOperationQueue block_main_id" {
  @Objc2Runtime.run_async_with_runloop(() => {
    @AppKit.with_main_thread_ui_async((mtm) => {
      let app = @AppKit.NSApplication::shared_on_main(mtm)
      assert_true(
        app.as_nsobject().is_kind_of_class(@AppKit.NSApplication::class()),
      )

      let style_mask = @AppKit.NSWindowStyleMask::titled() |
        @AppKit.NSWindowStyleMask::closable() |
        @AppKit.NSWindowStyleMask::resizable()
      let win = need(
        @AppKit.NSWindow::buffered_rect_on_main(
          mtm,
          @CoreFoundation.CGRect::new(0.0, 0.0, 640.0, 480.0),
          style_mask,
        ),
        "buffered_rect_on_main",
      )
      assert_false(win.is_released_when_closed())
      win.set_title(@Foundation.NSString::of("Loading Workspace..."))

      let content = need(win.content_view(), "contentView")
      let toolbar = need(
        @AppKit.NSView::with_frame_on_main(
          mtm,
          @CoreFoundation.CGRect::new(0.0, 432.0, 640.0, 48.0),
        ),
        "toolbar",
      )
      let sidebar = need(
        @AppKit.NSView::with_frame_on_main(
          mtm,
          @CoreFoundation.CGRect::new(0.0, 28.0, 180.0, 404.0),
        ),
        "sidebar",
      )
      let detail = need(
        @AppKit.NSView::with_frame_on_main(
          mtm,
          @CoreFoundation.CGRect::new(180.0, 28.0, 460.0, 404.0),
        ),
        "detail",
      )
      let status_bar = need(
        @AppKit.NSView::with_frame_on_main(
          mtm,
          @CoreFoundation.CGRect::new(0.0, 0.0, 640.0, 28.0),
        ),
        "status_bar",
      )
      let status_label = need(
        @AppKit.NSTextField::label_on_main(mtm, "Pending..."),
        "status_label",
      )
      status_bar.add_subview(status_label.as_nscontrol().as_nsview())

      content.add_subview(toolbar)
      content.add_subview(sidebar)
      content.add_subview(detail)
      content.add_subview(status_bar)
      assert_eq(need(content.subviews(), "initial subviews").len(), 4)

      // Dispatch background computation on NSOperationQueue and hop result back
      // onto the main RunLoop via block_main_id + AsyncBox
      let bg_queue = need(@Foundation.NSOperationQueue::new(), "bg_queue")
      let bg_done_box = @Objc2Runtime.AsyncBox::new()
      let ui_applied_box = @Objc2Runtime.AsyncBox::new()
      let callback_ran_on_main = Ref(false)
      let worker_ran_off_main = Ref(false)

      let main_ui_cb = need(
        @Objc2Runtime.block_main_id((raw_obj) => {
          callback_ran_on_main.val = @Objc2Runtime.is_main_thread()
          let hop_mtm = @Objc2Runtime.MainThreadMarker::assert_main()
          let title_ns = @Foundation.NSString::from_object(
            need(raw_obj, "block_main_id payload"),
          )
          win.set_title(title_ns)
          status_label.as_nscontrol().set_string_value(title_ns)
          let badge = need(
            @AppKit.NSView::with_frame_on_main(
              hop_mtm,
              @CoreFoundation.CGRect::new(16.0, 16.0, 140.0, 32.0),
            ),
            "badge",
          )
          detail.add_subview(badge)
          @Objc2Runtime.block_call_void(ui_applied_box.block_void())
        }),
        "block_main_id",
      )

      let computed_title = @Foundation.NSString::of(
        "objc2 Async AppKit Ready (4 panes)",
      )
      let bg_op = need(
        @Objc2Runtime.block_void(() => {
          worker_ran_off_main.val = !@Objc2Runtime.is_main_thread()
          @Objc2Runtime.block_call_id(
            main_ui_cb,
            Some(computed_title.as_object()),
          )
          @Objc2Runtime.block_call_id(
            bg_done_box.block_id(),
            Some(computed_title.as_object()),
          )
        }),
        "bg_op",
      )
      bg_queue.add_operation_with_block_raw(bg_op)

      let bg_result_obj = need(bg_done_box.wait_id(), "bg_done_box.wait_id")
      assert_eq(
        @Foundation.NSString::from_object(bg_result_obj).to_str(),
        "objc2 Async AppKit Ready (4 panes)",
      )
      let waited = @Objc2Runtime.with_timeout_ms(5000, () => {
        ui_applied_box.wait_void()
        true
      })
      assert_eq(waited, Some(true))

      assert_true(worker_ran_off_main.val)
      assert_true(callback_ran_on_main.val)
      assert_eq(
        need(win.title(), "updated title").to_str(),
        "objc2 Async AppKit Ready (4 panes)",
      )
      assert_eq(
        need(status_label.as_nscontrol().string_value(), "updated status").to_str(),
        "objc2 Async AppKit Ready (4 panes)",
      )

      assert_eq(content.frame().size, @CoreFoundation.CGSize::new(640.0, 480.0))
      assert_eq(detail.frame(), @CoreFoundation.CGRect::new(180.0, 28.0, 460.0, 404.0))

      assert_eq(need(content.subviews(), "content subviews").len(), 4)
      assert_eq(need(detail.subviews(), "detail subviews").len(), 1)
      assert_eq(need(status_bar.subviews(), "status_bar subviews").len(), 1)
    })
  })
}

///|
test "run_async_with_runloop concurrent NSOperationQueue barrier and dynamic NSView layout resize" {
  @Objc2Runtime.run_async_with_runloop(() => {
    @AppKit.with_main_thread_ui_async((mtm) => {
      let style_mask = @AppKit.NSWindowStyleMask::borderless()
      let win = need(
        @AppKit.NSWindow::buffered_rect_on_main(
          mtm,
          @CoreFoundation.CGRect::new(0.0, 0.0, 500.0, 300.0),
          style_mask,
        ),
        "borderless window",
      )
      let content = need(win.content_view(), "contentView")
      let cards : Array[@AppKit.NSView] = []
      let mut idx = 0
      while idx < 3 {
        let x = (idx * 160).to_double()
        let card = need(
          @AppKit.NSView::with_frame_on_main(
            mtm,
            @CoreFoundation.CGRect::new(x, 10.0, 150.0, 280.0),
          ),
          "card",
        )
        content.add_subview(card)
        cards.push(card)
        idx = idx + 1
      }
      assert_eq(need(content.subviews(), "3 cards").len(), 3)

      let bg_queue = need(@Foundation.NSOperationQueue::new(), "bg_queue")
      let tasks : Array[async () -> Double] = []
      let mut t = 0
      while t < 3 {
        let slot = t
        tasks.push(() => {
          let box = @Objc2Runtime.AsyncBox::new()
          let op = need(
            @Objc2Runtime.block_void(() => {
              @Objc2Runtime.block_call_void(box.block_void())
            }),
            "slot op",
          )
          bg_queue.add_operation_with_block_raw(op)
          box.wait_void()
          120.0 + (slot * 40).to_double()
        })
        t = t + 1
      }
      let heights = @Objc2Runtime.all_async(tasks[:])
      bg_queue.wait_barrier_async()
      assert_eq(heights, [120.0, 160.0, 200.0])

      // Apply computed heights and resize window on the main thread
      let mut j = 0
      while j < 3 {
        let old = cards[j].frame()
        cards[j].set_frame({
          ..old,
          size: { ..old.size, height: heights[j] },
        })
        j = j + 1
      }
      win.set_frame_display(@CoreFoundation.CGRect::new(0.0, 0.0, 520.0, 320.0), false)
      win.set_title(@Foundation.NSString::of("Layout Synchronized"))

      assert_eq(need(win.title(), "win title").to_str(), "Layout Synchronized")
      assert_eq(
        need(win.content_view(), "resized contentView").frame().size,
        @CoreFoundation.CGSize::new(520.0, 320.0),
      )
      assert_eq(cards[0].frame().size.height, 120.0)
      assert_eq(cards[1].frame().size.height, 160.0)
      assert_eq(cards[2].frame().size.height, 200.0)
      assert_eq(cards[1].frame(), @CoreFoundation.CGRect::new(160.0, 10.0, 150.0, 160.0))
    })
  })
}

///|
fn[T : @Objc2Runtime.MainThreadOnly] verify_main_thread_only_witness(
  item : T,
) -> @Objc2Runtime.MainThreadMarker {
  item.mtm()
}

///|
test "Auto-emitted MainThreadOnly trait (new_on_main, alloc_on_main, mtm) and Bitflags style mask" {
  let mtm = @Objc2Runtime.MainThreadMarker::assert_main()
  let view = need(@AppKit.NSView::new_on_main(mtm), "NSView::new_on_main")
  let tf = need(
    @AppKit.NSTextField::new_on_main(mtm),
    "NSTextField::new_on_main",
  )
  let _ = verify_main_thread_only_witness(view)
  let _ = verify_main_thread_only_witness(tf)

  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  assert_true(style.contains(@AppKit.NSWindowStyleMask::titled()))
  assert_true(style.contains(@AppKit.NSWindowStyleMask::closable()))
  let raw_win : @AppKit.NSWindow = need(
    @AppKit.NSWindow::alloc_on_main(mtm),
    "NSWindow::alloc_on_main",
  )
  let win = need(
    raw_win.init_with_content_rect_style_mask_backing_defer(
      @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
      style,
      @AppKit.NSBackingStoreBuffered,
      true,
    ),
    "initWithContentRect",
  )
  assert_eq(
    win.style_mask() & @AppKit.NSWindowStyleMask::titled(),
    @AppKit.NSWindowStyleMask::titled(),
  )
}

///|
test "NSLayoutManager glyphRange with actualCharacterRange out (struct return + struct out)" {
  let storage = need(
    need(@AppKit.NSTextStorage::alloc(), "alloc").init_with_string(
      @Foundation.NSString::of("hello world"),
    ),
    "NSTextStorage",
  )
  let lm = need(@AppKit.NSLayoutManager::new(), "NSLayoutManager")
  let tc = need(
    need(@AppKit.NSTextContainer::alloc(), "alloc").init_with_size(
      @CoreFoundation.CGSize::new(200.0, 100.0),
    ),
    "NSTextContainer",
  )
  lm.add_text_container(tc)
  storage.add_layout_manager(lm)
  assert_eq(lm.number_of_glyphs(), 11UL)
  let (glyphs, actual) = lm.glyph_range_for_character_range_actual_character_range(
    @Foundation.NSRange::new(0UL, 5UL),
  )
  assert_eq(glyphs, @Foundation.NSRange::new(0UL, 5UL))
  assert_eq(actual, @Foundation.NSRange::new(0UL, 5UL))
  // The layout manager holds its text storage unretained: keep it alive.
  assert_true(storage.layout_managers() is Some(_))
}

///|
test "NSSpellChecker grammar check: NSRange return plus details Out[NSArray]" {
  guard @AppKit.NSSpellChecker::shared_spell_checker() is Some(checker) else {
    return
  }
  let tag = @AppKit.NSSpellChecker::unique_spell_document_tag()
  let details : @Objc2Runtime.Out[@Foundation.NSArray] = @Objc2Runtime.Out::new()
  let range = checker.check_grammar_of_string_starting_at_language_wrap_in_spell_document_with_tag_details(
    @Foundation.NSString::of("This is fine."),
    0L,
    None,
    false,
    tag,
    details,
  )
  // No grammar issue: NSNotFound location, and details (if any) is empty.
  assert_true(range.location != 0UL || range.length == 0UL)
  match details.val {
    Some(arr) => assert_eq(arr.count(), 0UL)
    None => ()
  }
  checker.close_spell_document_with_tag(tag)
}
///|
test "NSApplication::stop_and_wake returns from run() promptly" {
  let app = @AppKit.ns_app().unwrap()
  let fired = Ref(false)
  let block = @Objc2Runtime.block_id(fn(_timer) {
    fired.val = true
    app.stop_and_wake()
  }).unwrap()
  ignore(
    @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats_block_raw(
      0.1, false, block,
    ),
  )
  app.run()
  assert_true(fired.val)
}
///|
/// `unsigned char **planes` is `Bytes` (empty → NULL, so AppKit allocates);
/// single `T **` slots are `Ref[Ptr]` (`Objc2Tools/emit_raw_ptr.mbt`).
test "NSBitmapImageRep pointer-to-pointer arguments" {
  let rep = need(
    @AppKit.NSBitmapImageRep::new_with_bitmap_data_planes_pixels_wide_pixels_high_bits_per_sample_samples_per_pixel_has_alpha_is_planar_color_space_name_bytes_per_row_bits_per_pixel(
      Bytes::new(0),
      4L,
      4L,
      8L,
      4L,
      true,
      false,
      need(@AppKit.ns_device_rgb_color_space(), "NSDeviceRGBColorSpace"),
      0L,
      0L,
    ),
    "rep",
  )
  let planes = Bytes::make(40, b'\x00')
  rep.get_bitmap_data_planes(planes)
  let mut addr = 0L
  for i in 0..<8 {
    addr = addr | (planes[i].to_int64() << (8 * i))
  }
  assert_true(addr != 0L)
  let list = Ref(@Objc2Runtime.Ptr::null())
  let count = Ref(0L)
  @AppKit.NSBitmapImageRep::get_tiff_compression_types_count(list, count)
  assert_true(count.val > 0L)
  assert_false(list.val.is_null())
}
