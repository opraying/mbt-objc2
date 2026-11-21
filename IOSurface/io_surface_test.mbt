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
    @CoreFoundation.cf_number_i64(@IOSurface.IO_SURFACE_PIXEL_FORMAT_BGRA.to_int64()),
    "format",
  )
  let dict = @CoreFoundation.cf_dictionary_create_mutable(
    @CoreFoundation.cf_null(),
    0L,
    @CoreFoundation.cf_null(),
    @CoreFoundation.cf_null(),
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
  let surf = need(
    @IOSurface.adopt_iosurface(@IOSurface.io_surface_create(dict.raw())),
    "IOSurfaceCreate",
  )
  assert_eq(@IOSurface.io_surface_get_width(surf), 32UL)
  assert_eq(@IOSurface.io_surface_get_height(surf), 16UL)
  assert_eq(@IOSurface.io_surface_get_bytes_per_element(surf), 4UL)
  // Lock / write / unlock bumps the seed; ID lookup finds the same surface.
  let seed0 = @IOSurface.io_surface_get_seed(surf)
  // `uint32_t *seed` is `Ref[UInt]?`; `None` passes NULL.
  let seed_out = Ref(0U)
  assert_eq(
    @IOSurface.io_surface_lock(surf, @Objc2Runtime.Bitflags::empty(), Some(seed_out)),
    0,
  )
  assert_eq(seed_out.val, @IOSurface.io_surface_get_seed(surf))
  assert_true(@IOSurface.io_surface_get_bytes_per_row(surf) >= 128UL)
  assert_true(@IOSurface.io_surface_get_alloc_size(surf) >= 128UL * 16UL)
  let base = @IOSurface.io_surface_get_base_address(surf).as_ptr()
  @Objc2Runtime.ptr_write_bytes(base, b"objc2")
  assert_eq(@Objc2Runtime.ptr_read_bytes(base, 5), b"objc2")
  assert_eq(
    @IOSurface.io_surface_unlock(surf, @Objc2Runtime.Bitflags::empty(), None),
    0,
  )
  assert_true(@IOSurface.io_surface_get_seed(surf) != seed0)
  assert_eq(@IOSurface.io_surface_get_use_count(surf), 0)
  @IOSurface.io_surface_increment_use_count(surf)
  assert_eq(@IOSurface.io_surface_get_use_count(surf), 1)
  @IOSurface.io_surface_decrement_use_count(surf)
  let found = @IOSurface.io_surface_lookup(@IOSurface.io_surface_get_id(surf))
  assert_eq(@IOSurface.io_surface_get_id(found), @IOSurface.io_surface_get_id(surf))
  @CoreFoundation.cf_release_now(@IOSurface.iosurface_as_cftype(found))
  let plane = @IOSurface.iosurface_plane_size(
    @IOSurface.iosurface_as_cftype(surf),
    @IOSurface.IO_SURFACE_PLANE_0,
  )
  assert_eq(plane.0, 32L)
  assert_eq(plane.1, 16L)
  @CoreFoundation.cf_release_now(@IOSurface.iosurface_as_cftype(surf))
}
///|
fn make_surface(w : Int64, h : Int64) -> @IOSurface.IOSurface {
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
  need(
    @IOSurface.adopt_iosurface(@IOSurface.io_surface_create(dict.raw())),
    "IOSurfaceCreate",
  )
}

///|
test "IOSurface attachments set / copy / remove" {
  let surf = make_surface(8L, 8L)
  let key = need(@CoreFoundation.cf_string_from_utf8(b"objc2.test.key"), "key")
  let value = need(@CoreFoundation.cf_number_i64(42L), "value")
  // IOSurface keeps a few values of its own; count ours relative to them.
  let base = need(
    @IOSurface.io_surface_copy_all_values(surf),
    "copy_all_values before",
  )
  let n0 = @CoreFoundation.cf_dictionary_count(base.raw())
  assert_true(@CoreFoundation.cf_dictionary_get(base.raw(), key.raw()) is None)
  assert_true(
    @IOSurface.io_surface_copy_value(surf, key.raw())
    is None,
  )
  @IOSurface.io_surface_set_value(surf, key.raw(), value.raw())
  let got = need(
    @IOSurface.io_surface_copy_value(surf, key.raw()),
    "copy_value",
  )
  assert_eq(@CoreFoundation.cfnumber_as_i64(got.raw()), 42L)
  let all = need(
    @IOSurface.io_surface_copy_all_values(surf),
    "copy_all_values",
  )
  assert_eq(@CoreFoundation.cf_dictionary_count(all.raw()), n0 + 1L)
  assert_true(@CoreFoundation.cf_dictionary_get(all.raw(), key.raw()) is Some(_))
  @IOSurface.io_surface_remove_value(surf, key.raw())
  assert_true(
    @IOSurface.io_surface_copy_value(surf, key.raw())
    is None,
  )
  @IOSurface.io_surface_set_value(surf, key.raw(), value.raw())
  @IOSurface.io_surface_remove_all_values(surf)
  let after = need(
    @IOSurface.io_surface_copy_all_values(surf),
    "copy_all_values after remove_all",
  )
  assert_true(@CoreFoundation.cf_dictionary_get(after.raw(), key.raw()) is None)
  // Single-plane surface; property alignment helpers are pure functions.
  assert_eq(@IOSurface.io_surface_get_plane_count(surf), 0UL)
  let width_key = need(@IOSurface.k_io_surface_bytes_per_row(), "kIOSurfaceBytesPerRow")
  let align = @IOSurface.io_surface_get_property_alignment(width_key)
  assert_true(align >= 1UL)
  assert_eq(@IOSurface.io_surface_align_property(width_key, 1UL) % align, 0UL)
  assert_true(@IOSurface.io_surface_get_property_maximum(width_key) > 0UL)
  assert_false(@IOSurface.io_surface_is_in_use(surf))
  @CoreFoundation.cf_release_now(@IOSurface.iosurface_as_cftype(surf))
}