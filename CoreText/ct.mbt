///|
/// Handwritten CoreText entry points. objc2 extra rust is only
/// `thread_safety.rs` (Send/Sync assertions). Owned (Create / Copy) results
/// are `CFRetained`.

///|
/// GC-managed `CFRetained[CTFont]` (`CTFontCreateWithName`, `matrix` NULL).
pub fn ct_font_with_name(
  name : String,
  size : Double,
) -> @Objc2Runtime.CFRetained[CTFont]? {
  let cf_name = match @Objc2Runtime.cfstring_from_string(name) {
    Some(s) => s
    None => return None
  }
  @Objc2Runtime.CFRetained::adopt(
    ct_font_create_with_name(cf_name.raw(), size, None),
  )
}

///|
/// Copy and convert a font's family name to a MoonBit `String` without leaking
/// the `+1` `CFStringRef` returned by `CTFontCopyFamilyName`.
pub fn ct_font_family_name_str(font : CTFont) -> String {
  match ct_font_copy_family_name(font) {
    Some(cf) => @Objc2Runtime.cfstring_to_string(cf.raw())
    None => ""
  }
}
