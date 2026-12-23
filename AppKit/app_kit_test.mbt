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
  let app = @AppKit.ns_app()
  let same = @AppKit.NSApplication::shared_application()
  assert_true(app == same)
  assert_true(
    app.as_nsobject().is_kind_of_class(@AppKit.NSApplication::class()),
  )
}

///|
test "NSColor class colors" {
  let red = @AppKit.NSColor::red_color()
  let black = @AppKit.NSColor::black_color()
  assert_true(red.alpha_component() == 1.0)
  assert_true(red.as_nsobject().is_equal(red.as_nsobject()))
  assert_false(red.as_nsobject().is_equal(black.as_nsobject()))
  let custom = @AppKit.NSColor::color_with_srgb_red(
    1.0,
    green=0.0,
    blue=0.0,
    alpha=0.5,
  )
  assert_true(custom.alpha_component() == 0.5)
}

///|
test "NSFont system_font_of_size and NSView hierarchy with tuple frame" {
  let font = @AppKit.NSFont::system_font_of_size(14.0)
  assert_eq(font.point_size(), 14.0)

  let root = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0),
  )
  let child = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(10.0, 20.0, 80.0, 40.0),
  )
  root.add_subview(child)
  assert_eq(child.frame(), @CoreFoundation.CGRect::new(10.0, 20.0, 80.0, 40.0))
  assert_eq(child.frame().max_x(), 90.0)
  let subs = root.subviews()
  assert_eq(subs.len(), 1)
  let first : @AppKit.NSView = need(subs.get_as(0), "first subview")
  assert_true(first == child)
}

///|
test "headless NSWindow buffered_rect, NSApplicationDelegate, and RunLoop pump" {
  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
    style,
  )
  assert_false(win.is_released_when_closed())
  win.set_title("objc2 Headless Window")
  assert_eq(win.title(), "objc2 Headless Window")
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
  let app = @AppKit.ns_app()
  app.set_delegate(
    Some(@AppKit.NSApplicationDelegate::from_object(del.as_object())),
  )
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
  ignore(@AppKit.ns_app())

  let label = @AppKit.NSTextField::label("Hello AppKit")
  assert_false(label.is_editable())
  assert_eq(label.as_nscontrol().string_value(), "Hello AppKit")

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
  ignore(@AppKit.ns_app())

  let btn = @AppKit.NSButton::new()
  btn.set_title("Submit")
  assert_eq(btn.title(), "Submit")

  let target = @Foundation.NSObject::new()
  let action = @Objc2Runtime.sel_register(b"performClick:")
  let checkbox = @AppKit.NSButton::checkbox_with_title(
    @Foundation.NSString::of("Enable Logs"),
    target~,
    action~,
  )
  assert_eq(checkbox.title(), "Enable Logs")
  assert_eq(checkbox.state(), 0L)
  checkbox.set_state(1L)
  assert_eq(checkbox.state(), 1L)

  let alert = @AppKit.NSAlert::new()
  alert.set_message_text("Confirm Action")
  alert.set_informative_text("Proceed with operation?")
  assert_eq(alert.message_text(), "Confirm Action")
  let ok_btn = alert.add_button_with_title("OK")
  assert_eq(ok_btn.title(), "OK")
  let buttons = alert.buttons()
  assert_eq(buttons.len(), 1)
}

///|
test "NSScreen mainScreen positive dimensions and backing scale" {
  ignore(@AppKit.ns_app())
  let screen = need(@AppKit.NSScreen::main_screen(), "NSScreen::main_screen")
  let { width: w, height: h, } = screen.frame().size
  assert_true(w > 0.0)
  assert_true(h > 0.0)
  let { width: vw, height: vh, } = screen.visible_frame().size
  assert_true(vw > 0.0 && vw <= w)
  assert_true(vh > 0.0 && vh <= h)
  assert_true(screen.backing_scale_factor() >= 1.0)
}

///|
test "NSPasteboard generalPasteboard read-only inspection" {
  let pb = @AppKit.NSPasteboard::general_pasteboard()
  assert_true(pb.as_nsobject().is_kind_of_class(@AppKit.NSPasteboard::class()))
  assert_true(pb.change_count() >= 0L)
  let name = pb.name()
  assert_true(name.length() > 0)
}

///|
test "NSMenu and NSMenuItem hierarchy, separator, and lookup" {
  let menu_raw = @AppKit.NSMenu::alloc()
  let menu = menu_raw.init_with_title("File")
  assert_eq(menu.title(), "File")
  assert_eq(menu.number_of_items(), 0L)

  let open_sel = @Objc2Runtime.sel_register(b"openDocument:")
  let item1 = menu.add_item_with_title(
    @Foundation.NSString::of("Open"),
    action=Some(open_sel),
    key_equivalent=@Foundation.NSString::of("o"),
  )
  item1.set_tag(101L)

  let sep = @AppKit.NSMenuItem::separator_item()
  assert_true(sep.is_separator_item())
  menu.add_item(sep)

  let item2_raw = @AppKit.NSMenuItem::alloc()
  let quit_sel = @Objc2Runtime.sel_register(b"terminate:")
  let item2 = item2_raw.init_with_title(
    @Foundation.NSString::of("Quit"),
    action=Some(quit_sel),
    key_equivalent=@Foundation.NSString::of("q"),
  )
  menu.add_item(item2)

  assert_eq(menu.number_of_items(), 3L)
  assert_eq(menu.index_of_item_with_title("Quit"), 2L)
  let found = need(menu.item_with_tag(101L), "item_with_tag(101)")
  assert_eq(found.title(), "Open")
  assert_eq(found.key_equivalent(), "o")
}

///|
test "NSWorkspace sharedWorkspace inspection" {
  let ws = @AppKit.NSWorkspace::shared_workspace()
  let same = @AppKit.NSWorkspace::shared_workspace()
  assert_true(ws == same)
  assert_true(ws.as_nsobject().is_kind_of_class(@AppKit.NSWorkspace::class()))
  let apps = ws.running_applications()
  assert_true(apps.len() > 0)
}

///|
test "MainThreadMarker synchronous UI covers and background thread obtain None" {
  @AppKit.with_main_thread_ui(mtm => {
    let app = @AppKit.NSApplication::shared_on_main(mtm)
    let expected = @AppKit.ns_app()
    assert_true(app == expected)

    let ctrl = @AppKit.NSControl::with_frame_on_main(
      mtm,
      @CoreFoundation.CGRect::new(5.0, 10.0, 120.0, 28.0),
    )
    assert_eq(
      ctrl.as_nsview().frame(),
      @CoreFoundation.CGRect::new(5.0, 10.0, 120.0, 28.0),
    )

    let lbl = @AppKit.NSTextField::label_on_main(mtm, "Main Thread Label")
    assert_eq(lbl.as_nscontrol().string_value(), "Main Thread Label")

    let btn = @AppKit.NSButton::new_on_main(mtm)
    btn.set_title("Apply")
    assert_eq(btn.title(), "Apply")

    let alert = @AppKit.NSAlert::new_on_main(mtm)
    alert.set_message_text("MTM Verified")
    assert_eq(alert.message_text(), "MTM Verified")
  })

  // Verify MainThreadMarker::obtain() returns None on a background NSOperationQueue
  let bg_queue = @Foundation.NSOperationQueue::new()
  let saw_none_off_main = Ref(false)
  let check_blk = need(
    @Objc2Runtime.with_any_thread_block(() => {
      @Objc2Runtime.block_void(() => {
        saw_none_off_main.val = @Objc2Runtime.MainThreadMarker::obtain() is None
      })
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
    @AppKit.with_main_thread_ui_async(mtm => {
      let app = @AppKit.NSApplication::shared_on_main(mtm)
      assert_true(
        app.as_nsobject().is_kind_of_class(@AppKit.NSApplication::class()),
      )

      let style_mask = @AppKit.NSWindowStyleMask::titled() |
        @AppKit.NSWindowStyleMask::closable() |
        @AppKit.NSWindowStyleMask::resizable()
      let win = @AppKit.NSWindow::buffered_rect_on_main(
        mtm,
        @CoreFoundation.CGRect::new(0.0, 0.0, 640.0, 480.0),
        style_mask,
      )
      assert_false(win.is_released_when_closed())
      win.set_title("Loading Workspace...")

      let content = need(win.content_view(), "contentView")
      let toolbar = @AppKit.NSView::with_frame_on_main(
        mtm,
        @CoreFoundation.CGRect::new(0.0, 432.0, 640.0, 48.0),
      )
      let sidebar = @AppKit.NSView::with_frame_on_main(
        mtm,
        @CoreFoundation.CGRect::new(0.0, 28.0, 180.0, 404.0),
      )
      let detail = @AppKit.NSView::with_frame_on_main(
        mtm,
        @CoreFoundation.CGRect::new(180.0, 28.0, 460.0, 404.0),
      )
      let status_bar = @AppKit.NSView::with_frame_on_main(
        mtm,
        @CoreFoundation.CGRect::new(0.0, 0.0, 640.0, 28.0),
      )
      let status_label = @AppKit.NSTextField::label_on_main(mtm, "Pending...")
      status_bar.add_subview(status_label.as_nscontrol().as_nsview())

      content.add_subview(toolbar)
      content.add_subview(sidebar)
      content.add_subview(detail)
      content.add_subview(status_bar)
      assert_eq(content.subviews().len(), 4)

      // Dispatch background computation on NSOperationQueue and hop result back
      // onto the main RunLoop via block_main_id + AsyncBox
      let bg_queue = @Foundation.NSOperationQueue::new()
      let bg_done_box = @Objc2Runtime.AsyncBox::new()
      let ui_applied_box = @Objc2Runtime.AsyncBox::new()
      let callback_ran_on_main = Ref(false)
      let worker_ran_off_main = Ref(false)

      let main_ui_cb = need(
        @Objc2Runtime.block_main_id(raw_obj => {
          callback_ran_on_main.val = @Objc2Runtime.is_main_thread()
          let hop_mtm = @Objc2Runtime.MainThreadMarker::assert_main()
          let title_ns = @Foundation.NSString::from_object(
            need(raw_obj, "block_main_id payload"),
          )
          win.set_title(title_ns)
          status_label.as_nscontrol().set_string_value(title_ns)
          let badge = @AppKit.NSView::with_frame_on_main(
            hop_mtm,
            @CoreFoundation.CGRect::new(16.0, 16.0, 140.0, 32.0),
          )
          detail.add_subview(badge)
          @Objc2Runtime.block_call_void(ui_applied_box.block_void())
        }),
        "block_main_id",
      )

      let computed_title = @Foundation.NSString::of(
        "objc2 Async AppKit Ready (4 panes)",
      )
      // The worker Block runs MoonBit on an NSOperationQueue thread, so it
      // must be AnyThread; a default (MainOnly) void Block hops to main.
      let bg_op = need(
        @Objc2Runtime.with_any_thread_block(() => {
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
          })
        }),
        "bg_op",
      )
      bg_queue.add_operation_with_block_raw(bg_op)

      let bg_result_obj = need(bg_done_box.wait_id(), "bg_done_box.wait_id")
      assert_eq(
        @Foundation.NSString::from_object(bg_result_obj).to_string(),
        "objc2 Async AppKit Ready (4 panes)",
      )
      let waited = @Objc2Runtime.with_timeout_ms(5000, () => {
        ui_applied_box.wait_void()
        true
      })
      assert_eq(waited, Some(true))

      assert_true(worker_ran_off_main.val)
      assert_true(callback_ran_on_main.val)
      assert_eq(win.title(), "objc2 Async AppKit Ready (4 panes)")
      assert_eq(
        status_label.as_nscontrol().string_value(),
        "objc2 Async AppKit Ready (4 panes)",
      )

      assert_eq(content.frame().size, @CoreFoundation.CGSize::new(640.0, 480.0))
      assert_eq(
        detail.frame(),
        @CoreFoundation.CGRect::new(180.0, 28.0, 460.0, 404.0),
      )

      assert_eq(content.subviews().len(), 4)
      assert_eq(detail.subviews().len(), 1)
      assert_eq(status_bar.subviews().len(), 1)
    })
  })
}

///|
test "run_async_with_runloop concurrent NSOperationQueue barrier and dynamic NSView layout resize" {
  @Objc2Runtime.run_async_with_runloop(() => {
    @AppKit.with_main_thread_ui_async(mtm => {
      let style_mask = @AppKit.NSWindowStyleMask::borderless()
      let win = @AppKit.NSWindow::buffered_rect_on_main(
        mtm,
        @CoreFoundation.CGRect::new(0.0, 0.0, 500.0, 300.0),
        style_mask,
      )
      let content = need(win.content_view(), "contentView")
      let cards : Array[@AppKit.NSView] = []
      let mut idx = 0
      while idx < 3 {
        let x = (idx * 160).to_double()
        let card = @AppKit.NSView::with_frame_on_main(
          mtm,
          @CoreFoundation.CGRect::new(x, 10.0, 150.0, 280.0),
        )
        content.add_subview(card)
        cards.push(card)
        idx = idx + 1
      }
      assert_eq(content.subviews().len(), 3)

      let bg_queue = @Foundation.NSOperationQueue::new()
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
        cards[j].set_frame({ ..old, size: { ..old.size, height: heights[j], }, })
        j = j + 1
      }
      win.set_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 520.0, 320.0),
        display=false,
      )
      win.set_title("Layout Synchronized")

      assert_eq(win.title(), "Layout Synchronized")
      assert_eq(
        need(win.content_view(), "resized contentView").frame().size,
        @CoreFoundation.CGSize::new(520.0, 320.0),
      )
      assert_eq(cards[0].frame().size.height, 120.0)
      assert_eq(cards[1].frame().size.height, 160.0)
      assert_eq(cards[2].frame().size.height, 200.0)
      assert_eq(
        cards[1].frame(),
        @CoreFoundation.CGRect::new(160.0, 10.0, 150.0, 160.0),
      )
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
  let view = @AppKit.NSView::new_on_main(mtm)
  let tf = @AppKit.NSTextField::new_on_main(mtm)
  let _ = verify_main_thread_only_witness(view)
  let _ = verify_main_thread_only_witness(tf)

  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  assert_true(style.contains(@AppKit.NSWindowStyleMask::titled()))
  assert_true(style.contains(@AppKit.NSWindowStyleMask::closable()))
  let raw_win : @AppKit.NSWindow = @AppKit.NSWindow::alloc_on_main(mtm)
  let win = raw_win.init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
    style_mask=style,
    backing=@AppKit.NSBackingStoreBuffered,
    defer_=true,
  )
  assert_eq(
    win.style_mask() & @AppKit.NSWindowStyleMask::titled(),
    @AppKit.NSWindowStyleMask::titled(),
  )
}

///|
test "NSLayoutManager glyphRange with actualCharacterRange out (struct return + struct out)" {
  let storage = @AppKit.NSTextStorage::alloc().init_with_string(
    @Foundation.NSString::of("hello world"),
  )
  let lm = @AppKit.NSLayoutManager::new()
  let tc = @AppKit.NSTextContainer::alloc().init_with_size(
    @CoreFoundation.CGSize::new(200.0, 100.0),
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
  assert_true(storage.layout_managers().len() > 0)
}

///|
test "NSSpellChecker grammar check: NSRange return plus details Out[NSArray]" {
  let checker = @AppKit.NSSpellChecker::shared_spell_checker()
  let tag = @AppKit.NSSpellChecker::unique_spell_document_tag()
  let details : @Objc2Runtime.Out[@Foundation.NSArray] = @Objc2Runtime.Out::new()
  let range = checker.check_grammar_of_string(
    @Foundation.NSString::of("This is fine."),
    starting_at=0L,
    language=None,
    wrap=false,
    in_spell_document_with_tag=tag,
    details~,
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
  let app = @AppKit.ns_app()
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
    @AppKit.NSBitmapImageRep::new_with_bitmap_data_planes(
      b"",
      pixels_wide=4L,
      pixels_high=4L,
      bits_per_sample=8L,
      samples_per_pixel=4L,
      has_alpha=true,
      is_planar=false,
      color_space_name=need(
        @AppKit.ns_device_rgb_color_space(),
        "NSDeviceRGBColorSpace",
      ),
      bytes_per_row=0L,
      bits_per_pixel=0L,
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
  @AppKit.NSBitmapImageRep::get_tiff_compression_types(list, count~)
  assert_true(count.val > 0L)
  assert_false(list.val.is_null())
}

///|
test "NSControl::on_action and NSMenuItem::on_action fire and cancel cleanly" {
  ignore(@AppKit.ns_app())
  let btn = @AppKit.NSButton::new()
  let btn_clicks = Ref(0)
  let btn_sub = btn
    .as_nscontrol()
    .on_action(fn(_ctrl) { btn_clicks.val = btn_clicks.val + 1 })
  assert_true(btn_sub.is_active())
  btn.as_nscontrol().perform_click()
  assert_eq(btn_clicks.val, 1)
  btn_sub.cancel()
  assert_false(btn_sub.is_active())
  btn_sub.cancel()
  btn.as_nscontrol().perform_click()
  assert_eq(btn_clicks.val, 1)

  let menu = @AppKit.NSMenu::alloc().init_with_title("Actions")
  let item = @AppKit.NSMenuItem::alloc().init_with_title(
    "Ping",
    action=None,
    key_equivalent="",
  )
  let item_hits = Ref(0)
  let item_sub = item.on_action(fn(_it) { item_hits.val = item_hits.val + 1 })
  menu.add_item(item)
  assert_true(item_sub.is_active())
  menu.perform_action_for_item_at_index(0L)
  assert_eq(item_hits.val, 1)
  item_sub.cancel()
  assert_false(item_sub.is_active())
  menu.perform_action_for_item_at_index(0L)
  assert_eq(item_hits.val, 1)
}

///|
test "NSBitmapImageRep::bitmap_data returns Ptr and preserves interior 0x00 RGBA bytes" {
  let rep = need(
    @AppKit.NSBitmapImageRep::new_with_bitmap_data_planes(
      b"",
      pixels_wide=2L,
      pixels_high=2L,
      bits_per_sample=8L,
      samples_per_pixel=4L,
      has_alpha=true,
      is_planar=false,
      color_space_name=need(
        @AppKit.ns_device_rgb_color_space(),
        "NSDeviceRGBColorSpace",
      ),
      bytes_per_row=8L,
      bits_per_pixel=32L,
    ),
    "rep",
  )
  let ptr : @Objc2Runtime.Ptr = rep.bitmap_data()
  assert_false(ptr.is_null())
  let rgba = b"\x00\xFF\x00\xFF\x12\x00\x34\x80\x00\x00\x00\x00\xAA\xBB\xCC\xDD"
  ptr.copy_bytes_from(rgba)
  assert_eq(ptr.read_bytes(16), rgba)
  ignore(rep)
}

///|
test "NSPasteboard text/set_text/has_text and clipboard helpers" {
  let pb = @AppKit.NSPasteboard::pasteboard_with_unique_name()
  assert_false(pb.has_text())
  assert_eq(pb.text(), None)
  assert_true(pb.set_text("hello objc2"))
  assert_true(pb.has_text())
  assert_eq(pb.text(), Some("hello objc2"))
  ignore(pb.clear_contents())
  assert_false(pb.has_text())
  assert_eq(pb.text(), None)
  pb.release_globally()

  // Read-only probe on general pasteboard helpers
  ignore(@AppKit.has_clipboard_text())
  ignore(@AppKit.clipboard_text())
}

///|
test "AppKit dark mode, on_appearance_change, button on_click, text field, window events" {
  let app = @AppKit.ns_app()
  ignore(app.is_dark_mode())
  let app_sub = app.on_appearance_change(fn(_dark) { () })
  assert_true(app_sub.is_active())
  app_sub.cancel()
  assert_false(app_sub.is_active())

  let btn = @AppKit.NSButton::button_with_title("Tap")
  let clicks = Ref(0)
  let seen_title = Ref("")
  let click_sub = btn.on_click(fn(b) {
    seen_title.val = b.title()
    clicks.val = clicks.val + 1
  })
  btn.as_nscontrol().perform_click()
  assert_eq(seen_title.val, "Tap")
  assert_eq(clicks.val, 1)
  click_sub.cancel()
  btn.as_nscontrol().perform_click()
  assert_eq(clicks.val, 1)

  let tf = @AppKit.NSTextField::label("init")
  assert_eq(tf.text(), "init")
  tf.set_text("updated")
  assert_eq(tf.text(), "updated")

  let changed : Array[String] = []
  let tf_sub = tf.on_change(fn(_field, s) { changed.push(s) })
  let change_name = @AppKit.ns_control_text_did_change_notification().unwrap_or(
    "NSControlTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().post_name(
    change_name,
    Some(tf.as_nsobject()),
  )
  assert_eq(changed, ["updated"])
  tf_sub.cancel()
  @Foundation.NSNotificationCenter::default_center().post_name(
    change_name,
    Some(tf.as_nsobject()),
  )
  assert_eq(changed, ["updated"])

  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 120.0),
    style,
  )
  ignore(win.is_dark_mode())

  let resized = Ref(0)
  let resize_sub = win.on_resize(fn(_w) { resized.val = resized.val + 1 })
  win.set_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 260.0, 160.0),
    display=false,
  )
  assert_true(resized.val >= 1)
  let before_cancel_resize = resized.val
  resize_sub.cancel()
  win.set_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 180.0),
    display=false,
  )
  assert_eq(resized.val, before_cancel_resize)

  let closed = Ref(0)
  let close_sub = win.on_will_close(fn(_w) { closed.val = closed.val + 1 })
  win.close()
  assert_eq(closed.val, 1)
  close_sub.cancel()
  win.close()
  assert_eq(closed.val, 1)

  ignore(@AppKit.is_reduce_motion_enabled())
  let dl_view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  let dl_sub = dl_view.on_display_frame(fn(_ts_ms) { () })
  assert_true(dl_sub.is_active())
  dl_sub.cancel()
  assert_false(dl_sub.is_active())
}

///|
test "NSCursor helpers, CursorStyle, and NSView::set_cursor / clear_cursor" {
  ignore(@AppKit.ns_app())
  assert_true(@AppKit.NSCursor::arrow() == @AppKit.NSCursor::arrow_cursor())
  assert_true(
    @AppKit.NSCursor::pointing_hand() ==
    @AppKit.NSCursor::pointing_hand_cursor(),
  )
  assert_true(@AppKit.NSCursor::ibeam() == @AppKit.NSCursor::i_beam_cursor())
  assert_true(
    @AppKit.NSCursor::crosshair() == @AppKit.NSCursor::crosshair_cursor(),
  )
  assert_true(
    @AppKit.NSCursor::resize_left_right() ==
    @AppKit.NSCursor::resize_left_right_cursor(),
  )
  assert_true(
    @AppKit.NSCursor::resize_up_down() ==
    @AppKit.NSCursor::resize_up_down_cursor(),
  )
  assert_true(
    @AppKit.NSCursor::open_hand() == @AppKit.NSCursor::open_hand_cursor(),
  )
  assert_true(
    @AppKit.NSCursor::closed_hand() == @AppKit.NSCursor::closed_hand_cursor(),
  )
  assert_true(
    @AppKit.NSCursor::operation_not_allowed() ==
    @AppKit.NSCursor::operation_not_allowed_cursor(),
  )

  let style = @AppKit.CursorStyle::PointingHand
  assert_eq(style.to_string(), "PointingHand")
  assert_true(
    @AppKit.NSCursor::from_style(style) == @AppKit.NSCursor::pointing_hand(),
  )
  assert_true(@AppKit.CursorStyle::IBeam != style)
  assert_eq(@AppKit.CursorStyle::ZoomIn.to_string(), "ZoomIn")
  assert_true(
    @AppKit.NSCursor::from_style(@AppKit.CursorStyle::ZoomIn) ==
    @AppKit.NSCursor::zoom_in(),
  )
  assert_eq(@AppKit.CursorStyle::ZoomOut.to_string(), "ZoomOut")
  assert_true(
    @AppKit.NSCursor::from_style(@AppKit.CursorStyle::ZoomOut) ==
    @AppKit.NSCursor::zoom_out(),
  )
  assert_eq(@AppKit.CursorStyle::Invisible.to_string(), "Invisible")
  assert_true(
    @AppKit.NSCursor::from_style(@AppKit.CursorStyle::Invisible) ==
    @AppKit.NSCursor::invisible(),
  )

  let view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 40.0),
  )
  view.set_cursor(@AppKit.NSCursor::pointing_hand())
  view.set_cursor_style(@AppKit.CursorStyle::IBeam)
  view.set_cursor_style(@AppKit.CursorStyle::ZoomIn)
  view.set_cursor_style(@AppKit.CursorStyle::Invisible)
  view.clear_cursor()
}

///|
test "NSMenu::new_popup, add_action_item, add_separator, and popup_in_view signature" {
  ignore(@AppKit.ns_app())
  let menu = @AppKit.NSMenu::new_popup(title="Context")
  assert_false(menu.autoenables_items())

  let hits = Ref(0)
  let seen = Ref("")
  let s1 = menu.add_action_item(
    "Copy",
    fn(it) {
      hits.val = hits.val + 1
      seen.val = it.title()
    },
    key_equivalent="c",
    checked=true,
  )
  menu.add_separator()
  let s2 = menu.add_action_item(
    "Disabled",
    fn(_it) { hits.val = hits.val + 100 },
    enabled=false,
  )
  assert_eq(menu.number_of_items(), 3L)
  let item0 = need(menu.item_at_index(0L), "item0")
  assert_true(item0.is_enabled())
  assert_eq(item0.state(), 1L)
  assert_eq(item0.key_equivalent(), "c")
  assert_true(need(menu.item_at_index(1L), "item1").is_separator_item())
  assert_false(need(menu.item_at_index(2L), "item2").is_enabled())

  menu.perform_action_for_item_at_index(0L)
  assert_eq(hits.val, 1)
  assert_eq(seen.val, "Copy")

  s1.cancel()
  assert_false(s1.is_active())
  menu.perform_action_for_item_at_index(0L)
  assert_eq(hits.val, 1)
  s2.cancel()

  let _popup_fn : (@AppKit.NSMenu, @AppKit.NSView, Double, Double) -> Bool = @AppKit.NSMenu::popup_in_view
}

///|
test "NSView::on_file_drop registers NSPasteboardTypeFileURL and dispatches local files" {
  ignore(@AppKit.ns_app())
  let view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
  )
  let dropped : Array[(Array[String], @CoreFoundation.CGPoint)] = []
  let sub = view.on_file_drop(fn(paths, pt) {
    dropped.push((paths, pt))
    true
  })
  assert_true(sub.is_active())
  let subs = view.subviews()
  assert_eq(subs.len(), 1)
  let drop_view = need(subs[0], "drop_view")
  let ptype = @AppKit.ns_pasteboard_type_file_url().unwrap_or("public.file-url")
  let reg_arr : Array[@Foundation.NSString] = drop_view
    .registered_dragged_types()
    .to_array()
  let reg_types = reg_arr.map(fn(s) { s.to_string() })
  assert_true(reg_types.contains(ptype))

  let pb = @AppKit.NSPasteboard::pasteboard_with_unique_name()
  defer pb.release_globally()
  ignore(pb.clear_contents())
  assert_true(pb.set_string("file:///tmp/objc2-w12.txt", for_type=ptype))

  let drag_info_obj = need(
    @Objc2Runtime.ClassDecl::new(
      "Obc2TestDraggingInfo_\{@Objc2Runtime.image_id()}",
    ).conform("NSDraggingInfo")
    |> @AppKit.NSDraggingInfo::on_dragging_pasteboard(fn(_me) { Some(pb) })
    |> @AppKit.NSDraggingInfo::on_dragging_location(fn(_me) {
      @CoreFoundation.CGPoint::new(24.0, 36.0)
    })
    |> @AppKit.NSDraggingInfo::on_dragging_source_operation_mask(fn(_me) {
      @AppKit.NSDragOperation::copy()
    })
    |> @Objc2Runtime.ClassDecl::instance(),
    "drag_info",
  )
  let drag_info = @AppKit.NSDraggingInfo::from_object(drag_info_obj)
  let dest = drop_view.as_nsdraggingdestination()
  assert_eq(dest.dragging_entered(drag_info), @AppKit.NSDragOperation::copy())
  assert_true(dest.prepare_for_drag_operation(drag_info))
  assert_true(dest.perform_drag_operation(drag_info))
  assert_eq(dropped.length(), 1)
  assert_eq(dropped[0].0, ["/tmp/objc2-w12.txt"])
  assert_eq(dropped[0].1, @CoreFoundation.CGPoint::new(24.0, 36.0))

  sub.cancel()
  assert_false(sub.is_active())
  assert_eq(view.subviews().len(), 0)
  assert_false(dest.perform_drag_operation(drag_info))
}

///|
test "perform_generic_haptic and perform_haptic patterns do not crash" {
  ignore(@AppKit.ns_app())
  @AppKit.perform_generic_haptic()
  assert_true(@AppKit.perform_haptic("generic"))
  assert_true(@AppKit.perform_haptic("alignment"))
  assert_true(@AppKit.perform_haptic("level"))
  assert_false(@AppKit.perform_haptic("unknown"))
  assert_false(@AppKit.perform_haptic(""))
}

///|
test "NSView::begin_file_drag validation and windowless rejection" {
  ignore(@AppKit.ns_app())
  let view = @AppKit.NSView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0),
  )
  let ev = need(
    @AppKit.NSEvent::mouse_event_with_type(
      @AppKit.NSEventType::left_mouse_dragged(),
      location=@CoreFoundation.CGPoint::new(50.0, 50.0),
      modifier_flags=@Objc2Runtime.Bitflags::new(0L),
      timestamp=0.0,
      window_number=0L,
      context=None,
      event_number=0L,
      click_count=1L,
      pressure=1.0,
    ),
    "synthetic drag event",
  )
  // Unparented view (no window) and empty/invalid paths must return false cleanly
  assert_false(view.begin_file_drag([], ev))
  assert_false(view.begin_file_drag(["/tmp"], ev))

  let win = @AppKit.NSWindow::alloc().init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 200.0),
    style_mask=@AppKit.NSWindowStyleMask::titled(),
    backing=@AppKit.NSBackingStoreType::buffered(),
    defer_=true,
  )
  win.set_content_view(Some(view))
  assert_false(view.begin_file_drag([], ev))
  assert_false(
    view.begin_file_drag(["relative/path.txt", "https://example.com/a"], ev),
  )
}

///|
test "Wave 15: cursor extensions, local event monitor, mouse tracking, and file_drop_events" {
  ignore(@AppKit.ns_app())

  // Cursor helpers
  let inv = @AppKit.NSCursor::invisible()
  assert_true(inv == @AppKit.NSCursor::invisible())
  ignore(@AppKit.NSCursor::zoom_in())
  ignore(@AppKit.NSCursor::zoom_out())
  ignore(@AppKit.NSCursor::frame_resize_nwse())
  ignore(@AppKit.NSCursor::frame_resize_nesw())

  // Local event monitor Subscription
  let mon_sub = @AppKit.NSEvent::on_local_events(
    @AppKit.NSEventMask::mouse_moved(),
    fn(ev) { Some(ev) },
  )
  assert_true(mon_sub.is_active())
  mon_sub.cancel()
  assert_false(mon_sub.is_active())
  mon_sub.cancel()

  // Mouse tracking Subscription
  let view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 60.0),
  )
  let track_sub = view.on_mouse_tracking(
    on_moved=fn(_) { () },
    on_entered=fn(_) { () },
    on_exited=fn(_) { () },
    on_cursor_update=fn(_) { () },
  )
  assert_true(track_sub.is_active())
  assert_eq(view.tracking_areas().len(), 1)
  track_sub.cancel()
  assert_false(track_sub.is_active())
  assert_eq(view.tracking_areas().len(), 0)

  // File drop lifecycle events (enter, exit, perform, end)
  let phases : Array[String] = []
  let drop_sub = view.on_file_drop_events(
    on_entered=fn(paths, _pt) {
      phases.push("enter:" + paths[0])
      true
    },
    on_exited=fn() { phases.push("exit") },
    on_perform=fn(paths, _pt) {
      phases.push("perform:" + paths[0])
      true
    },
    on_ended=fn() { phases.push("end") },
  )
  let drop_view = need(view.subviews()[0], "drop_view")
  let ptype = @AppKit.ns_pasteboard_type_file_url().unwrap_or("public.file-url")
  let pb = @AppKit.NSPasteboard::pasteboard_with_unique_name()
  defer pb.release_globally()
  ignore(pb.clear_contents())
  assert_true(pb.set_string("file:///tmp/objc2-w15-drop.txt", for_type=ptype))

  let drag_info_obj = need(
    @Objc2Runtime.ClassDecl::new(
      "Obc2TestDraggingInfoW15_\{@Objc2Runtime.image_id()}",
    ).conform("NSDraggingInfo")
    |> @AppKit.NSDraggingInfo::on_dragging_pasteboard(fn(_me) { Some(pb) })
    |> @AppKit.NSDraggingInfo::on_dragging_location(fn(_me) {
      @CoreFoundation.CGPoint::new(10.0, 20.0)
    })
    |> @AppKit.NSDraggingInfo::on_dragging_source_operation_mask(fn(_me) {
      @AppKit.NSDragOperation::copy()
    })
    |> @Objc2Runtime.ClassDecl::instance(),
    "drag_info_w15",
  )
  let drag_info = @AppKit.NSDraggingInfo::from_object(drag_info_obj)
  let dest = drop_view.as_nsdraggingdestination()
  assert_false(dest.wants_periodic_dragging_updates())
  assert_eq(dest.dragging_entered(drag_info), @AppKit.NSDragOperation::copy())
  dest.dragging_exited()
  assert_true(dest.perform_drag_operation(drag_info))
  dest.dragging_ended(drag_info)
  assert_eq(phases, [
    "enter:/tmp/objc2-w15-drop.txt", "exit", "perform:/tmp/objc2-w15-drop.txt", "end",
  ])
  drop_sub.cancel()
}

///|
test "Wave 15: panels config, passthrough vibrancy/glass, and NSWindow titlebar/safe area" {
  ignore(@AppKit.ns_app())
  assert_eq(@AppKit.NS_MODAL_RESPONSE_CANCEL, 0L)
  assert_eq(@AppKit.NS_MODAL_RESPONSE_OK, 1L)

  let open_panel = need(
    @AppKit.NSOpenPanel::new_configured(
      title="Open Test",
      extensions=["png", "txt"],
      can_choose_files=true,
      can_choose_directories=true,
      allows_multiple_selection=true,
    ),
    "open_panel",
  )
  assert_true(open_panel.can_choose_files())
  assert_true(open_panel.can_choose_directories())
  assert_true(open_panel.allows_multiple_selection())
  let _open_present = fn(
    p : @AppKit.NSOpenPanel,
    w : @AppKit.NSWindow?,
    cb : (Array[@Foundation.NSURL]) -> Unit,
  ) {
    p.present(window?=w, cb)
  }
  let _open_async : async (@AppKit.NSOpenPanel, @AppKit.NSWindow?) -> Array[
    @Foundation.NSURL,
  ] raise @Objc2Runtime.CocoaError = (p, w) => p.pick_urls_async(window?=w)
  ignore(_open_present)
  ignore(_open_async)

  let save_panel = need(
    @AppKit.NSSavePanel::new_configured(
      title="Save Test",
      default_name="out.png",
      extensions=["png"],
    ),
    "save_panel",
  )
  assert_eq(save_panel.name_field_string_value(), "out.png")
  let _save_present = fn(
    p : @AppKit.NSSavePanel,
    w : @AppKit.NSWindow?,
    cb : (@Foundation.NSURL?) -> Unit,
  ) {
    p.present(window?=w, cb)
  }
  let _save_async : async (@AppKit.NSSavePanel, @AppKit.NSWindow?) -> @Foundation.NSURL? raise @Objc2Runtime.CocoaError = (
    p,
    w,
  ) => p.pick_url_async(window?=w)
  ignore(_save_present)
  ignore(_save_async)

  // Passthrough view & vibrancy / glass fallback
  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 120.0)
  let pt = @AppKit.NSView::new_passthrough(frame)
  assert_true(pt.hit_test(@CoreFoundation.CGPoint::new(10.0, 10.0)) is None)

  let vev = @AppKit.make_visual_effect_view(frame, passthrough_hit_test=true)
  assert_true(vev.hit_test(@CoreFoundation.CGPoint::new(10.0, 10.0)) is None)

  let (glass_or_vev, _used_glass) = @AppKit.make_glass_or_visual_effect_view(
    frame,
    clear_glass=true,
    corner_radius=12.0,
    passthrough_hit_test=true,
  )
  assert_true(
    glass_or_vev.hit_test(@CoreFoundation.CGPoint::new(10.0, 10.0)) is None,
  )

  // Window titlebar & safe area
  let mask = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
    mask,
  )
  win.set_titlebar_style(transparent=true, hide_title=true)
  assert_true(win.titlebar_appears_transparent())
  assert_eq(win.title_visibility(), @AppKit.NSWindowTitleVisibility::hidden())
  let insets = win.effective_safe_area_insets()
  assert_true(insets.left > 0.0)
  win.set_titlebar_style(transparent=false)
  assert_false(win.titlebar_appears_transparent())
}

///|
test "Wave 18: NSTextField::on_submit, NSTextView::on_text_changed, and NSImage::from_bytes" {
  ignore(@AppKit.ns_app())

  // NSTextField::on_submit
  let tf = @AppKit.NSTextField::label("initial")
  tf.set_text("hello submit")
  let submitted : Array[String] = []
  let sub = tf.on_submit(fn(s) { submitted.push(s) })
  assert_true(sub.is_active())
  assert_true(
    tf
    .as_nscontrol()
    .send_action(
      action=tf.as_nscontrol().action(),
      to?=tf.as_nscontrol().target(),
    ),
  )
  assert_eq(submitted, ["hello submit"])
  tf.set_text("second submit")
  assert_true(
    tf
    .as_nscontrol()
    .send_action(
      action=tf.as_nscontrol().action(),
      to?=tf.as_nscontrol().target(),
    ),
  )
  assert_eq(submitted, ["hello submit", "second submit"])
  sub.cancel()
  assert_false(sub.is_active())
  sub.cancel()
  assert_false(
    tf
    .as_nscontrol()
    .send_action(
      action=tf.as_nscontrol().action(),
      to?=tf.as_nscontrol().target(),
    ),
  )
  assert_eq(submitted, ["hello submit", "second submit"])

  // NSTextView::on_text_changed
  let tv = @AppKit.NSTextView::new()
  let other_tv = @AppKit.NSTextView::new()
  let tv_changes : Array[String] = []
  let tv_sub = tv.on_text_changed(fn(s) { tv_changes.push(s) })
  assert_true(tv_sub.is_active())
  tv.as_nstext().set_string("draft 1")
  other_tv.as_nstext().set_string("other")
  let tv_note_name = @AppKit.ns_text_did_change_notification().unwrap_or(
    "NSTextDidChangeNotification",
  )
  let center = @Foundation.NSNotificationCenter::default_center()
  center.post_name(tv_note_name, Some(other_tv.as_nsobject()))
  assert_eq(tv_changes, [])
  center.post_name(tv_note_name, Some(tv.as_nsobject()))
  assert_eq(tv_changes, ["draft 1"])
  tv_sub.cancel()
  assert_false(tv_sub.is_active())
  tv_sub.cancel()
  tv.as_nstext().set_string("draft 2")
  center.post_name(tv_note_name, Some(tv.as_nsobject()))
  assert_eq(tv_changes, ["draft 1"])

  // NSImage::from_bytes
  let png_1x1 = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82"
  let img = need(@AppKit.NSImage::from_bytes(png_1x1), "NSImage::from_bytes")
  assert_true(img.size().width > 0.0)
  assert_true(img.size().height > 0.0)
  assert_true(@AppKit.NSImage::from_bytes(b"not an image") is None)
  assert_true(@AppKit.NSImage::from_bytes(b"") is None)
}

///|
test "Wave 19: NSTextField/NSTextView selection_range and NSPasteboard::set_rgba/get_rgba" {
  ignore(@AppKit.ns_app())

  // NSTextField::selection_range when not editing -> None, set_selection_range is a no-op
  let tf = @AppKit.NSTextField::new_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 24.0),
  )
  tf.set_editable(true)
  tf.set_selectable(true)
  tf.set_text("hello world")
  assert_eq(tf.selection_range(), None)
  tf.set_selection_range(2, 5)
  assert_eq(tf.selection_range(), None)

  // Activate field editor inside an NSWindow
  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 120.0),
    style,
  )
  match win.content_view() {
    Some(cv) => cv.add_subview(tf.as_nsview())
    None => ()
  }
  if win.make_first_responder(Some(tf.as_nsview().as_nsresponder())) {
    tf.set_selection_range(2, 5)
    assert_eq(tf.selection_range(), Some((2, 5)))
    tf.set_selection_range(-3, 99)
    assert_eq(tf.selection_range(), Some((0, 11)))
  }
  win.close()

  // NSTextView::selection_range / set_selection_range
  let tv = @AppKit.NSTextView::new()
  tv.as_nstext().set_string("abcdef")
  tv.set_selection_range(1, 4)
  assert_eq(tv.selection_range(), (1, 4))
  tv.set_selection_range(-2, 50)
  assert_eq(tv.selection_range(), (0, 6))
  tv.set_selection_range(99, 5)
  assert_eq(tv.selection_range(), (6, 0))

  // NSPasteboard::set_rgba / get_rgba
  let pb = @AppKit.NSPasteboard::pasteboard_with_unique_name()
  assert_true(pb.get_rgba() is None)
  let rgba = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\x12\x34\x56\x80"
  assert_false(pb.set_rgba(0, 2, rgba))
  assert_false(pb.set_rgba(2, 2, b"\x00\x01"))
  assert_true(pb.set_rgba(2, 2, rgba))
  let (w, h, got) = need(pb.get_rgba(), "pb.get_rgba")
  assert_eq(w, 2)
  assert_eq(h, 2)
  assert_eq(got, rgba)
  ignore(pb.clear_contents())
  assert_true(pb.get_rgba() is None)
  pb.release_globally()
}

///|
test "Wave 20: NSWindow::configure_chromeless_titlebar, perform_drag_with_current_event, and install_vibrancy_view" {
  ignore(@AppKit.ns_app())

  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable() |
    @AppKit.NSWindowStyleMask::resizable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 360.0, 240.0),
    style,
  )

  win.configure_chromeless_titlebar(
    hidden_titlebar=true,
    transparent=true,
    full_size_content=true,
  )
  assert_true(win.titlebar_appears_transparent())
  assert_eq(win.title_visibility(), @AppKit.NSWindowTitleVisibility::hidden())
  assert_true(
    win
    .style_mask()
    .contains(@AppKit.NSWindowStyleMask::full_size_content_view()),
  )

  win.configure_chromeless_titlebar(
    hidden_titlebar=false,
    transparent=false,
    full_size_content=false,
  )
  assert_false(win.titlebar_appears_transparent())
  assert_eq(win.title_visibility(), @AppKit.NSWindowTitleVisibility::visible())
  assert_false(
    win
    .style_mask()
    .contains(@AppKit.NSWindowStyleMask::full_size_content_view()),
  )

  // Headless test has no mouse-down currentEvent -> safely returns false
  assert_false(win.perform_drag_with_current_event())

  let content = need(win.content_view(), "contentView")
  let child = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(10.0, 10.0, 100.0, 40.0),
  )
  content.add_subview(child)

  let vev = need(
    @AppKit.install_vibrancy_view(
      win,
      material=@AppKit.NSVisualEffectMaterialSidebar.to_int(),
      blending_mode=@AppKit.NSVisualEffectBlendingModeBehindWindow.to_int(),
    ),
    "install_vibrancy_view",
  )
  assert_eq(vev.material(), @AppKit.NSVisualEffectMaterial::sidebar())
  assert_eq(
    vev.blending_mode(),
    @AppKit.NSVisualEffectBlendingMode::behind_window(),
  )
  assert_false(win.is_opaque())
  assert_eq(content.subviews().len(), 2)
  let first_subview : @AppKit.NSView = need(
    content.subviews().get_as(0),
    "first_subview",
  )
  assert_true(first_subview == vev.as_nsview())
  assert_eq(vev.as_nsview().frame(), content.bounds())

  // Default arguments form
  let win2 = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 150.0),
    style,
  )
  let vev2 = need(
    @AppKit.install_vibrancy_view(win2),
    "install_vibrancy_view default",
  )
  assert_eq(
    vev2.material(),
    @AppKit.NSVisualEffectMaterial::under_window_background(),
  )
  assert_eq(
    vev2.blending_mode(),
    @AppKit.NSVisualEffectBlendingMode::behind_window(),
  )

  win.close()
  win2.close()
}

///|
test "Wave 21: NSScreen enumeration and secondary NSWindow lifecycle helpers" {
  let app = @AppKit.ns_app()
  let screens = @AppKit.NSScreen::enumerate_screens()
  if screens.length() > 0 {
    let primary = need(@AppKit.NSScreen::primary_screen(), "primary_screen")
    assert_true(screens[0].is_primary)
    assert_true(screens[0].screen == primary)
    assert_true(screens[0].frame.size.width > 0.0)
    assert_true(screens[0].frame.size.height > 0.0)
    assert_true(screens[0].backing_scale_factor > 0.0)
  }

  let parent = @AppKit.NSWindow::create_secondary(
    320.0,
    240.0,
    title="Primary Host",
    floating=false,
  )
  assert_eq(parent.title(), "Primary Host")
  assert_eq(parent.level(), @AppKit.NS_WINDOW_LEVEL_NORMAL)
  assert_true(app.all_windows().length() >= 1)

  let child = @AppKit.NSWindow::create_secondary(
    180.0,
    120.0,
    title="Inspector",
    floating=true,
    resizable=false,
  )
  assert_eq(child.title(), "Inspector")
  assert_eq(child.level(), @AppKit.NS_WINDOW_LEVEL_FLOATING)

  let moved_hits = Ref(0)
  let move_sub = child.on_did_move(fn(_w) {
    moved_hits.val = moved_hits.val + 1
  })
  let key_sub = parent.on_did_become_key(fn(_w) { () })
  let resign_sub = parent.on_did_resign_key(fn(_w) { () })
  let screen_sub = parent.on_did_change_screen(fn(_w) { () })

  parent.attach_child(child)
  assert_eq(parent.child_window_list().length(), 1)
  match @AppKit.NSScreen::primary_screen() {
    Some(scr) => child.move_to_screen(scr)
    None => ()
  }
  parent.detach_child(child)
  assert_eq(parent.child_window_list().length(), 0)

  child.hide_window()
  assert_false(child.is_visible())
  move_sub.cancel()
  key_sub.cancel()
  resign_sub.cancel()
  screen_sub.cancel()
  child.close_window()
  parent.close_window()
}

///|
test "Wave 21: SystemTrayItem status bar item, SF symbol, RGBA8 icon, NSMenu actions, and lifecycle" {
  ignore(@AppKit.ns_app())
  let tray = @AppKit.SystemTrayItem::new(title="Holt", tooltip="Holt Tray")
  assert_eq(tray.title(), "Holt")
  assert_false(tray.is_removed())

  // SF Symbol template icon
  assert_true(tray.set_sf_symbol("star.fill", template=true))
  match tray.button() {
    Some(btn) => {
      let img = need(btn.as_nsbutton().image(), "sf symbol image")
      assert_true(img.is_template())
    }
    None => ()
  }

  // RGBA8 2x2 icon upload
  let rgba = b"\xFF\x00\x00\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF"
  assert_true(tray.set_icon_rgba8(2, 2, rgba, point_size=16.0, template=false))
  assert_false(tray.set_icon_rgba8(0, 2, rgba))

  // Menu items wired to MoonBit closures
  let hits = Ref(0)
  let _open_item = tray.add_menu_item("Open Holt", fn(_it) {
    hits.val = hits.val + 1
  })
  tray.add_separator()
  let _checked_item = tray.add_menu_item(
    "Enabled",
    fn(_it) { hits.val = hits.val + 10 },
    checked=true,
  )
  let menu = need(tray.menu(), "tray.menu")
  assert_eq(menu.number_of_items(), 3L)
  menu.perform_action_for_item_at_index(0L)
  menu.perform_action_for_item_at_index(2L)
  assert_eq(hits.val, 11)

  tray.hide()
  assert_false(tray.is_visible())
  tray.show()
  assert_true(tray.is_visible())

  tray.clear_menu()
  assert_eq(menu.number_of_items(), 0L)
  menu.perform_action_for_item_at_index(0L)
  assert_eq(hits.val, 11)

  tray.set_appears_disabled(true)
  tray.set_appears_disabled(false)
  let _ = tray.anchor_rect()
  let click_hits = Ref(0)
  let click_sub = tray.on_click_event(fn(ev) {
    if !ev.is_right_click {
      click_hits.val = click_hits.val + 1
    }
  })
  click_sub.cancel()

  tray.remove()
  assert_true(tray.is_removed())
  assert_false(tray.is_visible())
  assert_eq(tray.anchor_rect(), None)
  tray.remove() // idempotent
}

///|
test "Wave 21: GlobalHotKey registration, modifiers, and idempotent unregister" {
  ignore(@AppKit.ns_app())
  let mods = @AppKit.hotkey_modifiers(
    cmd=true,
    shift=true,
    option=true,
    control=true,
  )
  assert_eq(
    mods,
    @AppKit.HOTKEY_MOD_CMD |
    @AppKit.HOTKEY_MOD_SHIFT |
    @AppKit.HOTKEY_MOD_OPTION |
    @AppKit.HOTKEY_MOD_CONTROL,
  )

  // Keycode 0x50 (F19) + all 4 modifiers to avoid conflicting with system shortcuts
  let hk = need(
    @AppKit.GlobalHotKey::register(0x50U, mods, fn() { () }),
    "GlobalHotKey::register",
  )
  assert_true(hk.id() > 0U)
  assert_eq(hk.keycode(), 0x50U)
  assert_eq(hk.modifiers(), mods)
  assert_true(hk.is_active())
  hk.unregister()
  assert_false(hk.is_active())
  assert_eq(hk.id(), 0U)
  hk.unregister() // idempotent

  // Subscription wrapper with on_release
  let sub = need(
    @AppKit.register_global_hotkey(0x4FU, mods, fn() { () }, on_release=fn() {
      ()
    }),
    "register_global_hotkey",
  )
  assert_true(sub.is_active())
  sub.cancel()
  assert_false(sub.is_active())
  sub.cancel()
}

///|
test "Wave 22: NSView geometry, layer, backing_scale_factor, and fill_superview helpers" {
  let root = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0),
  )
  assert_eq(root.frame_rect(), (0.0, 0.0, 400.0, 300.0))
  assert_eq(root.origin(), (0.0, 0.0))
  assert_eq(root.size(), (400.0, 300.0))
  assert_true(root.backing_scale_factor() > 0.0)

  let child = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(10.0, 20.0, 50.0, 60.0),
  )
  root.add_subview(child)
  assert_eq(root.subview_list().length(), 1)
  child.set_origin(15.0, 25.0)
  child.set_size(80.0, 90.0)
  assert_eq(child.frame_rect(), (15.0, 25.0, 80.0, 90.0))
  child.set_bounds_rect(0.0, 0.0, 80.0, 90.0)
  assert_eq(child.bounds_rect(), (0.0, 0.0, 80.0, 90.0))

  child.set_background_rgba(0.1, 0.2, 0.3, 1.0)
  child.set_corner_radius(8.0)
  let layer = need(child.ensure_layer(), "ensure_layer")
  assert_eq(layer.corner_radius(), 8.0)
  assert_true(layer.masks_to_bounds())

  child.fill_superview()
  assert_eq(child.frame_rect(), (0.0, 0.0, 400.0, 300.0))

  root.remove_all_subviews()
  assert_eq(root.subview_list().length(), 0)
}

///|
test "IsNSView trait object helpers: NSWindow::set_view and NSView::add_view" {
  let root = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 200.0),
  )
  let label = @AppKit.NSTextField::label("Hello")
  root.add_view(label)
  assert_eq(root.subview_list().length(), 1)
  let views : Array[&@AppKit.IsNSView] = [label, root]
  assert_eq(views.length(), 2)
  ignore(views[0].as_nsview())

  let style = @AppKit.NSWindowStyleMask::titled()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 120.0),
    style,
  )
  win.set_view(view=@AppKit.NSTextField::label("Hello from MoonBit"))
  assert_true(win.content_view() is Some(_))
  win.set_view()
  // Note: AppKit restores a default contentView when setContentView(nil) is called.
  ignore(win.content_view())
}

///|
test "Wave 3: NSView::flipped_with_frame, NSClipView::flipped, NSImage::system_symbol, gesture & scroll subscriptions" {
  ignore(@AppKit.ns_app())

  // Flipped NSView & NSClipView share a single ObjC subclass across instances
  let fv1 = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(10.0, 20.0, 120.0, 80.0),
  )
  let fv2 = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 60.0, 40.0),
  )
  assert_true(fv1.is_flipped())
  assert_true(fv2.is_flipped())
  assert_eq(fv1.frame_rect(), (10.0, 20.0, 120.0, 80.0))
  assert_true(
    @Objc2Runtime.object_is_equal(
      need(
        @Objc2Runtime.msg_send_id_object(
          fv1.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "fv1 class",
      ),
      need(
        @Objc2Runtime.msg_send_id_object(
          fv2.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "fv2 class",
      ),
    ),
  )

  let clip1 = @AppKit.NSClipView::flipped()
  let clip2 = @AppKit.NSClipView::flipped()
  assert_true(clip1.as_nsview().is_flipped())
  assert_true(
    @Objc2Runtime.object_is_equal(
      need(
        @Objc2Runtime.msg_send_id_object(
          clip1.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "clip1 class",
      ),
      need(
        @Objc2Runtime.msg_send_id_object(
          clip2.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "clip2 class",
      ),
    ),
  )

  // SF Symbol helper
  let sym = @AppKit.NSImage::system_symbol("star.fill", point_size=14.0)
  assert_true(sym is Some(_))
  assert_true(
    @AppKit.NSImage::system_symbol("nonexistent.symbol.objc2.xyz") is None,
  )

  // NSGestureRecognizer::on_action + typed wrappers share ONE target class with independent closures
  let pan1 = @AppKit.NSPanGestureRecognizer::new()
  let pan2 = @AppKit.NSPanGestureRecognizer::new()
  let hits : Array[String] = []
  let s1 = pan1.on_pan(fn(_p) { hits.push("pan1") })
  let s2 = pan2.on_pan(fn(_p) { hits.push("pan2") })
  let t1 = need(pan1.as_nsgesturerecognizer().target(), "pan1 target")
  let t2 = need(pan2.as_nsgesturerecognizer().target(), "pan2 target")
  assert_true(
    @Objc2Runtime.object_is_equal(
      need(
        @Objc2Runtime.msg_send_id_object(
          t1.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "t1 class",
      ),
      need(
        @Objc2Runtime.msg_send_id_object(
          t2.as_object(),
          @Objc2Runtime.sel_register(b"class"),
          @Objc2Runtime.Other,
        ),
        "t2 class",
      ),
    ),
  )
  let inv_sel = @Objc2Runtime.sel_register(b"invokeAction:")
  @Objc2Runtime.msg_send_void_id(t1.as_object(), inv_sel, pan1.as_object())
  @Objc2Runtime.msg_send_void_id(t2.as_object(), inv_sel, pan2.as_object())
  assert_eq(hits, ["pan1", "pan2"])
  s1.cancel()
  assert_true(pan1.as_nsgesturerecognizer().target() is None)
  s2.cancel()

  let click = @AppKit.NSClickGestureRecognizer::new()
  let csub = click.on_click(fn(_c) { hits.push("click") })
  let ct = need(click.as_nsgesturerecognizer().target(), "click target")
  @Objc2Runtime.msg_send_void_id(ct.as_object(), inv_sel, click.as_object())
  assert_eq(hits, ["pan1", "pan2", "click"])
  csub.cancel()

  let mag = @AppKit.NSMagnificationGestureRecognizer::new()
  let msub = mag.on_magnify(fn(_m) { () })
  assert_true(msub.is_active())
  msub.cancel()

  // NSScrollView::on_did_scroll fires on bounds change and stops after cancel
  let sv = @AppKit.NSScrollView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0),
  )
  sv.set_content_view(clip1)
  let doc = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 600.0),
  )
  sv.set_document_view(Some(doc))
  let scroll_ys : Array[Double] = []
  let sv_sub = sv.on_did_scroll(fn(s) {
    scroll_ys.push(s.content_view().as_nsview().bounds().origin.y)
  })
  clip1.scroll_to_point(@CoreFoundation.CGPoint::new(0.0, 75.0))
  assert_true(scroll_ys.length() >= 1)
  let count_before_cancel = scroll_ys.length()
  sv_sub.cancel()
  clip1.scroll_to_point(@CoreFoundation.CGPoint::new(0.0, 150.0))
  assert_eq(scroll_ys.length(), count_before_cancel)
}

///|
test "NSWindowDelegate::implement shares canonical class and preserves exact respondsToSelector" {
  ignore(@AppKit.ns_app())
  let sel_should_close = @Objc2Runtime.sel_register(b"windowShouldClose:")
  let sel_did_resize = @Objc2Runtime.sel_register(b"windowDidResize:")
  let first = @AppKit.NSWindowDelegate::implement(fn(d) {
    d
    |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) {
      true
    })
  })
  let first_cls = need(
    @Objc2Runtime.object_class(first.as_object()),
    "first_cls",
  )
  assert_true(
    @Objc2Runtime.object_responds_to_selector(
      first.as_object(),
      sel_should_close,
    ),
  )
  assert_false(
    @Objc2Runtime.object_responds_to_selector(first.as_object(), sel_did_resize),
  )

  // 100 identical-shape delegates share one ObjC Class with isolated closures.
  let win = @AppKit.NSWindow::alloc().init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 120.0, 80.0),
    style_mask=@AppKit.NSWindowStyleMask::titled(),
    backing=@AppKit.NSBackingStoreType::buffered(),
    defer_=true,
  )
  for i in 0..<100 {
    let allow = i % 2 == 0
    let del = @AppKit.NSWindowDelegate::implement(fn(d) {
      d
      |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) {
        allow
      })
    })
    let cls = need(@Objc2Runtime.object_class(del.as_object()), "del_cls")
    assert_eq(cls.name_str(), first_cls.name_str())
    assert_eq(
      @Objc2Runtime.msg_send_bool_id(
        del.as_object(),
        sel_should_close,
        win.as_object(),
      ),
      allow,
    )
  }

  // Different optional-method subset gets a distinct canonical class.
  let resized = Ref(0)
  let second = @AppKit.NSWindowDelegate::implement(fn(d) {
    d
    |> @AppKit.NSWindowDelegate::on_window_should_close(fn(_me, _sender) {
      false
    })
    |> @AppKit.NSWindowDelegate::on_window_did_resize(fn(_me, _note) {
      resized.val = resized.val + 1
    })
  })
  let second_cls = need(
    @Objc2Runtime.object_class(second.as_object()),
    "second_cls",
  )
  assert_true(second_cls.name_str() != first_cls.name_str())
  assert_true(
    @Objc2Runtime.object_responds_to_selector(
      second.as_object(),
      sel_should_close,
    ),
  )
  assert_true(
    @Objc2Runtime.object_responds_to_selector(
      second.as_object(),
      sel_did_resize,
    ),
  )
  assert_false(
    @Objc2Runtime.object_responds_to_selector(first.as_object(), sel_did_resize),
  )

  // NSView::subclass_anonymous shares one canonical class per override set.
  let v1 = need(
    (@AppKit.NSView::subclass_anonymous()
    |> @AppKit.NSView::on_is_flipped(fn(_me) { true })).instance(),
    "anon_v1",
  )
  let v2 = need(
    (@AppKit.NSView::subclass_anonymous()
    |> @AppKit.NSView::on_is_flipped(fn(_me) { false })).instance(),
    "anon_v2",
  )
  assert_eq(
    need(@Objc2Runtime.object_class(v1), "v1_cls").name_str(),
    need(@Objc2Runtime.object_class(v2), "v2_cls").name_str(),
  )
  assert_true(@AppKit.NSView::from_object(v1).is_flipped())
  assert_false(@AppKit.NSView::from_object(v2).is_flipped())
}

///|
test "NSScreen display_id / screen_for_mouse, NSPanel::create_overlay, NSGraphicsContext::with_cg_context, NSEvent::on_global_events" {
  ignore(@AppKit.ns_app())
  assert_eq(@AppKit.NS_WINDOW_LEVEL_SCREEN_SAVER, 1000L)
  match @AppKit.NSScreen::primary_screen() {
    Some(scr) => {
      assert_true(scr.display_id() is Some(_))
      let f = scr.frame()
      let mid = @CoreFoundation.CGPoint::new(
        f.origin.x + f.size.width * 0.5,
        f.origin.y + f.size.height * 0.5,
      )
      assert_true(@AppKit.NSScreen::screen_at_point(mid) is Some(_))
      assert_true(@AppKit.NSScreen::screen_for_mouse() is Some(_))
    }
    None => ()
  }

  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 100.0)
  let overlay = @AppKit.NSPanel::create_overlay(
    frame,
    level=@AppKit.NS_WINDOW_LEVEL_SCREEN_SAVER,
    key_behavior=@AppKit.OverlayKeyBehavior::KeyWhenInteractive,
    ignores_mouse_events=true,
  )
  let win = overlay.as_nswindow()
  assert_eq(win.level(), @AppKit.NS_WINDOW_LEVEL_SCREEN_SAVER)
  assert_false(win.is_opaque())
  assert_true(win.ignores_mouse_events())
  assert_false(win.can_become_key_window())
  assert_false(win.can_become_main_window())
  win.set_ignores_mouse_events(false)
  assert_true(win.can_become_key_window())
  win.close()

  let hud = @AppKit.NSPanel::create_overlay(
    frame,
    level=@AppKit.NS_WINDOW_LEVEL_SCREEN_SAVER + 1L,
    key_behavior=@AppKit.OverlayKeyBehavior::NeverKey,
    movable_by_background=true,
  )
  let hud_win = hud.as_nswindow()
  assert_false(hud_win.can_become_key_window())
  assert_false(hud_win.can_become_main_window())
  assert_true(hud_win.is_movable_by_window_background())
  let hud2 = @AppKit.NSPanel::create_overlay(
    frame,
    level=@AppKit.NS_WINDOW_LEVEL_SCREEN_SAVER + 1L,
    key_behavior=@AppKit.OverlayKeyBehavior::NeverKey,
  )
  assert_eq(
    need(@Objc2Runtime.object_class(hud.as_object()), "hud_cls").name_str(),
    need(@Objc2Runtime.object_class(hud2.as_object()), "hud2_cls").name_str(),
  )
  hud2.as_nswindow().close()
  hud_win.close()

  let prev_ctx = @AppKit.NSGraphicsContext::current_context()
  let bm = need(@CoreGraphics.cg_bitmap_context_rgba8(16, 16), "bitmap ctx")
  let had_ctx = bm.with_raw(fn(raw_ctx) {
    @AppKit.NSGraphicsContext::with_cg_context(raw_ctx, fn() {
      @AppKit.NSGraphicsContext::current_context() is Some(_)
    })
  })
  assert_true(had_ctx)
  assert_true(@AppKit.NSGraphicsContext::current_context() == prev_ctx)
  let caught = Ref(false)
  let _ = bm.with_raw(fn(raw_ctx) {
    @AppKit.NSGraphicsContext::with_cg_context(raw_ctx, fn() raise {
      raise Failure::Failure("boom")
    }) catch {
      _ => caught.val = true
    }
  })
  assert_true(caught.val)
  assert_true(@AppKit.NSGraphicsContext::current_context() == prev_ctx)
  bm.release()

  let global_sub = @AppKit.NSEvent::on_global_events(
    @AppKit.NSEventMask::flags_changed(),
    fn(_ev) { () },
  )
  global_sub.cancel()
  assert_false(global_sub.is_active())

  // Regression test: self-disposing a Block inside its own invocation (e.g.
  // NSTimer::invalidate inside the timer block) must not UAF/SIGSEGV on return.
  let fired = Ref(0)
  let timer = @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats(
    0.001,
    false,
    block=fn(t) {
      fired.val = fired.val + 1
      t.invalidate()
    },
  )
  timer.fire()
  assert_eq(fired.val, 1)
}

///|
fn drop_display_link_subscription_on_view(view : @AppKit.NSView) -> Unit {
  let _sub = view.on_display_frame(
    fn(_ts_ms) { () },
    preferred_frame_rate_range=@QuartzCore.CAFrameRateRange::new(
      60.0, 120.0, 120.0,
    ),
  )
}

///|
fn attach_appearance_change_on_ephemeral_view() -> @Objc2Runtime.Subscription {
  let v = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  v.on_effective_appearance_change(fn(_view, _is_dark) { () })
}

///|
test "OBJC2-API-1 & OBJC2-API-2: NSView on_display_frame, on_effective_appearance_change, set_border_rgba, and NSFont::resolve_styled" {
  ignore(@AppKit.ns_app())

  // 1. NSView::on_display_frame with ProMotion range + cancel + dropped Subscription cleanup
  let dl_view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 80.0, 40.0),
  )
  let dl_sub = dl_view.on_display_frame(
    fn(_ts_ms) { () },
    preferred_frame_rate_range=@QuartzCore.CAFrameRateRange::new(
      60.0, 120.0, 120.0,
    ),
  )
  assert_true(dl_sub.is_active())
  dl_sub.cancel()
  assert_false(dl_sub.is_active())
  @Objc2Runtime.autoreleasepool(fn() {
    drop_display_link_subscription_on_view(dl_view)
  })
  @Objc2Runtime.drain_deferred_releases()

  // 2. NSView::on_effective_appearance_change fires on Dark <-> Light transitions & cleans up
  let style = @AppKit.NSWindowStyleMask::titled() |
    @AppKit.NSWindowStyleMask::closable()
  let win = @AppKit.NSWindow::buffered_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 240.0, 160.0),
    style,
  )
  let content = need(win.content_view(), "contentView")
  let child = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 60.0),
  )
  content.add_subview(child)
  let aqua = need(
    @AppKit.NSAppearance::appearance_named("NSAppearanceNameAqua"),
    "Aqua",
  )
  let dark_aqua = need(
    @AppKit.NSAppearance::appearance_named("NSAppearanceNameDarkAqua"),
    "DarkAqua",
  )
  win.as_nsappearancecustomization().set_appearance(Some(aqua))
  assert_false(child.is_dark_mode())

  let seen : Array[Bool] = []
  let ap_sub = child.on_effective_appearance_change(fn(_v, is_dark) {
    seen.push(is_dark)
  })
  assert_true(ap_sub.is_active())
  win.as_nsappearancecustomization().set_appearance(Some(dark_aqua))
  assert_true(child.is_dark_mode())
  win.as_nsappearancecustomization().set_appearance(Some(aqua))
  assert_false(child.is_dark_mode())
  assert_eq(seen, [true, false])

  ap_sub.cancel()
  assert_false(ap_sub.is_active())
  win.as_nsappearancecustomization().set_appearance(Some(dark_aqua))
  assert_eq(seen, [true, false])
  win.as_nsappearancecustomization().set_appearance(None)
  win.close()

  // Auto-deactivation when observed NSView deallocates
  let eph_sub = @Objc2Runtime.autoreleasepool(fn() {
    attach_appearance_change_on_ephemeral_view()
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_false(eph_sub.is_active())
  eph_sub.cancel()

  // 3. NSView::set_border_rgba
  child.set_border_rgba(0.2, 0.4, 0.8, 1.0, width=2.0)
  let layer = need(child.layer(), "layer")
  assert_eq(layer.border_width(), 2.0)
  child.set_border_rgba(0.0, 0.0, 0.0, 0.0, width=0.0)
  assert_eq(layer.border_width(), 0.0)

  // 4. NSFont::resolve_styled (system italic, mono bold italic, custom family, fallback)
  let sys_it = @AppKit.NSFont::resolve_styled(
    size=15.0,
    weight=0.0,
    italic=true,
  )
  assert_eq(sys_it.point_size(), 15.0)
  assert_true(
    sys_it
    .font_descriptor()
    .symbolic_traits()
    .contains(@AppKit.NSFontDescriptorSymbolicTraits::trait_italic()) ||
    sys_it.italic_angle() != 0.0,
  )

  let mono_it = @AppKit.NSFont::resolve_styled(
    size=13.0,
    weight=0.40,
    family="mono",
    italic=true,
  )
  assert_eq(mono_it.point_size(), 13.0)
  assert_true(
    mono_it
    .font_descriptor()
    .symbolic_traits()
    .contains(@AppKit.NSFontDescriptorSymbolicTraits::trait_italic()) ||
    mono_it.italic_angle() != 0.0,
  )

  let custom_it = @AppKit.NSFont::resolve_styled(
    size=16.0,
    weight=0.0,
    family="Menlo",
    italic=true,
  )
  assert_eq(custom_it.point_size(), 16.0)
  assert_true(custom_it.font_name().contains("Menlo"))
  assert_true(
    custom_it
    .font_descriptor()
    .symbolic_traits()
    .contains(@AppKit.NSFontDescriptorSymbolicTraits::trait_italic()) ||
    custom_it.italic_angle() != 0.0,
  )

  let fallback = @AppKit.NSFont::resolve_styled(
    size=14.0,
    weight=0.30,
    family="NonExistentFontFamilyXYZ123",
    italic=false,
  )
  assert_eq(fallback.point_size(), 14.0)
}

///|
test "NSClipView::flipped deallocates without over-releasing during super dealloc" {
  let _ = @AppKit.ns_app()
  let win = @AppKit.NSWindow::alloc().init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
    style_mask=@AppKit.NSWindowStyleMask::borderless(),
    backing=@AppKit.NSBackingStoreType::buffered(),
    defer_=false,
  )
  win.set_released_when_closed(false)
  let root = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 240.0),
  )
  win.set_view(view=root)
  // Exercise repeated mount/scroll/teardown of NSScrollView + NSClipView::flipped()
  // so AppKit invokes `[self isFlipped]` during `-[NSClipView dealloc]`.
  for _ in 0..<8 {
    @Objc2Runtime.autoreleasepool(fn() {
      let sv = @AppKit.NSScrollView::new()
      sv
      .as_nsview()
      .set_frame(@CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 180.0))
      let clip = @AppKit.NSClipView::flipped()
      sv.set_content_view(clip)
      let doc = @AppKit.NSView::flipped_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 600.0),
      )
      let tf = @AppKit.NSTextField::new_with_frame(
        @CoreFoundation.CGRect::new(0.0, 0.0, 260.0, 24.0),
      )
      doc.add_subview(tf.as_nsview())
      sv.set_document_view(Some(doc))
      clip.as_nsview().set_wants_layer(true)
      doc.set_wants_layer(true)
      root.add_subview(sv.as_nsview())
      root.layout_subtree_if_needed()
      sv.as_nsview().remove_from_superview()
    })
    @Objc2Runtime.drain_deferred_releases()
    @Foundation.NSRunLoop::main_run_loop().run_until_date(
      @Foundation.NSDate::date_with_time_interval_since_now(0.01),
    )
  }
  win.close()
  @Objc2Runtime.drain_deferred_releases()
}

///|
test "dropped NSApplication::on_appearance_change and anonymous targets do not UAF or leak first closure" {
  let app = @AppKit.ns_app()
  // 1. Dropped NSApplication::on_appearance_change Subscription auto-unregisters
  //    KVO via guard_obj instead of leaving a dangling observer pointer.
  let fired = Ref(0)
  @Objc2Runtime.autoreleasepool(() => {
    let sub = app.on_appearance_change(fn(_) { fired.val += 1 })
    assert_true(sub.is_active())
    // Intentionally drop `sub` without calling `sub.cancel()`.
  })
  @Objc2Runtime.drain_deferred_releases()
  let prev_ap = app.as_nsappearancecustomization().appearance()
  app
  .as_nsappearancecustomization()
  .set_appearance(
    @AppKit.NSAppearance::appearance_named("NSAppearanceNameDarkAqua"),
  )
  app
  .as_nsappearancecustomization()
  .set_appearance(
    @AppKit.NSAppearance::appearance_named("NSAppearanceNameAqua"),
  )
  app.as_nsappearancecustomization().set_appearance(prev_ap)
  assert_eq(fired.val, 0)

  // 2. NSControl::on_action uses ClassDecl::anonymous() so the first instance's
  //    captured ObjC object is released instead of pinned forever in default_host.
  let captured_weak : Ref[@Objc2Runtime.WeakRef[@Foundation.NSObject]?] = {
    val: None,
  }
  @Objc2Runtime.autoreleasepool(fn() {
    let sentinel = @Foundation.NSObject::new()
    captured_weak.val = Some(@Objc2Runtime.WeakRef::new(sentinel))
    let btn = @AppKit.NSButton::button_with_title("t")
    let sub = btn
      .as_nscontrol()
      .on_action(fn(_) { @Objc2Runtime.keep_alive(sentinel) })
    sub.cancel()
  })
  @Objc2Runtime.drain_deferred_releases()
  match captured_weak.val {
    Some(w) => assert_true(w.get() is None)
    None => fail("missing weak ref")
  }

  // 3. NSView::on_mouse_tracking uses ClassDecl::anonymous() so different
  //    callback subsets do not pollute each other's tracking-area selectors.
  let v1 = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  let s1 = v1.on_mouse_tracking(on_moved=fn(_) { () })
  let v2 = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  let s2 = v2.on_mouse_tracking(on_entered=fn(_) { () })
  let areas2 = v2.tracking_areas()
  assert_true(areas2.count() >= 1UL)
  let a2 = areas2.object_at_index(0UL).unwrap()
  let owner2 = a2.owner().unwrap()
  assert_true(
    owner2
    .as_nsobject()
    .responds_to_selector(@Objc2Runtime.sel_register(b"mouseEntered:")),
  )
  assert_false(
    owner2
    .as_nsobject()
    .responds_to_selector(@Objc2Runtime.sel_register(b"mouseMoved:")),
  )
  s1.cancel()
  s2.cancel()
}

///|
test "Perceus-safe interior-pointer overlays: NSColor, NSImage, NSBitmapImageRep, NSBezierPath, NSColorSpace, NSView border" {
  // Stress temporary chained calls + deferred release draining to catch any UAF under ASan.
  let layer = @QuartzCore.CALayer::new()
  for i in 0..<64 {
    let a = (i % 10).to_double() / 10.0
    @Objc2Runtime.autoreleasepool(fn() {
      @AppKit.NSColor::color_with_srgb_red(0.8, green=0.2, blue=0.4, alpha=a).with_cg_color(fn(
          cg,
        ) {
          layer.set_border_color(Some(cg))
        },
      )
    })
    @Objc2Runtime.drain_deferred_releases()
  }

  // retained_cg_color outlives temporary NSColor after pool + deferred release drain.
  let kept_color : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGColor]?] = {
    val: None,
  }
  @Objc2Runtime.autoreleasepool(fn() {
    kept_color.val = @AppKit.NSColor::color_with_srgb_red(
      0.1,
      green=0.5,
      blue=0.9,
      alpha=0.75,
    ).retained_cg_color()
  })
  @Objc2Runtime.drain_deferred_releases()
  let kc = need(kept_color.val, "retained NSColor CGColor")
  let kc_alpha = kc.with_raw(fn(cg) {
    layer.set_background_color(Some(cg))
    @CoreGraphics.cg_color_get_alpha(Some(cg))
  })
  assert_true((kc_alpha - 0.75).abs() < 1.0e-3)

  // Temporary NSBitmapImageRep -> to_rgba_bytes / with_cg_image / retained_cg_image / with_bitmap_data_raw
  let rgba = b"\xFF\x00\x80\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xFF\xFF\xFF\xFF"
  let cg_src = need(
    @CoreGraphics.CGImage::create_rgba8(2, 2, rgba, premultiplied=false),
    "create_rgba8",
  )
  let rep_rgba = cg_src.with_raw(fn(raw) {
    @AppKit.NSBitmapImageRep::alloc().init_with_cg_image(raw).to_rgba_bytes()
  })
  let (rw, rh, rbytes) = need(rep_rgba, "NSBitmapImageRep::to_rgba_bytes")
  assert_eq((rw, rh), (2, 2))
  assert_eq(rbytes.length(), 16)
  assert_eq(rbytes[0], b'\xFF')
  assert_eq(rbytes[3], b'\xFF')

  let kept_rep_img : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGImage]?] = {
    val: None,
  }
  let mut bitmap_bytes_len = 0L
  @Objc2Runtime.autoreleasepool(() => {
    let rep = cg_src.with_raw(fn(raw) {
      @AppKit.NSBitmapImageRep::alloc().init_with_cg_image(raw)
    })
    kept_rep_img.val = rep.retained_cg_image()
    bitmap_bytes_len = rep.with_bitmap_data_raw((ptr, len) => {
      assert_false(ptr.is_null())
      len
    })
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_true(bitmap_bytes_len >= 16L)
  let kri = need(kept_rep_img.val, "retained NSBitmapImageRep CGImage")
  assert_eq(
    kri.with_raw(fn(cg) { @CoreGraphics.cg_image_get_width(Some(cg)) }),
    2UL,
  )

  // Temporary NSImage from PNG bytes -> to_rgba_bytes / retained_cg_image
  let png_1x1 : Bytes = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89\x00\x00\x00\nIDATx\x9cc\x00\x01\x00\x00\x05\x00\x01\r\n-\xb4\x00\x00\x00\x00IEND\xaeB`\x82"
  let img_res = need(
    @AppKit.NSImage::from_bytes(png_1x1).unwrap().to_rgba_bytes(),
    "NSImage::to_rgba_bytes",
  )
  assert_eq((img_res.0, img_res.1), (1, 1))
  assert_eq(img_res.2.length(), 4)
  let kept_nsimg : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGImage]?] = {
    val: None,
  }
  @Objc2Runtime.autoreleasepool(fn() {
    kept_nsimg.val = @AppKit.NSImage::from_bytes(png_1x1)
      .unwrap()
      .retained_cg_image()
  })
  @Objc2Runtime.drain_deferred_releases()
  let kni = need(kept_nsimg.val, "retained NSImage CGImage")
  assert_eq(
    kni.with_raw(fn(cg) { @CoreGraphics.cg_image_get_width(Some(cg)) }),
    1UL,
  )

  // Temporary NSBezierPath -> with_cg_path & retained_cg_path
  let path_non_empty = @AppKit.NSBezierPath::bezier_path_with_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 24.0, 12.0),
  ).with_cg_path(fn(p) { !@CoreGraphics.cg_path_is_empty(Some(p)) })
  assert_true(path_non_empty)
  let kept_path : Ref[@Objc2Runtime.CFRetained[@CoreGraphics.CGPath]?] = {
    val: None,
  }
  @Objc2Runtime.autoreleasepool(fn() {
    kept_path.val = @AppKit.NSBezierPath::bezier_path_with_rect(
      @CoreFoundation.CGRect::new(0.0, 0.0, 16.0, 16.0),
    ).retained_cg_path()
  })
  @Objc2Runtime.drain_deferred_releases()
  let kp = need(kept_path.val, "retained NSBezierPath CGPath")
  assert_false(kp.with_raw(fn(p) { @CoreGraphics.cg_path_is_empty(Some(p)) }))

  // NSColorSpace -> with_cg_color_space & retained_cg_color_space
  let comps = @AppKit.NSColorSpace::s_rgb_color_space().with_cg_color_space(fn(
    cs_opt,
  ) {
    match cs_opt {
      Some(cs) =>
        @CoreGraphics.cg_color_space_get_number_of_components(Some(cs))
      None => 0UL
    }
  })
  assert_eq(comps, 3UL)
  let kept_cs = need(
    @AppKit.NSColorSpace::s_rgb_color_space().retained_cg_color_space(),
    "retained NSColorSpace CGColorSpace",
  )
  assert_eq(
    kept_cs.with_raw(fn(cs) {
      @CoreGraphics.cg_color_space_get_number_of_components(Some(cs))
    }),
    3UL,
  )

  // NSView::set_border_color_rgba preserves borderWidth & set_border_nscolor is safe on temporary NSColor
  let view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 40.0, 40.0),
  )
  let vlayer = need(view.ensure_layer(), "NSView layer")
  vlayer.set_border_width(2.5)
  view.set_border_color_rgba(0.3, 0.6, 0.9, 1.0)
  assert_eq(vlayer.border_width(), 2.5)
  view.set_border_nscolor(
    Some(
      @AppKit.NSColor::color_with_srgb_red(0.5, green=0.2, blue=0.7, alpha=0.8),
    ),
  )
  assert_eq(vlayer.border_width(), 2.5)
  view.set_border_nscolor(None)

  // NSPasteboard set_rgba / get_rgba round-trip (uses Perceus-safe to_rgba_bytes)
  let pb = @AppKit.NSPasteboard::pasteboard_with_unique_name()
  assert_true(pb.set_rgba(2, 2, rgba))
  let (pw, ph, pbytes) = need(pb.get_rgba(), "NSPasteboard::get_rgba")
  assert_eq((pw, ph), (2, 2))
  assert_eq(pbytes.length(), 16)
}

///|
fn attach_split_item_kvo_on_ephemeral() -> @Objc2Runtime.Subscription {
  let v = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 400.0),
  )
  let item = @AppKit.NSSplitViewItem::sidebar(v)
  item.on_collapsed_change(fn(_) { () })
}

///|
test "AppKit NSSplitViewController::two_column, NSSplitViewItem::{sidebar, content_pane, on_collapsed_change}" {
  ignore(@AppKit.ns_app())
  let sidebar_view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 220.0, 480.0),
  )
  let detail_view = @AppKit.NSView::with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 600.0, 480.0),
  )
  let sidebar = @AppKit.NSSplitViewItem::sidebar(
    sidebar_view,
    min_width=180.0,
    max_width=320.0,
    can_collapse=true,
    full_height=true,
  )
  let detail = @AppKit.NSSplitViewItem::content_pane(
    detail_view,
    min_width=260.0,
  )
  assert_eq(sidebar.minimum_thickness(), 180.0)
  assert_eq(sidebar.maximum_thickness(), 320.0)
  assert_true(sidebar.can_collapse())
  assert_true(sidebar.allows_full_height_layout())
  assert_eq(detail.minimum_thickness(), 260.0)

  let svc = @AppKit.NSSplitViewController::two_column(sidebar, detail)
  assert_eq(svc.split_view_items().count(), 2UL)

  let transitions : Array[Bool] = []
  let sub = sidebar.on_collapsed_change(fn(collapsed) {
    transitions.push(collapsed)
  })
  assert_true(sub.is_active())
  sidebar.set_collapsed(true)
  assert_true(sidebar.is_collapsed())
  sidebar.set_collapsed(false)
  assert_false(sidebar.is_collapsed())
  assert_eq(transitions, [true, false])
  sub.cancel()
  assert_false(sub.is_active())

  // KVO subscription auto-cleans up when NSSplitViewItem deallocates
  let ephem_sub = @Objc2Runtime.autoreleasepool(fn() {
    attach_split_item_kvo_on_ephemeral()
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_false(ephem_sub.is_active())
}

///|
fn attach_win_appearance_kvo_on_ephemeral() -> @Objc2Runtime.Subscription {
  let win = @AppKit.NSWindow::alloc().init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 120.0),
    style_mask=@AppKit.NSWindowStyleMask::titled(),
    backing=@AppKit.NSBackingStoreType::buffered(),
    defer_=false,
  )
  win.set_released_when_closed(false)
  win.on_effective_appearance_change(fn(_w, _dark) { () })
}

///|
test "AppKit NSScrollView::set_scroll_axes & set_locked_content_size prevent cross-axis wheel capture" {
  ignore(@AppKit.ns_app())
  let sv = @AppKit.NSScrollView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 120.0),
  )
  let clip = @AppKit.NSClipView::flipped()
  sv.set_content_view(clip)
  let doc = @AppKit.NSView::flipped_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 300.0, 120.0),
  )
  sv.set_document_view(Some(doc))

  // 1. Horizontal-only scroll view locks vertical elasticity + clamps doc height <= clip height
  sv.set_scroll_axes(horizontal=true, vertical=false)
  assert_true(sv.has_horizontal_scroller())
  assert_false(sv.has_vertical_scroller())
  assert_eq(
    sv.horizontal_scroll_elasticity(),
    @AppKit.NSScrollElasticity::automatic(),
  )
  assert_eq(sv.vertical_scroll_elasticity(), @AppKit.NSScrollElasticity::none())
  sv.set_locked_content_size(820.0, 260.0)
  let clip_h = sv.content_view().as_nsview().frame().size.height
  let doc_h_sz = doc.frame().size
  assert_eq(doc_h_sz.width, 820.0)
  assert_true(clip_h > 0.0)
  assert_true(doc_h_sz.height <= clip_h)

  // 2. Vertical-only scroll view locks horizontal elasticity + clamps doc width <= clip width
  sv.set_scroll_axes(horizontal=false, vertical=true)
  assert_false(sv.has_horizontal_scroller())
  assert_true(sv.has_vertical_scroller())
  assert_eq(
    sv.horizontal_scroll_elasticity(),
    @AppKit.NSScrollElasticity::none(),
  )
  assert_eq(
    sv.vertical_scroll_elasticity(),
    @AppKit.NSScrollElasticity::automatic(),
  )
  sv.set_locked_content_size(640.0, 900.0)
  let clip_w = sv.content_view().as_nsview().frame().size.width
  let doc_v_sz = doc.frame().size
  assert_true(clip_w > 0.0)
  assert_true(doc_v_sz.width <= clip_w)
  assert_eq(doc_v_sz.height, 900.0)

  // 3. Bidirectional scroll view preserves both axes unclamped
  sv.set_scroll_axes(horizontal=true, vertical=true)
  assert_eq(
    sv.horizontal_scroll_elasticity(),
    @AppKit.NSScrollElasticity::automatic(),
  )
  assert_eq(
    sv.vertical_scroll_elasticity(),
    @AppKit.NSScrollElasticity::automatic(),
  )
  sv.set_locked_content_size(640.0, 900.0)
  let doc_both = doc.frame().size
  assert_eq(doc_both.width, 640.0)
  assert_eq(doc_both.height, 900.0)
}

///|
test "AppKit IME markedText helpers (NSTextView / NSTextField) and NSWindow::on_effective_appearance_change" {
  ignore(@AppKit.ns_app())
  // 1. NSTextView IME composition lifecycle
  let tv = @AppKit.NSTextView::alloc().init_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 240.0, 80.0),
  )
  assert_false(tv.has_marked_text())
  assert_eq(tv.marked_range(), None)
  assert_eq(tv.marked_text(), None)
  assert_true(tv.set_text_unless_composing("hi"))
  assert_false(tv.set_text_unless_composing("hi"))

  let committed_tv : Array[String] = []
  let tv_sub = tv.on_committed_text_changed(fn(_v, s) { committed_tv.push(s) })
  let client = tv.as_nstextinputclient()
  client.set_marked_text(
    @Foundation.NSString::of("nihao").as_nsobject(),
    selected_range=@Foundation.NSRange::new(0UL, 5UL),
    replacement_range=@Foundation.NSRange::new(0x7fffffffffffffffUL, 0UL),
  )
  assert_true(tv.has_marked_text())
  assert_eq(tv.marked_text(), Some("nihao"))
  match tv.marked_range() {
    Some((_, len)) => assert_eq(len, 5)
    None => fail("expected marked_range during composition")
  }
  // Programmatic controlled sync is skipped while IME is composing
  assert_false(tv.set_text_unless_composing("overwrite"))
  let center = @Foundation.NSNotificationCenter::default_center()
  let text_change_name = @AppKit.ns_text_did_change_notification().unwrap_or(
    "NSTextDidChangeNotification",
  )
  center.post_notification_name(
    @Foundation.NSString::of(text_change_name),
    object=tv.as_nsobject(),
  )
  assert_eq(committed_tv.length(), 0)

  // Unmarking commits and re-enables committed callbacks + controlled sync
  client.unmark_text()
  assert_false(tv.has_marked_text())
  assert_eq(tv.marked_range(), None)
  assert_eq(tv.marked_text(), None)
  let before_post = committed_tv.length()
  center.post_notification_name(
    @Foundation.NSString::of(text_change_name),
    object=tv.as_nsobject(),
  )
  assert_eq(committed_tv.length(), before_post + 1)
  assert_true(tv.set_text_unless_composing("done"))
  assert_eq(tv.as_nstext().string(), "done")
  tv_sub.cancel()

  // 2. NSTextField without active field editor + with active field editor in a window
  let tf = @AppKit.NSTextField::new_with_frame(
    @CoreFoundation.CGRect::new(0.0, 0.0, 200.0, 24.0),
  )
  assert_false(tf.has_marked_text())
  assert_eq(tf.marked_range(), None)
  assert_eq(tf.marked_text(), None)
  assert_true(tf.set_text_unless_composing("hello"))
  assert_false(tf.set_text_unless_composing("hello"))
  let win = @AppKit.NSWindow::alloc().init_with_content_rect(
    @CoreFoundation.CGRect::new(0.0, 0.0, 320.0, 200.0),
    style_mask=@AppKit.NSWindowStyleMask::titled(),
    backing=@AppKit.NSBackingStoreType::buffered(),
    defer_=false,
  )
  win.set_released_when_closed(false)
  match win.content_view() {
    Some(cv) => cv.add_subview(tf.as_nsview())
    None => ()
  }
  ignore(win.make_first_responder(Some(tf.as_nsresponder())))
  let committed_tf : Array[String] = []
  let tf_sub = tf.on_committed_change(fn(_f, s) { committed_tf.push(s) })
  match tf.as_nscontrol().current_editor() {
    Some(ed) =>
      match @AppKit.NSTextView::cast(ed) {
        Some(ed_tv) => {
          ed_tv
          .as_nstextinputclient()
          .set_marked_text(
            @Foundation.NSString::of("zhong").as_nsobject(),
            selected_range=@Foundation.NSRange::new(0UL, 5UL),
            replacement_range=@Foundation.NSRange::new(
              0x7fffffffffffffffUL, 0UL,
            ),
          )
          assert_true(tf.has_marked_text())
          assert_eq(tf.marked_text(), Some("zhong"))
          assert_false(tf.set_text_unless_composing("blocked"))
          ed_tv.as_nstextinputclient().unmark_text()
          assert_false(tf.has_marked_text())
        }
        None => ()
      }
    None => ()
  }
  tf_sub.cancel()

  // 3. NSWindow::on_effective_appearance_change KVO + dealloc cleanup
  let win_modes : Array[Bool] = []
  let win_sub = win.on_effective_appearance_change(fn(_w, is_dark) {
    win_modes.push(is_dark)
  })
  assert_true(win_sub.is_active())
  let aqua = @AppKit.NSAppearance::appearance_named("NSAppearanceNameAqua")
  let dark_aqua = @AppKit.NSAppearance::appearance_named(
    "NSAppearanceNameDarkAqua",
  )
  win.as_nsappearancecustomization().set_appearance(aqua)
  win.as_nsappearancecustomization().set_appearance(dark_aqua)
  win.as_nsappearancecustomization().set_appearance(aqua)
  assert_true(win_modes.length() >= 2)
  assert_true(win_modes.contains(true))
  assert_true(win_modes.contains(false))
  win_sub.cancel()
  assert_false(win_sub.is_active())
  win.close()

  let ephem_win_sub = @Objc2Runtime.autoreleasepool(fn() {
    attach_win_appearance_kvo_on_ephemeral()
  })
  @Objc2Runtime.drain_deferred_releases()
  assert_false(ephem_win_sub.is_active())
}

///|
test "NSView::set_hit_test_passthrough toggles hitTest: per instance without touching siblings" {
  ignore(@AppKit.ns_app())
  let frame = @CoreFoundation.CGRect::new(0.0, 0.0, 100.0, 100.0)
  let parent = @AppKit.NSView::flipped_with_frame(frame)
  let below = @AppKit.NSView::flipped_with_frame(frame)
  let overlay = @AppKit.NSView::flipped_with_frame(frame)
  let child = @AppKit.NSView::flipped_with_frame(frame)
  parent.add_subview(below)
  parent.add_subview(overlay)
  overlay.add_subview(child)
  let pt = @CoreFoundation.CGPoint::new(10.0, 10.0)
  let same = fn(a : @AppKit.NSView?, b : @AppKit.NSView) {
    match a {
      Some(v) => @Objc2Runtime.object_is_equal(v.as_object(), b.as_object())
      None => false
    }
  }
  assert_true(same(parent.hit_test(pt), child))
  // On: the overlay and its subtree stop being hit targets; the class the
  // object reports, its flipped geometry and its siblings are unchanged.
  assert_true(overlay.set_hit_test_passthrough(true))
  assert_true(overlay.set_hit_test_passthrough(true))
  assert_true(overlay.hit_test(pt) is None)
  assert_true(same(parent.hit_test(pt), below))
  assert_true(overlay.is_flipped())
  assert_true(same(below.hit_test(pt), below))
  // A second instance of the same class shares the subclass.
  assert_true(below.set_hit_test_passthrough(true))
  assert_true(same(parent.hit_test(pt), parent))
  assert_true(below.set_hit_test_passthrough(false))
  // Off: back to the original behaviour.
  assert_true(overlay.set_hit_test_passthrough(false))
  assert_true(overlay.set_hit_test_passthrough(false))
  assert_true(same(parent.hit_test(pt), child))
  // Selectors that do not return an object are refused.
  assert_false(
    @Objc2Runtime.object_set_nil_override(
      overlay.as_object(),
      "isFlipped",
      true,
    ),
  )
}

///|
test "the Dock is given the menu, through the delegate that is there" {
  let app = @AppKit.ns_app()
  let del = need(@AppKit.app_delegate(), "delegate")
  app.set_delegate(
    Some(@AppKit.NSApplicationDelegate::from_object(del.as_object())),
  )
  let asked = fn() {
    @Objc2Runtime.msg_send_id_id(
      del.as_object(),
      @Objc2Runtime.sel_register(b"applicationDockMenu:"),
      app.as_object(),
      @Objc2Runtime.Other,
    )
  }
  let menu = @AppKit.NSMenu::new_popup(title="Dock")
  assert_true(app.set_dock_menu(Some(menu)))
  assert_true(need(app.delegate(), "kept").as_object() == del.as_object())
  assert_true(asked() is Some(o) && o == menu.as_object())
  assert_true(app.set_dock_menu(None))
  assert_true(asked() is None)
  app.set_delegate(None)
}

///|
test "a key event keeps its key code and whether it repeats" {
  let make = fn(repeats : Bool, code : UInt16) {
    need(
      @AppKit.NSEvent::key_event_with_type(
        @AppKit.NSEventType::key_down(),
        location=@CoreFoundation.CGPoint::new(1.0, 2.0),
        modifier_flags=@Objc2Runtime.Bitflags::new(0L),
        timestamp=0.0,
        window_number=0L,
        context=None,
        characters="a",
        characters_ignoring_modifiers="a",
        is_a_repeat=repeats,
        key_code=code,
      ),
      "event",
    )
  }
  let one = make(true, (125 : UInt16))
  assert_eq(one.key_code(), 125)
  assert_true(one.is_a_repeat())
  let two = make(false, (126 : UInt16))
  assert_eq(two.key_code(), 126)
  assert_false(two.is_a_repeat())
}
