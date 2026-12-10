///|
/// - **Overlay**: higher-order
///
/// Unique associated-object key holding a control/menu-item's `Obc2AppKitActionTarget`
/// instance alive as long as the control/menu-item itself.
fn action_assoc_key() -> @Objc2Runtime.Ptr {
  @Objc2Runtime.Ptr::from_addr(0x4F424A3241435401L)
}

///|
/// Register a closure action on `self`, returning a `Subscription` whose
/// `cancel()` clears `target`/`action` and detaches the closure.
pub fn NSControl::on_action(
  self : NSControl,
  handler : (NSControl) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target = @Objc2Runtime.ClassDecl::anonymous()
    .action("invokeAction:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(NSControl::from_object(obj))
        None =>
          match weak_self.get() {
            Some(ctrl) => handler(ctrl)
            None => ()
          }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::new(fn() { () })
    Some(target_obj) => {
      let key = action_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_target(Some(@Foundation.NSObject::from_object(target_obj)))
      self.set_action(Some(@Objc2Runtime.sel_register(b"invokeAction:")))
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(ctrl) => {
            ctrl.set_action(None)
            ctrl.set_target(None)
            @Objc2Runtime.set_associated_object(
              ctrl,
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
/// Register a closure action on `self`, returning a `Subscription` whose
/// `cancel()` clears `target`/`action` and detaches the closure.
pub fn NSMenuItem::on_action(
  self : NSMenuItem,
  handler : (NSMenuItem) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target = @Objc2Runtime.ClassDecl::anonymous()
    .action("invokeAction:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(NSMenuItem::from_object(obj))
        None =>
          match weak_self.get() {
            Some(item) => handler(item)
            None => ()
          }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::new(fn() { () })
    Some(target_obj) => {
      let key = action_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_target(Some(@Foundation.NSObject::from_object(target_obj)))
      self.set_action(Some(@Objc2Runtime.sel_register(b"invokeAction:")))
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(item) => {
            item.set_action(None)
            item.set_target(None)
            @Objc2Runtime.set_associated_object(
              item,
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
/// Register a typed click handler on `self`, returning a `Subscription` whose
/// `cancel()` clears `target`/`action` and detaches the closure.
pub fn NSButton::on_click(
  self : NSButton,
  handler : (NSButton) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nscontrol()
  .on_action(fn(ctrl) { handler(NSButton::from_object(ctrl.as_object())) })
}

///|
/// Read the field's text (`-[NSControl stringValue]`).
pub fn NSTextField::text(self : NSTextField) -> String {
  self.as_nscontrol().string_value()
}

///|
/// Set the field's text (`-[NSControl setStringValue:]`).
pub fn NSTextField::set_text(self : NSTextField, text : String) -> Unit {
  self.as_nscontrol().set_string_value(text)
}

///|
/// Subscribe to `NSControlTextDidChangeNotification` for `self`, delivering
/// `(field, current_text)` until `Subscription::cancel()` is called.
pub fn NSTextField::on_change(
  self : NSTextField,
  handler : (NSTextField, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_control_text_did_change_notification().unwrap_or(
    "NSControlTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => {
          let tf = NSTextField::from_object(obj.as_object())
          handler(tf, tf.text())
        }
        None =>
          match weak_self.get() {
            Some(tf) => handler(tf, tf.text())
            None => ()
          }
      }
    },
  )
}

///|
/// Register a submit handler on `self` (fires when Enter/Return triggers the
/// control's action via `NSControl::on_action`), delivering `self.text()` until
/// `Subscription::cancel()` is called.
pub fn NSTextField::on_submit(
  self : NSTextField,
  handler : (String) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nscontrol()
  .on_action(fn(ctrl) {
    let tf = NSTextField::from_object(ctrl.as_object())
    handler(tf.text())
  })
}

///|
/// Register a focus callback invoked immediately when `self` becomes first
/// responder (`-[NSTextField becomeFirstResponder]`, BEFORE any character is
/// typed and before `NSControlTextDidBeginEditingNotification` fires). Works on
/// `NSTextField`, `NSSecureTextField`, and `NSSearchField`. Returns an
/// idempotent `@Objc2Runtime.Subscription`.
pub fn NSTextField::on_become_first_responder(
  self : NSTextField,
  handler : (NSTextField) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nsview()
  .on_become_first_responder(fn(v) {
    handler(NSTextField::from_object(v.as_object()))
  })
}

///|
/// Return `true` when `self`'s window's `firstResponder` is either `self` or
/// `self`'s active AppKit field editor (`NSTextView` / `currentEditor`).
pub fn NSTextField::is_first_responder_or_field_editor(
  self : NSTextField,
) -> Bool {
  self.as_nsview().is_first_responder_or_field_editor()
}

///|
/// Resign first responder on `self`'s window when `self` or its active field
/// editor currently holds focus. Returns `true` when focus was resigned.
pub fn NSTextField::resign_if_focused(self : NSTextField) -> Bool {
  self.as_nsview().resign_if_focused()
}

///|
/// Subscribe to `NSTextDidChangeNotification` for `self`, delivering the
/// current string (`NSText::string`) until `Subscription::cancel()` is called.
pub fn NSTextView::on_text_changed(
  self : NSTextView,
  handler : (String) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_text_did_change_notification().unwrap_or(
    "NSTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      match note.object() {
        Some(obj) => {
          let tv = NSTextView::from_object(obj.as_object())
          handler(tv.as_nstext().string())
        }
        None =>
          match weak_self.get() {
            Some(tv) => handler(tv.as_nstext().string())
            None => ()
          }
      }
    },
  )
}

///|
fn ns_range_to_pair(r : @Foundation.NSRange) -> (Int32, Int32)? {
  // NSNotFound on 64-bit Darwin is NSIntegerMax (0x7fffffffffffffff).
  if r.location >= 0x7fffffffffffffffUL {
    None
  } else {
    Some((r.location.to_int(), r.length.to_int()))
  }
}

///|
fn clamp_selection_nsrange(
  start : Int32,
  len : Int32,
  text_len : Int32,
) -> @Foundation.NSRange {
  let max_len = if text_len < 0 { 0 } else { text_len }
  let clamped_start = if start < 0 {
    0
  } else if start > max_len {
    max_len
  } else {
    start
  }
  let remain = max_len - clamped_start
  let clamped_len = if len < 0 {
    0
  } else if len > remain {
    remain
  } else {
    len
  }
  @Foundation.NSRange::new(clamped_start.to_uint64(), clamped_len.to_uint64())
}

///|
/// Read the active selection range `(start, length)` in UTF-16 code units from
/// `self`'s field editor (`-[NSControl currentEditor]`). Returns `None` when
/// the text field is not actively being edited (no active field editor) or if
/// no valid selection is reported.
pub fn NSTextField::selection_range(self : NSTextField) -> (Int32, Int32)? {
  match self.as_nscontrol().current_editor() {
    Some(editor) => ns_range_to_pair(editor.selected_range())
    None => None
  }
}

///|
/// Set the selection range `(start, len)` in UTF-16 code units on `self`'s
/// active field editor (`-[NSControl currentEditor]`), clamping out-of-bounds
/// indices to `[0, text.length()]`. No-op when `self` has no active field editor.
pub fn NSTextField::set_selection_range(
  self : NSTextField,
  start : Int32,
  len : Int32,
) -> Unit {
  match self.as_nscontrol().current_editor() {
    Some(editor) => {
      let text_len = editor.string().length()
      editor.set_selected_range(clamp_selection_nsrange(start, len, text_len))
    }
    None => ()
  }
}

///|
/// Read the primary selection range `(start, length)` in UTF-16 code units from
/// `self` (`-[NSText selectedRange]`).
pub fn NSTextView::selection_range(self : NSTextView) -> (Int32, Int32) {
  match ns_range_to_pair(self.as_nstext().selected_range()) {
    Some(pair) => pair
    None => (0, 0)
  }
}

///|
/// Set the primary selection range `(start, len)` in UTF-16 code units on `self`
/// (`-[NSTextView setSelectedRange:]`), clamping out-of-bounds indices to
/// `[0, text.length()]`.
pub fn NSTextView::set_selection_range(
  self : NSTextView,
  start : Int32,
  len : Int32,
) -> Unit {
  let text_len = self.as_nstext().string().length()
  self.set_selected_range(clamp_selection_nsrange(start, len, text_len))
}

///|
fn text_input_client_marked_range(
  client : NSTextInputClient,
) -> (Int32, Int32)? {
  if !client.has_marked_text() {
    return None
  }
  match ns_range_to_pair(client.marked_range()) {
    Some((start, len)) if len > 0 => Some((start, len))
    _ => None
  }
}

///|
fn text_input_client_marked_text(client : NSTextInputClient) -> String? {
  if !client.has_marked_text() {
    return None
  }
  let range = client.marked_range()
  if range.location >= 0x7fffffffffffffffUL || range.length == 0UL {
    return None
  }
  let (attr, _) = client.attributed_substring_for_proposed_range_actual_range(
    range,
  )
  attr.map(fn(s) { s.string() })
}

///|
/// Return `true` when `self`'s active field editor currently has uncommitted
/// IME marked/preedit text (`-[NSTextInputClient hasMarkedText]`).
pub fn NSTextField::has_marked_text(self : NSTextField) -> Bool {
  match self.as_nscontrol().current_editor() {
    Some(ed) =>
      match NSTextView::cast(ed) {
        Some(tv) => tv.as_nstextinputclient().has_marked_text()
        None => false
      }
    None => false
  }
}

///|
/// Return the active IME marked/preedit range `(start, length)` in UTF-16 code
/// units from `self`'s field editor, or `None` when not composing.
pub fn NSTextField::marked_range(self : NSTextField) -> (Int32, Int32)? {
  match self.as_nscontrol().current_editor() {
    Some(ed) =>
      match NSTextView::cast(ed) {
        Some(tv) => text_input_client_marked_range(tv.as_nstextinputclient())
        None => None
      }
    None => None
  }
}

///|
/// Return the active IME marked/preedit substring from `self`'s field editor,
/// or `None` when not composing.
pub fn NSTextField::marked_text(self : NSTextField) -> String? {
  match self.as_nscontrol().current_editor() {
    Some(ed) =>
      match NSTextView::cast(ed) {
        Some(tv) => text_input_client_marked_text(tv.as_nstextinputclient())
        None => None
      }
    None => None
  }
}

///|
/// Update `self`'s text to `text` only when no IME composition is active
/// (`!self.has_marked_text()`) and the current value differs. Returns `true`
/// when `self` was updated, `false` when skipped.
pub fn NSTextField::set_text_unless_composing(
  self : NSTextField,
  text : String,
) -> Bool {
  if self.has_marked_text() || self.text() == text {
    return false
  }
  self.set_text(text)
  true
}

///|
/// Subscribe to `NSControlTextDidChangeNotification` for `self`, suppressing
/// intermediate IME composition callbacks (`field.has_marked_text() == true`)
/// and invoking `handler(field, text)` only on committed text changes.
pub fn NSTextField::on_committed_change(
  self : NSTextField,
  handler : (NSTextField, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  self.on_change(fn(tf, txt) { if !tf.has_marked_text() { handler(tf, txt) } })
}

///|
/// Return `true` when `self` currently has uncommitted IME marked/preedit text
/// (`-[NSTextInputClient hasMarkedText]`).
pub fn NSTextView::has_marked_text(self : NSTextView) -> Bool {
  self.as_nstextinputclient().has_marked_text()
}

///|
/// Return the active IME marked/preedit range `(start, length)` in UTF-16 code
/// units on `self`, or `None` when not composing.
pub fn NSTextView::marked_range(self : NSTextView) -> (Int32, Int32)? {
  text_input_client_marked_range(self.as_nstextinputclient())
}

///|
/// Return the active IME marked/preedit substring on `self`, or `None` when
/// not composing.
pub fn NSTextView::marked_text(self : NSTextView) -> String? {
  text_input_client_marked_text(self.as_nstextinputclient())
}

///|
/// Update `self`'s text to `text` only when no IME composition is active
/// (`!self.has_marked_text()`) and the current string differs. Returns `true`
/// when `self` was updated, `false` when skipped.
pub fn NSTextView::set_text_unless_composing(
  self : NSTextView,
  text : String,
) -> Bool {
  if self.has_marked_text() || self.as_nstext().string() == text {
    return false
  }
  self.as_nstext().set_string(text)
  true
}

///|
/// Subscribe to `NSTextDidChangeNotification` for `self`, suppressing
/// intermediate IME composition callbacks (`view.has_marked_text() == true`)
/// and invoking `handler(view, text)` only on committed text changes.
pub fn NSTextView::on_committed_text_changed(
  self : NSTextView,
  handler : (NSTextView, String) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_text_did_change_notification().unwrap_or(
    "NSTextDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=self.as_nsobject(),
    fn(note) {
      let tv_opt = match note.object() {
        Some(obj) => Some(NSTextView::from_object(obj.as_object()))
        None => weak_self.get()
      }
      match tv_opt {
        Some(tv) =>
          if !tv.has_marked_text() {
            handler(tv, tv.as_nstext().string())
          }
        None => ()
      }
    },
  )
}

///|
/// Register a closure action on `self` using the shared `Obc2AppKitActionTarget`
/// class (zero per-recognizer `objc_registerClassPair` growth).
/// `Subscription::cancel()` clears `target`/`action` and detaches the closure.
pub fn NSGestureRecognizer::on_action(
  self : NSGestureRecognizer,
  handler : (NSGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target = @Objc2Runtime.ClassDecl::anonymous()
    .action("invokeAction:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(NSGestureRecognizer::from_object(obj))
        None =>
          match weak_self.get() {
            Some(gr) => handler(gr)
            None => ()
          }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::empty()
    Some(target_obj) => {
      let key = action_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_target(Some(@Foundation.NSObject::from_object(target_obj)))
      self.set_action(Some(@Objc2Runtime.sel_register(b"invokeAction:")))
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(gr) => {
            gr.set_action(None)
            gr.set_target(None)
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
/// Register a typed click gesture handler on `self`.
pub fn NSClickGestureRecognizer::on_click(
  self : NSClickGestureRecognizer,
  handler : (NSClickGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nsgesturerecognizer()
  .on_action(fn(gr) {
    handler(NSClickGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Register a typed pan gesture handler on `self`.
pub fn NSPanGestureRecognizer::on_pan(
  self : NSPanGestureRecognizer,
  handler : (NSPanGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nsgesturerecognizer()
  .on_action(fn(gr) {
    handler(NSPanGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Register a typed magnification gesture handler on `self`.
pub fn NSMagnificationGestureRecognizer::on_magnify(
  self : NSMagnificationGestureRecognizer,
  handler : (NSMagnificationGestureRecognizer) -> Unit,
) -> @Objc2Runtime.Subscription {
  self
  .as_nsgesturerecognizer()
  .on_action(fn(gr) {
    handler(NSMagnificationGestureRecognizer::from_object(gr.as_object()))
  })
}

///|
/// Subscribe to `NSViewBoundsDidChangeNotification` on `self`'s clip view
/// (automatically enabling `postsBoundsChangedNotifications`), invoking
/// `handler(self)` on scroll until `Subscription::cancel()` is called.
pub fn NSScrollView::on_did_scroll(
  self : NSScrollView,
  handler : (NSScrollView) -> Unit,
) -> @Objc2Runtime.Subscription {
  let clip = self.content_view()
  clip.as_nsview().set_posts_bounds_changed_notifications(true)
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let name = ns_view_bounds_did_change_notification().unwrap_or(
    "NSViewBoundsDidChangeNotification",
  )
  @Foundation.NSNotificationCenter::default_center().on_notification(
    name,
    object=clip.as_nsview().as_nsobject(),
    fn(_note) {
      match weak_self.get() {
        Some(sv) => handler(sv)
        None => ()
      }
    },
  )
}
