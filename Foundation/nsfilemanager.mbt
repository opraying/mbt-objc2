///|
/// - **Overlay**: builder-values
///
/// Handwritten NSFileManager cover. `BOOL *isDirectory` is a typed out
/// (the generated method already returns `(exists, is_dir)`).

///|
/// The shared file manager (`defaultManager`).
pub fn NSFileManager::default() -> NSFileManager {
  NSFileManager::default_manager()
}

///|
/// Returns `(exists, is_directory)` for `path`.
pub fn NSFileManager::exists_is_directory(
  self : NSFileManager,
  path : String,
) -> (Bool, Bool) {
  let (exists, is_dir) = self.file_exists_at_path_is_directory(path)
  (exists, exists && is_dir)
}
