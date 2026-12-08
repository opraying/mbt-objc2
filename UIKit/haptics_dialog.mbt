///|
/// - **Overlay**: higher-order
///
/// Ergonomic UIKit haptic feedback (`UIImpactFeedbackGenerator`,
/// `UISelectionFeedbackGenerator`, `UINotificationFeedbackGenerator`),
/// document picker (`UIDocumentPickerViewController`) presentation, and
/// `UIApplication::open_settings` helpers. All methods guard
/// `is_uikit_available()` and `Class::static_class()` so macOS / tvOS runs
/// remain nil-safe.

///|
/// Prepare the Taptic Engine for upcoming impact feedback
/// (`-[UIFeedbackGenerator prepare]`). No-op when UIKit is unavailable.
pub fn UIImpactFeedbackGenerator::prepare(
  self : UIImpactFeedbackGenerator,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.as_uifeedbackgenerator().prepare()
}

///|
/// Prepare the Taptic Engine for upcoming selection feedback
/// (`-[UIFeedbackGenerator prepare]`). No-op when UIKit is unavailable.
pub fn UISelectionFeedbackGenerator::prepare(
  self : UISelectionFeedbackGenerator,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.as_uifeedbackgenerator().prepare()
}

///|
/// Prepare the Taptic Engine for upcoming notification feedback
/// (`-[UIFeedbackGenerator prepare]`). No-op when UIKit is unavailable.
pub fn UINotificationFeedbackGenerator::prepare(
  self : UINotificationFeedbackGenerator,
) -> Unit {
  guard is_uikit_available() else { return () }
  self.as_uifeedbackgenerator().prepare()
}

///|
/// Trigger a one-shot impact haptic with `style` (and optional `intensity` in
/// `[0.0, 1.0]`). Returns `false` when UIKit or `UIImpactFeedbackGenerator` is
/// unavailable (macOS, tvOS).
pub fn UIImpactFeedbackGenerator::trigger(
  style : UIImpactFeedbackStyle,
  intensity? : Double,
) -> Bool {
  guard is_uikit_available() &&
    UIImpactFeedbackGenerator::static_class() is Some(_) else {
    return false
  }
  let gen = UIImpactFeedbackGenerator::new_with_style(style)
  gen.prepare()
  match intensity {
    Some(v) => gen.impact_occurred_with_intensity(v)
    None => gen.impact_occurred()
  }
  true
}

///|
/// Trigger a one-shot selection haptic (`UISelectionFeedbackGenerator`).
/// Returns `false` when UIKit or `UISelectionFeedbackGenerator` is unavailable.
pub fn UISelectionFeedbackGenerator::trigger() -> Bool {
  guard is_uikit_available() &&
    UISelectionFeedbackGenerator::static_class() is Some(_) else {
    return false
  }
  let gen = UISelectionFeedbackGenerator::new()
  gen.prepare()
  gen.selection_changed()
  true
}

///|
/// Trigger a one-shot notification haptic (`UINotificationFeedbackGenerator`).
/// Returns `false` when UIKit or `UINotificationFeedbackGenerator` is
/// unavailable.
pub fn UINotificationFeedbackGenerator::trigger(
  feedback_type : UINotificationFeedbackType,
) -> Bool {
  guard is_uikit_available() &&
    UINotificationFeedbackGenerator::static_class() is Some(_) else {
    return false
  }
  let gen = UINotificationFeedbackGenerator::new()
  gen.prepare()
  gen.notification_occurred(feedback_type)
  true
}

///|
/// Trigger a named UIKit haptic feedback pattern (`"light"`, `"medium"`,
/// `"heavy"`, `"soft"`, `"rigid"`, `"selection"`, `"success"`, `"warning"`,
/// `"error"`, or `"generic"`). Returns `false` for unrecognized pattern names
/// or when feedback generators are unavailable.
pub fn perform_haptic(pattern : String) -> Bool {
  match pattern {
    "light" =>
      UIImpactFeedbackGenerator::trigger(UIImpactFeedbackStyle::light())
    "medium" | "generic" =>
      UIImpactFeedbackGenerator::trigger(UIImpactFeedbackStyle::medium())
    "heavy" =>
      UIImpactFeedbackGenerator::trigger(UIImpactFeedbackStyle::heavy())
    "soft" => UIImpactFeedbackGenerator::trigger(UIImpactFeedbackStyle::soft())
    "rigid" =>
      UIImpactFeedbackGenerator::trigger(UIImpactFeedbackStyle::rigid())
    "selection" => UISelectionFeedbackGenerator::trigger()
    "success" =>
      UINotificationFeedbackGenerator::trigger(
        UINotificationFeedbackType::success(),
      )
    "warning" =>
      UINotificationFeedbackGenerator::trigger(
        UINotificationFeedbackType::warning(),
      )
    "error" =>
      UINotificationFeedbackGenerator::trigger(
        UINotificationFeedbackType::error(),
      )
    _ => false
  }
}

///|
fn uikit_doc_picker_delegate_assoc_key() -> @Objc2Runtime.Ptr {
  @Objc2Runtime.Ptr::from_addr(0x4F42325549445001L)
}

///|
/// Construct and configure a `UIDocumentPickerViewController` for opening
/// documents matching `content_types` (defaults to `UTType::item()` /
/// `"public.item"` when omitted or empty). Returns `None` when UIKit or
/// `UIDocumentPickerViewController` is unavailable.
pub fn UIDocumentPickerViewController::new_for_opening(
  content_types? : ArrayView[@UniformTypeIdentifiers.UTType],
  allows_multiple_selection~ : Bool = false,
  as_copy~ : Bool = true,
  directory_url? : @Foundation.NSURL,
) -> UIDocumentPickerViewController? {
  guard is_uikit_available() &&
    UIDocumentPickerViewController::static_class() is Some(_) else {
    return None
  }
  let resolved : Array[@UniformTypeIdentifiers.UTType] = match content_types {
    Some(ts) if !ts.is_empty() => ts.to_owned()
    _ =>
      match @UniformTypeIdentifiers.ut_type_item() {
        Some(t) => [t]
        None =>
          match @UniformTypeIdentifiers.UTType::from_identifier("public.item") {
            Some(t) => [t]
            None => []
          }
      }
  }
  if resolved.is_empty() {
    return None
  }
  let ns_types = @Foundation.NSArrayOf::from_array(resolved[:])
  let picker = UIDocumentPickerViewController::alloc().init_for_opening_content_types_as_copy(
    ns_types, as_copy,
  )
  picker.set_allows_multiple_selection(allows_multiple_selection)
  match directory_url {
    Some(url) => picker.set_directory_url(Some(url))
    None => ()
  }
  Some(picker)
}

///|
/// Construct and configure a `UIDocumentPickerViewController` for exporting
/// `urls`. Returns `None` when `urls` is empty or UIKit /
/// `UIDocumentPickerViewController` is unavailable.
pub fn UIDocumentPickerViewController::new_for_exporting(
  urls : ArrayView[@Foundation.NSURL],
  as_copy~ : Bool = true,
  directory_url? : @Foundation.NSURL,
) -> UIDocumentPickerViewController? {
  guard is_uikit_available() &&
    UIDocumentPickerViewController::static_class() is Some(_) &&
    !urls.is_empty() else {
    return None
  }
  let ns_urls = @Foundation.NSArrayOf::from_array(urls)
  let picker = UIDocumentPickerViewController::alloc().init_for_exporting_urls_as_copy(
    ns_urls, as_copy,
  )
  match directory_url {
    Some(url) => picker.set_directory_url(Some(url))
    None => ()
  }
  Some(picker)
}

///|
/// Present `self` on `presenter` with a typed, associated-object-retained
/// delegate handling both `UIDocumentPickerDelegate` and swipe-to-dismiss
/// (`UIAdaptivePresentationControllerDelegate`), invoking `completion(urls)`
/// once (`[]` on cancel or dismissal).
pub fn UIDocumentPickerViewController::present(
  self : UIDocumentPickerViewController,
  presenter : UIViewController,
  animated~ : Bool = true,
  completion : (Array[@Foundation.NSURL]) -> Unit,
) -> Unit {
  guard is_uikit_available() &&
    UIDocumentPickerViewController::static_class() is Some(_) else {
    completion([])
    return
  }
  let weak_picker = @Objc2Runtime.WeakRef::new(self)
  let settled : Ref[Bool] = { val: false, }
  let assoc_key = uikit_doc_picker_delegate_assoc_key()
  let finish = fn(urls : Array[@Foundation.NSURL]) {
    if settled.val {
      return
    }
    settled.val = true
    match weak_picker.get() {
      Some(p) => {
        p.set_delegate(None)
        if p.as_uiviewcontroller().presentation_controller() is Some(pc) {
          pc.set_delegate(None)
        }
        @Objc2Runtime.set_associated_object(
          p,
          assoc_key,
          None,
          @Objc2Runtime.RetainNonatomic,
        )
      }
      None => ()
    }
    completion(urls)
  }
  let del_opt = @Objc2Runtime.ClassDecl::anonymous()
    |> UIDocumentPickerDelegate::on_document_picker_did_pick_documents_at_urls(fn(
      _me,
      _picker,
      urls_arr,
    ) {
      let out : Array[@Foundation.NSURL] = []
      for item in urls_arr.iter() {
        match @Foundation.NSURL::cast(item) {
          Some(u) => out.push(u)
          None => ()
        }
      }
      finish(out)
    })
    |> UIDocumentPickerDelegate::on_document_picker_was_cancelled(fn(
      _me,
      _picker,
    ) {
      finish([])
    })
    |> UIAdaptivePresentationControllerDelegate::on_presentation_controller_did_dismiss(fn(
        _me,
        _pc,
      ) {
        finish([])
      },
    )
    |> @Objc2Runtime.ClassDecl::instance()
  match del_opt {
    Some(del_obj) => {
      @Objc2Runtime.set_associated_object(
        self,
        assoc_key,
        Some(del_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_delegate(Some(UIDocumentPickerDelegate::from_object(del_obj)))
      if self.as_uiviewcontroller().presentation_controller() is Some(pc) {
        pc.set_delegate(
          Some(UIAdaptivePresentationControllerDelegate::from_object(del_obj)),
        )
      }
      presenter.present_view_controller(self.as_uiviewcontroller(), animated~, completion=fn() {
        ()
      })
    }
    None => finish([])
  }
}

///|
/// Asynchronously present `self` on `presenter` and return the picked URLs
/// (`[]` on cancel or dismissal).
pub async fn UIDocumentPickerViewController::pick_urls_async(
  self : UIDocumentPickerViewController,
  presenter : UIViewController,
  animated~ : Bool = true,
) -> Array[@Foundation.NSURL] {
  let q : @Objc2Runtime.AsyncQueue[Array[@Foundation.NSURL]] = @Objc2Runtime.AsyncQueue::bounded(
    1,
  )
  self.present(presenter, animated~, fn(urls) {
    ignore(q.try_put(urls)) catch {
      _ => ()
    }
  })
  q.get() catch {
    _ => []
  }
}

///|
/// Open this app's page in the iOS Settings app via the non-deprecated
/// `-[UIApplication openURL:options:completionHandler:]`. Returns `false` if
/// UIKit or `UIApplicationOpenSettingsURLString` is unavailable.
pub fn UIApplication::open_settings(
  self : UIApplication,
  completion? : (Bool) -> Unit,
) -> Bool {
  guard is_uikit_available() else { return false }
  match ui_application_open_settings_url_string() {
    Some(url_str) =>
      match @Foundation.NSURL::url_with_string(url_str) {
        Some(url) => {
          self.open_url_options(url, @Foundation.NSDictionary::new(), fn(ok) {
            match completion {
              Some(cb) => cb(ok)
              None => ()
            }
          })
          true
        }
        None => false
      }
    None => false
  }
}

///|
/// Asynchronously open this app's page in the iOS Settings app via
/// `-[UIApplication openURL:options:completionHandler:]`. Returns `false` when
/// UIKit or `UIApplicationOpenSettingsURLString` is unavailable.
pub async fn UIApplication::open_settings_async(
  self : UIApplication,
) -> Bool raise @Objc2Runtime.CocoaError {
  guard is_uikit_available() else { return false }
  match ui_application_open_settings_url_string() {
    Some(url_str) =>
      match @Foundation.NSURL::url_with_string(url_str) {
        Some(url) =>
          self.open_url_options_async(url, @Foundation.NSDictionary::new())
        None => false
      }
    None => false
  }
}

///|
/// Key window of the foreground-active window scene, the scene-aware
/// replacement for `-[UIApplication keyWindow]` (deprecated in iOS 13: it
/// spans every connected scene). Falls back to any foreground scene's key
/// window, then its first window. `None` when UIKit is unavailable.
pub fn UIApplication::active_key_window(self : UIApplication) -> UIWindow? {
  guard is_uikit_available() else { return None }
  let scenes = self.connected_scenes().to_array()
  let windows : Array[UIWindowScene] = []
  for s in scenes {
    match UIWindowScene::cast(s) {
      Some(ws) =>
        if s.activation_state() == UISceneActivationState::foreground_active() {
          windows.insert(0, ws)
        } else if s.activation_state() ==
          UISceneActivationState::foreground_inactive() {
          windows.push(ws)
        }
      None => ()
    }
  }
  for ws in windows {
    match ws.key_window() {
      Some(w) => return Some(w)
      None => ()
    }
  }
  for ws in windows {
    match ws.windows().to_array() {
      [w, ..] => return Some(w)
      [] => ()
    }
  }
  None
}
