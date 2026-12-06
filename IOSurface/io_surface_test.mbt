///|
/// Black-box IOSurface. No objc2 `src/tests`. Areas: create + geometry,
/// lock / base address / seed, use count, ID lookup, planes, attachments
/// (set / copy / remove values), property alignment helpers.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "IOSurfaceGetTypeID" {
  assert_true(@IOSurface.io_surface_get_type_id() > 0UL)
}

///|
test "IOSurfaceCreate width height" {
  let w = need(@CoreFoundation.cf_number_i64(32L), "width")
  let h = need(@CoreFoundation.cf_number_i64(16L), "height")
  let bpp = need(@CoreFoundation.cf_number_i64(4L), "bpp")
  let fmt = need(
    @CoreFoundation.cf_number_i64(
      @IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA.to_int64(),
    ),
    "format",
  )
  let dict = @CoreFoundation.cf_dictionary_create_mutable(
    0L,
    @Objc2Runtime.Ptr::null(),
    @Objc2Runtime.Ptr::null(),
  ).unwrap()
  @CoreFoundation.cf_dictionary_set_value(
    dict.raw(),
    @IOSurface.k_iosurface_width(),
    w.raw(),
  )
  @CoreFoundation.cf_dictionary_set_value(
    dict.raw(),
    @IOSurface.k_iosurface_height(),
    h.raw(),
  )
  @CoreFoundation.cf_dictionary_set_value(
    dict.raw(),
    @IOSurface.k_iosurface_bytes_per_element(),
    bpp.raw(),
  )
  @CoreFoundation.cf_dictionary_set_value(
    dict.raw(),
    @IOSurface.k_iosurface_pixel_format(),
    fmt.raw(),
  )
  let surf_owned = need(
    @IOSurface.io_surface_create(dict.raw()),
    "IOSurfaceCreate",
  )
  let surf = surf_owned.raw()
  assert_eq(@IOSurface.io_surface_get_width(surf), 32UL)
  assert_eq(@IOSurface.io_surface_get_height(surf), 16UL)
  assert_eq(@IOSurface.io_surface_get_bytes_per_element(surf), 4UL)
  // Lock / write / unlock bumps the seed; ID lookup finds the same surface.
  let seed0 = @IOSurface.io_surface_get_seed(surf)
  // `uint32_t *seed` is `Ref[UInt]?`; `None` passes NULL.
  let seed_out = Ref(0U)
  @IOSurface.io_surface_lock(
    surf,
    @Objc2Runtime.Bitflags::empty(),
    Some(seed_out),
  )
  assert_eq(seed_out.val, @IOSurface.io_surface_get_seed(surf))
  assert_true(@IOSurface.io_surface_get_bytes_per_row(surf) >= 128UL)
  assert_true(@IOSurface.io_surface_get_alloc_size(surf) >= 128UL * 16UL)
  let base = @IOSurface.io_surface_get_base_address(surf)
  @Objc2Runtime.ptr_write_bytes(base, b"objc2")
  assert_eq(@Objc2Runtime.ptr_read_bytes(base, 5), b"objc2")
  @IOSurface.io_surface_unlock(surf, @Objc2Runtime.Bitflags::empty(), None)
  assert_true(@IOSurface.io_surface_get_seed(surf) != seed0)
  assert_eq(@IOSurface.io_surface_get_use_count(surf), 0)
  @IOSurface.io_surface_increment_use_count(surf)
  assert_eq(@IOSurface.io_surface_get_use_count(surf), 1)
  @IOSurface.io_surface_decrement_use_count(surf)
  let found = need(
    @IOSurface.io_surface_lookup(@IOSurface.io_surface_get_id(surf)),
    "IOSurfaceLookup",
  )
  assert_eq(
    @IOSurface.io_surface_get_id(found.raw()),
    @IOSurface.io_surface_get_id(surf),
  )
  found.release()
  let plane = @IOSurface.iosurface_plane_size(
    @IOSurface.iosurface_as_cftype(surf),
    @IOSurface.IO_SURFACE_PLANE_0,
  )
  assert_eq(plane.0, 32L)
  assert_eq(plane.1, 16L)
  surf_owned.release()
}

///|
fn make_surface(
  w : Int64,
  h : Int64,
) -> @Objc2Runtime.CFRetained[@IOSurface.IOSurface] {
  let dict = need(@CoreFoundation.cf_mutable_dictionary(), "dict")
  let keys = [
    (@IOSurface.k_iosurface_width(), w),
    (@IOSurface.k_iosurface_height(), h),
    (@IOSurface.k_iosurface_bytes_per_element(), 4L),
  ]
  for kv in keys {
    let n = need(@CoreFoundation.cf_number_i64(kv.1), "number")
    @CoreFoundation.cf_dictionary_set_value(dict.raw(), kv.0, n.raw())
  }
  need(@IOSurface.io_surface_create(dict.raw()), "IOSurfaceCreate")
}

///|
test "IOSurface attachments set / copy / remove" {
  let surf_owned = make_surface(8L, 8L)
  let surf = surf_owned.raw()
  let key = need(@CoreFoundation.cf_string_from_utf8(b"objc2.test.key"), "key")
  let value = need(@CoreFoundation.cf_number_i64(42L), "value")
  // IOSurface keeps a few values of its own; count ours relative to them.
  let base = need(
    @IOSurface.io_surface_copy_all_values(surf),
    "copy_all_values before",
  )
  let n0 = @CoreFoundation.cf_dictionary_count(base.raw())
  assert_true(@CoreFoundation.cf_dictionary_get(base.raw(), key.raw()) is None)
  assert_true(@IOSurface.io_surface_copy_value(surf, key.raw()) is None)
  @IOSurface.io_surface_set_value(surf, key.raw(), value.raw())
  let got = need(
    @IOSurface.io_surface_copy_value(surf, key.raw()),
    "copy_value",
  )
  assert_eq(
    @CoreFoundation.cfnumber_as_i64(
      @CoreFoundation.CFNumber::from_cftype(got.raw()),
    ),
    42L,
  )
  let all = need(@IOSurface.io_surface_copy_all_values(surf), "copy_all_values")
  assert_eq(@CoreFoundation.cf_dictionary_count(all.raw()), n0 + 1L)
  assert_true(
    @CoreFoundation.cf_dictionary_get(all.raw(), key.raw()) is Some(_),
  )
  @IOSurface.io_surface_remove_value(surf, key.raw())
  assert_true(@IOSurface.io_surface_copy_value(surf, key.raw()) is None)
  @IOSurface.io_surface_set_value(surf, key.raw(), value.raw())
  @IOSurface.io_surface_remove_all_values(surf)
  let after = need(
    @IOSurface.io_surface_copy_all_values(surf),
    "copy_all_values after remove_all",
  )
  assert_true(@CoreFoundation.cf_dictionary_get(after.raw(), key.raw()) is None)
  // Single-plane surface; property alignment helpers are pure functions.
  assert_eq(@IOSurface.io_surface_get_plane_count(surf), 0UL)
  let width_key = need(
    @IOSurface.k_io_surface_bytes_per_row(),
    "kIOSurfaceBytesPerRow",
  )
  let align = @IOSurface.io_surface_get_property_alignment(width_key)
  assert_true(align >= 1UL)
  assert_eq(@IOSurface.io_surface_align_property(width_key, 1UL) % align, 0UL)
  assert_true(@IOSurface.io_surface_get_property_maximum(width_key) > 0UL)
  assert_false(@IOSurface.io_surface_is_in_use(surf))
  @CoreFoundation.cf_release_now(@IOSurface.iosurface_as_cftype(surf))
}

///|
test "Wave 22: IOSurface::create_bgra8/rgba8, upload_pixels, read_pixels, and with_locked_bytes" {
  let surf = need(@IOSurface.IOSurface::create_bgra8(4, 2), "create_bgra8")
  // Upload RGBA8 bytes with R<->B swizzle into BGRA8 surface
  let rgba = b"\xFF\x10\x20\xFF\x00\xFF\x00\xFF\x00\x00\xFF\xFF\xAA\xBB\xCC\xFF" +
    b"\x11\x22\x33\xFF\x44\x55\x66\xFF\x77\x88\x99\xFF\x01\x02\x03\xFF"
  assert_true(surf.raw().upload_pixels(4, 2, rgba, swizzle_rb=true))

  // Verify raw BGRA byte order inside with_locked_bytes
  let (lw, lh, lbpr, first_b) = need(
    surf
    .raw()
    .with_locked_bytes(read_only=true, fn(ptr, w, h, bpr) {
      (w, h, bpr, ptr.read_u8(offset=0L))
    }),
    "with_locked_bytes",
  )
  assert_eq(lw, 4)
  assert_eq(lh, 2)
  assert_true(lbpr >= 16)
  assert_eq(first_b, 0x20)

  // Read back swizzled to RGBA8
  let (rw, rh, read_rgba) = need(
    surf.raw().read_pixels(swizzle_rb=true),
    "read_pixels",
  )
  assert_eq(rw, 4)
  assert_eq(rh, 2)
  assert_eq(read_rgba, rgba)

  // Sub-rect upload into RGBA8 surface without swizzle
  let rgba_surf = need(@IOSurface.IOSurface::create_rgba8(4, 4), "create_rgba8")
  let patch = b"\xFE\xED\xFA\xFF\xCA\xFE\xBA\xFF"
  assert_true(rgba_surf.raw().upload_pixels(2, 1, patch, dst_x=1, dst_y=2))
  assert_false(rgba_surf.raw().upload_pixels(2, 1, patch, dst_x=3, dst_y=0))
  let (_, _, full_out) = need(rgba_surf.raw().read_pixels(), "read_pixels rgba")
  let p = (2 * 4 + 1) * 4
  assert_eq(full_out[p:p + 8].to_owned(), patch)
  rgba_surf.release()
  surf.release()
}

///|
suberror TestAbortLock {
  AbortLock
}

///|
test "Wave 3: IOSurface::lookup (+1 CFRetained) and with_locked_plane_raw defer unlock" {
  // Invalid / zero IDs return None instead of wrapping NULL.
  assert_true(@IOSurface.IOSurface::lookup(0U) is None)
  assert_true(@IOSurface.IOSurface::lookup_from_mach_port(0U) is None)

  let surf = need(@IOSurface.IOSurface::create_bgra8(16, 8), "create_bgra8")
  let id = surf.raw().id()
  assert_true(id != 0U)
  // 500x +1 lookup round-trips adopt and release cleanly.
  for _ in 0..<500 {
    let looked = need(@IOSurface.IOSurface::lookup(id), "lookup")
    assert_eq(looked.raw().id(), id)
    assert_eq(looked.raw().width(), 16UL)
    looked.release()
  }
  assert_eq(surf.raw().use_count(), 0)

  // Out-of-range plane returns None.
  assert_true(
    surf.raw().with_locked_plane_raw(plane=1, read_only=true, (_, _, _, _) => 1)
    is None,
  )
  assert_true(
    surf
    .raw()
    .with_locked_plane_raw(plane=-1, read_only=true, (_, _, _, _) => 1)
    is None,
  )

  // Write via plane 0, then verify early raise still unlocks cleanly.
  let wrote = need(
    surf
    .raw()
    .with_locked_plane_raw(plane=0, read_only=false, (ptr, w, h, bpr) => {
      assert_eq(w, 16)
      assert_eq(h, 8)
      assert_true(bpr >= 64)
      ptr.write_bytes_view(b"\x12\x34\x56\x78"[:])
      true
    }),
    "write plane 0",
  )
  assert_true(wrote)

  let mut raised = false
  try {
    let _ : Int32? = surf
      .raw()
      .with_locked_plane_raw(plane=0, read_only=true, (_ptr, _w, _h, _bpr) => {
        raise TestAbortLock::AbortLock
      })
    ()
  } catch {
    TestAbortLock::AbortLock => raised = true
  }
  assert_true(raised)

  // Subsequent lock succeeds and sees the written bytes.
  let read_back = need(
    surf
    .raw()
    .with_locked_plane_raw(plane=0, read_only=true, (ptr, _w, _h, _bpr) => {
      ptr.read_bytes(4)
    }),
    "read after raise",
  )
  assert_eq(read_back, b"\x12\x34\x56\x78")

  // with_locked_bytes also propagates raise? while unlocking via defer, and
  // rejects NULL IOSurface handles safely.
  let null_surf = @IOSurface.IOSurface::from_ptr(@Objc2Runtime.Ptr::null())
  assert_true(
    null_surf.with_locked_bytes(read_only=true, (_, _, _, _) => 1) is None,
  )
  assert_true(
    null_surf.with_locked_plane_raw(plane=0, read_only=true, (_, _, _, _) => 1)
    is None,
  )
  let mut raised_bytes = false
  try {
    let _ : Int32? = surf
      .raw()
      .with_locked_bytes(read_only=true, (_ptr, _w, _h, _bpr) => {
        raise TestAbortLock::AbortLock
      })
    ()
  } catch {
    TestAbortLock::AbortLock => raised_bytes = true
  }
  assert_true(raised_bytes)
  let read_after_bytes = need(
    surf
    .raw()
    .with_locked_bytes(read_only=true, (ptr, _w, _h, _bpr) => ptr.read_bytes(4)),
    "read after with_locked_bytes raise",
  )
  assert_eq(read_after_bytes, b"\x12\x34\x56\x78")
  surf.release()
}

///|
test "P0-2: IOSurface::upload_pixels fast path does not over-read last row padding" {
  // 3x2 RGBA8 has row_bytes = 12, while hardware IOSurface bytes_per_row >= 16.
  // Passing bytes_per_row == surf_bpr with exact length (height - 1) * bpr + width * 4
  // (strictly smaller than height * bpr) must succeed without over-reading trailing padding.
  let surf = need(@IOSurface.IOSurface::create_rgba8(3, 2), "create_rgba8 3x2")
  let bpr = surf.raw().bytes_per_row().to_int()
  assert_true(bpr > 12)
  let exact_len = bpr + 12
  let src = FixedArray::make(exact_len, b'\x00')
  // Row 0: 3 pixels (12 bytes)
  for i in 0..<12 {
    src[i] = (0x10 + i).to_byte()
  }
  // Row 1 at offset `bpr`: 3 pixels (12 bytes), NO trailing padding bytes!
  for i in 0..<12 {
    src[bpr + i] = (0x80 + i).to_byte()
  }
  let tight = src.unsafe_reinterpret_as_bytes()
  assert_eq(tight.length(), exact_len)
  assert_true(
    surf.raw().upload_pixels(3, 2, tight, bytes_per_row=bpr, swizzle_rb=false),
  )
  let (w, h, out) = need(surf.raw().read_pixels(), "read_pixels 3x2")
  assert_eq((w, h), (3, 2))
  assert_eq(out[0:12].to_owned(), tight[0:12].to_owned())
  assert_eq(out[12:24].to_owned(), tight[bpr:bpr + 12].to_owned())
  surf.release()
}
