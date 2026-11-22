///|
/// Black-box FSKit. Upstream `tests/version_string.rs` reads the
/// `FSKitVersionString` C array (`fs_kit_version_string()`, the bytes up to
/// the NUL) alongside `FSKitVersionNumber`. Offline value objects: `FSFileName`,
/// `FSItemAttributes`, `FSItemGetAttributesRequest`, `FSStatFSResult`,
/// `FSContainerStatus`, `FSEntityIdentifier`, `FSMetadataRange`,
/// `FSVolumeSupportedCapabilities`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "FSKitVersionNumber (version_string.rs)" {
  // FSKit is macOS-only; elsewhere the symbol is absent.
  guard @Objc2Runtime.symbol_available(b"FSKitVersionNumber") else { return }
  assert_true(@FSKit.fs_kit_version_number() > 0.0)
}

///|
test "FSFileName from C string, bytes, NSString, and NSData" {
  let name = @FSKit.FSFileName::name_with_c_string("hello")
  assert_eq(need(name.string(), "string"), "hello")
  assert_eq(name.data().to_bytes(), b"hello")

  let from_str = @FSKit.FSFileName::name_with_string("caf\u{e9}.txt")
  // UTF-8 bytes of "café.txt".
  assert_eq(from_str.data().to_bytes(), b"caf\xc3\xa9.txt")

  let from_bytes = @FSKit.FSFileName::name_with_bytes(b"abcdef", length=3UL)
  assert_eq(need(from_bytes.string(), "string"), "abc")

  let from_data = @FSKit.FSFileName::name_with_data(
      @Foundation.NSData::from_bytes(b"x.y"),
    )
  assert_eq(need(from_data.string(), "string"), "x.y")
  assert_true(from_data == @FSKit.FSFileName::name_with_c_string("x.y"))
  assert_true(from_data != name)
}

///|
test "FSItemAttributes setters mark attributes valid" {
  let attrs = @FSKit.FSItemAttributes::new()
  assert_false(attrs.is_valid(@FSKit.FSItemAttribute::size()))
  attrs.set_uid(501)
  attrs.set_gid(20)
  attrs.set_mode(0o644)
  attrs.set_type(@FSKit.FSItemTypeFile)
  attrs.set_link_count(1)
  attrs.set_size(4096UL)
  attrs.set_alloc_size(8192UL)
  attrs.set_file_id(42UL)
  attrs.set_parent_id(@FSKit.FSItemIDRootDirectory)
  assert_eq(attrs.uid(), 501)
  assert_eq(attrs.gid(), 20)
  assert_eq(attrs.mode(), 0o644)
  assert_eq(attrs.type_(), @FSKit.FSItemTypeFile)
  assert_eq(attrs.link_count(), 1)
  assert_eq(attrs.size(), 4096UL)
  assert_eq(attrs.alloc_size(), 8192UL)
  assert_eq(attrs.file_id(), 42UL)
  assert_eq(attrs.parent_id(), 2UL)
  assert_true(attrs.is_valid(@FSKit.FSItemAttribute::uid()))
  assert_true(attrs.is_valid(@FSKit.FSItemAttribute::size()))
  assert_true(attrs.is_valid(@FSKit.FSItemAttribute::parent_id()))
  assert_false(attrs.is_valid(@FSKit.FSItemAttribute::flags()))
  attrs.invalidate_all_properties()
  assert_false(attrs.is_valid(@FSKit.FSItemAttribute::uid()))
  assert_false(attrs.is_valid(@FSKit.FSItemAttribute::size()))

  let req = @FSKit.FSItemGetAttributesRequest::new()
  req.set_wanted_attributes(@FSKit.FSItemAttribute::size() | @FSKit.FSItemAttribute::mode())
  assert_true(req.is_attribute_wanted(@FSKit.FSItemAttribute::size()))
  assert_true(req.is_attribute_wanted(@FSKit.FSItemAttribute::mode()))
  assert_false(req.is_attribute_wanted(@FSKit.FSItemAttribute::uid()))
  assert_eq(req.wanted_attributes().bits(), 66L)
}

///|
test "FSStatFSResult initWithFileSystemTypeName: and counters" {
  let st = @FSKit.FSStatFSResult::alloc().init_with_file_system_type_name(
      @Foundation.NSString::of("mbtfs"),
    )
  assert_eq(st.file_system_type_name(), "mbtfs")
  st.set_block_size(4096L)
  st.set_io_size(65536L)
  st.set_total_blocks(1000UL)
  st.set_free_blocks(250UL)
  st.set_available_blocks(200UL)
  st.set_used_blocks(750UL)
  st.set_total_files(64UL)
  st.set_free_files(10UL)
  st.set_file_system_sub_type(3L)
  assert_eq(st.block_size(), 4096L)
  assert_eq(st.io_size(), 65536L)
  assert_eq(st.total_blocks(), 1000UL)
  assert_eq(st.free_blocks(), 250UL)
  assert_eq(st.available_blocks(), 200UL)
  assert_eq(st.used_blocks(), 750UL)
  assert_eq(st.total_files(), 64UL)
  assert_eq(st.free_files(), 10UL)
  assert_eq(st.file_system_sub_type(), 3L)
}

///|
test "FSContainerStatus, FSEntityIdentifier, FSMetadataRange, capabilities" {
  let ready = @FSKit.FSContainerStatus::ready()
  assert_eq(ready.state(), @FSKit.FSContainerStateReady)
  assert_true(ready.status() is None)
  assert_eq(@FSKit.FSContainerStatus::active().state(), @FSKit.FSContainerStateActive)
  let err = @Foundation.NSError::new(
      @FSKit.FSErrorResourceDamaged,
      @Foundation.NSString::of("FSKitTestDomain"),
    )
  let blocked = @FSKit.FSContainerStatus::blocked_with_status(err)
  assert_eq(blocked.state(), @FSKit.FSContainerStateBlocked)
  assert_eq(need(blocked.status(), "status").code(), 4502L)

  let uuid = need(
    @Foundation.NSUUID::from_string("E621E1F8-C36C-495A-93FC-0C247A3E6E5F"),
    "NSUUID",
  )
  let ident = @FSKit.FSEntityIdentifier::alloc().init_with_uuid(uuid)
  assert_eq(
    ident.uuid().to_str(),
    "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
  )
  assert_true(ident.qualifier() is None)
  ident.set_qualifier(Some(@Foundation.NSData::from_bytes(b"\x01\x02")))
  assert_eq(need(ident.qualifier(), "qualifier").to_bytes(), b"\x01\x02")

  let range = @FSKit.FSMetadataRange::range_with_offset(
      8192L,
      segment_length=4096UL,
      segment_count=3UL,
    )
  assert_eq(range.start_offset(), 8192L)
  assert_eq(range.segment_length(), 4096UL)
  assert_eq(range.segment_count(), 3UL)

  let caps = @FSKit.FSVolumeSupportedCapabilities::new()
  caps.set_supports_symbolic_links(true)
  caps.set_supports_hard_links(false)
  caps.set_case_format(@FSKit.FSVolumeCaseFormatInsensitiveCasePreserving)
  assert_true(caps.supports_symbolic_links())
  assert_false(caps.supports_hard_links())
  assert_eq(caps.case_format(), 2L)
}

///|
test "FSKit enum values match the SDK headers" {
  assert_eq(@FSKit.FSItemIDInvalid, 0UL)
  assert_eq(@FSKit.FSItemIDParentOfRoot, 1UL)
  assert_eq(@FSKit.FSItemIDRootDirectory, 2UL)
  assert_eq(@FSKit.FSItemAttribute::inhibit_kernel_offloaded_io().bits(), (1L << 17))
  assert_eq(@FSKit.FSItemTypeSocket, 7L)
  assert_eq(@FSKit.FSErrorModuleLoadFailed, 4500L)
  assert_eq(@FSKit.FSMatchResultUsable, 3L)
  assert_eq(@FSKit.FSAccessMask::take_ownership().bits(), 8192L)
}
///|
test "FSKitVersionString (version_string.rs)" {
  let v = @FSKit.fs_kit_version_string()
  assert_true(v.length() > 0)
}