// macOS menu-bar utility built only on the generated bindings + Objc2Runtime.
//
// An NSStatusItem in the system status bar owns an NSMenu:
//   system info rows (NSProcessInfo + IOKit IOPowerSources), Refresh,
//   Copy info (NSPasteboard), Watch ~/Downloads (a Dispatch vnode source on
//   the directory + NSFileManager listing, local notification via
//   UserNotifications),
//   Open Activity Monitor (NSWorkspace), Quit.
// Menu items target a define_class'd NSObject subclass (target-action).
//
// `--smoke` (or OBJC2_SMOKE=1) builds the same UI, drives every action
// once through the real target-action path, prints results and exits 0.

///|
fn[T] expect(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => {
      println("missing \{what}")
      abort(what)
    }
  }
}

///|
fn ns(text : String) -> @Foundation.NSString {
  @Foundation.NSString::of(text)
}

///|
fn ns_opt(s : @Foundation.NSString?, fallback : String) -> String {
  match s {
    Some(x) => x.to_str()
    None => fallback
  }
}

///|
fn process_info() -> @Foundation.NSProcessInfo {
  expect(@Foundation.NSProcessInfo::process_info(), "NSProcessInfo")
}

// ---------------------------------------------------------------- config

///|
fn smoke_requested() -> Bool {
  let info = process_info()
  let by_arg = match info.arguments() {
    None => false
    Some(args) => {
      let mut found = false
      for obj in args.iter() {
        let s = @Foundation.NSString::from_object(obj.as_object()).to_str()
        if s == "--smoke" {
          found = true
        }
      }
      found
    }
  }
  by_arg || env_flag("OBJC2_SMOKE")
}

///|
fn env_flag(name : String) -> Bool {
  match process_info().environment() {
    None => false
    Some(env) => {
      let v : @Foundation.NSString? = env.get_str(name)
      match v {
        Some(s) => s.to_str() == "1"
        None => false
      }
    }
  }
}

// ---------------------------------------------------------------- system info

///|
fn format_uptime(seconds : Double) -> String {
  match @Foundation.NSDateComponentsFormatter::new() {
    None => "\{seconds.to_int()}s"
    Some(f) => {
      f.set_units_style(
        @Foundation.NSDateComponentsFormatterUnitsStyle::abbreviated(),
      )
      f.set_allowed_units(
        @Foundation.NSCalendarUnit::day() |
        @Foundation.NSCalendarUnit::hour() |
        @Foundation.NSCalendarUnit::minute(),
      )
      ns_opt(f.string_from_time_interval(seconds), "\{seconds.to_int()}s")
    }
  }
}

///|
fn format_bytes(n : UInt64) -> String {
  ns_opt(
    @Foundation.NSByteCountFormatter::string_from_byte_count_count_style(
      n.reinterpret_as_int64(),
      @Foundation.NSByteCountFormatterCountStyle::memory(),
    ),
    "\{n} bytes",
  )
}

///|
fn thermal_text(state : @Foundation.NSProcessInfoThermalState) -> String {
  match state.0 {
    @Foundation.NSProcessInfoThermalStateNominal => "nominal"
    @Foundation.NSProcessInfoThermalStateFair => "fair"
    @Foundation.NSProcessInfoThermalStateSerious => "serious"
    @Foundation.NSProcessInfoThermalStateCritical => "critical"
    raw => "unknown(\{raw})"
  }
}

///|
fn cf_is_null(cf : @Objc2Runtime.CFType) -> Bool {
  @Objc2Runtime.ptr_is_null(cf.as_ptr())
}

///|
/// IOKit IOPowerSources. Keys are the string values of the kIOPS*Key
/// macros, which the bindings do not emit (FINDINGS).
fn power_info() -> String {
  // Copy rule: `CFRetained[CFType]?`, released when dropped.
  let blob = match @IOKit.iops_copy_power_sources_info() {
    Some(b) => b.raw()
    None => return "unavailable"
  }
  let providing = @IOKit.iops_get_providing_power_source_type(blob)
  let source = if cf_is_null(providing) {
    "?"
  } else {
    @Objc2Runtime.cfstring_to_string(providing)
  }
  let parts = []
  if @IOKit.iops_copy_power_sources_list(blob) is Some(owned_list) {
    let list = owned_list.raw()
    let n = @CoreFoundation.cf_array_get_count(list)
    for i = 0L; i < n; i = i + 1L {
      let ps = @CoreFoundation.cf_array_get_value_at_index(list, i)
      let desc = @IOKit.iops_get_power_source_description(blob, ps)
      if cf_is_null(desc) {
        continue
      }
      let dict : @Foundation.NSDictionary? = @Objc2Runtime.bridge_from_cf(desc)
      match dict {
        None => ()
        Some(d) => {
          let cur : @Foundation.NSNumber? = d.get_str("Current Capacity")
          let max : @Foundation.NSNumber? = d.get_str("Max Capacity")
          let charging : @Foundation.NSNumber? = d.get_str("Is Charging")
          let name : @Foundation.NSString? = d.get_str("Name")
          let pct = match (cur, max) {
            (Some(c), Some(m)) if m.integer_value() > 0L =>
              "\{c.integer_value() * 100L / m.integer_value()}%"
            _ => "?%"
          }
          let chg = match charging {
            Some(b) if b.bool_value() => ", charging"
            _ => ""
          }
          parts.push("\{ns_opt(name, "battery")} \{pct}\{chg}")
        }
      }
    }
  }
  if parts.is_empty() {
    "\{source} (no battery)"
  } else {
    let est = @IOKit.iops_get_time_remaining_estimate()
    let remain = if est > 0.0 {
      ", \{format_uptime(est)} left"
    } else {
      ""
    }
    "\{source}: \{parts.join(", ")}\{remain}"
  }
}

///|
struct InfoRow {
  label : String
  value : String
}

///|
fn collect_info() -> Array[InfoRow] {
  let info = process_info()
  let version = info.operating_system_version()
  [
    { label: "Host", value: ns_opt(info.host_name(), "?") },
    {
      label: "macOS",
      value: "\{version} (\{ns_opt(info.operating_system_version_string(), "?")})",
    },
    { label: "Uptime", value: format_uptime(info.system_uptime()) },
    { label: "Memory", value: format_bytes(info.physical_memory()) },
    {
      label: "CPU",
      value: "\{info.active_processor_count()}/\{info.processor_count()} cores active",
    },
    { label: "Thermal", value: thermal_text(info.thermal_state()) },
    {
      label: "Low power",
      value: if info.is_low_power_mode_enabled() { "on" } else { "off" },
    },
    { label: "Power", value: power_info() },
  ]
}

///|
fn info_text(rows : Array[InfoRow]) -> String {
  rows.map(fn(r) { "\{r.label}: \{r.value}" }).join("\n")
}

// ---------------------------------------------------------------- app state

///|
struct App {
  smoke : Bool
  status_item : @AppKit.NSStatusItem?
  menu : @AppKit.NSMenu
  info_items : Array[@AppKit.NSMenuItem]
  watch_item : @AppKit.NSMenuItem
  watch_dir : Ref[String]
  watch_source : Ref[@Dispatch.DispatchSource?]
  known : Map[String, Bool]
  detected : Array[String]
  tick_timer : Ref[@Foundation.NSTimer?]
  ticks : Ref[Int]
  last_copy : Ref[String]
  pasteboard : Ref[@AppKit.NSPasteboard?]
  notifications : Array[String]
  quit_requested : Ref[Bool]
  opened : Ref[Bool]
  events : Array[String]
}

///|
fn log(app : App, line : String) -> Unit {
  app.events.push(line)
  println(line)
}

///|
fn set_status_title(app : App, text : String) -> Unit {
  match app.status_item {
    None => ()
    Some(item) =>
      match item.button() {
        Some(button) => button.as_nsbutton().set_title(ns(text))
        // Fallback: the deprecated NSStatusItem.title setter.
        None => item.set_title(Some(ns(text)))
      }
  }
}

///|
fn status_title(app : App) -> String {
  match app.status_item {
    None => "(no status item)"
    Some(item) =>
      match item.button() {
        Some(button) => ns_opt(button.as_nsbutton().title(), "")
        None => ns_opt(item.title(), "")
      }
  }
}

///|
fn refresh_info(app : App) -> Array[InfoRow] {
  let rows = collect_info()
  for i, row in rows {
    if i < app.info_items.length() {
      app.info_items[i].set_title(ns("\{row.label}: \{row.value}"))
    }
  }
  rows
}

///|
fn on_tick(app : App) -> Unit {
  app.ticks.val = app.ticks.val + 1
  let up = process_info().system_uptime()
  let watching = if app.watch_source.val is Some(_) { " +watch" } else { "" }
  set_status_title(app, "objc2 \{format_uptime(up)}\{watching}")
}

// ---------------------------------------------------------------- copy info

///|
fn copy_info(app : App) -> Unit {
  let text = info_text(refresh_info(app))
  // Smoke mode writes to a private pasteboard so it never clobbers the
  // user's clipboard.
  let pb = match app.pasteboard.val {
    Some(pb) => pb
    None => {
      let pb = if app.smoke {
        expect(@AppKit.NSPasteboard::pasteboard_with_unique_name(), "pasteboard")
      } else {
        expect(@AppKit.NSPasteboard::general_pasteboard(), "general pasteboard")
      }
      app.pasteboard.val = Some(pb)
      pb
    }
  }
  let kind = expect(@AppKit.ns_pasteboard_type_string(), "NSPasteboardTypeString")
  ignore(pb.clear_contents())
  let ok = pb.set_string_for_type(ns(text), kind)
  let back = ns_opt(pb.string_for_type(kind), "")
  app.last_copy.val = back
  log(
    app,
    "copy: wrote \{text.length()} chars to \{ns_opt(pb.name(), "?")} ok=\{ok} roundtrip=\{back == text}",
  )
}

// ---------------------------------------------------------------- notifications

///|
fn notification_center() -> @UserNotifications.UNUserNotificationCenter? {
  // current_checked() is None in an unbundled executable such as the one
  // `moon run` builds; the raw +currentNotificationCenter would terminate the
  // process there (FINDINGS 1). OBJC2_MENUBAR_FORCE_UN=1 reproduces that.
  if env_flag("OBJC2_MENUBAR_FORCE_UN") {
    return @UserNotifications.UNUserNotificationCenter::current_notification_center()
  }
  @UserNotifications.UNUserNotificationCenter::current_checked()
}

///|
fn make_request(
  title : String,
  body : String,
) -> @UserNotifications.UNNotificationRequest? {
  let content = match @UserNotifications.UNMutableNotificationContent::new() {
    Some(c) => c
    None => return None
  }
  content.set_title(ns(title))
  content.set_body(ns(body))
  content.set_sound(@UserNotifications.UNNotificationSound::default_sound())
  @UserNotifications.UNNotificationRequest::request_with_identifier_content_trigger(
    ns("objc2.menubar.\{process_info().system_uptime()}"),
    content.as_unnotificationcontent(),
    None,
  )
}

///|
/// Interactive path: completion-handler Blocks; UI work hops to main.
fn post_notification(app : App, title : String, body : String) -> Unit {
  app.notifications.push("\{title}: \{body}")
  match notification_center() {
    None => log(app, "notify (no UN center, unbundled): \{title}: \{body}")
    Some(center) => {
      let opts = @UserNotifications.UNAuthorizationOptions::alert() |
        @UserNotifications.UNAuthorizationOptions::sound()
      // Typed completion closures: (Bool, CocoaError?) and (CocoaError?).
      // Completion handlers land on the main queue.
      center.request_authorization_with_options_completion_handler(
        opts,
        fn(granted, err) {
          if !granted || err is Some(_) {
            log(app, "notify: permission denied; \{title}: \{body}")
            return
          }
          match make_request(title, body) {
            None => log(app, "notify: could not build request")
            Some(req) =>
              center.add_notification_request_with_completion_handler(
                req,
                fn(err) {
                  let status = match err {
                    Some(e) => "failed (\{e})"
                    None => "posted"
                  }
                  log(app, "notify: \{status}: \{title}")
                },
              )
          }
        },
      )
    }
  }
}

///|
/// Smoke path: the generated async companions.
async fn smoke_notification(app : App) -> Unit {
  match notification_center() {
    None => log(app, "notify: skipped (unbundled executable, no bundle identifier)")
    Some(center) => {
      let opts = @UserNotifications.UNAuthorizationOptions::alert() |
        @UserNotifications.UNAuthorizationOptions::sound()
      let auth = @Objc2Runtime.with_timeout_ms(3000, async fn() {
        // Typed raise CocoaError: domain / code / message without a cast.
        try center.request_authorization_with_options_async(opts) catch {
          e => "error: \{e.domain()}(\{e.code()}): \{e.message()}"
        } noraise {
          granted => "granted=\{granted}"
        }
      })
      log(app, "notify: requestAuthorization -> \{auth.unwrap_or("timeout")}")
      // Cross-check the answer against the current settings.
      let status = @Objc2Runtime.with_timeout_ms(3000, async fn() {
        match center.get_notification_settings_async() {
          Some(s) => Some(s.authorization_status())
          None => None
        }
      })
      let granted = match status {
        Some(Some(s)) =>
          s == @UserNotifications.UNAuthorizationStatus::authorized() ||
          s == @UserNotifications.UNAuthorizationStatus::provisional()
        _ => false
      }
      let status_text = match status {
        Some(Some(s)) => s.to_string()
        Some(None) => "no settings"
        None => "timeout"
      }
      log(app, "notify: authorizationStatus=\{status_text} granted=\{granted}")
      if granted {
        match make_request("objc2 menubar", "smoke notification") {
          None => log(app, "notify: request build failed")
          Some(req) => {
            let r = @Objc2Runtime.with_timeout_ms(3000, async fn() {
              try center.add_notification_request_async(req) catch {
                e => "error: \{e.message()}"
              } noraise {
                _ => "posted"
              }
            })
            log(app, "notify: add -> \{r.unwrap_or("timeout")}")
          }
        }
      }
    }
  }
}

// ---------------------------------------------------------------- watcher

///|
fn list_dir(path : String) -> Result[Array[String], String] {
  let fm = expect(@Foundation.NSFileManager::default_manager(), "NSFileManager")
  let arr = try fm.contents_of_directory_at_path_error(ns(path)) catch {
    e => return Err(e.message())
  }
  match arr {
    None => Err("nil listing")
    Some(a) =>
      Ok(
        a
        .iter()
        .map(fn(o) { @Foundation.NSString::from_object(o.as_object()).to_str() })
        .collect(),
      )
  }
}

///|
fn downloads_dir() -> String {
  let home = ns_opt(@Foundation.ns_home_directory(), "/tmp")
  ns_opt(ns(home).string_by_appending_path_component(ns("Downloads")), home + "/Downloads")
}

///|
fn scan_watch(app : App) -> Unit {
  match list_dir(app.watch_dir.val) {
    Err(why) => log(app, "watch: cannot list \{app.watch_dir.val}: \{why}")
    Ok(names) => {
      let fresh = []
      for name in names {
        if !app.known.contains(name) {
          app.known.set(name, true)
          if !name.has_prefix(".") {
            fresh.push(name)
          }
        }
      }
      for name in fresh {
        app.detected.push(name)
        log(app, "watch: new file \{name}")
        post_notification(app, "New download", name)
      }
    }
  }
}

///|
fn start_watch(app : App) -> Unit {
  app.known.clear()
  match list_dir(app.watch_dir.val) {
    Err(why) => {
      log(app, "watch: cannot list \{app.watch_dir.val}: \{why}")
      return
    }
    Ok(names) => for name in names { app.known.set(name, true) }
  }
  // A vnode source on the directory fires (on the main queue) when an entry
  // is added, removed or renamed; the handler re-lists and diffs.
  let source = match
    @Dispatch.DispatchSource::watch_path(
      app.watch_dir.val,
      @Dispatch.DISPATCH_VNODE_WRITE |
      @Dispatch.DISPATCH_VNODE_DELETE |
      @Dispatch.DISPATCH_VNODE_RENAME,
      @Dispatch.DispatchQueue::main(),
      fn(_bits) { scan_watch(app) },
    ) {
    Some(s) => s
    None => {
      log(app, "watch: cannot open \{app.watch_dir.val}")
      return
    }
  }
  source.resume_()
  app.watch_source.val = Some(source)
  app.watch_item.set_state(1L)
  app.watch_item.set_title(ns("Watching \{app.watch_dir.val}"))
  log(app, "watch: started on \{app.watch_dir.val} (\{app.known.length()} existing entries)")
}

///|
fn stop_watch(app : App) -> Unit {
  match app.watch_source.val {
    Some(s) => s.cancel()
    None => ()
  }
  app.watch_source.val = None
  app.watch_item.set_state(0L)
  app.watch_item.set_title(ns("Watch ~/Downloads"))
  log(app, "watch: stopped")
}

///|
fn toggle_watch(app : App) -> Unit {
  if app.watch_source.val is Some(_) {
    stop_watch(app)
  } else {
    start_watch(app)
  }
}

// ---------------------------------------------------------------- workspace

///|
fn activity_monitor_url() -> @Foundation.NSURL? {
  let ws = match @AppKit.NSWorkspace::shared_workspace() {
    Some(ws) => ws
    None => return None
  }
  ws.url_for_application_with_bundle_identifier(ns("com.apple.ActivityMonitor"))
}

///|
fn open_activity_monitor(app : App) -> Unit {
  match (@AppKit.NSWorkspace::shared_workspace(), activity_monitor_url()) {
    (Some(ws), Some(url)) => {
      let path = url.path_str().unwrap_or("?")
      if app.smoke && !env_flag("OBJC2_MENUBAR_OPEN") {
        log(app, "activity monitor: resolved \{path} (not launched in smoke)")
        return
      }
      let config = expect(
        @AppKit.NSWorkspaceOpenConfiguration::configuration(),
        "NSWorkspaceOpenConfiguration",
      )
      config.set_activates(!app.smoke)
      // Only close it again in smoke if it was not already running.
      let was_running = match
        @AppKit.NSRunningApplication::running_applications_with_bundle_identifier(
          ns("com.apple.ActivityMonitor"),
        ) {
        Some(list) => list.count() > 0UL
        None => false
      }
      // Typed completion: (NSRunningApplication?, CocoaError?), on main.
      ws.open_application_at_url_configuration_completion_handler(
        url,
        config,
        fn(running, err) {
          let pid = match running {
            Some(ra) => {
              if app.smoke && !was_running {
                // Smoke launched it in the background; close it again.
                ignore(ra.terminate())
              }
              "pid \{ra.process_identifier()}"
            }
            None => "no app"
          }
          let e = match err {
            Some(e) => " (\{e})"
            None => ""
          }
          app.opened.val = true
          log(app, "activity monitor: opened \{pid}\{e}")
        },
      )
      log(app, "activity monitor: launching \{path}")
    }
    _ => log(app, "activity monitor: not found")
  }
}

// ---------------------------------------------------------------- quit

///|
fn quit(app : App) -> Unit {
  app.quit_requested.val = true
  match app.tick_timer.val {
    Some(t) => t.invalidate()
    None => ()
  }
  if app.watch_source.val is Some(_) {
    stop_watch(app)
  }
  if app.smoke {
    log(app, "quit: requested (smoke: returning instead of terminate:)")
    return
  }
  match @AppKit.ns_app() {
    Some(nsapp) => nsapp.terminate(None)
    None => ()
  }
}

// ---------------------------------------------------------------- controller

///|
fn controller_methods(app : App) -> @Objc2Runtime.Methods {
  let menu_delegate = expect(
    @Objc2Runtime.protocol_get_str("NSMenuDelegate"),
    "NSMenuDelegate",
  )
  @Objc2Runtime.Methods::new()
    .add_void_id("refresh:", fn(_me, _sender) {
      let rows = refresh_info(app)
      log(app, "refresh: \{rows.length()} rows")
    })
    .add_void_id("copyInfo:", fn(_me, _sender) { copy_info(app) })
    .add_void_id("toggleWatch:", fn(_me, _sender) { toggle_watch(app) })
    .add_void_id("openActivityMonitor:", fn(_me, _sender) {
      open_activity_monitor(app)
    })
    .add_void_id("quit:", fn(_me, _sender) { quit(app) })
    .add_protocol_void_id_exn(menu_delegate, "menuWillOpen:", fn(_me, _menu) {
      ignore(refresh_info(app))
    })
}

///|
fn controller_class(methods : @Objc2Runtime.Methods) -> @Objc2Runtime.Class {
  match @Objc2Runtime.Class::lookup_str("Obc2MenubarController") {
    Some(existing) => existing
    None => {
      let sup = expect(@Objc2Runtime.Class::lookup_str("NSObject"), "NSObject")
      let cls = expect(
        @Objc2Runtime.define_class(b"Obc2MenubarController", sup),
        "define_class",
      )
      if !methods.install(cls) {
        abort("define_class methods")
      }
      match @Objc2Runtime.protocol_get_str("NSMenuDelegate") {
        Some(p) => ignore(@Objc2Runtime.class_add_protocol(cls, p))
        None => ()
      }
      @Objc2Runtime.register_class_pair(cls)
      cls
    }
  }
}

// ---------------------------------------------------------------- UI

///|
fn menu_item(
  title : String,
  action : String,
  key : String,
  target : @Foundation.NSObject?,
) -> @AppKit.NSMenuItem {
  let item = expect(
    expect(@AppKit.NSMenuItem::alloc(), title).init_with_title_action_key_equivalent(
      ns(title),
      Some(@Objc2Runtime.Sel::from_string(action)),
      ns(key),
    ),
    title,
  )
  item.set_target(target)
  item
}

///|
fn info_item(text : String) -> @AppKit.NSMenuItem {
  let item = expect(
    expect(@AppKit.NSMenuItem::alloc(), text).init_with_title_action_key_equivalent(
      ns(text),
      // No action: the nil SEL.
      None,
      ns(""),
    ),
    text,
  )
  item.set_enabled(false)
  item
}

///|
fn build(smoke : Bool) -> (App, @Foundation.NSObject) {
  let nsapp = expect(@AppKit.ns_app(), "NSApp")
  ignore(
    nsapp.set_activation_policy(
      @AppKit.NSApplicationActivationPolicy::accessory(),
    ),
  )
  let status_item = match @AppKit.NSStatusBar::system_status_bar() {
    // FINDINGS: NSVariableStatusItemLength (-1.0) is not emitted.
    Some(bar) => bar.status_item_with_length(-1.0)
    None => None
  }
  let menu = expect(
    expect(@AppKit.NSMenu::alloc(), "NSMenu").init_with_title(ns("objc2")),
    "NSMenu init",
  )
  menu.set_autoenables_items(false)
  let rows = collect_info()
  let info_items = rows.map(fn(r) { info_item("\{r.label}: \{r.value}") })
  let watch_item = menu_item("Watch ~/Downloads", "toggleWatch:", "w", None)
  let app : App = {
    smoke,
    status_item,
    menu,
    info_items,
    watch_item,
    watch_dir: Ref(downloads_dir()),
    watch_source: Ref(None),
    known: Map([]),
    detected: [],
    tick_timer: Ref(None),
    ticks: Ref(0),
    last_copy: Ref(""),
    pasteboard: Ref(None),
    notifications: [],
    quit_requested: Ref(false),
    opened: Ref(false),
    events: [],
  }
  let methods = controller_methods(app)
  let cls = controller_class(methods)
  let controller = @Foundation.NSObject::from_object(
    expect(@Objc2Runtime.class_new(cls, methods.host()), "class_new"),
  )
  let target = Some(controller)
  for item in info_items {
    menu.add_item(item)
  }
  menu.add_item(expect(@AppKit.NSMenuItem::separator_item(), "separator"))
  menu.add_item(menu_item("Refresh", "refresh:", "r", target))
  menu.add_item(menu_item("Copy info", "copyInfo:", "c", target))
  watch_item.set_target(target)
  menu.add_item(watch_item)
  menu.add_item(menu_item("Open Activity Monitor", "openActivityMonitor:", "a", target))
  menu.add_item(expect(@AppKit.NSMenuItem::separator_item(), "separator"))
  menu.add_item(menu_item("Quit", "quit:", "q", target))
  menu.set_delegate(Some(@AppKit.NSMenuDelegate::from_object(controller.as_object())))
  match status_item {
    Some(item) => {
      item.set_menu(Some(menu))
      match item.button() {
        Some(b) =>
          b.as_nsview().set_tool_tip(Some(ns("objc2 menubar (MoonBit)")))
        None => ()
      }
    }
    None => println("warning: no status item (no WindowServer?)")
  }
  set_status_title(app, "objc2")
  app.tick_timer.val = @Foundation.NSTimer::scheduled_timer_with_time_interval_repeats_block(
    1.0,
    true,
    fn(_timer) { on_tick(app) },
  )
  (app, controller)
}

///|
fn find_item(app : App, title : String) -> Int64 {
  let n = app.menu.number_of_items()
  for i = 0L; i < n; i = i + 1L {
    match app.menu.item_at_index(i) {
      Some(item) =>
        if ns_opt(item.title(), "") == title {
          return i
        }
      None => ()
    }
  }
  -1L
}

///|
fn perform(app : App, title : String) -> Bool {
  let idx = find_item(app, title)
  if idx < 0L {
    log(app, "smoke: no menu item \{title}")
    return false
  }
  app.menu.perform_action_for_item_at_index(idx)
  true
}

// ---------------------------------------------------------------- smoke

///|
fn check(failures : Ref[Int], what : String, ok : Bool) -> Unit {
  println("[\{if ok { "ok" } else { "FAIL" }}] \{what}")
  if !ok {
    failures.val = failures.val + 1
  }
}

///|
async fn smoke_run(app : App, controller : @Foundation.NSObject) -> Int {
  let failures = Ref(0)
  println("== ui")
  // Soft: a session without WindowServer access gets no status item, but
  // the menu and every action still run.
  match app.status_item {
    Some(_) => println("[ok] status item created")
    None => println("[warn] no status item (no WindowServer session?)")
  }
  println("status title: \{status_title(app)}")
  let n = app.menu.number_of_items()
  for i = 0L; i < n; i = i + 1L {
    match app.menu.item_at_index(i) {
      None => ()
      Some(item) => {
        let t = ns_opt(item.title(), "")
        if t == "" {
          println("  ---")
        } else {
          let sel = item.action()
          let action = if sel.is_null() { "(none)" } else { sel.to_string() }
          let wired = match item.target() {
            Some(obj) => obj == controller
            None => false
          }
          println("  \{t}  [action=\{action} target=\{wired} enabled=\{item.is_enabled()}]")
        }
      }
    }
  }
  check(failures, "menu has items", n >= 12L)
  println("== info (Refresh via target-action)")
  check(failures, "perform Refresh", perform(app, "Refresh"))
  println(info_text(collect_info()))
  println("== copy (private pasteboard)")
  check(failures, "perform Copy info", perform(app, "Copy info"))
  check(failures, "pasteboard roundtrip", app.last_copy.val.has_prefix("Host: "))
  match app.pasteboard.val {
    // FINDINGS: -releaseGlobally is skipped in AppKit/translation-config.toml.
    Some(pb) =>
      @Objc2Runtime.msg_send_void(
        pb.as_object(),
        @Objc2Runtime.Sel::from_string("releaseGlobally"),
      )
    None => ()
  }
  println("== timer")
  @Objc2Runtime.sleep_ms(1300)
  check(failures, "NSTimer block ticked (\{app.ticks.val})", app.ticks.val >= 1)
  println("status title: \{status_title(app)}")
  println("== watch")
  match list_dir(downloads_dir()) {
    Ok(names) => println("~/Downloads: \{names.length()} entries")
    Err(why) => println("~/Downloads: not readable (\{why})")
  }
  let tmp = ns_opt(@Foundation.ns_temporary_directory(), "/tmp")
  let dir = ns_opt(
    ns(tmp).string_by_appending_path_component(
      ns("objc2-menubar-smoke-\{process_info().process_identifier()}"),
    ),
    tmp + "/objc2-menubar-smoke",
  )
  let fm = expect(@Foundation.NSFileManager::default_manager(), "NSFileManager")
  let made = try
    fm.create_directory_at_path_with_intermediate_directories_attributes_error(
      ns(dir),
      true,
      None,
    ) catch {
    e => {
      println("mkdir failed: \{e.message()}")
      false
    }
  } noraise {
    _ => true
  }
  check(failures, "temp watch dir", made)
  app.watch_dir.val = dir
  check(failures, "perform Watch", perform(app, "Watch ~/Downloads"))
  check(failures, "watch source armed", app.watch_source.val is Some(_))
  let file = ns_opt(
    ns(dir).string_by_appending_path_component(ns("report.pdf")),
    dir + "/report.pdf",
  )
  let wrote = try
    ns("objc2 menubar smoke").write_to_file_atomically_encoding_error(
      ns(file),
      true,
      @Foundation.NSUTF8StringEncoding,
    ) catch {
    e => {
      println("write failed: \{e.message()}")
      false
    }
  } noraise {
    _ => true
  }
  check(failures, "wrote \{file}", wrote)
  @Objc2Runtime.sleep_ms(700)
  check(
    failures,
    "watcher detected new file",
    app.detected.contains("report.pdf"),
  )
  let title = "Watching \{dir}"
  check(failures, "perform stop watch", perform(app, title))
  check(failures, "watch source cancelled", app.watch_source.val is None)
  try fm.remove_item_at_path_error(ns(dir)) catch {
    e => println("cleanup failed: \{e.message()}")
  }
  println("== notifications")
  smoke_notification(app)
  println("== workspace")
  check(failures, "Activity Monitor resolvable", activity_monitor_url() is Some(_))
  check(failures, "perform Open Activity Monitor", perform(app, "Open Activity Monitor"))
  if env_flag("OBJC2_MENUBAR_OPEN") {
    for i = 0; i < 30 && !app.opened.val; i = i + 1 {
      @Objc2Runtime.sleep_ms(100)
    }
    check(failures, "open completion ran", app.opened.val)
  }
  failures.val
}

///|
/// Second phase: the real NSApplication event loop (what interactive mode
/// runs), driven from the main dispatch queue.
fn smoke_app_run(app : App, failures : Ref[Int]) -> Unit {
  println("== NSApplication.run")
  let nsapp = expect(@AppKit.ns_app(), "NSApp")
  let before = app.ticks.val
  let refreshed = Ref(false)
  @Dispatch.DispatchQueue::async_main(fn() {
    refreshed.val = perform(app, "Refresh")
  })
  @Dispatch.DispatchQueue::after_ms_main(1500, fn() {
    nsapp.stop_and_wake()
  })
  nsapp.run()
  check(failures, "main-queue action inside -run", refreshed.val)
  check(
    failures,
    "NSTimer ticked inside -run (\{app.ticks.val - before})",
    app.ticks.val > before,
  )
  println("== quit")
  check(failures, "perform Quit", perform(app, "Quit"))
  check(failures, "quit handled", app.quit_requested.val)
  check(failures, "watcher stopped", app.watch_source.val is None)
}

///|
fn main {
  let smoke = smoke_requested()
  let (app, controller) = build(smoke)
  if !smoke {
    println("objc2 menubar: look for 'objc2' in the menu bar (Quit from its menu)")
    expect(@AppKit.ns_app(), "NSApp").run()
    return
  }
  println("objc2 menubar --smoke")
  let result : Ref[Int?] = Ref(None)
  @Objc2Runtime.run_async_with_runloop(async fn() {
    result.val = @Objc2Runtime.with_timeout_ms(10000, async fn() {
      smoke_run(app, controller)
    })
  })
  let failures = match result.val {
    None => abort("smoke timed out")
    Some(n) => Ref(n)
  }
  smoke_app_run(app, failures)
  match failures.val {
    0 => println("smoke: all checks passed")
    n => {
      println("smoke: \{n} check(s) failed")
      abort("smoke failed")
    }
  }
}