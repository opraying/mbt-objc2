///|
/// Idiomatic MoonBit `String` covers for `UTType` (`UniformTypeIdentifiers`).

///|
/// Look up a `UTType` by identifier string (e.g. `"public.json"`), wrapping `+[UTType typeWithIdentifier:]`.
pub fn UTType::from_identifier(identifier : String) -> UTType? {
  UTType::type_with_identifier(@Foundation.NSString::of(identifier))
}

///|
/// Look up a `UTType` by filename extension (e.g. `"png"`), wrapping `+[UTType typeWithFilenameExtension:]`.
pub fn UTType::from_extension(ext : String) -> UTType? {
  UTType::type_with_filename_extension(@Foundation.NSString::of(ext))
}

///|
/// Look up a `UTType` by MIME type (e.g. `"text/plain"`), wrapping `+[UTType typeWithMIMEType:]`.
pub fn UTType::from_mime_type(mime_type : String) -> UTType? {
  UTType::type_with_mime_type(@Foundation.NSString::of(mime_type))
}

///|
/// Identifier of this `UTType` as a MoonBit `String` (`-[UTType identifier]`).
pub fn UTType::identifier_str(self : UTType) -> String {
  match self.identifier() {
    Some(s) => s.to_str()
    None => ""
  }
}

///|
/// Preferred filename extension as a MoonBit `String` (`-[UTType preferredFilenameExtension]`).
pub fn UTType::preferred_filename_extension_str(self : UTType) -> String? {
  match self.preferred_filename_extension() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Preferred MIME type as a MoonBit `String` (`-[UTType preferredMIMEType]`).
pub fn UTType::preferred_mime_type_str(self : UTType) -> String? {
  match self.preferred_mime_type() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Localized user-facing description as a MoonBit `String` (`-[UTType localizedDescription]`).
pub fn UTType::localized_description_str(self : UTType) -> String? {
  match self.localized_description() {
    Some(s) => Some(s.to_str())
    None => None
  }
}
