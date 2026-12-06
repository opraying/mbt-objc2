///|
/// - **Overlay**: c-procedural
///
/// GIL-safe macOS Accessibility (`AXUIElement`) helpers for trust checks,
/// reading the system-wide focused element's selected text, and detecting
/// whether the focused target accepts text input.

///|
extern "C" fn objc2_ax_is_process_trusted(prompt : Int32) -> Int32 = "objc2_ax_is_process_trusted"

///|
#borrow(out_ok)
extern "C" fn objc2_ax_focused_selected_text(
  pid : Int32,
  timeout_sec : Double,
  detect_empty_caret : Int32,
  out_ok : FixedArray[Int32],
) -> String = "objc2_ax_focused_selected_text"

///|
extern "C" fn objc2_ax_focused_element_is_editable(
  pid : Int32,
  timeout_sec : Double,
) -> Int32 = "objc2_ax_focused_element_is_editable"

///|
#borrow(out_quads)
extern "C" fn objc2_ax_focused_selection_line_rects(
  pid : Int32,
  timeout_sec : Double,
  out_quads : FixedArray[Double],
  max_rects : Int32,
) -> Int32 = "objc2_ax_focused_selection_line_rects"

///|
/// Return whether the current process is trusted for macOS Accessibility
/// (`AXIsProcessTrustedWithOptions`), releasing the GIL during the IPC check.
/// When `prompt = true`, macOS displays the system Accessibility prompt if
/// not yet trusted.
pub fn ax_check_process_trusted(prompt~ : Bool = false) -> Bool {
  objc2_ax_is_process_trusted(if prompt { 1 } else { 0 }) != 0
}

///|
/// Query the focused UI element's `kAXSelectedTextAttribute` with
/// `timeout_sec` IPC timeout (default `0.1` s). Passing a frontmost
/// application `pid > 0` scopes the timeout to that application instead of
/// using the system-wide element. Returns `None` if untrusted, unavailable, or
/// not a string.
pub fn ax_focused_selected_text(
  pid~ : Int32 = 0,
  timeout_sec~ : Double = 0.1,
) -> String? {
  let ok : FixedArray[Int32] = [0]
  let s = objc2_ax_focused_selected_text(pid, timeout_sec, 0, ok)
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

///|
/// Like `ax_focused_selected_text`, but returns `Some("")` only when the
/// focused element exposes non-empty text (`kAXNumberOfCharactersAttribute > 0`)
/// and a 0-length selection range (caret), distinguishing an explicit empty
/// selection from an app that does not expose AX text attributes (`None`).
pub fn ax_focused_selection_or_empty(
  pid~ : Int32 = 0,
  timeout_sec~ : Double = 0.1,
) -> String? {
  let ok : FixedArray[Int32] = [0]
  let s = objc2_ax_focused_selected_text(pid, timeout_sec, 1, ok)
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

///|
/// Return `true` if the focused UI element has an editable text role/subrole
/// (`AXTextField`, `AXTextArea`, `AXComboBox`, `AXSearchField`,
/// `AXSecureTextField`) or a settable `kAXSelectedTextRangeAttribute`, with
/// `timeout_sec` IPC timeout.
pub fn ax_focused_element_is_editable(
  pid~ : Int32 = 0,
  timeout_sec~ : Double = 0.1,
) -> Bool {
  objc2_ax_focused_element_is_editable(pid, timeout_sec) != 0
}

///|
/// Query screen-space bounding rectangles (top-left primary-screen origin) of
/// the focused element's selected text — one `CGRect` per line when the target
/// supports line queries, falling back to a single union `CGRect` via
/// `AXSelectedTextMarkerRange` for web/Electron views.
///
/// Passing `pid > 0` targets that application (and opts Chromium/Electron into
/// `AXManualAccessibility`). Returns an empty array if untrusted or nothing is
/// selected.
pub fn ax_focused_selection_line_rects(
  pid~ : Int32 = 0,
  max_rects~ : Int32 = 400,
  timeout_sec~ : Double = 0.1,
) -> Array[@CoreFoundation.CGRect] {
  if max_rects <= 0 {
    return []
  }
  let limit = if max_rects > 4096 { 4096 } else { max_rects }
  let buf = FixedArray::make(limit * 4, 0.0)
  let n = objc2_ax_focused_selection_line_rects(pid, timeout_sec, buf, limit)
  let clamped = if n < 0 { 0 } else if n > limit { limit } else { n }
  let out : Array[@CoreFoundation.CGRect] = Array(capacity=clamped)
  for i in 0..<clamped {
    out.push(
      @CoreFoundation.CGRect::new(
        buf[i * 4],
        buf[i * 4 + 1],
        buf[i * 4 + 2],
        buf[i * 4 + 3],
      ),
    )
  }
  out
}
