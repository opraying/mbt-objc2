///|
/// Handwritten NSURL entry points (objc2 `url.rs`). Class constructors,
/// not alloc+init.

///|
/// `fileURLWithPath:`.
pub fn NSURL::from_file_path(path : NSString) -> NSURL? {
  NSURL::file_url_with_path(path)
}

///|
/// `fileURLWithPath:isDirectory:`.
pub fn NSURL::from_directory_path(path : NSString) -> NSURL? {
  NSURL::file_url_with_path_is_directory(path, true)
}

///|
/// `URLWithString:`.
pub fn NSURL::from_str(url_string : NSString) -> NSURL? {
  NSURL::url_with_string(url_string)
}

///|
/// Parse a URL directly from a MoonBit `String`.
pub fn NSURL::parse(url : String) -> NSURL? {
  NSURL::url_with_string(url)
}

///|
/// Create a file URL directly from a MoonBit filesystem path `String`.
pub fn NSURL::file_path(path : String) -> NSURL? {
  NSURL::file_url_with_path(path)
}

///|
/// Create a directory file URL directly from a MoonBit path `String`.
pub fn NSURL::dir_path(path : String) -> NSURL? {
  NSURL::file_url_with_path_is_directory(path, true)
}

///|
/// The URL's path as a MoonBit `String` (`path`), or `None`.
pub fn NSURL::path_str(self : NSURL) -> String? {
  match self.path() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// The absolute URL string (`absoluteString`), or `None`.
pub fn NSURL::absolute_str(self : NSURL) -> String? {
  match self.absolute_string() {
    Some(s) => Some(s.to_str())
    None => None
  }
}
