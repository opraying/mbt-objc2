// Bundles.
// Upstream cases are named "<rust file>: <rust test>".

///|
test "bundle: safari_executable_url" {
  let path = port_dir_url("/Applications/Safari.app")
  let bundle = need(
    @CoreFoundation.cf_bundle_create(@CoreFoundation.cf_null(), path.raw()),
    "Safari not present")
  let exe = need(
    @CoreFoundation.cf_bundle_copy_executable_url(bundle.raw()),
    "executable")
  let abs = port_absolute(exe.raw())
  assert_eq(
    port_fs_path(abs.raw(), @CoreFoundation.kCFURLPOSIXPathStyle),
    Some("/Applications/Safari.app/Contents/MacOS/Safari"),
  )
  abs.release_now()
  exe.release_now()
  bundle.release_now()
}

///|
test "bundle: safari_private_frameworks_url" {
  let path = port_dir_url("/Applications/Safari.app")
  let bundle = need(
    @CoreFoundation.cf_bundle_create(@CoreFoundation.cf_null(), path.raw()),
    "Safari not present")
  let fw = need(
    @CoreFoundation.cf_bundle_copy_private_frameworks_url(bundle.raw()),
    "frameworks")
  let abs = port_absolute(fw.raw())
  assert_eq(
    port_fs_path(abs.raw(), @CoreFoundation.kCFURLPOSIXPathStyle),
    Some("/Applications/Safari.app/Contents/Frameworks"),
  )
  abs.release_now()
  fw.release_now()
  bundle.release_now()
}

///|
test "bundle: non_existent_bundle" {
  let path = port_dir_url("/usr/local/non_existent")
  let bundle = @CoreFoundation.cf_bundle_create(
    @CoreFoundation.cf_null(),
    path.raw(),
  )
  assert_true(bundle is None)
}

///|
test "bundle: main" {
  // std::env::current_exe has no MoonBit counterpart: check the main bundle's
  // executable is an absolute file whose parent is the bundle URL.
  let bundle = @CoreFoundation.cf_bundle_get_main_bundle()
  assert_false(@Objc2Runtime.cftype_is_null(bundle))
  let exe = need(
    @CoreFoundation.cf_bundle_copy_executable_url(bundle),
    "executable")
  let exe_path = need(port_file_path(exe.raw()), "exe path")
  assert_eq(exe_path[0], b'/')
  let parent = need(
    @CoreFoundation.cfurl_create_copy_deleting_last_path_component(
      @CoreFoundation.cf_null(),
      exe.raw(),
    ),
    "parent")
  let dir = need(@CoreFoundation.cf_bundle_copy_bundle_url(bundle), "dir")
  assert_eq(
    port_strip_slash(need(port_file_path(parent.raw()), "parent path")),
    port_strip_slash(need(port_file_path(dir.raw()), "dir path")),
  )
  assert_true(exe_path.length() > 1)
  parent.release_now()
  exe.release_now()
  dir.release_now()
}

// ------------------------------------------------- __cf_macros/cf_dictionary.rs