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
  timeout_sec : Double,
  out_ok : FixedArray[Int32],
) -> String = "objc2_ax_focused_selected_text"

///|
extern "C" fn objc2_ax_focused_element_is_editable(
  timeout_sec : Double,
) -> Int32 = "objc2_ax_focused_element_is_editable"

///|
/// Return whether the current process is trusted for macOS Accessibility
/// (`AXIsProcessTrustedWithOptions`), releasing the GIL during the IPC check.
/// When `prompt = true`, macOS displays the system Accessibility prompt if
/// not yet trusted.
pub fn ax_check_process_trusted(prompt~ : Bool = false) -> Bool {
  objc2_ax_is_process_trusted(if prompt { 1 } else { 0 }) != 0
}

///|
/// Query the system-wide focused UI element's `kAXSelectedTextAttribute` with
/// `timeout_sec` IPC timeout (default `0.1` s), returning `None` if untrusted,
/// unavailable, or not a string.
pub fn ax_focused_selected_text(timeout_sec~ : Double = 0.1) -> String? {
  let ok : FixedArray[Int32] = [0]
  let s = objc2_ax_focused_selected_text(timeout_sec, ok)
  if ok[0] != 0 {
    Some(s)
  } else {
    None
  }
}

///|
/// Return `true` if the system-wide focused UI element has a settable
/// `kAXValueAttribute` or an editable text role (`AXTextField`, `AXTextArea`,
/// `AXComboBox`, `AXWebArea`), with `timeout_sec` IPC timeout.
pub fn ax_focused_element_is_editable(timeout_sec~ : Double = 0.1) -> Bool {
  objc2_ax_focused_element_is_editable(timeout_sec) != 0
}
