///|
/// - **Overlay**: builder-values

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

///|
fn pasteboard_png_type() -> String {
  match ns_pasteboard_type_png() {
    Some(t) => t
    None => "public.png"
  }
}

///|
fn pasteboard_tiff_type() -> String {
  match ns_pasteboard_type_tiff() {
    Some(t) => t
    None => "public.tiff"
  }
}

///|
/// Clear `self` and write straight-alpha 8-bpc RGBA pixel data (`width * height * 4`
/// bytes in `[R, G, B, A]` order) onto it as PNG data (`NSPasteboardTypePNG`).
/// Returns `false` if AppKit is unavailable, dimensions/buffer are invalid, or
/// encoding fails.
pub fn NSPasteboard::set_rgba(
  self : NSPasteboard,
  width : Int32,
  height : Int32,
  rgba : Bytes,
) -> Bool {
  guard NSPasteboard::static_class() is Some(_) &&
    NSBitmapImageRep::static_class() is Some(_) else {
    return false
  }
  if width <= 0 || height <= 0 {
    return false
  }
  let expected = width.to_int64() * height.to_int64() * 4L
  if expected <= 0L || rgba.length().to_int64() < expected {
    return false
  }
  let cg_img = match
    @CoreGraphics.CGImage::create_rgba8(
      width,
      height,
      rgba,
      premultiplied=false,
    ) {
    Some(img) => img
    None => return false
  }
  let rep = cg_img.with_raw(fn(raw_cg) {
    NSBitmapImageRep::alloc().init_with_cg_image(raw_cg)
  })
  let tagged = rep
    .bitmap_image_rep_by_retagging_with_color_space(
      NSColorSpace::s_rgb_color_space(),
    )
    .unwrap_or(rep)
  let png_data = match
    tagged.representation_using_type(
      NSBitmapImageFileType::png(),
      properties=@Foundation.NSDictionary::new(),
    ) {
    Some(d) => d
    None => return false
  }
  ignore(self.clear_contents())
  self.set_data(Some(png_data), for_type=pasteboard_png_type())
}

///|
/// Read image contents from `self` as straight-alpha 8-bpc RGBA pixels,
/// returning `(width, height, rgba_bytes)` or `None` when no image is present
/// or AppKit is unavailable.
pub fn NSPasteboard::get_rgba(self : NSPasteboard) -> (Int32, Int32, Bytes)? {
  guard NSPasteboard::static_class() is Some(_) &&
    NSBitmapImageRep::static_class() is Some(_) else {
    return None
  }
  let rep_opt = match self.data_for_type(pasteboard_png_type()) {
    Some(data) => NSBitmapImageRep::image_rep_with_data(data)
    None =>
      match self.data_for_type(pasteboard_tiff_type()) {
        Some(data) => NSBitmapImageRep::image_rep_with_data(data)
        None => None
      }
  }
  match rep_opt {
    Some(rep) => rep.cg_image().to_rgba_bytes()
    None =>
      match NSImage::new_with_pasteboard(self) {
        Some(img) => {
          let (cg, _) = img.cg_image_for_proposed_rect_context_hints()
          cg.to_rgba_bytes()
        }
        None => None
      }
  }
}
