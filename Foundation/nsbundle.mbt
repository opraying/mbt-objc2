///|
/// - **Overlay**: builder-values
///
/// Handwritten NSBundle entry points (objc2 `bundle.rs`).

///|
/// Read a string key from `infoDictionary` using checked `@Objc2Runtime.cast`.
fn NSBundle::info_string(self : NSBundle, key : String) -> NSString? {
  match self.info_dictionary() {
    None => None
    Some(info) =>
      match info.object_for_key(NSString::of(key)) {
        None => None
        Some(v) => @Objc2Runtime.cast(v)
      }
  }
}

///|
/// `infoDictionary` → `CFBundleName`. Missing or non-string → `None`.
pub fn NSBundle::name(self : NSBundle) -> NSString? {
  self.info_string("CFBundleName")
}

///|
/// `infoDictionary` → `CFBundleName` as a MoonBit `String`.
pub fn NSBundle::name_string(self : NSBundle) -> String? {
  self.name().map(fn(s) { s.to_string() })
}

///|
/// `-[NSBundle bundleIdentifier]` as a MoonBit `String`.
pub fn NSBundle::bundle_id(self : NSBundle) -> String? {
  self.bundle_identifier().map(fn(s) { s.to_string() })
}

///|
/// `infoDictionary` → `CFBundleShortVersionString` as a MoonBit `String`.
pub fn NSBundle::short_version(self : NSBundle) -> String? {
  self.info_string("CFBundleShortVersionString").map(fn(s) { s.to_string() })
}

///|
/// `infoDictionary` → `CFBundleVersion` as a MoonBit `String`.
pub fn NSBundle::build_version(self : NSBundle) -> String? {
  self.info_string("CFBundleVersion").map(fn(s) { s.to_string() })
}

///|
/// `-[NSBundle pathForResource:ofType:]` accepting MoonBit `String` arguments.
pub fn NSBundle::path_for_resource_string(
  self : NSBundle,
  name : String,
  of_type? : String,
) -> String? {
  self
    .path_for_resource_of_type(
      name=NSString::of(name),
      ext?=of_type.map(NSString::of),
    )
    .map(fn(s) { s.to_string() })
}