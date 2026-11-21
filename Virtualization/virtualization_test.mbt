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
fn temp_file(name : String, size : Int) -> @Foundation.NSURL {
  let uuid = need(@Foundation.NSUUID::random(), "uuid").to_str()
  let path = "/tmp/objc2-vz-\{uuid}-\{name}"
  let data = need(@Foundation.NSData::from_bytes(Bytes::make(size, b'\x00')), "data")
  if !data.write_to_file_atomically(ns(path), true) {
    abort("write " + path)
  }
  need(@Foundation.NSURL::file_path(path), "file url")
}

///|
fn remove(url : @Foundation.NSURL) -> Unit {
  let fm = need(@Foundation.NSFileManager::default_manager(), "file manager")
  try ignore(fm.remove_item_at_path_error(need(url.path(), "path"))) catch {
    _ => ()
  }
}

///|
test "VZVirtualMachineConfiguration cpuCount" {
  if !has_vz() {
    return
  }
  let cfg = need(
    @Virtualization.VZVirtualMachineConfiguration::new(),
    "VZVirtualMachineConfiguration",
  )
  cfg.set_cpu_count(2UL)
  assert_eq(cfg.cpu_count(), 2UL)
  let plat = need(
    @Virtualization.VZGenericPlatformConfiguration::new(),
    "VZGenericPlatformConfiguration",
  )
  let desc = need(plat.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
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
  let cfg = need(@Virtualization.VZVirtualMachineConfiguration::new(), "cfg")
  cfg.set_label(Some(ns("objc2 test")))
  assert_eq(need(cfg.label(), "label").to_str(), "objc2 test")
  try cfg.validate_with_error() catch {
    @Objc2Runtime.Failed(_) as e => {
      assert_eq(e.domain(), need(@Virtualization.vz_error_domain(), "domain").to_str())
      assert_eq(e.code(), @Virtualization.VZErrorInvalidVirtualMachineConfiguration)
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
  let cfg = need(@Virtualization.VZVirtualMachineConfiguration::new(), "cfg")
  cfg.set_cpu_count(@Virtualization.VZVirtualMachineConfiguration::minimum_allowed_cpu_count())
  cfg.set_memory_size(@Virtualization.VZVirtualMachineConfiguration::minimum_allowed_memory_size())
  let boot = need(
    need(@Virtualization.VZLinuxBootLoader::alloc(), "alloc").init_with_kernel_url(kernel),
    "initWithKernelURL:",
  )
  boot.set_command_line(ns("console=hvc0 root=/dev/vda"))
  assert_eq(need(boot.command_line(), "commandLine").to_str(), "console=hvc0 root=/dev/vda")
  assert_true(boot.initial_ramdisk_url() is None)
  cfg.set_boot_loader(Some(boot.as_vzbootloader()))
  let net = need(@Virtualization.VZVirtioNetworkDeviceConfiguration::new(), "net")
  let mac = need(
    need(@Virtualization.VZMACAddress::alloc(), "alloc").init_with_string(ns("02:00:00:12:34:56")),
    "mac",
  )
  let net_base = net.as_vznetworkdeviceconfiguration()
  net_base.set_mac_address(mac)
  net_base.set_attachment(
    Some(need(@Virtualization.VZNATNetworkDeviceAttachment::new(), "nat").as_vznetworkdeviceattachment()),
  )
  cfg.set_network_devices(@Foundation.NSArrayOf::from_array([net.as_vznetworkdeviceconfiguration()]))
  let attachment = need(
    need(@Virtualization.VZDiskImageStorageDeviceAttachment::alloc(), "alloc").init_with_url_read_only_error(
      disk,
      true,
    ),
    "initWithURL:readOnly:error:",
  )
  assert_true(attachment.is_read_only())
  let block = need(
    need(@Virtualization.VZVirtioBlockDeviceConfiguration::alloc(), "alloc").init_with_attachment(
      attachment.as_vzstoragedeviceattachment(),
    ),
    "block",
  )
  block.set_block_device_identifier(ns("rootfs"))
  cfg.set_storage_devices(@Foundation.NSArrayOf::from_array([block.as_vzstoragedeviceconfiguration()]))
  let shared = need(
    need(@Virtualization.VZSharedDirectory::alloc(), "alloc").init_with_url_read_only(
      need(@Foundation.NSURL::dir_path("/tmp"), "tmp"),
      true,
    ),
    "shared dir",
  )
  let fs = need(
    need(@Virtualization.VZVirtioFileSystemDeviceConfiguration::alloc(), "alloc").init_with_tag(ns("hosttmp")),
    "fs",
  )
  fs.set_share(
    Some(
      need(
        need(@Virtualization.VZSingleDirectoryShare::alloc(), "alloc").init_with_directory(shared),
        "share",
      ).as_vzdirectoryshare(),
    ),
  )
  cfg.set_directory_sharing_devices(@Foundation.NSArrayOf::from_array([fs.as_vzdirectorysharingdeviceconfiguration()]))
  cfg.set_entropy_devices(
    @Foundation.NSArrayOf::from_array([need(@Virtualization.VZVirtioEntropyDeviceConfiguration::new(), "entropy").as_vzentropydeviceconfiguration()]),
  )
  cfg.set_memory_balloon_devices(
    @Foundation.NSArrayOf::from_array([
      need(@Virtualization.VZVirtioTraditionalMemoryBalloonDeviceConfiguration::new(), "balloon").as_vzmemoryballoondeviceconfiguration(),
    ]),
  )
  cfg.set_socket_devices(
    @Foundation.NSArrayOf::from_array([need(@Virtualization.VZVirtioSocketDeviceConfiguration::new(), "vsock").as_vzsocketdeviceconfiguration()]),
  )
  let validated : Result[Unit, Error] = try Ok(cfg.validate_with_error()) catch {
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
        abort("validate: " + e.domain_str() + " " + e.code().to_string() + " " + msg)
      }
    }
    Err(e) => fail("validate: unexpected \{e}")
  }
  assert_eq(need(cfg.network_devices(), "networkDevices").count(), 1UL)
  let net_back : @Virtualization.VZVirtioNetworkDeviceConfiguration = need(
    need(cfg.network_devices(), "networkDevices").get_as(0),
    "net 0",
  )
  assert_eq(
    need(need(net_back.as_vznetworkdeviceconfiguration().mac_address(), "mac").string(), "mac string").to_str(),
    "02:00:00:12:34:56",
  )
  assert_eq(
    need(need(fs.share(), "share").as_nsobject().class_name(), "class").to_str(),
    "VZSingleDirectoryShare",
  )
}

///|
test "VZMACAddress parsing and flags" {
  if !has_vz() {
    return
  }
  let parse = (s : String) => need(@Virtualization.VZMACAddress::alloc(), "alloc").init_with_string(ns(s))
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
  let random = need(@Virtualization.VZMACAddress::random_locally_administered_address(), "random")
  assert_true(random.is_locally_administered_address() && random.is_unicast_address())
  assert_eq(need(random.string(), "string").to_str().length(), 17)
}

///|
test "machine identifier, EFI variable store, and static validators" {
  if !has_vz() {
    return
  }
  let id = need(@Virtualization.VZGenericMachineIdentifier::new(), "machine id")
  let data = need(id.data_representation(), "dataRepresentation")
  assert_true(data.len() > 0L)
  let back = need(
    need(@Virtualization.VZGenericMachineIdentifier::alloc(), "alloc").init_with_data_representation(data),
    "initWithDataRepresentation:",
  )
  assert_eq(need(back.data_representation(), "again").to_bytes(), data.to_bytes())
  let junk = need(@Foundation.NSData::from_bytes(b"junk"), "junk")
  assert_true(
    need(@Virtualization.VZGenericMachineIdentifier::alloc(), "alloc").init_with_data_representation(junk)
    is None,
  )
  let plat = need(@Virtualization.VZGenericPlatformConfiguration::new(), "platform")
  plat.set_machine_identifier(back)
  assert_eq(
    need(need(plat.machine_identifier(), "machineIdentifier").data_representation(), "data").to_bytes(),
    data.to_bytes(),
  )
  let uuid = need(@Foundation.NSUUID::random(), "uuid").to_str()
  let store_path = "/tmp/objc2-vz-\{uuid}-efi.vars"
  let store_url = need(@Foundation.NSURL::file_path(store_path), "store url")
  let store = need(
    need(@Virtualization.VZEFIVariableStore::alloc(), "alloc").init_creating_variable_store_at_url_options_error(
      store_url,
      @Objc2Runtime.Bitflags::empty(),
    ),
    "initCreatingVariableStoreAtURL:options:error:",
  )
  let boot = need(@Virtualization.VZEFIBootLoader::new(), "EFI boot loader")
  boot.set_variable_store(Some(store))
  assert_true(
    need(need(need(boot.variable_store(), "variableStore").url(), "url").path_str(), "path").has_suffix("-efi.vars"),
  )
  let fm = need(@Foundation.NSFileManager::default_manager(), "file manager")
  assert_true(fm.file_exists_at_path(ns(store_path)))
  try ignore(fm.remove_item_at_path_error(ns(store_path))) catch {
    _ => ()
  }
  @Virtualization.VZVirtioFileSystemDeviceConfiguration::validate_tag_error(ns("share"))
  let empty_tag_rejected = try
    @Virtualization.VZVirtioFileSystemDeviceConfiguration::validate_tag_error(ns(""))
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(empty_tag_rejected)
  @Virtualization.VZVirtioBlockDeviceConfiguration::validate_block_device_identifier_error(ns("disk0"))
  let long_id_rejected = try
    @Virtualization.VZVirtioBlockDeviceConfiguration::validate_block_device_identifier_error(
      ns("this-block-device-identifier-is-far-too-long"),
    )
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(long_id_rejected)
  assert_true(@Virtualization.VZVirtioFileSystemDeviceConfiguration::mac_os_guest_automount_tag() is Some(_))
  assert_eq(need(@Virtualization.vz_error_domain(), "domain").to_str(), "VZErrorDomain")
  assert_eq(@Virtualization.VZErrorInvalidDiskImage, 5L)
  assert_eq(@Virtualization.VZErrorInstallationFailed, 10007L)
}