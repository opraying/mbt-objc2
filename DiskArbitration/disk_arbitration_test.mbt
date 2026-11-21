///|
/// Black-box DiskArbitration. No upstream `#[test]`; `src/error.rs` is
/// the DAReturn wrapper only (kDAReturn* come from the objc2 cover, not the
/// header emit). DASession / DAApprovalSession create, DADissenter status
/// round-trip, and a read-only DADisk for the root volume (BSD name,
/// whole disk, description dictionary). No mount / unmount / claim.
/// Skips: none in generate.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "DASession and DADissenter" {
  let session = need(
    @DiskArbitration.adopt_dasession_retained(
      @DiskArbitration.da_session_create(@CoreFoundation.cf_null()),
    ),
    "DASessionCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(@DiskArbitration.dasession_as_cftype(session.raw())),
    @DiskArbitration.da_session_get_type_id(),
  )
  let reason = need(@CoreFoundation.cf_string_from_utf8(b"objc2-test"), "reason")
  let dissenter = need(
    @DiskArbitration.adopt_dadissenter(
      @DiskArbitration.da_dissenter_create(@CoreFoundation.cf_null(), 0, Some(reason.raw())),
    ),
    "DADissenterCreate",
  )
  assert_eq(@DiskArbitration.da_dissenter_get_status(dissenter), 0)
  let status_s = @DiskArbitration.da_dissenter_get_status_string(dissenter).unwrap()
  assert_eq(@CoreFoundation.cfstring_length(status_s), 10L)
  assert_eq(@CoreFoundation.cfstring_to_string(status_s), "objc2-test")
  // DADissenter is not an IsCFType opaque: release by hand.
  @CoreFoundation.cf_release_now(@DiskArbitration.dadissenter_as_cftype(dissenter))
}
///|
fn bytes_str(b : Bytes) -> String {
  let sb = StringBuilder()
  for x in b {
    sb.write_char(x.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
test "DAApprovalSession type id" {
  let s = need(
    @DiskArbitration.adopt_daapprovalsession_retained(
      @DiskArbitration.da_approval_session_create(@CoreFoundation.cf_null()),
    ),
    "DAApprovalSessionCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(s.as_cftype()),
    @DiskArbitration.da_approval_session_get_type_id(),
  )
  // DiskArbitration backs approval sessions with the DASession class.
  assert_eq(
    @DiskArbitration.da_approval_session_get_type_id(),
    @DiskArbitration.da_session_get_type_id(),
  )
  s.release_now()
}

///|
test "DADisk for root volume: BSD name, whole disk, description" {
  let session = need(
    @DiskArbitration.adopt_dasession_retained(
      @DiskArbitration.da_session_create(@CoreFoundation.cf_null()),
    ),
    "DASessionCreate",
  )
  let root = need(@CoreFoundation.cf_url_from_file_path(b"/", is_directory=true), "root url")
  let disk = need(
    @DiskArbitration.adopt_dadisk_retained(
      @DiskArbitration.da_disk_create_from_volume_path(
        @CoreFoundation.cf_null(),
        session.raw(),
        root.raw(),
      ),
    ),
    "DADiskCreateFromVolumePath",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(disk.as_cftype()),
    @DiskArbitration.da_disk_get_type_id(),
  )
  let bsd = bytes_str(@DiskArbitration.da_disk_get_bsd_name(disk.raw()))
  assert_true(bsd.has_prefix("disk"))

  // Same BSD name through DADiskCreateFromBSDName.
  let again = need(
    @DiskArbitration.adopt_dadisk_retained(
      @DiskArbitration.da_disk_create_from_bsd_name(
        @CoreFoundation.cf_null(),
        session.raw(),
        bsd,
      ),
    ),
    "DADiskCreateFromBSDName",
  )
  assert_eq(bytes_str(@DiskArbitration.da_disk_get_bsd_name(again.raw())), bsd)

  let whole = need(
    @DiskArbitration.adopt_dadisk_retained(
      @DiskArbitration.da_disk_copy_whole_disk(disk.raw()),
    ),
    "DADiskCopyWholeDisk",
  )
  let whole_bsd = bytes_str(@DiskArbitration.da_disk_get_bsd_name(whole.raw()))
  assert_true(whole_bsd.has_prefix("disk"))
  assert_true(bsd.has_prefix(whole_bsd))

  let desc = need(
    @DiskArbitration.da_disk_copy_description(disk.raw()),
    "DADiskCopyDescription",
  )
  assert_true(@CoreFoundation.cf_dictionary_count(desc.raw()) > 0L)
  let path_key = need(
    @DiskArbitration.k_da_disk_description_volume_path_key(),
    "kDADiskDescriptionVolumePathKey",
  )
  let path = need(@CoreFoundation.cf_dictionary_get(desc.raw(), path_key), "volume path")
  assert_eq(@CoreFoundation.cf_url_string(path), "file:///")
  let bsd_key = need(
    @DiskArbitration.k_da_disk_description_media_bsd_name_key(),
    "kDADiskDescriptionMediaBSDNameKey",
  )
  let bsd_val = need(@CoreFoundation.cf_dictionary_get(desc.raw(), bsd_key), "bsd name")
  assert_eq(@CoreFoundation.cfstring_to_string(bsd_val), bsd)
  whole.release_now()
  again.release_now()
  disk.release_now()
  session.release_now()
}

///|
test "DiskArbitration constants" {
  assert_eq(@DiskArbitration.kDADiskUnmountOptionForce, 0x80000U)
  assert_eq(@DiskArbitration.kDADiskMountOptionNoFollow, 2U)
  let key = need(
    @DiskArbitration.k_da_disk_description_volume_name_key(),
    "kDADiskDescriptionVolumeNameKey",
  )
  assert_eq(@CoreFoundation.cfstring_to_string(key), "DAVolumeName")
}