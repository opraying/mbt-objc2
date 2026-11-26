///|
/// Black-box ParavirtualizedGraphics. No objc2 `src/tests` (thin `lib.rs`).
/// Offline descriptors (`PGDeviceDescriptor`, `PGDisplayDescriptor`,
/// `PGDisplayMode`), the C entry points that need no VM
/// (`PGMaxDisplayPortCount`, `PGCopyOptionROMURL`), and PCI constants.
/// The `void (^)(uint32_t)` interrupt Block round-trips through
/// `PGDeviceDescriptor` (`block_u32`); a `PGDevice` (needs a VM) is not created.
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
test "PGDeviceDescriptor mmioLength and display ports" {
  let desc = @ParavirtualizedGraphics.PGDeviceDescriptor::new()
  desc.set_mmio_length(4096UL)
  assert_eq(desc.mmio_length(), 4096UL)
  desc.set_display_port_count(2)
  assert_eq(desc.display_port_count(), 2)
  assert_true(desc.device() is None)
  assert_true(desc.raise_interrupt() is None)
}

///|
test "PGDisplayDescriptor name and size" {
  let d = @ParavirtualizedGraphics.PGDisplayDescriptor::new()
  d.set_name(Some(@Foundation.NSString::of("Virtual Display")))
  assert_eq(need(d.name(), "name"), "Virtual Display")
  d.set_size_in_millimeters(@CoreFoundation.CGSize::new(600.0, 340.0))
  assert_eq(d.size_in_millimeters(), @CoreFoundation.CGSize::new(600.0, 340.0))
  d.set_queue(None)
  assert_true(d.queue() is None)
}

///|
test "PGDisplayMode size and refresh rate" {
  let mode = need(
    @ParavirtualizedGraphics.PGDisplayMode::alloc().init_with_size_in_pixels(
      (1920, 1080),
      refresh_rate_in_hz=60.0,
    ),
    "initWithSizeInPixels:refreshRateInHz:",
  )
  assert_eq(mode.size_in_pixels(), (1920, 1080))
  assert_eq(mode.refresh_rate(), 60.0)
}

///|
test "PGMaxDisplayPortCount and PGCopyOptionROMURL" {
  assert_true(@ParavirtualizedGraphics.pg_max_display_port_count() >= 1)
  let url = @ParavirtualizedGraphics.pg_copy_option_romurl()
  let path = need(url.path_str(), "path")
  assert_true(path.length() > 0)
}

///|
test "ParavirtualizedGraphics constants" {
  // Apple's PCI vendor id and the PG device id.
  assert_eq(@ParavirtualizedGraphics.PG_PCI_VENDOR_ID, 0x106BL)
  assert_eq(@ParavirtualizedGraphics.PG_PCI_DEVICE_ID, 0xEEEEL)
  assert_eq(
    @ParavirtualizedGraphics.PGResumeErrorCodeInvalidDisplayPortCount,
    5UL,
  )
  assert_eq(
    need(@ParavirtualizedGraphics.pg_resume_error_domain(), "domain"),
    "PGResumeErrorDomain",
  )
}

///|
test "PGDeviceDescriptor raiseInterrupt u32 Block" {
  let desc = @ParavirtualizedGraphics.PGDeviceDescriptor::new()
  let seen = Ref(0U)
  let block = need(@Objc2Runtime.block_u32(v => seen.val = v), "block_u32")
  desc.set_raise_interrupt_raw(block)
  let got = need(desc.raise_interrupt(), "raiseInterrupt")
  @Objc2Runtime.block_call_u32(got, 0xdeadbeefU)
  assert_eq(seen.val, 0xdeadbeefU)
}
