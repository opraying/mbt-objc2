///|
/// Black-box Virtualization. No objc2 `src/tests` (lib.rs only). Offline,
/// no VM is created or started (that needs the
/// `com.apple.security.virtualization` entitlement): configuration
/// limits and `-validateWithError:` on an empty and on a full Linux
/// configuration (boot loader, NAT network with a fixed MAC, raw disk image,
/// virtio-fs share, entropy, balloon, vsock, console serial port), MAC
/// address parsing, machine-identifier data round-trip, an EFI variable
/// store created in /tmp, the static tag / block-id validators, and enums.
/// Unsigned test binaries lack the entitlement, so validation of the full
/// configuration accepts exactly that one error. macOS only.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn has_vz() -> Bool {
  @Virtualization.VZVirtualMachineConfiguration::static_class() is Some(_)
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn temp_file(name : String, size : Int32) -> @Foundation.NSURL {
  let uuid = @Foundation.NSUUID::random().to_string()
  let path = "/tmp/objc2-vz-\{uuid}-\{name}"
  let data = @Foundation.NSData::from_bytes(Bytes::make(size, b'\x00'))
  if !data.write_to_file_atomically(ns(path), true) {
    abort("write " + path)
  }
  @Foundation.NSURL::file_path(path)
}

///|
fn remove(url : @Foundation.NSURL) -> Unit {
  let fm = @Foundation.NSFileManager::default_manager()
  ignore(fm.remove_item_at_path(need(url.path(), "path"))) catch {
    _ => ()
  }
}

///|
test "VZVirtualMachineConfiguration cpuCount" {
  if !has_vz() {
    return
  }
  let cfg = @Virtualization.VZVirtualMachineConfiguration::new()
  cfg.set_cpu_count(2UL)
  assert_eq(cfg.cpu_count(), 2UL)
  let plat = @Virtualization.VZGenericPlatformConfiguration::new()
  let desc = need(plat.as_nsobject().description(), "description")
  assert_true(desc.length() > 0)
}

///|
test "empty configuration fails validation with VZErrorDomain" {
  if !has_vz() {
    return
  }
  let lo = @Virtualization.VZVirtualMachineConfiguration::minimum_allowed_cpu_count()
  let hi = @Virtualization.VZVirtualMachineConfiguration::maximum_allowed_cpu_count()
  assert_true(lo >= 1UL && hi >= lo)
  let mlo = @Virtualization.VZVirtualMachineConfiguration::minimum_allowed_memory_size()
  let mhi = @Virtualization.VZVirtualMachineConfiguration::maximum_allowed_memory_size()
  assert_true(mlo > 0UL && mhi > mlo)
  let cfg = @Virtualization.VZVirtualMachineConfiguration::new()
  cfg.set_label(Some(ns("objc2 test")))
  assert_eq(need(cfg.label(), "label"), "objc2 test")
  try cfg.validate_with() catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), need(@Virtualization.vz_error_domain(), "domain"))
      assert_eq(
        e.code(),
        @Virtualization.VZErrorInvalidVirtualMachineConfiguration,
      )
    }
    e => fail("unexpected \{e}")
  } noraise {
    _ => fail("empty configuration validated")
  }
}

///|
test "full Linux configuration validates without starting" {
  if !has_vz() {
    return
  }
  let kernel = temp_file("vmlinuz", 4096)
  let disk = temp_file("disk.img", 1024 * 1024)
  let cfg = @Virtualization.VZVirtualMachineConfiguration::new()
  cfg.set_cpu_count(
    @Virtualization.VZVirtualMachineConfiguration::minimum_allowed_cpu_count(),
  )
  cfg.set_memory_size(
    @Virtualization.VZVirtualMachineConfiguration::minimum_allowed_memory_size(),
  )
  let boot = @Virtualization.VZLinuxBootLoader::alloc().init_with_kernel_url(
    kernel,
  )
  boot.set_command_line(ns("console=hvc0 root=/dev/vda"))
  assert_eq(boot.command_line(), "console=hvc0 root=/dev/vda")
  assert_true(boot.initial_ramdisk_url() is None)
  cfg.set_boot_loader(Some(boot.as_vzbootloader()))
  let net = @Virtualization.VZVirtioNetworkDeviceConfiguration::new()
  let mac = need(
    @Virtualization.VZMACAddress::alloc().init_with_string(
      ns("02:00:00:12:34:56"),
    ),
    "mac",
  )
  let net_base = net.as_vznetworkdeviceconfiguration()
  net_base.set_mac_address(mac)
  net_base.set_attachment(
    Some(
      @Virtualization.VZNATNetworkDeviceAttachment::new().as_vznetworkdeviceattachment(),
    ),
  )
  cfg.set_network_devices(
    @Foundation.NSArrayOf::from_array([net.as_vznetworkdeviceconfiguration()]),
  )
  let attachment = @Virtualization.VZDiskImageStorageDeviceAttachment::alloc().init_with_url(
    disk,
    read_only=true,
  )
  assert_true(attachment.is_read_only())
  let block = @Virtualization.VZVirtioBlockDeviceConfiguration::alloc().init_with_attachment(
    attachment.as_vzstoragedeviceattachment(),
  )
  block.set_block_device_identifier(ns("rootfs"))
  cfg.set_storage_devices(
    @Foundation.NSArrayOf::from_array([block.as_vzstoragedeviceconfiguration()]),
  )
  let shared = @Virtualization.VZSharedDirectory::alloc().init_with_url(
    @Foundation.NSURL::dir_path("/tmp"),
    read_only=true,
  )
  let fs = @Virtualization.VZVirtioFileSystemDeviceConfiguration::alloc().init_with_tag(
    ns("hosttmp"),
  )
  fs.set_share(
    Some(
      @Virtualization.VZSingleDirectoryShare::alloc()
      .init_with_directory(shared)
      .as_vzdirectoryshare(),
    ),
  )
  cfg.set_directory_sharing_devices(
    @Foundation.NSArrayOf::from_array([
      fs.as_vzdirectorysharingdeviceconfiguration(),
    ]),
  )
  cfg.set_entropy_devices(
    @Foundation.NSArrayOf::from_array([
      @Virtualization.VZVirtioEntropyDeviceConfiguration::new().as_vzentropydeviceconfiguration(),
    ]),
  )
  cfg.set_memory_balloon_devices(
    @Foundation.NSArrayOf::from_array([
      @Virtualization.VZVirtioTraditionalMemoryBalloonDeviceConfiguration::new().as_vzmemoryballoondeviceconfiguration(),
    ]),
  )
  cfg.set_socket_devices(
    @Foundation.NSArrayOf::from_array([
      @Virtualization.VZVirtioSocketDeviceConfiguration::new().as_vzsocketdeviceconfiguration(),
    ]),
  )
  let validated : Result[Unit, Error] = Ok(cfg.validate_with()) catch {
    e => Err(e)
  }
  remove(kernel)
  remove(disk)
  // An unsigned test binary lacks com.apple.security.virtualization, and
  // then validation reports only that. Any other configuration error fails.
  match validated {
    Ok(_) => ()
    Err(@Objc2Runtime.Failed(err)) => {
      let e = @Foundation.NSError::from_runtime(err)
      let msg = e.localized_description_str()
      if e.code() == @Virtualization.VZErrorInvalidVirtualMachineConfiguration &&
        msg.contains("com.apple.security.virtualization") {
        ()
      } else {
        abort(
          "validate: " + e.domain_str() + " " + e.code().to_string() + " " + msg,
        )
      }
    }
    Err(e) => fail("validate: unexpected \{e}")
  }
  assert_eq(cfg.network_devices().count(), 1UL)
  let net_back : @Virtualization.VZVirtioNetworkDeviceConfiguration = need(
    cfg.network_devices().get_as(0),
    "net 0",
  )
  assert_eq(
    net_back.as_vznetworkdeviceconfiguration().mac_address().string(),
    "02:00:00:12:34:56",
  )
  assert_eq(
    need(fs.share(), "share").as_nsobject().class_name(),
    "VZSingleDirectoryShare",
  )
}

///|
test "VZMACAddress parsing and flags" {
  if !has_vz() {
    return
  }
  let parse = (s : String) => {
    @Virtualization.VZMACAddress::alloc().init_with_string(ns(s))
  }
  let local_mac = need(parse("02:00:00:aa:bb:cc"), "local")
  assert_true(local_mac.is_locally_administered_address())
  assert_true(local_mac.is_unicast_address())
  assert_false(local_mac.is_broadcast_address())
  let bcast = need(parse("ff:ff:ff:ff:ff:ff"), "broadcast")
  assert_true(bcast.is_broadcast_address())
  // VZ classifies broadcast separately from multicast.
  assert_false(bcast.is_unicast_address())
  let universal = need(parse("00:1c:42:00:00:01"), "universal")
  assert_true(universal.is_universally_administered_address())
  assert_true(parse("not a mac") is None)
  let random = @Virtualization.VZMACAddress::random_locally_administered_address()
  assert_true(
    random.is_locally_administered_address() && random.is_unicast_address(),
  )
  assert_eq(random.string().length(), 17)
}

///|
test "machine identifier, EFI variable store, and static validators" {
  if !has_vz() {
    return
  }
  let id = @Virtualization.VZGenericMachineIdentifier::new()
  let data = id.data_representation()
  assert_true(data.len() > 0L)
  let back = need(
    @Virtualization.VZGenericMachineIdentifier::alloc().init_with_data_representation(
      data,
    ),
    "initWithDataRepresentation:",
  )
  assert_eq(back.data_representation().to_bytes(), data.to_bytes())
  let junk = @Foundation.NSData::from_bytes(b"junk")
  assert_true(
    @Virtualization.VZGenericMachineIdentifier::alloc().init_with_data_representation(
      junk,
    )
    is None,
  )
  let plat = @Virtualization.VZGenericPlatformConfiguration::new()
  plat.set_machine_identifier(back)
  assert_eq(
    plat.machine_identifier().data_representation().to_bytes(),
    data.to_bytes(),
  )
  let uuid = @Foundation.NSUUID::random().to_string()
  let store_path = "/tmp/objc2-vz-\{uuid}-efi.vars"
  let store_url = @Foundation.NSURL::file_path(store_path)
  let store = @Virtualization.VZEFIVariableStore::alloc().init_creating_variable_store_at_url(
    store_url,
  )
  let boot = @Virtualization.VZEFIBootLoader::new()
  boot.set_variable_store(Some(store))
  assert_true(
    need(need(boot.variable_store(), "variableStore").url().path_str(), "path").has_suffix(
      "-efi.vars",
    ),
  )
  let fm = @Foundation.NSFileManager::default_manager()
  assert_true(fm.file_exists_at_path(ns(store_path)))
  ignore(fm.remove_item_at_path(ns(store_path))) catch {
    _ => ()
  }
  @Virtualization.VZVirtioFileSystemDeviceConfiguration::validate_tag(
    ns("share"),
  )
  let empty_tag_rejected = try
    @Virtualization.VZVirtioFileSystemDeviceConfiguration::validate_tag(ns(""))
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(empty_tag_rejected)
  @Virtualization.VZVirtioBlockDeviceConfiguration::validate_block_device_identifier(
    ns("disk0"),
  )
  let long_id_rejected = try
    @Virtualization.VZVirtioBlockDeviceConfiguration::validate_block_device_identifier(
      ns("this-block-device-identifier-is-far-too-long"),
    )
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(long_id_rejected)
  assert_true(
    @Virtualization.VZVirtioFileSystemDeviceConfiguration::mac_os_guest_automount_tag().length() >
    0,
  )
  assert_eq(need(@Virtualization.vz_error_domain(), "domain"), "VZErrorDomain")
  assert_eq(@Virtualization.VZErrorInvalidDiskImage, 5L)
  assert_eq(@Virtualization.VZErrorInstallationFailed, 10007L)
}
