// URLs and URL sessions.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "url: from_string" {
  let url = need(
    @CoreFoundation.cf_url_from_string("https://example.com/xyz"),
    "url",
  )
  assert_eq(port_file_path(url.raw()), Some(b"/xyz"))
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "https://example.com/xyz")
  // Invalid.
  assert_true(@CoreFoundation.cf_url_from_string("\u{0}") is None)
  // Also invalid.
  assert_true(
    @CoreFoundation.cf_url_from_string("http://example.com/%a") is None,
  )
  // Though from_str_unchecked (CFURLCreateWithBytes) succeeds.
  let url = need(port_url_unchecked(b"http://example.com/%a"), "unchecked")
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "http://example.com/%25a")
  assert_eq(port_file_path(url.raw()), Some(b"/%a"))
  let url = need(port_url_unchecked(b"/\x00a\x00"), "nul")
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "/%00a%00")
  assert_eq(port_file_path(url.raw()), None)
}

///|
test "url: to_string_may_extra_percent_encode" {
  let url = need(@CoreFoundation.cf_url_from_string("["), "url")
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "%5B")
}

///|
test "url: invalid_with_nul_bytes" {
  // macOS >= 12: CFURLCreateWithBytes rejects interior NULs.
  assert_true(port_url_unchecked(b"a\x00aaaaaa") is None)
}

///|
test "url: to_from_path" {
  let url = need(port_url_path(b"/"), "/")
  assert_eq(port_file_path(url.raw()), Some(b"/"))
  let url = need(port_url_path(b"/abc/def"), "file")
  assert_eq(port_file_path(url.raw()), Some(b"/abc/def"))
  let url = need(port_url_path(b"/abc/def", dir=true), "dir")
  // objc2 expects "/abc/def/"; macOS 27 CF drops the trailing slash from the
  // file-system representation but keeps the URL a directory URL.
  port_one_of(port_file_path(url.raw()), [b"/abc/def/", b"/abc/def"])
  assert_true(@CoreFoundation.cfurl_has_directory_path(url.raw()))
  // Relative: resolved against the current directory.
  let url = need(port_url_path(b"relative.txt"), "relative")
  let p = port_ascii(need(port_file_path(url.raw()), "relative path"))
  assert_true(p.has_prefix("/"))
  assert_true(p.has_suffix("/relative.txt"))
  let abs = port_absolute(url.raw())
  assert_eq(port_ascii(need(port_file_path(abs.raw()), "abs")), p)
  let utf8 = b"/with space and w\xc3\xa9ird UTF-8 chars: \xf0\x9f\x98\x80"
  let url = need(port_url_path(utf8), "utf8")
  assert_eq(port_file_path(url.raw()), Some(utf8))
}

///|
test "url: invalid_path" {
  assert_true(port_url_path(b"") is None)
  assert_true(port_url_path(b"/\x00/a") is None)
}

///|
test "url: from_dir_strips_dot" {
  let url = need(port_url_path(b"/Library/.", dir=true), "dir")
  // objc2 expects "/Library/"; macOS 27 CF keeps the "/." component.
  port_one_of(port_file_path(url.raw()), [b"/Library/", b"/Library/."])
  assert_true(@CoreFoundation.cfurl_has_directory_path(url.raw()))
}

///|
test "url: path_with_trailing_nul" {
  let url = need(port_url_path(b"/abc/def\x00\x00\x00"), "url")
  assert_eq(port_file_path(url.raw()), Some(b"/abc/def"))
  assert_eq(
    port_fs_path(url.raw(), @CoreFoundation.kCFURLPOSIXPathStyle),
    Some("/abc/def"),
  )
  // HFS path style is macOS-only; iOS-family CF returns NULL.
  match port_fs_path(url.raw(), @CoreFoundation.kCFURLHFSPathStyle) {
    Some(hfs) => assert_true(hfs.has_suffix(":abc:def"))
    None => ()
  }
  assert_eq(
    port_fs_path(url.raw(), @CoreFoundation.kCFURLWindowsPathStyle),
    Some("\\abc\\def"),
  )
}

///|
test "url: path_with_base" {
  let base = need(port_url_path(b"/abc/", dir=true), "base")
  let url = port_url_relative(b"def", base.raw())
  assert_eq(port_file_path(url.raw()), Some(b"/abc/def"))
  let url = port_url_relative(b"def/", base.raw())
  // objc2 expects "/abc/def/"; macOS 27 CF drops the trailing slash.
  port_one_of(port_file_path(url.raw()), [b"/abc/def/", b"/abc/def"])
  let url = port_url_relative(b"/def", base.raw())
  assert_eq(port_file_path(url.raw()), Some(b"/def"))
}

///|
test "url: path_invalid_utf8" {
  // Current directory, via a relative path (std::env::current_dir).
  let rel = need(port_url_path(b"x"), "x")
  let cwd_x = need(port_file_path(rel.raw()), "cwd/x")
  let cwd = cwd_x[0:cwd_x.length() - 2].to_owned()
  // Non-root path.
  let url = need(port_url_path(b"abc\xd4def/xyz"), "non-root")
  // objc2 gets current_dir() back ("Huh?"); macOS 27 CF fails instead.
  let p = port_file_path(url.raw())
  assert_true(p is None || p == Some(cwd))
  assert_eq(port_fs_path(url.raw(), @CoreFoundation.kCFURLPOSIXPathStyle), None)
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "abc%D4def/xyz")
  assert_eq(port_url_copy_path(url.raw()), Some("abc%D4def/xyz"))
  // Root path with a lone invalid byte.
  let root = need(port_url_path(b"/\xf8a/b/c"), "root")
  assert_eq(port_file_path(root.raw()), Some(b"/\xf8a/b/c"))
  assert_eq(@CoreFoundation.cf_url_string(root.raw()), "file:///%F8a/b/c")
  assert_eq(port_url_copy_path(root.raw()), Some("/%F8a/b/c"))
  // Joined paths.
  let url = port_url_relative(b"sub\xd4/%D4", root.raw())
  assert_eq(port_file_path(url.raw()), None)
  assert_eq(@CoreFoundation.cf_url_string(url.raw()), "sub%D4/%25D4")
  assert_eq(port_url_copy_path(url.raw()), Some("sub%D4/%25D4"))
  let abs = port_absolute(url.raw())
  assert_eq(port_file_path(abs.raw()), None)
  assert_eq(
    @CoreFoundation.cf_url_string(abs.raw()),
    "file:///%F8a/b/sub%D4/%25D4",
  )
  assert_eq(port_url_copy_path(abs.raw()), Some("/%F8a/b/sub%D4/%25D4"))
}

///|
test "url: path_percent_encoded" {
  let url = need(port_url_path(b"/%D4"), "d4")
  assert_eq(port_url_copy_path(url.raw()), Some("/%25D4"))
  assert_eq(port_file_path(url.raw()), Some(b"/%D4"))
  let url = need(port_url_path(b"/%invalid"), "invalid")
  assert_eq(port_url_copy_path(url.raw()), Some("/%25invalid"))
  assert_eq(port_file_path(url.raw()), Some(b"/%invalid"))
}

///|
test "url: path_percent_encoded_eq" {
  let normal = need(port_url_path(b"\xf8"), "normal")
  let percent = need(port_url_path(b"%F8"), "percent")
  // Not equal, even though the filesystem may consider these paths equal.
  assert_true(normal != percent)
}

// ------------------------------------------------------------ uuid.rs
