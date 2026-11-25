///|
/// - **Overlay**: builder-values
///
/// Ergonomic `NSOpenPanel` and `NSSavePanel` configuration and presentation
/// helpers.

///|
/// `NSModalResponseCancel` (`0`).
pub const NS_MODAL_RESPONSE_CANCEL : Int64 = 0L

///|
/// `NSModalResponseOK` (`1`).
pub const NS_MODAL_RESPONSE_OK : Int64 = 1L

///|
/// Configure `allowedContentTypes` on `self` from filename extensions (such as
/// `["png", "jpg"]`) via `UniformTypeIdentifiers.UTType`.
pub fn NSSavePanel::set_allowed_extensions(
  self : NSSavePanel,
  extensions : Array[String],
) -> Unit {
  let types : Array[@UniformTypeIdentifiers.UTType] = []
  for ext in extensions {
    if ext != "" {
      match @UniformTypeIdentifiers.UTType::type_with_filename_extension(ext) {
        Some(ut) => types.push(ut)
        None => ()
      }
    }
  }
  if types.length() > 0 {
    self.set_allowed_content_types(@Foundation.NSArrayOf::from_array(types))
  }
}

///|
/// Construct and configure an `NSSavePanel` (`title`, `message`, `prompt`,
/// `directory_url`, `default_name`, `extensions`, `can_create_directories`).
pub fn NSSavePanel::new_configured(
  title? : String,
  message? : String,
  prompt? : String,
  directory_url? : @Foundation.NSURL,
  default_name? : String,
  extensions? : Array[String] = [],
  can_create_directories? : Bool = true,
) -> NSSavePanel? {
  let panel = match NSSavePanel::save_panel() {
    Some(p) => p
    None => return None
  }
  match title {
    Some(t) => if t != "" { panel.set_title(t) }
    None => ()
  }
  match message {
    Some(m) => if m != "" { panel.set_message(m) }
    None => ()
  }
  match prompt {
    Some(p) => if p != "" { panel.set_prompt(p) }
    None => ()
  }
  match directory_url {
    Some(u) => panel.set_directory_url(Some(u))
    None => ()
  }
  match default_name {
    Some(n) => if n != "" { panel.set_name_field_string_value(n) }
    None => ()
  }
  panel.set_can_create_directories(can_create_directories)
  if extensions.length() > 0 {
    panel.set_allowed_extensions(extensions)
  }
  Some(panel)
}

///|
/// Present `self` (as a sheet on `window` when provided, otherwise modeless)
/// and invoke `completion(Some(url))` on OK or `completion(None)` on cancel.
pub fn NSSavePanel::present(
  self : NSSavePanel,
  window? : NSWindow,
  completion : (@Foundation.NSURL?) -> Unit,
) -> Unit {
  let done = fn(response : Int64) {
    if response == NS_MODAL_RESPONSE_OK {
      completion(self.url())
    } else {
      completion(None)
    }
  }
  match window {
    Some(w) => self.begin_sheet_modal_for_window(w, done)
    None => self.begin(done)
  }
}

///|
/// Asynchronously present `self` (as a sheet on `window` when provided,
/// otherwise modeless) and return `Some(url)` on OK or `None` on cancel.
pub async fn NSSavePanel::pick_url_async(
  self : NSSavePanel,
  window? : NSWindow,
) -> @Foundation.NSURL? raise @Objc2Runtime.CocoaError {
  let response = match window {
    Some(w) => self.begin_sheet_modal_for_window_async(w)
    None => self.begin_async()
  }
  if response == NS_MODAL_RESPONSE_OK {
    self.url()
  } else {
    None
  }
}

///|
/// Configure `allowedContentTypes` on `self` from filename extensions while
/// preserving `canChooseFiles` and `canChooseDirectories` (macOS 27+ otherwise
/// recalculates them when `allowedContentTypes` changes).
pub fn NSOpenPanel::set_allowed_extensions(
  self : NSOpenPanel,
  extensions : Array[String],
) -> Unit {
  let choose_files = self.can_choose_files()
  let choose_dirs = self.can_choose_directories()
  self.as_nssavepanel().set_allowed_extensions(extensions)
  self.set_can_choose_files(choose_files)
  self.set_can_choose_directories(choose_dirs)
}

///|
/// Construct and configure an `NSOpenPanel`.
pub fn NSOpenPanel::new_configured(
  title? : String,
  message? : String,
  prompt? : String,
  directory_url? : @Foundation.NSURL,
  extensions? : Array[String] = [],
  can_choose_files? : Bool = true,
  can_choose_directories? : Bool = false,
  allows_multiple_selection? : Bool = false,
) -> NSOpenPanel? {
  let panel = match NSOpenPanel::open_panel() {
    Some(p) => p
    None => return None
  }
  let choose_files = if !can_choose_files && !can_choose_directories {
    true
  } else {
    can_choose_files
  }
  panel.set_allows_multiple_selection(allows_multiple_selection)
  let sp = panel.as_nssavepanel()
  match title {
    Some(t) => if t != "" { sp.set_title(t) }
    None => ()
  }
  match message {
    Some(m) => if m != "" { sp.set_message(m) }
    None => ()
  }
  match prompt {
    Some(p) => if p != "" { sp.set_prompt(p) }
    None => ()
  }
  match directory_url {
    Some(u) => sp.set_directory_url(Some(u))
    None => ()
  }
  if extensions.length() > 0 {
    sp.set_allowed_extensions(extensions)
  }
  // Set after allowedContentTypes: macOS 27+ recalculates canChooseFiles /
  // canChooseDirectories whenever allowedContentTypes changes.
  panel.set_can_choose_files(choose_files)
  panel.set_can_choose_directories(can_choose_directories)
  Some(panel)
}

///|
/// Present `self` (as a sheet on `window` when provided, otherwise modeless)
/// and invoke `completion(urls)` (`[]` on cancel).
pub fn NSOpenPanel::present(
  self : NSOpenPanel,
  window? : NSWindow,
  completion : (Array[@Foundation.NSURL]) -> Unit,
) -> Unit {
  let sp = self.as_nssavepanel()
  let done = fn(response : Int64) {
    if response == NS_MODAL_RESPONSE_OK {
      completion(self.urls().to_array())
    } else {
      completion([])
    }
  }
  match window {
    Some(w) => sp.begin_sheet_modal_for_window(w, done)
    None => sp.begin(done)
  }
}

///|
/// Asynchronously present `self` (as a sheet on `window` when provided,
/// otherwise modeless) and return chosen URLs (`[]` on cancel).
pub async fn NSOpenPanel::pick_urls_async(
  self : NSOpenPanel,
  window? : NSWindow,
) -> Array[@Foundation.NSURL] raise @Objc2Runtime.CocoaError {
  let sp = self.as_nssavepanel()
  let response = match window {
    Some(w) => sp.begin_sheet_modal_for_window_async(w)
    None => sp.begin_async()
  }
  if response == NS_MODAL_RESPONSE_OK {
    self.urls().to_array()
  } else {
    []
  }
}
