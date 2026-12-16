///|
/// - **Overlay**: builder-values
///
/// Ergonomic MoonBit cover for UIKit (`UIColor`, `UIFont`, `UIImage`,
/// `UIDevice`, `UIView`, `UILabel`, and geometry/text/image constants from
/// upstream `objc2-ui-kit`). Works seamlessly with both full `--target ios-sim`
/// bindings and `--target macos` stub shells. Does not call `UIApplicationMain`.

///|
/// True when the `UIKit` Objective-C runtime classes are loaded in the current
/// process (`true` on iOS / Simulator / visionOS / tvOS / Mac Catalyst, `false`
/// on plain macOS without `UIKit.framework`).
pub fn is_uikit_available() -> Bool {
  match UIView::static_class() {
    Some(_) => true
    None => false
  }
}

///|
/// `UIRectEdge` (`objc2-ui-kit/src/geometry.rs`).
pub const UI_RECT_EDGE_NONE : UInt64 = 0UL

///|
pub const UI_RECT_EDGE_TOP : UInt64 = 1UL

///|
pub const UI_RECT_EDGE_LEFT : UInt64 = 2UL

///|
pub const UI_RECT_EDGE_BOTTOM : UInt64 = 4UL

///|
pub const UI_RECT_EDGE_RIGHT : UInt64 = 8UL

///|
pub const UI_RECT_EDGE_ALL : UInt64 = 15UL

///|
/// `UIAxis` (`objc2-ui-kit/src/geometry.rs`).
pub const UI_AXIS_NEITHER : UInt64 = 0UL

///|
pub const UI_AXIS_HORIZONTAL : UInt64 = 1UL

///|
pub const UI_AXIS_VERTICAL : UInt64 = 2UL

///|
pub const UI_AXIS_BOTH : UInt64 = 3UL

///|
/// `NSTextAlignment` iOS ABI values (`objc2-ui-kit/src/text.rs`).
pub const NS_TEXT_ALIGNMENT_LEFT : Int64 = 0L

///|
pub const NS_TEXT_ALIGNMENT_CENTER : Int64 = 1L

///|
pub const NS_TEXT_ALIGNMENT_RIGHT : Int64 = 2L

///|
pub const NS_TEXT_ALIGNMENT_JUSTIFIED : Int64 = 3L

///|
pub const NS_TEXT_ALIGNMENT_NATURAL : Int64 = 4L

///|
/// `UIImageResizingMode` iOS ABI values (`objc2-ui-kit/src/image.rs`).
pub const UI_IMAGE_RESIZING_MODE_STRETCH : Int64 = 0L

///|
pub const UI_IMAGE_RESIZING_MODE_TILE : Int64 = 1L

///|
/// `[UIColor redColor]`.
pub fn UIColor::red() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"redColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor greenColor]`.
pub fn UIColor::green() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"greenColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor blueColor]`.
pub fn UIColor::blue() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"blueColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor whiteColor]`.
pub fn UIColor::white() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"whiteColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor blackColor]`.
pub fn UIColor::black() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"blackColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor clearColor]`.
pub fn UIColor::clear() -> UIColor? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"clearColor"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIColor colorWithRed:green:blue:alpha:]`.
pub fn UIColor::rgba(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> UIColor? {
  match
    @Objc2Runtime.msg_send_id_f64_f64_f64_f64_class(
      @Objc2Runtime.class_get(b"UIColor"),
      @Objc2Runtime.sel_register(b"colorWithRed:green:blue:alpha:"),
      red,
      green,
      blue,
      alpha,
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `-[UIColor colorWithAlphaComponent:]`.
pub fn UIColor::with_alpha(self : UIColor, alpha : Double) -> UIColor? {
  match
    @Objc2Runtime.msg_send_id_f64(
      self.as_object(),
      @Objc2Runtime.sel_register(b"colorWithAlphaComponent:"),
      alpha,
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIColor::from_object(o))
  }
}

///|
/// `[UIFont systemFontOfSize:]`.
pub fn UIFont::system(size : Double) -> UIFont? {
  // macOS ships a private `UIFont` (UIFoundation) whose class methods
  // assert without UIKit; only use it where UIKit itself is present.
  guard is_uikit_available() else { return None }
  match
    @Objc2Runtime.msg_send_id_f64_class(
      @Objc2Runtime.class_get(b"UIFont"),
      @Objc2Runtime.sel_register(b"systemFontOfSize:"),
      size,
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIFont::from_object(o))
  }
}

///|
/// `[UIFont boldSystemFontOfSize:]`.
pub fn UIFont::bold_system(size : Double) -> UIFont? {
  guard is_uikit_available() else { return None }
  match
    @Objc2Runtime.msg_send_id_f64_class(
      @Objc2Runtime.class_get(b"UIFont"),
      @Objc2Runtime.sel_register(b"boldSystemFontOfSize:"),
      size,
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIFont::from_object(o))
  }
}

///|
/// `-[UIFont pointSize]`.
pub fn UIFont::point_size_value(self : UIFont) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"pointSize"),
  )
}

///|
/// Resolve a styled `UIFont` using `UIFontDescriptor` symbolic traits,
/// supporting `"mono"` / `"monospace"`, `"serif"`, `"system"` / `"sans"`, and
/// custom font family or PostScript names with `weight` (`UIFontWeight`, e.g.
/// `0.0` regular, `0.40` bold) and `italic`. Returns `None` on macOS without
/// `UIKit.framework`.
pub fn UIFont::resolve_styled(
  size~ : Double,
  weight~ : Double = 0.0,
  family? : String,
  italic~ : Bool = false,
) -> UIFont? {
  guard is_uikit_available() else { return None }
  let pt_size = if size > 0.0 { size } else { UIFont::system_font_size() }
  let sys_base = fn() {
    if weight == 0.0 {
      UIFont::system_font_of_size(pt_size)
    } else {
      UIFont::system_font_of_size_weight(pt_size, weight)
    }
  }
  let mut is_mono = false
  let mut is_system = false
  let base = match family {
    None
    | Some("")
    | Some("system")
    | Some("sans")
    | Some("sans-serif")
    | Some("ui-sans-serif")
    | Some("-apple-system") => {
      is_system = true
      sys_base()
    }
    Some("mono") | Some("monospace") | Some("ui-monospace") => {
      is_mono = true
      UIFont::monospaced_system_font_of_size(pt_size, weight~)
    }
    Some("serif") | Some("ui-serif") => {
      let s = sys_base()
      match
        s
        .font_descriptor()
        .font_descriptor_with_design("NSCTFontUIFontDesignSerif") {
        Some(d) => UIFont::font_with_descriptor(d, size=pt_size)
        None => UIFont::font_with_name("Georgia", size=pt_size).unwrap_or(s)
      }
    }
    Some(fam) => {
      let custom_opt = match UIFont::font_with_name(fam, size=pt_size) {
        Some(f) => Some(f)
        None => {
          let names = UIFont::font_names_for_family_name(fam)
          if names.len() > 0 {
            let first : @Foundation.NSString? = names.get_as(0)
            match first {
              Some(n) => UIFont::font_with_name(n, size=pt_size)
              None => None
            }
          } else {
            None
          }
        }
      }
      match custom_opt {
        Some(f) =>
          if weight >= 0.30 {
            let desc = f.font_descriptor()
            match
              desc.font_descriptor_with_symbolic_traits(
                desc.symbolic_traits() |
                UIFontDescriptorSymbolicTraits::trait_bold(),
              ) {
              Some(bd) => UIFont::font_with_descriptor(bd, size=pt_size)
              None => f
            }
          } else {
            f
          }
        None => {
          is_system = true
          sys_base()
        }
      }
    }
  }
  if !italic {
    return Some(base)
  }
  let desc = base.font_descriptor()
  match
    desc.font_descriptor_with_symbolic_traits(
      desc.symbolic_traits() | UIFontDescriptorSymbolicTraits::trait_italic(),
    ) {
    Some(it_desc) => Some(UIFont::font_with_descriptor(it_desc, size=pt_size))
    None =>
      if is_mono {
        let fallback_name = if weight >= 0.30 {
          "Menlo-BoldItalic"
        } else {
          "Menlo-Italic"
        }
        Some(
          UIFont::font_with_name(fallback_name, size=pt_size).unwrap_or(base),
        )
      } else if is_system && weight == 0.0 {
        Some(UIFont::italic_system_font_of_size(pt_size))
      } else {
        Some(base)
      }
  }
}

///|
/// `-[UIFont fontName]` as a MoonBit `String`.
pub fn UIFont::font_name_string(self : UIFont) -> String {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"fontName"),
      @Objc2Runtime.Other,
    ) {
    None => ""
    Some(o) => @Foundation.NSString::from_object(o).to_string()
  }
}

///|
/// `[UIImage imageWithData:]`.
pub fn UIImage::from_data(data : @Foundation.NSData) -> UIImage? {
  match
    @Objc2Runtime.msg_send_id_id_class(
      @Objc2Runtime.class_get(b"UIImage"),
      @Objc2Runtime.sel_register(b"imageWithData:"),
      data.as_object(),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIImage::from_object(o))
  }
}

///|
/// Decode an in-memory PNG/JPEG `Bytes` buffer via `[UIImage imageWithData:]`.
pub fn UIImage::from_png_bytes(bytes : Bytes) -> UIImage? {
  UIImage::from_data(@Foundation.NSData::from_bytes(bytes))
}

///|
/// Decode an in-memory image `Bytes` buffer via `[UIImage imageWithData:]`.
pub fn UIImage::from_bytes(data : Bytes) -> UIImage? {
  UIImage::from_data(@Foundation.NSData::from_bytes(data))
}

///|
/// `-[UIImage size]` (`(width, height)` in points).
pub fn UIImage::pixel_size(self : UIImage) -> (Double, Double) {
  @Objc2Runtime.msg_send_d2_tuple(
    self.as_object(),
    @Objc2Runtime.sel_register(b"size"),
  )
}

///|
/// `[UIDevice currentDevice]` (`objc2-ui-kit/src/tests/device.rs`).
pub fn UIDevice::current() -> UIDevice? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIDevice"),
      @Objc2Runtime.sel_register(b"currentDevice"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(UIDevice::from_object(o))
  }
}

///|
/// `-[UIDevice systemName]` as a MoonBit `String`.
pub fn UIDevice::system_name_string(self : UIDevice) -> String {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"systemName"),
      @Objc2Runtime.Other,
    ) {
    None => ""
    Some(o) => @Foundation.NSString::from_object(o).to_string()
  }
}

///|
/// `-[UIDevice model]` as a MoonBit `String`.
pub fn UIDevice::model_string(self : UIDevice) -> String {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"model"),
      @Objc2Runtime.Other,
    ) {
    None => ""
    Some(o) => @Foundation.NSString::from_object(o).to_string()
  }
}

///|
/// Deprecated alias for `UIView::new()`.
#deprecated("Use `UIView::new()` instead.")
pub fn UIView::create() -> UIView? {
  Some(UIView::new())
}

///|
/// Allocate and initialize a `UIView` with `CGRectMake(x, y, width, height)`.
pub fn UIView::with_frame(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> UIView? {
  let raw = match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UIView"),
      @Objc2Runtime.sel_register(b"alloc"),
      @Objc2Runtime.Alloc,
    ) {
    None => return None
    Some(o) => o
  }
  match
    @Objc2Runtime.msg_send_id_d4(
      raw,
      @Objc2Runtime.sel_register(b"initWithFrame:"),
      x,
      y,
      width,
      height,
      @Objc2Runtime.Init,
    ) {
    None => None
    Some(o) => Some(UIView::from_object(o))
  }
}

///|
/// `-[UIView frame]` (`(x, y, width, height)`).
pub fn UIView::frame_rect(self : UIView) -> (Double, Double, Double, Double) {
  @Objc2Runtime.msg_send_d4_tuple(
    self.as_object(),
    @Objc2Runtime.sel_register(b"frame"),
  )
}

///|
/// `-[UIView setFrame:]`.
pub fn UIView::set_frame_rect(
  self : UIView,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  @Objc2Runtime.msg_send_void_d4(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setFrame:"),
    x,
    y,
    width,
    height,
  )
}

///|
/// `-[UIView bounds]` (`(x, y, width, height)`).
pub fn UIView::bounds_rect(self : UIView) -> (Double, Double, Double, Double) {
  @Objc2Runtime.msg_send_d4_tuple(
    self.as_object(),
    @Objc2Runtime.sel_register(b"bounds"),
  )
}

///|
/// `-[UIView addSubview:]`.
pub fn UIView::add_child(self : UIView, child : UIView) -> Unit {
  @Objc2Runtime.msg_send_void_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"addSubview:"),
    child.as_object(),
  )
}

///|
/// Count of `-[UIView subviews]`.
pub fn UIView::subview_count(self : UIView) -> Int64 {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"subviews"),
      @Objc2Runtime.Other,
    ) {
    None => 0L
    Some(arr) =>
      @Objc2Runtime.msg_send_i64(arr, @Objc2Runtime.sel_register(b"count"))
  }
}

///|
/// `-[UIView alpha]`.
pub fn UIView::alpha_value(self : UIView) -> Double {
  @Objc2Runtime.msg_send_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"alpha"),
  )
}

///|
/// `-[UIView setAlpha:]`.
pub fn UIView::set_alpha_value(self : UIView, alpha : Double) -> Unit {
  @Objc2Runtime.msg_send_void_f64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setAlpha:"),
    alpha,
  )
}

///|
/// `-[UIView isHidden]`.
pub fn UIView::is_hidden_flag(self : UIView) -> Bool {
  @Objc2Runtime.msg_send_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"isHidden"),
  )
}

///|
/// `-[UIView setHidden:]`.
pub fn UIView::set_hidden_flag(self : UIView, hidden : Bool) -> Unit {
  @Objc2Runtime.msg_send_void_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setHidden:"),
    hidden,
  )
}

///|
/// `-[UIView tag]`.
pub fn UIView::tag_value(self : UIView) -> Int64 {
  @Objc2Runtime.msg_send_i64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"tag"),
  )
}

///|
/// `-[UIView setTag:]`.
pub fn UIView::set_tag_value(self : UIView, tag : Int64) -> Unit {
  @Objc2Runtime.msg_send_void_i64(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setTag:"),
    tag,
  )
}

///|
/// `[UILabel new]`.
pub fn UILabel::create() -> UILabel? {
  match
    @Objc2Runtime.msg_send_id(
      @Objc2Runtime.class_get(b"UILabel"),
      @Objc2Runtime.sel_register(b"new"),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(UILabel::from_object(o))
  }
}

///|
/// Construct a `UILabel` initialized with a MoonBit `String`.
pub fn UILabel::with_text(text : String) -> UILabel? {
  match UILabel::create() {
    None => None
    Some(lbl) => {
      lbl.set_text_string(text)
      Some(lbl)
    }
  }
}

///|
/// `-[UILabel text]` as a MoonBit `String?`.
pub fn UILabel::text_string(self : UILabel) -> String? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"text"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(@Foundation.NSString::from_object(o).to_string())
  }
}

///|
/// `-[UILabel setText:]` from a MoonBit `String`.
pub fn UILabel::set_text_string(self : UILabel, text : String) -> Unit {
  let ns = @Foundation.NSString::of(text)
  @Objc2Runtime.msg_send_void_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setText:"),
    ns.as_object(),
  )
}

///|
/// Register a closure handler for `events` on this control using `UIAction`,
/// returning a `Subscription` whose `cancel()` removes the action.
pub fn UIControl::on_event(
  self : UIControl,
  events : @Objc2Runtime.Bitflags[UIControlEvents],
  handler : (UIControl) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let active : Ref[Bool] = { val: true, }
  let action = UIAction::action_with_handler(fn(_action) {
    if active.val {
      match weak_self.get() {
        Some(ctrl) => handler(ctrl)
        None => ()
      }
    }
  })
  let action_id = action.identifier()
  self.add_action(action, for_control_events=events)
  @Objc2Runtime.Subscription::new(fn() {
    active.val = false
    match weak_self.get() {
      Some(ctrl) =>
        ctrl.remove_action_for_identifier(action_id, for_control_events=events)
      None => ()
    }
  })
}

///|
/// Convert MoonBit `args` to a NUL-terminated C `argv` array and call
/// `UIApplicationMain(argc, argv, principalClassName, delegateClassName)`.
/// Never returns during normal GUI runs.
pub fn run_application_main(
  args~ : Array[String] = ["app"],
  principal_class~ : String? = None,
  delegate_class~ : String? = None,
) -> Int32 raise @Objc2Runtime.CocoaError {
  let principal = principal_class.map(fn(s) { @Foundation.NSString::of(s) })
  let delegate = delegate_class.map(fn(s) { @Foundation.NSString::of(s) })
  @Objc2Runtime.with_c_argv(args, (argc, argv) => {
    ui_application_main(argc, argv, principal, delegate)
  })
}

///|
/// Short ergonomic entry point forwarding to `run_application_main`.
pub fn run_app(
  args~ : Array[String] = ["app"],
  principal_class~ : String? = None,
  delegate_class~ : String? = None,
) -> Int32 raise @Objc2Runtime.CocoaError {
  run_application_main(args~, principal_class~, delegate_class~)
}

///|
/// Zero-config iOS `UIScene` application runner (iOS 13–26+ compliant).
///
/// Automatically registers internal `UIApplicationDelegate` and
/// `UIWindowSceneDelegate` classes and supplies a dynamic `UISceneConfiguration`
/// via `application:configurationForConnectingSceneSession:options:`, so apps do
/// not need a hardcoded `UISceneDelegateClassName` in `Info.plist`.
///
/// When the scene connects, a `UIWindow` attached to the connecting
/// `UIWindowScene` (with a default root `UIViewController` and semantic
/// `systemBackgroundColor`) is passed to `on_connect`, followed by
/// `makeKeyAndVisible()`.
pub fn run_scene_app(
  args~ : ArrayView[String] = ["app"],
  on_connect~ : (UIWindow) -> Unit,
  on_resize? : (UIWindow) -> Unit,
  on_active? : () -> Unit,
  on_resign_active? : () -> Unit,
  on_background? : () -> Unit,
  on_foreground? : () -> Unit,
  on_disconnect? : () -> Unit,
) -> Int32 raise @Objc2Runtime.CocoaError {
  let win_slot : Ref[UIWindow?] = { val: None, }
  let scene_cls_name = "MbtUIKitSceneDelegate"
  let app_cls_name = "MbtUIKitAppDelegate"

  let scene_del_cls = @Objc2Runtime.ClassDecl::new(scene_cls_name)
    .conform("UISceneDelegate")
    .conform("UIWindowSceneDelegate")
    |> UISceneDelegate::on_will_connect_to_session(fn(
      _me,
      scene,
      _session,
      _options,
    ) {
      guard UIWindowScene::cast(scene) is Some(ws) else { return }
      let win = UIWindow::new_with_window_scene(ws)
      let bounds = win.as_uiview().bounds()
      let vc = UIViewController::new()
      let root_v = UIView::new_with_frame(bounds)
      root_v.set_background_color(Some(UIColor::system_background_color()))
      vc.set_view(Some(root_v))
      win.set_root_view_controller(Some(vc))
      win
      .as_uiview()
      .set_background_color(Some(UIColor::system_background_color()))
      win_slot.val = Some(win)
      on_connect(win)
      win.make_key_and_visible()
    })
    |> UIWindowSceneDelegate::on_window(fn(_me) { win_slot.val })
    |> UIWindowSceneDelegate::on_set_window(fn(_me, w) { win_slot.val = w })
    |> UIWindowSceneDelegate::on_did_update_coordinate_space(fn(
      _me,
      _ws,
      _prev_coord,
      _prev_orient,
      _prev_traits,
    ) {
      match win_slot.val {
        Some(win) => {
          let b = win.as_uiview().bounds()
          if b.size.width > 0.0 && b.size.height > 0.0 {
            win.as_uiview().set_frame(b)
          }
          if on_resize is Some(cb) {
            cb(win)
          }
        }
        None => ()
      }
    })
    |> UISceneDelegate::on_scene_did_become_active(fn(_me, _scene) {
      if on_active is Some(cb) {
        cb()
      }
    })
    |> UISceneDelegate::on_scene_will_resign_active(fn(_me, _scene) {
      if on_resign_active is Some(cb) {
        cb()
      }
    })
    |> UISceneDelegate::on_scene_did_enter_background(fn(_me, _scene) {
      if on_background is Some(cb) {
        cb()
      }
    })
    |> UISceneDelegate::on_scene_will_enter_foreground(fn(_me, _scene) {
      if on_foreground is Some(cb) {
        cb()
      }
    })
    |> UISceneDelegate::on_scene_did_disconnect(fn(_me, _scene) {
      if on_disconnect is Some(cb) {
        cb()
      }
      win_slot.val = None
    })
    |> @Objc2Runtime.ClassDecl::register_default()

  let app_del_cls = @Objc2Runtime.ClassDecl::new(app_cls_name).conform(
      "UIApplicationDelegate",
    )
    |> UIApplicationDelegate::on_did_finish_launching_with_options(fn(
      _me,
      _app,
      _opts,
    ) {
      true
    })
    |> UIApplicationDelegate::on_configuration_for_connecting_scene_session(fn(
      _me,
      _app,
      session,
      _opts,
    ) {
      let cfg = UISceneConfiguration::configuration_with_name(
        None,
        session_role=session.role(),
      )
      if scene_del_cls is Some(cls) {
        cfg.set_delegate_class(cls)
      }
      Some(cfg)
    })
    |> @Objc2Runtime.ClassDecl::register_default()
  ignore(app_del_cls)

  run_application_main(args=args.to_owned(), delegate_class=Some(app_cls_name))
}

///|
/// `-[UIView setAccessibilityLabel:]` from a MoonBit `String?`.
pub fn UIView::set_accessibility_label(self : UIView, label : String?) -> Unit {
  let obj = label.map(fn(s) { @Foundation.NSString::of(s).as_object() })
  @Objc2Runtime.msg_send_void_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setAccessibilityLabel:"),
    @Objc2Runtime.object_or_none(obj),
  )
}

///|
/// `-[UIView accessibilityLabel]` as a MoonBit `String?`.
pub fn UIView::accessibility_label_string(self : UIView) -> String? {
  match
    @Objc2Runtime.msg_send_id_object(
      self.as_object(),
      @Objc2Runtime.sel_register(b"accessibilityLabel"),
      @Objc2Runtime.Other,
    ) {
    None => None
    Some(o) => Some(@Foundation.NSString::from_object(o).to_string())
  }
}

///|
/// `-[UITextField setSecureTextEntry:]`.
pub fn UITextField::set_secure_text_entry(
  self : UITextField,
  secure : Bool,
) -> Unit {
  @Objc2Runtime.msg_send_void_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setSecureTextEntry:"),
    secure,
  )
}

///|
/// `-[UITextField isSecureTextEntry]`.
pub fn UITextField::is_secure_text_entry(self : UITextField) -> Bool {
  @Objc2Runtime.msg_send_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"isSecureTextEntry"),
  )
}

///|
/// `-[UITextView setSecureTextEntry:]`.
pub fn UITextView::set_secure_text_entry(
  self : UITextView,
  secure : Bool,
) -> Unit {
  @Objc2Runtime.msg_send_void_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"setSecureTextEntry:"),
    secure,
  )
}

///|
/// `-[UITextView isSecureTextEntry]`.
pub fn UITextView::is_secure_text_entry(self : UITextView) -> Bool {
  @Objc2Runtime.msg_send_bool(
    self.as_object(),
    @Objc2Runtime.sel_register(b"isSecureTextEntry"),
  )
}

///|
/// Read plain text from `self` (`-[UIPasteboard string]`).
/// Returns `None` when UIKit/UIPasteboard is unavailable or no string is set.
pub fn UIPasteboard::text(self : UIPasteboard) -> String? {
  guard UIPasteboard::static_class() is Some(_) else { return None }
  self.string()
}

///|
/// Write plain `text` onto `self` (`-[UIPasteboard setString:]`).
pub fn UIPasteboard::set_text(self : UIPasteboard, text : String) -> Unit {
  guard UIPasteboard::static_class() is Some(_) else { return () }
  self.set_string(Some(@Foundation.NSString::of(text)))
}

///|
/// `true` when `self` currently contains strings (`-[UIPasteboard hasStrings]`).
pub fn UIPasteboard::has_text(self : UIPasteboard) -> Bool {
  guard UIPasteboard::static_class() is Some(_) else { return false }
  self.has_strings()
}

///|
/// Read plain text from `UIPasteboard.generalPasteboard`.
pub fn clipboard_text() -> String? {
  guard UIPasteboard::static_class() is Some(_) else { return None }
  UIPasteboard::general_pasteboard().text()
}

///|
/// Write plain `text` to `UIPasteboard.generalPasteboard`.
pub fn set_clipboard_text(text : String) -> Unit {
  guard UIPasteboard::static_class() is Some(_) else { return () }
  UIPasteboard::general_pasteboard().set_text(text)
}

///|
/// `true` when `UIPasteboard.generalPasteboard` currently contains strings.
pub fn has_clipboard_text() -> Bool {
  guard UIPasteboard::static_class() is Some(_) else { return false }
  UIPasteboard::general_pasteboard().has_text()
}

///|
/// Register a typed `touchUpInside` (`1UL << 6`) click handler on `self`.
/// On macOS without UIKit, returns an inactive `Subscription::empty()`.
pub fn UIButton::on_click(
  self : UIButton,
  handler : (UIButton) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  self
  .as_uicontrol()
  .on_event(UIControlEvents::touch_up_inside(), fn(ctrl) {
    handler(UIButton::from_object(ctrl.as_object()))
  })
}

///|
/// Register a typed `editingChanged` (`1UL << 17`) handler on `self`, delivering
/// `(field, current_text)`. On macOS without UIKit, returns `Subscription::empty()`.
pub fn UITextField::on_text_changed(
  self : UITextField,
  handler : (UITextField, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  self
  .as_uicontrol()
  .on_event(UIControlEvents::editing_changed(), fn(ctrl) {
    let tf = UITextField::from_object(ctrl.as_object())
    handler(tf, tf.text().unwrap_or(""))
  })
}

///|
/// Register a submit handler (`UIControlEventEditingDidEndOnExit`) on `self`,
/// passing the field's current text. On macOS without UIKit, returns an
/// inactive `Subscription::empty()`.
pub fn UITextField::on_submit(
  self : UITextField,
  handler : (String) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  self
  .as_uicontrol()
  .on_event(UIControlEvents::editing_did_end_on_exit(), fn(ctrl) {
    let tf = UITextField::from_object(ctrl.as_object())
    handler(tf.text().unwrap_or(""))
  })
}

///|
/// Subscribe to `UITextViewTextDidChangeNotification` for `self`, delivering the
/// current text string until `Subscription::cancel()` is called.
/// On macOS without UIKit, returns an inactive `Subscription::empty()`.
pub fn UITextView::on_text_changed(
  self : UITextView,
  handler : (String) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ui_text_view_text_did_change_notification().unwrap_or(
    "UITextViewTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => {
          let tv = UITextView::from_object(obj.as_object())
          handler(tv.text().unwrap_or(""))
        }
        None =>
          match weak_self.get() {
            Some(tv) => handler(tv.text().unwrap_or(""))
            None => ()
          }
      }
    },
  )
}

///|
/// Read the current selection range `(start, length)` in UTF-16 code units via
/// `UITextInput` (`selectedTextRange` / `beginningOfDocument` / `offsetFromPosition:toPosition:`).
/// Returns `None` when UIKit is unavailable, there is no active selection, or
/// the document positions cannot be resolved.
pub fn UITextField::selection_range(self : UITextField) -> (Int32, Int32)? {
  guard is_uikit_available() else { return None }
  let ti = self.as_uitextinput()
  let range = match ti.selected_text_range() {
    Some(r) => r
    None => return None
  }
  let doc_start = match
    @Objc2Runtime.msg_send_id_object(
      ti.as_object(),
      @Objc2Runtime.sel_register(b"beginningOfDocument"),
      @Objc2Runtime.Other,
    ) {
    Some(o) => UITextPosition::from_object(o)
    None => return None
  }
  let start = ti
    .offset_from_position(doc_start, to_position=range.start())
    .to_int()
  let len = ti
    .offset_from_position(range.start(), to_position=range.end())
    .to_int()
  Some((start, len))
}

///|
/// Set the selection range `(start, len)` in UTF-16 code units via `UITextInput`
/// (`beginningOfDocument` / `positionFromPosition:offset:` / `textRangeFromPosition:toPosition:`).
/// No-op when UIKit is unavailable or the positions are out of bounds.
pub fn UITextField::set_selection_range(
  self : UITextField,
  start : Int32,
  len : Int32,
) -> Unit {
  guard is_uikit_available() else { return () }
  let ti = self.as_uitextinput()
  let doc_start = match
    @Objc2Runtime.msg_send_id_object(
      ti.as_object(),
      @Objc2Runtime.sel_register(b"beginningOfDocument"),
      @Objc2Runtime.Other,
    ) {
    Some(o) => UITextPosition::from_object(o)
    None => return ()
  }
  let clamped_start = if start < 0 { 0 } else { start }
  let clamped_len = if len < 0 { 0 } else { len }
  let start_pos = match
    ti.position_from_position(doc_start, offset=clamped_start.to_int64()) {
    Some(p) => p
    None => return ()
  }
  let end_pos = match
    ti.position_from_position(start_pos, offset=clamped_len.to_int64()) {
    Some(p) => p
    None => return ()
  }
  match ti.text_range_from_position(start_pos, to_position=end_pos) {
    Some(range) => ti.set_selected_text_range(Some(range))
    None => ()
  }
}

///|
/// Read the current selection range `(start, length)` in UTF-16 code units from
/// `self` (`-[UITextView selectedRange]`). Returns `None` when UIKit is
/// unavailable or no valid selection is present (`NSNotFound`).
pub fn UITextView::selection_range(self : UITextView) -> (Int32, Int32)? {
  guard is_uikit_available() else { return None }
  let r = self.selected_range()
  // NSNotFound on 64-bit Darwin is NSIntegerMax (0x7fffffffffffffff).
  if r.location >= 0x7fffffffffffffffUL {
    None
  } else {
    Some((r.location.to_int(), r.length.to_int()))
  }
}

///|
/// Set the selection range `(start, len)` in UTF-16 code units on `self`
/// (`-[UITextView setSelectedRange:]`), clamping out-of-bounds indices to
/// `[0, text.length()]`. No-op when UIKit is unavailable.
pub fn UITextView::set_selection_range(
  self : UITextView,
  start : Int32,
  len : Int32,
) -> Unit {
  guard is_uikit_available() else { return () }
  let text_len = self.text().unwrap_or("").length()
  let clamped_start = if start < 0 {
    0
  } else if start > text_len {
    text_len
  } else {
    start
  }
  let remain = text_len - clamped_start
  let clamped_len = if len < 0 {
    0
  } else if len > remain {
    remain
  } else {
    len
  }
  self.set_selected_range(
    @Foundation.NSRange::new(clamped_start.to_uint64(), clamped_len.to_uint64()),
  )
}

///|
fn ui_text_input_marked_range(ti : UITextInput) -> (Int32, Int32)? {
  match ti.marked_text_range() {
    Some(range) => {
      let doc_start = ti.beginning_of_document()
      let start = ti
        .offset_from_position(doc_start, to_position=range.start())
        .to_int()
      let len = ti
        .offset_from_position(range.start(), to_position=range.end())
        .to_int()
      if len > 0 {
        Some((start, len))
      } else {
        None
      }
    }
    None => None
  }
}

///|
fn ui_text_input_marked_text(ti : UITextInput) -> String? {
  match ti.marked_text_range() {
    Some(range) => ti.text_in_range(range)
    None => None
  }
}

///|
/// Return `true` when `self` currently has uncommitted IME marked/preedit text
/// (`-[UITextInput markedTextRange] != nil`). Returns `false` on macOS without UIKit.
pub fn UITextField::has_marked_text(self : UITextField) -> Bool {
  guard is_uikit_available() else { return false }
  self.as_uitextinput().marked_text_range() is Some(_)
}

///|
/// Return the active IME marked/preedit range `(start, length)` in UTF-16 code
/// units on `self`, or `None` when not composing or when UIKit is unavailable.
pub fn UITextField::marked_range(self : UITextField) -> (Int32, Int32)? {
  guard is_uikit_available() else { return None }
  ui_text_input_marked_range(self.as_uitextinput())
}

///|
/// Return the active IME marked/preedit substring on `self`, or `None` when
/// not composing or when UIKit is unavailable.
pub fn UITextField::marked_text(self : UITextField) -> String? {
  guard is_uikit_available() else { return None }
  ui_text_input_marked_text(self.as_uitextinput())
}

///|
/// Update `self.text` to `text` only when no IME composition is active
/// (`!self.has_marked_text()`) and the current value differs. Returns `true`
/// when `self` was updated, `false` when skipped or UIKit is unavailable.
pub fn UITextField::set_text_unless_composing(
  self : UITextField,
  text : String,
) -> Bool {
  guard is_uikit_available() else { return false }
  if self.has_marked_text() || self.text().unwrap_or("") == text {
    return false
  }
  self.set_text(Some(@Foundation.NSString::of(text)))
  true
}

///|
/// Register an `editingChanged` handler on `self` that suppresses intermediate
/// IME composition events (`field.has_marked_text() == true`), invoking
/// `handler(field, text)` only on committed text changes.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn UITextField::on_committed_text_changed(
  self : UITextField,
  handler : (UITextField, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  self.on_text_changed(fn(tf, txt) {
    if !tf.has_marked_text() {
      handler(tf, txt)
    }
  })
}

///|
/// Return `true` when `self` currently has uncommitted IME marked/preedit text
/// (`-[UITextInput markedTextRange] != nil`). Returns `false` on macOS without UIKit.
pub fn UITextView::has_marked_text(self : UITextView) -> Bool {
  guard is_uikit_available() else { return false }
  self.as_uitextinput().marked_text_range() is Some(_)
}

///|
/// Return the active IME marked/preedit range `(start, length)` in UTF-16 code
/// units on `self`, or `None` when not composing or when UIKit is unavailable.
pub fn UITextView::marked_range(self : UITextView) -> (Int32, Int32)? {
  guard is_uikit_available() else { return None }
  ui_text_input_marked_range(self.as_uitextinput())
}

///|
/// Return the active IME marked/preedit substring on `self`, or `None` when
/// not composing or when UIKit is unavailable.
pub fn UITextView::marked_text(self : UITextView) -> String? {
  guard is_uikit_available() else { return None }
  ui_text_input_marked_text(self.as_uitextinput())
}

///|
/// Update `self.text` to `text` only when no IME composition is active
/// (`!self.has_marked_text()`) and the current value differs. Returns `true`
/// when `self` was updated, `false` when skipped or UIKit is unavailable.
pub fn UITextView::set_text_unless_composing(
  self : UITextView,
  text : String,
) -> Bool {
  guard is_uikit_available() else { return false }
  if self.has_marked_text() || self.text().unwrap_or("") == text {
    return false
  }
  self.set_text(text)
  true
}

///|
/// Subscribe to `UITextViewTextDidChangeNotification` for `self`, suppressing
/// intermediate IME composition callbacks (`view.has_marked_text() == true`)
/// and invoking `handler(view, text)` only on committed text changes.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn UITextView::on_committed_text_changed(
  self : UITextView,
  handler : (UITextView, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ui_text_view_text_did_change_notification().unwrap_or(
    "UITextViewTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      let tv_opt = match note.object() {
        Some(obj) => Some(UITextView::from_object(obj.as_object()))
        None => weak_self.get()
      }
      match tv_opt {
        Some(tv) =>
          if !tv.has_marked_text() {
            handler(tv, tv.text().unwrap_or(""))
          }
        None => ()
      }
    },
  )
}

///|
/// Dismiss the active software keyboard inside `self`'s view hierarchy
/// (`-[UIView endEditing:force]`). Returns `false` on macOS without UIKit.
pub fn UIView::dismiss_keyboard(self : UIView, force~ : Bool = true) -> Bool {
  guard is_uikit_available() else { return false }
  self.end_editing(force)
}

///|
/// `true` when the system "Reduce Motion" accessibility setting is enabled
/// (`UIAccessibilityIsReduceMotionEnabled()`). Returns `false` on macOS without UIKit.
pub fn is_reduce_motion_enabled() -> Bool {
  guard is_uikit_available() else { return false }
  ui_accessibility_is_reduce_motion_enabled()
}

///|
/// Schedule a `CADisplayLink` on `NSRunLoop.mainRunLoop` in
/// `NSRunLoopCommonModes`, invoking `handler(timestamp_ms)` on each frame until
/// `Subscription::cancel()` calls `invalidate()` or `self` is deallocated.
///
/// Pass `preferred_frame_rate_range` (e.g.
/// `@QuartzCore.CAFrameRateRange::new(60.0, 120.0, 120.0)`) to opt into
/// ProMotion high-refresh-rate pacing. Automatically attaches an `on_dealloc`
/// hook on `self` so dropping the `Subscription` without calling `cancel()`
/// does not leave a leaked `CADisplayLink` spinning on the main RunLoop.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn UIView::on_display_frame(
  self : UIView,
  handler : (Double) -> Unit,
  preferred_frame_rate_range? : @QuartzCore.CAFrameRateRange,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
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
      let link = @QuartzCore.CADisplayLink::display_link_with_target(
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
/// Payload decoded from `UIKeyboardWillChangeFrameNotification` and
/// `UIKeyboardWillHideNotification`.
#derive(Eq, Debug)
pub(all) struct KeyboardFrameEvent {
  /// Starting keyboard frame in screen coordinates (`UIKeyboardFrameBeginUserInfoKey`).
  begin_frame : @CoreFoundation.CGRect
  /// Target keyboard frame in screen coordinates (`UIKeyboardFrameEndUserInfoKey`).
  end_frame : @CoreFoundation.CGRect
  /// Animation duration in seconds (`UIKeyboardAnimationDurationUserInfoKey`).
  duration : Double
  /// UIKit animation curve raw value (`UIKeyboardAnimationCurveUserInfoKey`).
  animation_curve : Int64
  /// Whether the keyboard belongs to the current app (`UIKeyboardIsLocalUserInfoKey`,
  /// `true` when omitted; `false` for another Split View / Slide Over app on iPad).
  is_local : Bool
  /// Effective keyboard overlap height in points (`0.0` when dismissed, hidden,
  /// off-screen, or non-local).
  height : Double
}

///|
/// Return `true` when the keyboard is actively overlapping (`self.height > 0.0`).
pub fn KeyboardFrameEvent::is_visible(self : KeyboardFrameEvent) -> Bool {
  self.height > 0.0
}

///|
pub extend KeyboardFrameEvent with Eq::{equal, not_equal}

///|
pub extend KeyboardFrameEvent with @debug.Debug::{to_repr}

///|
pub impl Show for KeyboardFrameEvent with fn output(self, logger) {
  logger.write_string(
    "KeyboardFrameEvent(height=\{self.height}, duration=\{self.duration}, curve=\{self.animation_curve}, local=\{self.is_local})",
  )
}

///|
pub extend KeyboardFrameEvent with Show::{output, to_string}

///|
fn decode_keyboard_frame_event(
  note : @Foundation.NSNotification,
  view_opt : UIView?,
  is_hide~ : Bool = false,
) -> KeyboardFrameEvent {
  let mut begin_frame = @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0)
  let mut end_frame = @CoreFoundation.CGRect::new(0.0, 0.0, 0.0, 0.0)
  let mut duration = 0.0
  let mut animation_curve = 0L
  let mut is_local = true
  match note.user_info() {
    Some(info) => {
      let begin_key = ui_keyboard_frame_begin_user_info_key().unwrap_or(
        "UIKeyboardFrameBeginUserInfoKey",
      )
      match
        info.object_for_key(@Foundation.NSString::of(begin_key).as_nsobject()) {
        Some(obj) =>
          match @Foundation.NSValue::cast(obj) {
            Some(v) => begin_frame = ns_value_cg_rect_value(v)
            None => ()
          }
        None => ()
      }
      let end_key = ui_keyboard_frame_end_user_info_key().unwrap_or(
        "UIKeyboardFrameEndUserInfoKey",
      )
      match
        info.object_for_key(@Foundation.NSString::of(end_key).as_nsobject()) {
        Some(obj) =>
          match @Foundation.NSValue::cast(obj) {
            Some(v) => end_frame = ns_value_cg_rect_value(v)
            None => ()
          }
        None => ()
      }
      let dur_key = ui_keyboard_animation_duration_user_info_key().unwrap_or(
        "UIKeyboardAnimationDurationUserInfoKey",
      )
      match
        info.object_for_key(@Foundation.NSString::of(dur_key).as_nsobject()) {
        Some(obj) =>
          match @Foundation.NSNumber::cast(obj) {
            Some(n) => duration = n.double_value()
            None => ()
          }
        None => ()
      }
      let curve_key = ui_keyboard_animation_curve_user_info_key().unwrap_or(
        "UIKeyboardAnimationCurveUserInfoKey",
      )
      match
        info.object_for_key(@Foundation.NSString::of(curve_key).as_nsobject()) {
        Some(obj) =>
          match @Foundation.NSNumber::cast(obj) {
            Some(n) => animation_curve = n.integer_value()
            None => ()
          }
        None => ()
      }
      let local_key = ui_keyboard_is_local_user_info_key().unwrap_or(
        "UIKeyboardIsLocalUserInfoKey",
      )
      match
        info.object_for_key(@Foundation.NSString::of(local_key).as_nsobject()) {
        Some(obj) =>
          match @Foundation.NSNumber::cast(obj) {
            Some(n) => is_local = n.bool_value()
            None => ()
          }
        None => ()
      }
    }
    None => ()
  }
  let height = if is_hide || !is_local || end_frame.size.height <= 0.0 {
    0.0
  } else {
    let raw_height = end_frame.size.height
    let screen_overlap = fn() -> Double {
      let sb = UIScreen::main_screen().bounds()
      if sb.size.height > 0.0 {
        let bottom = sb.origin.y + sb.size.height
        let overlap = bottom - end_frame.origin.y
        if overlap <= 0.0 {
          0.0
        } else if overlap > raw_height {
          raw_height
        } else {
          overlap
        }
      } else {
        raw_height
      }
    }
    match view_opt {
      Some(view) =>
        match view.window() {
          Some(win) => {
            let win_rect = win.convert_rect_from_window(end_frame)
            let local_rect = view.convert_rect_from_view(win_rect)
            let bounds = view.bounds()
            let bottom = bounds.origin.y + bounds.size.height
            let overlap = bottom - local_rect.origin.y
            if overlap <= 0.0 || local_rect.size.height <= 0.0 {
              0.0
            } else if overlap > bounds.size.height {
              bounds.size.height
            } else {
              overlap
            }
          }
          None => screen_overlap()
        }
      None => screen_overlap()
    }
  }
  { begin_frame, end_frame, duration, animation_curve, is_local, height, }
}

///|
/// Observe `UIKeyboardWillChangeFrameNotification` and
/// `UIKeyboardWillHideNotification` globally on
/// `NSNotificationCenter.defaultCenter`, intersecting `end_frame` against
/// screen bounds and deduplicating consecutive identical emissions so both
/// docked iPhone dismiss and floating/undocked iPad dismiss report `height = 0.0`.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn on_keyboard_frame_change(
  handler : (KeyboardFrameEvent) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let change_name = ui_keyboard_will_change_frame_notification().unwrap_or(
    "UIKeyboardWillChangeFrameNotification",
  )
  let hide_name = ui_keyboard_will_hide_notification().unwrap_or(
    "UIKeyboardWillHideNotification",
  )
  let last_sig : Ref[(Double, @CoreFoundation.CGRect, Bool)?] = { val: None, }
  let emit = fn(ev : KeyboardFrameEvent) {
    let sig = (ev.height, ev.end_frame, ev.is_local)
    if last_sig.val == Some(sig) {
      return
    }
    last_sig.val = Some(sig)
    handler(ev)
  }
  let center = @Foundation.NSNotificationCenter::default_center()
  let s1 = center.on_notification(change_name, fn(note) {
    emit(decode_keyboard_frame_event(note, None, is_hide=false))
  })
  let s2 = center.on_notification(hide_name, fn(note) {
    emit(decode_keyboard_frame_event(note, None, is_hide=true))
  })
  @Objc2Runtime.Subscription::combine([s1, s2])
}

///|
/// Observe `UIKeyboardWillChangeFrameNotification` and
/// `UIKeyboardWillHideNotification` for `self`, computing the keyboard overlap
/// `height` in `self`'s coordinate space (converting through `self.window()`
/// when attached, and deduplicating consecutive identical emissions).
/// Automatically unsubscribes when `self` is deallocated via `on_dealloc`.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn UIView::on_keyboard_frame_change(
  self : UIView,
  handler : (KeyboardFrameEvent) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let change_name = ui_keyboard_will_change_frame_notification().unwrap_or(
    "UIKeyboardWillChangeFrameNotification",
  )
  let hide_name = ui_keyboard_will_hide_notification().unwrap_or(
    "UIKeyboardWillHideNotification",
  )
  let view_ref = @Objc2Runtime.WeakRef::new(self)
  let last_sig : Ref[(Double, @CoreFoundation.CGRect, Bool)?] = { val: None, }
  let emit = fn(note : @Foundation.NSNotification, is_hide : Bool) {
    match view_ref.get() {
      Some(v) => {
        let ev = decode_keyboard_frame_event(note, Some(v), is_hide~)
        let sig = (ev.height, ev.end_frame, ev.is_local)
        if last_sig.val == Some(sig) {
          return
        }
        last_sig.val = Some(sig)
        handler(ev)
      }
      None => ()
    }
  }
  let center = @Foundation.NSNotificationCenter::default_center()
  let s1 = center.on_notification(change_name, fn(note) { emit(note, false) })
  let s2 = center.on_notification(hide_name, fn(note) { emit(note, true) })
  let notif_sub = @Objc2Runtime.Subscription::combine([s1, s2])
  let notif_slot : Ref[@Objc2Runtime.Subscription?] = { val: Some(notif_sub), }
  let dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
  let teardown = fn() {
    match notif_slot.val {
      Some(s) => {
        notif_slot.val = None
        s.cancel()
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
  }
  dealloc_slot.val = Some(
    @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
  )
  @Objc2Runtime.Subscription::with_active(teardown, fn() {
    !(notif_slot.val is None)
  })
}

///|
let uikit_gesture_assoc_seq : Ref[Int64] = { val: 0x4F42325549475200L, }

///|
fn next_uikit_gesture_assoc_key() -> @Objc2Runtime.Ptr {
  uikit_gesture_assoc_seq.val += 1L
  @Objc2Runtime.Ptr::from_addr(uikit_gesture_assoc_seq.val)
}

///|
fn uikit_scroll_delegate_assoc_key() -> @Objc2Runtime.Ptr {
  @Objc2Runtime.Ptr::from_addr(0x4F42325549535601L)
}

///|
/// `-[UIGestureRecognizer state]` (restores the getter skipped due to the
/// duplicate readwrite redeclaration in `UIGestureRecognizerSubclass.h`).
/// Returns `UIGestureRecognizerState::possible()` on macOS without UIKit.
pub fn UIGestureRecognizer::state(
  self : UIGestureRecognizer,
) -> UIGestureRecognizerState {
  guard is_uikit_available() else {
    return UIGestureRecognizerState::possible()
  }
  UIGestureRecognizerState::from_raw(
    @Objc2Runtime.msg_send_i64(
      self.as_object(),
      @Objc2Runtime.sel_register(b"state"),
    ),
  )
}

///|
/// Load an SF Symbol via `[UIImage systemImageNamed:]`, optionally applying
/// a point-size `UIImageSymbolConfiguration` and `alwaysTemplate` rendering.
/// Returns `None` on macOS without UIKit or if the symbol does not exist.
pub fn[S : @Foundation.ToNSString] UIImage::system_symbol(
  name : S,
  point_size~ : Double = 0.0,
  always_template~ : Bool = false,
) -> UIImage? {
  guard is_uikit_available() else { return None }
  match UIImage::system_image_named(name) {
    None => None
    Some(base) => {
      let sized = if point_size > 0.0 {
        let cfg = UIImageSymbolConfiguration::configuration_with_point_size(
          point_size,
        )
        base.image_by_applying_symbol_configuration(cfg).unwrap_or(base)
      } else {
        base
      }
      if always_template {
        Some(
          sized.image_with_rendering_mode(
            UIImageRenderingMode::always_template(),
          ),
        )
      } else {
        Some(sized)
      }
    }
  }
}

///|
/// Register a closure action on `self` using a single shared Objective-C
/// target class (zero per-recognizer `objc_registerClassPair` growth) and
/// unique associated-object retention so multiple handlers can coexist.
/// `Subscription::cancel()` removes the target/action and clears the closure.
pub fn UIGestureRecognizer::on_action(
  self : UIGestureRecognizer,
  handler : (UIGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target_opt = @Objc2Runtime.ClassDecl::anonymous()
    .action("onGesture:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(UIGestureRecognizer::from_object(obj))
        None =>
          match weak_self.get() {
            Some(gr) => handler(gr)
            None => ()
          }
      }
    })
    .instance()
  match target_opt {
    None => @Objc2Runtime.Subscription::empty()
    Some(target_obj) => {
      let sel = @Objc2Runtime.sel_register(b"onGesture:")
      let key = next_uikit_gesture_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.add_target(@Foundation.NSObject::from_object(target_obj), action=sel)
      let weak_target = @Objc2Runtime.WeakRef::new(target_obj)
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(gr) => {
            match weak_target.get() {
              Some(t) =>
                gr.remove_target(
                  target=@Foundation.NSObject::from_object(t),
                  action=sel,
                )
              None => ()
            }
            @Objc2Runtime.set_associated_object(
              gr,
              key,
              None,
              @Objc2Runtime.RetainNonatomic,
            )
          }
          None => ()
        }
      })
    }
  }
}

///|
/// Register a typed tap handler on `self`.
pub fn UITapGestureRecognizer::on_tap(
  self : UITapGestureRecognizer,
  handler : (UITapGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_uigesturerecognizer()
  .on_action(fn(gr) {
    handler(UITapGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Register a typed pan handler on `self`.
pub fn UIPanGestureRecognizer::on_pan(
  self : UIPanGestureRecognizer,
  handler : (UIPanGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_uigesturerecognizer()
  .on_action(fn(gr) {
    handler(UIPanGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Register a typed long-press handler on `self`.
pub fn UILongPressGestureRecognizer::on_long_press(
  self : UILongPressGestureRecognizer,
  handler : (UILongPressGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_uigesturerecognizer()
  .on_action(fn(gr) {
    handler(UILongPressGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Register a typed pinch handler on `self`.
pub fn UIPinchGestureRecognizer::on_pinch(
  self : UIPinchGestureRecognizer,
  handler : (UIPinchGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_uigesturerecognizer()
  .on_action(fn(gr) {
    handler(UIPinchGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Subscribe to `scrollViewDidScroll:` on `self` via a single shared
/// `UIScrollViewDelegate` class (zero per-scroll-view class registration).
///
/// The delegate is retained on `self` via an associated object and cleaned up
/// automatically when `self` or the delegate deallocates, when a newer
/// `on_did_scroll` replaces it, or when `Subscription::cancel()` is called.
/// Calling `cancel()` on a superseded subscription never clears a newer
/// delegate, and releasing `self` deterministically clears the closure slot
/// with zero retain cycles.
pub fn UIScrollView::on_did_scroll(
  self : UIScrollView,
  handler : (UIScrollView) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let handler_slot : Ref[((UIScrollView) -> Unit)?] = { val: Some(handler), }
  let del_opt = @Objc2Runtime.ClassDecl::anonymous()
    |> UIScrollViewDelegate::on_scroll_view_did_scroll(fn(_me, sv) {
      match handler_slot.val {
        Some(h) => h(sv)
        None => ()
      }
    })
    |> @Objc2Runtime.ClassDecl::instance()
  match del_opt {
    None => @Objc2Runtime.Subscription::empty()
    Some(del_obj) => {
      let key = uikit_scroll_delegate_assoc_key()
      let weak_del = @Objc2Runtime.WeakRef::new(del_obj)
      let sv_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let del_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let teardown = fn() {
        handler_slot.val = None
        match sv_dealloc_slot.val {
          Some(d) => {
            sv_dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
        match del_dealloc_slot.val {
          Some(d) => {
            del_dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
        match (weak_self.get(), weak_del.get()) {
          (Some(sv), Some(d)) => {
            let d_ptr = d.raw_ptr()
            match sv.delegate() {
              Some(cur) if cur.as_object().raw_ptr() == d_ptr =>
                sv.set_delegate(None)
              _ => ()
            }
            match @Objc2Runtime.get_associated_object(sv, key) {
              Some(cur) if cur.raw_ptr() == d_ptr =>
                @Objc2Runtime.set_associated_object(
                  sv,
                  key,
                  None,
                  @Objc2Runtime.RetainNonatomic,
                )
              _ => ()
            }
          }
          _ => ()
        }
      }
      sv_dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
      )
      del_dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(del_obj, fn() { teardown() }),
      )
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(del_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_delegate(Some(UIScrollViewDelegate::from_object(del_obj)))
      @Objc2Runtime.Subscription::with_active(teardown, fn() {
        !(handler_slot.val is None)
      })
    }
  }
}
