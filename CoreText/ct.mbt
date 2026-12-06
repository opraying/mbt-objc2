///|
/// - **Overlay**: c-procedural
///
/// Handwritten CoreText entry points. objc2 extra rust is only
/// `thread_safety.rs` (Send/Sync assertions). Owned (Create / Copy) results
/// are `CFRetained`.

///|
/// GC-managed `CFRetained[CTFont]` (`CTFontCreateWithName`, `matrix` NULL).
pub fn ct_font_with_name(
  name : String,
  size : Double,
) -> @Objc2Runtime.CFRetained[CTFont]? {
  let cf_name = match @CoreFoundation.cfstring_from_string(name) {
    Some(s) => s
    None => return None
  }
  cf_name.with_raw(fn(raw) { ct_font_create_with_name(raw, size, None) })
}

///|
/// Copy and convert a font's family name to a MoonBit `String` without leaking
/// the `+1` `CFStringRef` returned by `CTFontCopyFamilyName`.
pub fn ct_font_family_name_str(font : CTFont) -> String {
  match ct_font_copy_family_name(font) {
    Some(cf) => cf.with_raw(fn(raw) { @CoreFoundation.cfstring_to_string(raw) })
    None => ""
  }
}

///|
extern "C" fn objc2_ct_run_delegate_new(
  ascent : Double,
  descent : Double,
  width : Double,
) -> CTRunDelegate = "objc2_ct_run_delegate_new"

///|
/// Create a GC-managed `CTRunDelegate` with fixed ascent, descent, and width
/// (`CTRunDelegateCreate`).
pub fn ct_run_delegate_new(
  ascent~ : Double,
  descent~ : Double,
  width~ : Double,
) -> @Objc2Runtime.CFRetained[CTRunDelegate]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_ct_run_delegate_new(ascent, descent, width),
  )
}

///|
priv struct CTRunDelegateBox {
  get_ascent : () -> Double
  get_descent : () -> Double
  get_width : () -> Double
}

///|
#borrow(box)
extern "C" fn objc2_ct_run_delegate_with_callbacks(
  box : CTRunDelegateBox,
  get_ascent : FuncRef[(CTRunDelegateBox) -> Double],
  get_descent : FuncRef[(CTRunDelegateBox) -> Double],
  get_width : FuncRef[(CTRunDelegateBox) -> Double],
) -> CTRunDelegate = "objc2_ct_run_delegate_with_callbacks"

///|
/// Create a GC-managed `CTRunDelegate` driven by MoonBit closures
/// (`CTRunDelegateCreate`). Releases the closure box in the C `dealloc`
/// callback when CoreText frees the delegate.
pub fn ct_run_delegate_with_callbacks(
  get_ascent~ : () -> Double,
  get_descent~ : () -> Double,
  get_width~ : () -> Double,
) -> @Objc2Runtime.CFRetained[CTRunDelegate]? {
  let box : CTRunDelegateBox = { get_ascent, get_descent, get_width, }
  @Objc2Runtime.CFRetained::adopt(
    objc2_ct_run_delegate_with_callbacks(
      box,
      fn(b) { (b.get_ascent)() },
      fn(b) { (b.get_descent)() },
      fn(b) { (b.get_width)() },
    ),
  )
}

///|
/// Build a GC-managed `CFAttributedString` from plain `text` and a single
/// `CTFont` (`kCTFontAttributeName`), avoiding manual `CFDictionary` setup.
pub fn ct_attributed_string_create(
  text : String,
  font : CTFont,
) -> @Objc2Runtime.CFRetained[@CoreFoundation.CFAttributedString]? {
  let cf_text = match @CoreFoundation.cfstring_from_string(text) {
    Some(s) => s
    None => return None
  }
  let font_key = match k_ct_font_attribute_name() {
    Some(k) => k
    None => return None
  }
  let attrs = match
    @CoreFoundation.cf_dictionary_from_pairs([(font_key, font.as_cftype())]) {
    Some(d) => d
    None => return None
  }
  cf_text.with_raw(fn(raw_text) {
    attrs.with_raw(fn(raw_attrs) {
      @CoreFoundation.cf_attributed_string_create(raw_text, raw_attrs)
    })
  })
}

///|
/// Ergonomic alias for `ct_framesetter_create_with_attributed_string`.
pub fn[S : @CoreFoundation.AsCFAttributedString] ct_framesetter_with_attributed_string(
  attr_str : S,
) -> @Objc2Runtime.CFRetained[CTFramesetter]? {
  ct_framesetter_create_with_attributed_string(attr_str)
}

///|
/// Safe `CTFramesetterCreateWithAttributedString` constructor method on `CTFramesetter`.
pub fn[S : @CoreFoundation.AsCFAttributedString] CTFramesetter::create_with_attributed_string_safe(
  attr_str : S,
) -> @Objc2Runtime.CFRetained[CTFramesetter]? {
  ct_framesetter_create_with_attributed_string(attr_str)
}

///|
#borrow(path)
extern "C" fn objc2_ct_register_font_file(
  path : String,
  scope : UInt32,
) -> Int32 = "objc2_ct_register_font_file"

///|
#borrow(dir_path)
extern "C" fn objc2_ct_register_fonts_in_dir(
  dir_path : String,
  scope : UInt32,
) -> Int32 = "objc2_ct_register_fonts_in_dir"

///|
/// Register a single font file (`.ttf` / `.otf` / `.ttc` / `.woff2`) with
/// CoreText at `scope` (default `CTFontManagerScope::process()`).
/// Returns `true` if registered or already registered in this process.
pub fn ct_register_font_file(
  path : String,
  scope~ : CTFontManagerScope = CTFontManagerScope::process(),
) -> Bool {
  objc2_ct_register_font_file(path, scope.0) != 0
}

///|
/// Scan `dir_path` for font files (`.ttf` / `.otf` / `.ttc` / `.woff2`) and
/// register each with CoreText at `scope` (default
/// `CTFontManagerScope::process()`). Returns the number of font files
/// registered (or already registered). Returns `0` if `dir_path` does not
/// exist.
pub fn ct_register_fonts_in_dir(
  dir_path : String,
  scope~ : CTFontManagerScope = CTFontManagerScope::process(),
) -> Int32 {
  objc2_ct_register_fonts_in_dir(dir_path, scope.0)
}
