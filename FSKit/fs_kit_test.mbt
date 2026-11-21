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
  let name = need(@FSKit.FSFileName::name_with_c_string("hello"), "FSFileName")
  assert_eq(need(name.string(), "string").to_str(), "hello")
  assert_eq(need(name.data(), "data").to_bytes(), b"hello")

  let from_str = need(
    @FSKit.FSFileName::name_with_string(@Foundation.NSString::of("caf\u{e9}.txt")),
    "name_with_string",
  )
  // UTF-8 bytes of "café.txt".
  assert_eq(need(from_str.data(), "data").to_bytes(), b"caf\xc3\xa9.txt")

  let from_bytes = need(
    @FSKit.FSFileName::name_with_bytes_length(b"abcdef", 3UL),
    "name_with_bytes_length",
  )
  assert_eq(need(from_bytes.string(), "string").to_str(), "abc")

  let from_data = need(
    @FSKit.FSFileName::name_with_data(
      need(@Foundation.NSData::from_bytes(b"x.y"), "NSData"),
    ),
    "name_with_data",
  )
  assert_eq(need(from_data.string(), "string").to_str(), "x.y")
  assert_true(from_data == need(@FSKit.FSFileName::name_with_c_string("x.y"), "eq"))
  assert_true(from_data != name)
}

///|
test "FSItemAttributes setters mark attributes valid" {
  let attrs = need(@FSKit.FSItemAttributes::new(), "FSItemAttributes")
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

  let req = need(@FSKit.FSItemGetAttributesRequest::new(), "GetAttributesRequest")
  req.set_wanted_attributes(@FSKit.FSItemAttribute::size() | @FSKit.FSItemAttribute::mode())
  assert_true(req.is_attribute_wanted(@FSKit.FSItemAttribute::size()))
  assert_true(req.is_attribute_wanted(@FSKit.FSItemAttribute::mode()))
  assert_false(req.is_attribute_wanted(@FSKit.FSItemAttribute::uid()))
  assert_eq(req.wanted_attributes().bits(), 66L)
}

///|
test "FSStatFSResult initWithFileSystemTypeName: and counters" {
  let st = need(
    need(@FSKit.FSStatFSResult::alloc(), "alloc").init_with_file_system_type_name(
      @Foundation.NSString::of("mbtfs"),
    ),
    "FSStatFSResult",
  )
  assert_eq(need(st.file_system_type_name(), "type name").to_str(), "mbtfs")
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
  let ready = need(@FSKit.FSContainerStatus::ready(), "ready")
  assert_eq(ready.state(), @FSKit.FSContainerStateReady)
  assert_true(ready.status() is None)
  assert_eq(need(@FSKit.FSContainerStatus::active(), "active").state(), @FSKit.FSContainerStateActive)
  let err = need(
    @Foundation.NSError::new(
      @FSKit.FSErrorResourceDamaged,
      @Foundation.NSString::of("FSKitTestDomain"),
    ),
    "NSError",
  )
  let blocked = need(@FSKit.FSContainerStatus::blocked_with_status(err), "blocked")
  assert_eq(blocked.state(), @FSKit.FSContainerStateBlocked)
  assert_eq(need(blocked.status(), "status").code(), 4502L)

  let uuid = need(
    @Foundation.NSUUID::from_string("E621E1F8-C36C-495A-93FC-0C247A3E6E5F"),
    "NSUUID",
  )
  let ident = need(
    need(@FSKit.FSEntityIdentifier::alloc(), "alloc").init_with_uuid(uuid),
    "FSEntityIdentifier",
  )
  assert_eq(
    need(ident.uuid(), "uuid").to_str(),
    "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
  )
  assert_true(ident.qualifier() is None)
  ident.set_qualifier(@Foundation.NSData::from_bytes(b"\x01\x02"))
  assert_eq(need(ident.qualifier(), "qualifier").to_bytes(), b"\x01\x02")

  let range = need(
    @FSKit.FSMetadataRange::range_with_offset_segment_length_segment_count(
      8192L, 4096UL, 3UL,
    ),
    "FSMetadataRange",
  )
  assert_eq(range.start_offset(), 8192L)
  assert_eq(range.segment_length(), 4096UL)
  assert_eq(range.segment_count(), 3UL)

  let caps = need(@FSKit.FSVolumeSupportedCapabilities::new(), "capabilities")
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