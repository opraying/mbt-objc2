///|
fn pasteboard_string_type() -> String {
  match ns_pasteboard_type_string() {
    Some(t) => t
    None => "public.utf8-plain-text"
  }
}

///|
/// Read plain UTF-8 text from `self`, returning `None` if unavailable or empty.
pub fn NSPasteboard::text(self : NSPasteboard) -> String? {
  self.string_for_type(pasteboard_string_type())
}

///|
/// Clear `self` and write plain UTF-8 `text` onto it.
pub fn NSPasteboard::set_text(self : NSPasteboard, text : String) -> Bool {
  ignore(self.clear_contents())
  self.set_string(text, for_type=pasteboard_string_type())
}

///|
/// `true` when `self` currently contains plain UTF-8 text.
pub fn NSPasteboard::has_text(self : NSPasteboard) -> Bool {
  let types = @Foundation.NSArrayOf::from_array([
    @Foundation.NSString::of(pasteboard_string_type()),
  ])
  self.available_type_from_array(types) is Some(_)
}

///|
/// Read plain UTF-8 text from the general pasteboard (`NSPasteboard.generalPasteboard`).
pub fn clipboard_text() -> String? {
  NSPasteboard::general_pasteboard().text()
}

///|
/// Replace the general pasteboard contents with `text`.
pub fn set_clipboard_text(text : String) -> Bool {
  NSPasteboard::general_pasteboard().set_text(text)
}

///|
/// `true` when the general pasteboard currently contains plain UTF-8 text.
pub fn has_clipboard_text() -> Bool {
  NSPasteboard::general_pasteboard().has_text()
}
