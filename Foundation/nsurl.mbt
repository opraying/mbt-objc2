///|
/// - **Overlay**: builder-values
///
/// Handwritten NSURL entry points (objc2 `url.rs`). Class constructors,
/// not alloc+init.

///|
/// `fileURLWithPath:`.
pub fn NSURL::from_file_path(path : NSString) -> NSURL {
  NSURL::file_url_with_path(path)
}

///|
/// `fileURLWithPath:isDirectory:`.
pub fn NSURL::from_directory_path(path : NSString) -> NSURL {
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
pub fn NSURL::file_path(path : String) -> NSURL {
  NSURL::file_url_with_path(path)
}

///|
/// Create a directory file URL directly from a MoonBit path `String`.
pub fn NSURL::dir_path(path : String) -> NSURL {
  NSURL::file_url_with_path_is_directory(path, true)
}

///|
/// The URL's path as a MoonBit `String` (`path`), or `None`.
pub fn NSURL::path_str(self : NSURL) -> String? {
  self.path()
}

///|
/// The absolute URL string (`absoluteString`), or `None`.
pub fn NSURL::absolute_str(self : NSURL) -> String? {
  self.absolute_string()
}

///|
/// Look up a cached/filesystem URL resource value by key (`-[NSURL getResourceValue:forKey:error:]`),
/// returning `None` if absent or unreadable.
pub fn NSURL::resource_value(self : NSURL, key : String) -> NSObject? {
  let out : @Objc2Runtime.Out[NSObject] = @Objc2Runtime.Out::new()
  try self.get_resource_value(out, for_key=key) catch {
    _ => None
  } noraise {
    _ => out.val
  }
}

///|
/// `true` when `NSURLIsDirectoryKey` is true for `self`.
pub fn NSURL::is_directory(self : NSURL) -> Bool {
  let key = nsurl_is_directory_key().unwrap_or("NSURLIsDirectoryKey")
  match self.resource_value(key) {
    Some(obj) =>
      match @Objc2Runtime.cast(obj) {
        Some(n) => (n : NSNumber).as_bool()
        None => false
      }
    None => false
  }
}

///|
/// File size in bytes from `NSURLFileSizeKey`, or `None` if unavailable.
pub fn NSURL::file_size(self : NSURL) -> Int64? {
  let key = nsurl_file_size_key().unwrap_or("NSURLFileSizeKey")
  match self.resource_value(key) {
    Some(obj) =>
      match @Objc2Runtime.cast(obj) {
        Some(n) => Some((n : NSNumber).as_i64())
        None => None
      }
    None => None
  }
}

///|
/// Create bookmark bytes for `self` (`-[NSURL bookmarkDataWithOptions:...]`).
///
/// When `security_scope` is `true` (default), tries `NSURLBookmarkCreationWithSecurityScope`
/// (combined with `NSURLBookmarkCreationSecurityScopeAllowOnlyReadAccess` when `read_only`
/// is `true`), and falls back to plain bookmark options if `security_scope` creation fails
/// for a non-sandboxed or unsupported URL (unless `read_only` was explicitly requested).
pub fn NSURL::create_bookmark_data(
  self : NSURL,
  security_scope~ : Bool = true,
  read_only~ : Bool = false,
) -> Bytes raise @Objc2Runtime.CocoaError {
  if security_scope {
    let mut opts = NSURLBookmarkCreationOptions::with_security_scope()
    if read_only {
      opts = opts |
        NSURLBookmarkCreationOptions::security_scope_allow_only_read_access()
    }
    try self.bookmark_data_with_options(options=opts) catch {
      err =>
        if read_only {
          raise err
        } else {
          self.bookmark_data_with_options().to_bytes()
        }
    } noraise {
      data => data.to_bytes()
    }
  } else {
    self.bookmark_data_with_options().to_bytes()
  }
}

///|
/// Resolve bookmark `data` into `(url, is_stale)`, returning `None` if `data`
/// is empty or resolution yields nil.
///
/// When `security_scope` is `true` (default), tries `NSURLBookmarkResolutionWithSecurityScope`
/// and falls back once to plain resolution options if needed.
pub fn NSURL::resolve_bookmark_data(
  data : Bytes,
  security_scope~ : Bool = true,
) -> (NSURL, Bool)? raise @Objc2Runtime.CocoaError {
  if data.length() == 0 {
    return None
  }
  let ns_data = NSData::from_bytes(data)
  let (url_opt, stale) = if security_scope {
    try
      NSURL::url_by_resolving_bookmark_data_options_relative_to_url_bookmark_data_is_stale(
        ns_data,
        options=NSURLBookmarkResolutionOptions::with_security_scope(),
      )
    catch {
      _ =>
        NSURL::url_by_resolving_bookmark_data_options_relative_to_url_bookmark_data_is_stale(
          ns_data,
        )
    } noraise {
      res => res
    }
  } else {
    NSURL::url_by_resolving_bookmark_data_options_relative_to_url_bookmark_data_is_stale(
      ns_data,
    )
  }
  match url_opt {
    Some(url) => Some((url, stale))
    None => None
  }
}

///|
/// Run `f(self)` inside a paired `startAccessingSecurityScopedResource` /
/// `stopAccessingSecurityScopedResource` scope.
pub fn[T] NSURL::with_security_scoped_access(
  self : NSURL,
  f : (NSURL) -> T raise?,
) -> T raise? {
  let started = self.start_accessing_security_scoped_resource()
  defer (if started { self.stop_accessing_security_scoped_resource() })
  f(self)
}
