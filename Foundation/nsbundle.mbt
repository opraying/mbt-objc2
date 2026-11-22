///|
/// Handwritten NSBundle entry points (objc2 `bundle.rs`).

///|
/// `infoDictionary` → `CFBundleName`. Missing or empty dict → None.
pub fn NSBundle::name(self : NSBundle) -> NSString? {
  match self.info_dictionary() {
    None => None
    Some(info) =>
      match NSString::from_utf8(b"CFBundleName") {
        None => None
        Some(key) =>
          match info.object_for_key(key) {
            None => None
            Some(v) => Some(NSString::from_object(v.as_object()))
          }
      }
  }
}