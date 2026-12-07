///|
/// - **Overlay**: higher-order

///|
/// `[NSApplication sharedApplication]`. Does not call `NSApplicationMain`.
pub fn ns_app() -> NSApplication {
  NSApplication::from_object(NSApplication::shared_application().as_object())
}

///|
/// Construct a buffered `NSWindow` (`defer = true` so WindowServer resources
/// are allocated lazily, and `releasedWhenClosed = false` so MoonBit GC owns
/// the window lifetime safely).
pub fn NSWindow::buffered_rect(
  content_rect : @CoreFoundation.CGRect,
  style_mask : @Objc2Runtime.Bitflags[NSWindowStyleMask],
) -> NSWindow {
  let raw = NSWindow::alloc()
  let win = raw.init_with_content_rect(
    content_rect,
    style_mask~,
    backing=NSBackingStoreBuffered,
    defer_=true,
  )
  win.set_released_when_closed(false)
  win
}

///|
/// Set `self`'s content view from any `&IsNSView` (or clear it when `view` is omitted).
pub fn NSWindow::set_view(self : NSWindow, view? : &IsNSView) -> Unit {
  let raw = match view {
    Some(v) => Some(v.as_nsview())
    None => None
  }
  self.set_content_view(raw)
}

///|
/// Allocate and initialize an `NSView` with `frame`.
pub fn NSView::with_frame(frame : @CoreFoundation.CGRect) -> NSView {
  NSView::alloc().init_with_frame(frame)
}

///|
fn ensure_app_delegate_class(
  methods : @Objc2Runtime.Methods,
) -> @Objc2Runtime.Class? {
  let name = @Objc2Runtime.cstring(
    "Obc2AppDelegate_\{@Objc2Runtime.image_id()}",
  )
  match @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(name)) {
    Some(existing) => Some(existing)
    None => {
      let sup = match
        @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"NSObject")) {
        Some(c) => c
        None => return None
      }
      let cls = match @Objc2Runtime.define_class(name, sup) {
        Some(c) => c
        None => return None
      }
      match @Objc2Runtime.protocol_get(b"NSApplicationDelegate") {
        Some(proto) => ignore(@Objc2Runtime.class_add_protocol(cls, proto))
        None => ()
      }
      if !methods.install(cls) {
        return None
      }
      @Objc2Runtime.register_class_pair(cls)
      Some(cls)
    }
  }
}

///|
/// Build a MoonBit-closure-backed `NSApplicationDelegate` object.
pub fn app_delegate(
  on_did_finish_launching~ : (@Foundation.NSNotification?) -> Unit = fn(_) {
    ()
  },
  on_will_terminate~ : (@Foundation.NSNotification?) -> Unit = fn(_) { () },
  should_terminate_after_last_window_closed~ : (NSApplication) -> Bool = fn(_) {
    false
  },
) -> @Foundation.NSObject? {
  let proto = match @Objc2Runtime.protocol_get(b"NSApplicationDelegate") {
    Some(p) => p
    None => return None
  }
  let methods = @Objc2Runtime.Methods::new()
  let methods = match
    methods.add_protocol_void_id(proto, "applicationDidFinishLaunching:", fn(
      _me,
      arg,
    ) {
      let note = match arg {
        Some(o) => Some(@Foundation.NSNotification::from_object(o))
        None => None
      }
      on_did_finish_launching(note)
    }) {
    Ok(m) => m
    Err(_) => return None
  }
  let methods = match
    methods.add_protocol_void_id(proto, "applicationWillTerminate:", fn(
      _me,
      arg,
    ) {
      let note = match arg {
        Some(o) => Some(@Foundation.NSNotification::from_object(o))
        None => None
      }
      on_will_terminate(note)
    }) {
    Ok(m) => m
    Err(_) => return None
  }
  let methods = match
    methods.add_protocol_bool_id(
      proto,
      "applicationShouldTerminateAfterLastWindowClosed:",
      fn(_me, arg) {
        match arg {
          Some(o) =>
            should_terminate_after_last_window_closed(
              NSApplication::from_object(o),
            )
          None => false
        }
      },
    ) {
    Ok(m) => m
    Err(_) => return None
  }
  let cls = match ensure_app_delegate_class(methods) {
    Some(c) => c
    None => return None
  }
  match @Objc2Runtime.class_new(cls, methods.host()) {
    Some(obj) => Some(@Foundation.NSObject::from_object(obj))
    None => None
  }
}

///|
/// `-[NSApplication stop:]` plus an application-defined dummy event posted
/// at the front of the queue, so `run()` returns now. `-stop:` alone only
/// takes effect after the next event is dequeued, which in an idle app can be
/// never. Call on the main thread (from a timer, a main-queue Block or an
/// action) while `run()` is running.
pub fn NSApplication::stop_and_wake(self : NSApplication) -> Unit {
  self.stop()
  match
    NSEvent::other_event_with_type(
      NSEventTypeApplicationDefined,
      location=@CoreFoundation.CGPoint::new(0.0, 0.0),
      modifier_flags=@Objc2Runtime.Bitflags::new(0L),
      timestamp=0.0,
      window_number=0L,
      context=None,
      subtype=0,
      data1=0L,
      data2=0L,
    ) {
    Some(event) => self.post_event(event, at_start=true)
    None => ()
  }
}

///|
/// Pump `[NSRunLoop mainRunLoop]` for one non-blocking turn.
pub fn pump_main_run_loop_once() -> Unit {
  @Foundation.NSRunLoop::main_run_loop().run_until_date(
    @Foundation.NSDate::date_with_time_interval_since1970(0.0),
  )
}

///|
/// `[NSImage imageNamed:]` from a MoonBit `String`.
pub fn NSImage::from_named(name : String) -> NSImage? {
  NSImage::image_named(name)
}

///|
/// Decode an in-memory image `Bytes` buffer via `-[NSImage initWithData:]`.
pub fn NSImage::from_bytes(data : Bytes) -> NSImage? {
  NSImage::alloc().init_with_data(@Foundation.NSData::from_bytes(data))
}

///|
/// Load an SF Symbol via `[NSImage imageWithSystemSymbolName:accessibilityDescription:]`,
/// optionally applying a point-size `NSImageSymbolConfiguration`.
pub fn[S : @Foundation.ToNSString] NSImage::system_symbol(
  name : S,
  description? : String,
  point_size~ : Double = 0.0,
) -> NSImage? {
  let desc = description.map(fn(s) { @Foundation.NSString::of(s) })
  match
    NSImage::image_with_system_symbol_name(
      name,
      accessibility_description?=desc,
    ) {
    None => None
    Some(base) =>
      if point_size > 0.0 {
        let cfg = NSImageSymbolConfiguration::configuration_with_point_size(
          point_size,
          weight=0.0,
        )
        Some(base.image_with_symbol_configuration(cfg).unwrap_or(base))
      } else {
        Some(base)
      }
  }
}

///|
/// `[NSTextField labelWithString:]` from a MoonBit `String`.
pub fn NSTextField::label(text : String) -> NSTextField {
  NSTextField::label_with_string(text)
}

///|
/// `NSEventTypeLeftMouseDown`.
pub const NS_EVENT_TYPE_LEFT_MOUSE_DOWN : UInt64 = 1UL

///|
/// `NSEventTypeLeftMouseUp`.
pub const NS_EVENT_TYPE_LEFT_MOUSE_UP : UInt64 = 2UL

///|
/// `NSEventTypeRightMouseDown`.
pub const NS_EVENT_TYPE_RIGHT_MOUSE_DOWN : UInt64 = 3UL

///|
/// `NSEventTypeRightMouseUp`.
pub const NS_EVENT_TYPE_RIGHT_MOUSE_UP : UInt64 = 4UL

///|
/// `NSEventTypeMouseMoved`.
pub const NS_EVENT_TYPE_MOUSE_MOVED : UInt64 = 5UL

///|
/// `NSEventTypeLeftMouseDragged`.
pub const NS_EVENT_TYPE_LEFT_MOUSE_DRAGGED : UInt64 = 6UL

///|
/// `NSEventTypeRightMouseDragged`.
pub const NS_EVENT_TYPE_RIGHT_MOUSE_DRAGGED : UInt64 = 7UL

///|
/// `NSEventTypeMouseEntered`.
pub const NS_EVENT_TYPE_MOUSE_ENTERED : UInt64 = 8UL

///|
/// `NSEventTypeMouseExited`.
pub const NS_EVENT_TYPE_MOUSE_EXITED : UInt64 = 9UL

///|
/// `NSEventTypeKeyDown`.
pub const NS_EVENT_TYPE_KEY_DOWN : UInt64 = 10UL

///|
/// `NSEventTypeKeyUp`.
pub const NS_EVENT_TYPE_KEY_UP : UInt64 = 11UL

///|
/// `NSEventTypeFlagsChanged`.
pub const NS_EVENT_TYPE_FLAGS_CHANGED : UInt64 = 12UL

///|
/// `NSEventTypeScrollWheel`.
pub const NS_EVENT_TYPE_SCROLL_WHEEL : UInt64 = 22UL

///|
/// `NSEventTypeOtherMouseDown`.
pub const NS_EVENT_TYPE_OTHER_MOUSE_DOWN : UInt64 = 25UL

///|
/// `NSEventTypeOtherMouseUp`.
pub const NS_EVENT_TYPE_OTHER_MOUSE_UP : UInt64 = 26UL

///|
/// `NSEventTypeOtherMouseDragged`.
pub const NS_EVENT_TYPE_OTHER_MOUSE_DRAGGED : UInt64 = 27UL

///|
/// `NSEventMaskFromType` (`1 << type`, objc2 `event.rs`).
pub fn ns_event_mask_from_type(event_type : UInt64) -> UInt64 {
  1UL << event_type.to_int()
}

///|
/// `NSImageResizingModeTile` on macOS (objc2 `image.rs`).
pub const NS_IMAGE_RESIZING_MODE_TILE : Int64 = 0L

///|
/// `NSImageResizingModeStretch` on macOS (objc2 `image.rs`).
pub const NS_IMAGE_RESIZING_MODE_STRETCH : Int64 = 1L

///|
/// `NSTextAlignmentLeft`.
pub const NS_TEXT_ALIGNMENT_LEFT : Int64 = 0L

///|
/// `NSTextAlignmentRight` on macOS (objc2 `text.rs`).
pub const NS_TEXT_ALIGNMENT_RIGHT : Int64 = 1L

///|
/// `NSTextAlignmentCenter` on macOS (objc2 `text.rs`).
pub const NS_TEXT_ALIGNMENT_CENTER : Int64 = 2L

///|
/// `NSTextAlignmentJustified`.
pub const NS_TEXT_ALIGNMENT_JUSTIFIED : Int64 = 3L

///|
/// `NSTextAlignmentNatural`.
pub const NS_TEXT_ALIGNMENT_NATURAL : Int64 = 4L

///|
/// Convert MoonBit `args` to a NUL-terminated C `argv` array and call
/// `NSApplicationMain(argc, argv)`. Never returns during normal GUI runs.
pub fn run_application_main(args~ : Array[String] = ["app"]) -> Int32 {
  @Objc2Runtime.with_c_argv(args, fn(argc, argv) {
    ns_application_main(argc, argv)
  })
}

///|
/// Configure `NSApplication.sharedApplication`, install a delegate calling
/// `on_launch(mtm)` (and optional `on_terminate`), and enter `NSApplication.run()`.
pub fn run_app(
  on_launch~ : (@Objc2Runtime.MainThreadMarker) -> Unit,
  on_terminate? : () -> Unit,
  activation_policy? : NSApplicationActivationPolicy,
) -> Unit {
  let app = ns_app()
  match activation_policy {
    Some(policy) => ignore(app.set_activation_policy(policy))
    None => ()
  }
  let delegate_obj = app_delegate(
    on_did_finish_launching=fn(_) {
      on_launch(@Objc2Runtime.MainThreadMarker::assert_main())
    },
    on_will_terminate=fn(_) {
      match on_terminate {
        Some(cb) => cb()
        None => ()
      }
    },
  )
  let delegate = delegate_obj.map(fn(o) {
    NSApplicationDelegate::from_object(o.as_object())
  })
  app.set_delegate(delegate)
  app.run()
  ignore(delegate)
}

///|
/// `true` when `NSApplication.effectiveAppearance.name` indicates a Dark appearance.
pub fn NSApplication::is_dark_mode(self : NSApplication) -> Bool {
  self.effective_appearance().name().contains("Dark")
}

///|
/// `true` when `NSWindow.effectiveAppearance.name` indicates a Dark appearance.
pub fn NSWindow::is_dark_mode(self : NSWindow) -> Bool {
  self
  .as_nsappearancecustomization()
  .effective_appearance()
  .name()
  .contains("Dark")
}

///|
/// `true` when `NSView.effectiveAppearance.name` indicates a Dark appearance.
pub fn NSView::is_dark_mode(self : NSView) -> Bool {
  self
  .as_nsappearancecustomization()
  .effective_appearance()
  .name()
  .contains("Dark")
}

///|
/// Observe `"effectiveAppearance"` changes on `self` via safe KVO
/// (`@Foundation.NSObject::observe_key_path` with `WeakRef` + `on_dealloc`
/// auto-cleanup), invoking `handler(window, is_dark)` whenever `self`'s
/// effective appearance changes until `Subscription::cancel()` is called,
/// `self` deallocates, or the `Subscription` is dropped.
pub fn NSWindow::on_effective_appearance_change(
  self : NSWindow,
  handler : (NSWindow, Bool) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_win = @Objc2Runtime.WeakRef::new(self)
  self
  .as_nsobject()
  .observe_key_path("effectiveAppearance", fn(new_val) {
    guard weak_win.get() is Some(win) else { return }
    let is_dark = match new_val {
      Some(obj) =>
        match NSAppearance::cast(obj) {
          Some(ap) => ap.name().contains("Dark")
          None => win.is_dark_mode()
        }
      None => win.is_dark_mode()
    }
    handler(win, is_dark)
  })
}

///|
/// Observe `"effectiveAppearance"` changes on `self` via safe KVO
/// (`@Foundation.NSObject::observe_key_path` with `WeakRef` + `on_dealloc`
/// auto-cleanup), invoking `handler(view, is_dark)` whenever `self`'s effective
/// appearance changes until `Subscription::cancel()` is called, `self`
/// deallocates, or the `Subscription` is dropped.
pub fn NSView::on_effective_appearance_change(
  self : NSView,
  handler : (NSView, Bool) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_view = @Objc2Runtime.WeakRef::new(self)
  self
  .as_nsobject()
  .observe_key_path("effectiveAppearance", fn(new_val) {
    guard weak_view.get() is Some(view) else { return }
    let is_dark = match new_val {
      Some(obj) =>
        match NSAppearance::cast(obj) {
          Some(ap) => ap.name().contains("Dark")
          None => view.is_dark_mode()
        }
      None => view.is_dark_mode()
    }
    handler(view, is_dark)
  })
}

///|
/// Observe `NSApplication.effectiveAppearance` changes via safe KVO
/// (`@Foundation.NSObject::observe_key_path` with `WeakRef` + `guard_obj`
/// auto-cleanup), invoking `f(is_dark_mode)` on changes until
/// `Subscription::cancel()` is called or the `Subscription` is dropped.
pub fn NSApplication::on_appearance_change(
  self : NSApplication,
  f : (Bool) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  self
  .as_nsobject()
  .observe_key_path("effectiveAppearance", fn(new_val) {
    guard weak_self.get() is Some(app) else { return }
    let is_dark = match new_val {
      Some(obj) =>
        match NSAppearance::cast(obj) {
          Some(ap) => ap.name().contains("Dark")
          None => app.is_dark_mode()
        }
      None => app.is_dark_mode()
    }
    f(is_dark)
  })
}

///|
/// Subscribe to `NSWindowWillCloseNotification` for `self`, returning a
/// `Subscription` whose `cancel()` removes the notification observer.
pub fn NSWindow::on_will_close(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_window_will_close_notification().unwrap_or(
    "NSWindowWillCloseNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => handler(NSWindow::from_object(obj.as_object()))
        None =>
          match weak_self.get() {
            Some(win) => handler(win)
            None => ()
          }
      }
    },
  )
}

///|
/// Subscribe to `NSWindowDidResizeNotification` for `self`, returning a
/// `Subscription` whose `cancel()` removes the notification observer.
pub fn NSWindow::on_resize(
  self : NSWindow,
  handler : (NSWindow) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_window_did_resize_notification().unwrap_or(
    "NSWindowDidResizeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => handler(NSWindow::from_object(obj.as_object()))
        None =>
          match weak_self.get() {
            Some(win) => handler(win)
            None => ()
          }
      }
    },
  )
}

///|
/// `true` when the system "Reduce motion" accessibility setting is enabled
/// (`NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion`).
pub fn is_reduce_motion_enabled() -> Bool {
  NSWorkspace::shared_workspace().accessibility_display_should_reduce_motion()
}

///|
/// Schedule a `CADisplayLink` bound to `self` (`-[NSView displayLinkWithTarget:selector:]`,
/// macOS 14+) on `NSRunLoop.mainRunLoop` in `NSRunLoopCommonModes`, invoking
/// `handler(timestamp_ms)` on each frame until `Subscription::cancel()` calls
/// `invalidate()`, `self` is deallocated, or the returned `Subscription` is dropped.
///
/// Pass `preferred_frame_rate_range` (e.g.
/// `@QuartzCore.CAFrameRateRange::new(60.0, 120.0, 120.0)`) to opt into
/// ProMotion high-refresh-rate pacing.
pub fn NSView::on_display_frame(
  self : NSView,
  handler : (Double) -> Unit,
  preferred_frame_rate_range? : @QuartzCore.CAFrameRateRange,
) -> @Objc2Runtime.Subscription {
  let target_opt = @Objc2Runtime.ClassDecl::anonymous()
    .action("onDisplayLink:", fn(_me, sender) {
      let ts_ms = match sender {
        Some(obj) =>
          @QuartzCore.CADisplayLink::from_object(obj).timestamp() * 1000.0
        None => 0.0
      }
      handler(ts_ms)
    })
    .instance()
  match target_opt {
    None => @Objc2Runtime.Subscription::empty()
    Some(target_obj) => {
      let link = self.display_link_with_target(
        @Foundation.NSObject::from_object(target_obj),
        selector=@Objc2Runtime.sel_register(b"onDisplayLink:"),
      )
      match preferred_frame_rate_range {
        Some(range) => link.set_preferred_frame_rate_range_struct(range)
        None => ()
      }
      let mode = @Foundation.NSRunLoop::common_modes().unwrap_or(
        @Foundation.NSString::of("kCFRunLoopCommonModes"),
      )
      link.add_to_run_loop(
        @Foundation.NSRunLoop::main_run_loop(),
        for_mode=mode,
      )
      let link_slot : Ref[@QuartzCore.CADisplayLink?] = { val: Some(link), }
      let dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let guard_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let teardown = fn() {
        match link_slot.val {
          Some(l) => {
            link_slot.val = None
            l.invalidate()
          }
          None => ()
        }
        match dealloc_slot.val {
          Some(d) => {
            dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
        match guard_dealloc_slot.val {
          Some(gd) => {
            guard_dealloc_slot.val = None
            gd.cancel()
          }
          None => ()
        }
      }
      dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
      )
      let guard_obj = @Foundation.NSObject::new().as_object()
      guard_dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(guard_obj, fn() { teardown() }),
      )
      @Objc2Runtime.Subscription::with_active(
        fn() {
          @Objc2Runtime.keep_alive(guard_obj)
          teardown()
        },
        fn() { !(link_slot.val is None) },
      )
    }
  }
}

///|
fn ns_font_has_italic(font : NSFont) -> Bool {
  font
  .font_descriptor()
  .symbolic_traits()
  .contains(NSFontDescriptorSymbolicTraits::trait_italic()) ||
  font.italic_angle() != 0.0
}

///|
/// Resolve a styled `NSFont` using `NSFontDescriptor` symbolic traits and
/// `NSFontManager` fallback, supporting `"mono"` / `"monospace"`, `"serif"`,
/// `"system"` / `"sans"`, and custom font family or PostScript names with
/// `weight` (`NSFontWeight`, e.g. `0.0` regular, `0.40` bold) and `italic`.
pub fn NSFont::resolve_styled(
  size~ : Double,
  weight~ : Double = 0.0,
  family? : String,
  italic~ : Bool = false,
) -> NSFont {
  let pt_size = if size > 0.0 { size } else { NSFont::system_font_size() }
  let sys_base = fn() {
    if weight == 0.0 {
      NSFont::system_font_of_size(pt_size)
    } else {
      NSFont::system_font_of_size_weight(pt_size, weight)
    }
  }
  let mut is_mono = false
  let base = match family {
    None
    | Some("")
    | Some("system")
    | Some("sans")
    | Some("sans-serif")
    | Some("ui-sans-serif")
    | Some("-apple-system") => sys_base()
    Some("mono") | Some("monospace") | Some("ui-monospace") => {
      is_mono = true
      NSFont::monospaced_system_font_of_size(pt_size, weight~)
    }
    Some("serif") | Some("ui-serif") => {
      let s = sys_base()
      match
        s
        .font_descriptor()
        .font_descriptor_with_design("NSCTFontUIFontDesignSerif") {
        Some(d) =>
          match NSFont::font_with_descriptor_size(d, pt_size) {
            Some(f) => f
            None => NSFont::font_with_name_size("Georgia", pt_size).unwrap_or(s)
          }
        None => NSFont::font_with_name_size("Georgia", pt_size).unwrap_or(s)
      }
    }
    Some(fam) => {
      let custom_opt = match NSFont::font_with_name_size(fam, pt_size) {
        Some(f) => Some(f)
        None => {
          let fam_desc = NSFontDescriptor::font_descriptor_with_font_attributes(
            None,
          ).font_descriptor_with_family(fam)
          match fam_desc.matching_font_descriptor_with_mandatory_keys(None) {
            Some(matched) => NSFont::font_with_descriptor_size(matched, pt_size)
            None => None
          }
        }
      }
      match custom_opt {
        Some(f) =>
          if weight >= 0.30 {
            let desc = f.font_descriptor()
            let bold_desc = desc.font_descriptor_with_symbolic_traits(
              desc.symbolic_traits() |
              NSFontDescriptorSymbolicTraits::trait_bold(),
            )
            match NSFont::font_with_descriptor_size(bold_desc, pt_size) {
              Some(bf) => bf
              None =>
                NSFontManager::shared_font_manager().convert_font_to_have_trait(
                  f,
                  trait_=NSFontTraitMask::bold_font_mask(),
                )
            }
          } else {
            f
          }
        None => sys_base()
      }
    }
  }
  if !italic {
    return base
  }
  let desc = base.font_descriptor()
  let it_desc = desc.font_descriptor_with_symbolic_traits(
    desc.symbolic_traits() | NSFontDescriptorSymbolicTraits::trait_italic(),
  )
  match NSFont::font_with_descriptor_size(it_desc, pt_size) {
    Some(f) if ns_font_has_italic(f) => return f
    _ => ()
  }
  let converted = NSFontManager::shared_font_manager().convert_font_to_have_trait(
    base,
    trait_=NSFontTraitMask::italic_font_mask(),
  )
  if ns_font_has_italic(converted) {
    return converted
  }
  if is_mono {
    let fallback_name = if weight >= 0.30 {
      "Menlo-BoldItalic"
    } else {
      "Menlo-Italic"
    }
    match NSFont::font_with_name_size(fallback_name, pt_size) {
      Some(f) => return f
      None => ()
    }
  }
  base
}
