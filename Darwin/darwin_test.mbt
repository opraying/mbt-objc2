///|
test "Darwin sysctl_string, sysctl_i64, and sysctl_bytes" {
  assert_eq(@Darwin.sysctl_string("kern.ostype"), Some("Darwin"))
  assert_eq(@Darwin.sysctl_string("no.such.sysctl.key.objc2"), None)
  assert_eq(@Darwin.sysctl_string(""), None)

  // 4-byte int32_t sysctl (hw.ncpu) and 8-byte int64_t sysctl (hw.memsize)
  match @Darwin.sysctl_i64("hw.ncpu") {
    Some(n) => assert_true(n > 0L)
    None => fail("expected hw.ncpu to succeed")
  }
  match @Darwin.sysctl_i64("hw.memsize") {
    Some(mem) => assert_true(mem > 0L)
    None => fail("expected hw.memsize to succeed")
  }
  assert_eq(@Darwin.sysctl_i64("no.such.sysctl.key.objc2"), None)
  // A string longer than 8 bytes should not decode as an integer
  assert_eq(@Darwin.sysctl_i64("kern.version"), None)

  // Raw sysctl bytes include trailing NUL for string sysctls
  match @Darwin.sysctl_bytes("kern.ostype") {
    Some(raw) => assert_eq(raw, b"Darwin\x00")
    None => fail("expected sysctl_bytes(kern.ostype) to succeed")
  }
  assert_eq(@Darwin.sysctl_bytes("no.such.sysctl.key.objc2"), None)
}

///|
test "Darwin host_name, host_uuid, executable_path, and uptime_ns" {
  match @Darwin.host_name() {
    Some(name) => assert_true(name.length() > 0)
    None => fail("expected host_name() to succeed")
  }

  match @Darwin.host_uuid() {
    Some(uuid) => assert_eq(uuid.length(), 16)
    None => () // Permitted on non-macOS targets
  }

  match @Darwin.executable_path() {
    Some(path) => assert_true(path.length() > 0 && path.has_prefix("/"))
    None => fail("expected executable_path() to succeed")
  }

  let t0 = @Darwin.uptime_ns()
  let t1 = @Darwin.uptime_ns()
  assert_true(t0 > 0UL)
  assert_true(t1 >= t0)
}

///|
test "Darwin cpu_load_ticks and task_memory_bytes" {
  match @Darwin.cpu_load_ticks() {
    Some((user, system, idle, nice)) =>
      assert_true(user + system + idle + nice > 0UL)
    None => fail("expected cpu_load_ticks() to succeed")
  }

  match @Darwin.task_memory_bytes() {
    Some((phys, virt)) => {
      assert_true(phys > 0UL)
      assert_true(virt > 0UL)
    }
    None => fail("expected task_memory_bytes() to succeed")
  }
}

///|
test "Darwin thread_self_instructions and task_phys_footprint_bytes" {
  let (i0, c0) = @Darwin.thread_self_instructions()
  let mut acc = 0UL
  for k in 0UL..<1000UL {
    acc = acc + (k ^ 0x55UL)
  }
  assert_true(acc > 0UL)
  let (i1, c1) = @Darwin.thread_self_instructions()
  assert_true(i0 > 0UL)
  assert_true(c0 > 0UL)
  assert_true(i1 > i0)
  assert_true(c1 >= c0)

  let fp = @Darwin.task_phys_footprint_bytes()
  assert_true(fp > 0UL)
}

///|
test "Darwin rename_swap and rename_excl round-trip and POSIX error paths" {
  let tmp_dir = @Foundation.ns_temporary_directory()
  let sep = if tmp_dir.has_suffix("/") { "" } else { "/" }
  let tag = @Darwin.uptime_ns().to_string()
  let path_a = "\{tmp_dir}\{sep}objc2_darwin_a_\{tag}.txt"
  let path_b = "\{tmp_dir}\{sep}objc2_darwin_b_\{tag}.txt"
  let path_c = "\{tmp_dir}\{sep}objc2_darwin_c_\{tag}.txt"
  let path_missing = "\{tmp_dir}\{sep}objc2_darwin_missing_\{tag}.txt"

  let fm = @Foundation.NSFileManager::default_manager()
  defer (fm.remove_item_at_path(path_a) catch { _ => () })
  defer (fm.remove_item_at_path(path_b) catch { _ => () })
  defer (fm.remove_item_at_path(path_c) catch { _ => () })

  assert_true(
    @Foundation.NSData::from_bytes(b"alpha").write_to_file(
      path_a,
      atomically=true,
    ),
  )
  assert_true(
    @Foundation.NSData::from_bytes(b"bravo").write_to_file(
      path_b,
      atomically=true,
    ),
  )

  // Atomic swap exchanges file contents.
  @Darwin.rename_swap(path_a, path_b)
  assert_eq(
    @Foundation.NSData::data_with_contents_of_file(path_a).unwrap().to_bytes(),
    b"bravo",
  )
  assert_eq(
    @Foundation.NSData::data_with_contents_of_file(path_b).unwrap().to_bytes(),
    b"alpha",
  )

  // rename_swap with a missing path fails with NSPOSIXErrorDomain / ENOENT (2).
  let swap_err : @Objc2Runtime.CocoaError? = try {
    @Darwin.rename_swap(path_a, path_missing)
    None
  } catch {
    e => Some(e)
  }
  match swap_err {
    Some(e) => {
      assert_eq(e.domain(), "NSPOSIXErrorDomain")
      assert_eq(e.code(), 2L)
    }
    None => fail("expected rename_swap on missing path to raise CocoaError")
  }

  // rename_excl onto an existing destination fails with NSPOSIXErrorDomain / EEXIST (17).
  let excl_exists : @Objc2Runtime.CocoaError? = try {
    @Darwin.rename_excl(path_a, path_b)
    None
  } catch {
    e => Some(e)
  }
  match excl_exists {
    Some(e) => {
      assert_eq(e.domain(), "NSPOSIXErrorDomain")
      assert_eq(e.code(), 17L)
    }
    None => fail("expected rename_excl onto existing file to raise EEXIST")
  }

  // rename_excl onto a fresh destination succeeds and moves the file.
  @Darwin.rename_excl(path_a, path_c)
  assert_true(@Foundation.NSData::data_with_contents_of_file(path_a) is None)
  assert_eq(
    @Foundation.NSData::data_with_contents_of_file(path_c).unwrap().to_bytes(),
    b"bravo",
  )
}
