///|
/// Black-box ImageIO. No objc2 `src/tests`; round-trip type identifiers
/// and in-memory PNG / TIFF decode + encode through `CGImageSource` and
/// `CGImageDestination`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// 1×1 RGB PNG.
fn png_1x1() -> Bytes {
  b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x02\x00\x00\x00\x90wS\xde\x00\x00\x00\x0cIDAT\x78\x9c\x63\xf8\xcf\xc0\x00\x00\x03\x01\x01\x00\xc9\xfe\x92\xef\x00\x00\x00\x00IEND\xaeB\x60\x82"
}

///|
test "CGImageSource type identifiers" {
  let ids = need(@ImageIO.cg_image_source_copy_type_identifiers(), "ids")
  assert_true(@CoreFoundation.cf_array_get_count(ids.raw()) > 0L)
}

///|
test "CGImageSource 1x1 PNG" {
  let data = need(@CoreFoundation.cf_data_from_bytes(png_1x1()), "png")
  let src = need(@ImageIO.cg_image_source_from_data(data.raw()), "source")
  assert_eq(@ImageIO.cg_image_source_get_count(src.raw()), 1UL)
  let img = need(
    @ImageIO.cg_image_source_create_image_at_index(src.raw(), 0UL, None),
    "image",
  )
  assert_eq(@CoreGraphics.cg_image_get_width(Some(img.raw())), 1UL)
}

///|
test "in-memory PNG decode properties and CGImageDestination PNG/TIFF round-trip" {
  // 1. Decode 1x1 PNG via CFRetained[CGImageSource]
  let cf_data = need(@CoreFoundation.cf_data_from_bytes(png_1x1()), "cf_data")
  let src = need(
    @ImageIO.cg_image_source_create_with_data(cf_data.raw(), None),
    "CGImageSource",
  )
  assert_eq(@ImageIO.cg_image_source_get_count(src.raw()), 1UL)

  let uti = need(@ImageIO.cg_image_source_type_str(src.raw()), "source UTI")
  assert_eq(uti, "public.png")

  // Verify CGImageSourceCopyPropertiesAtIndex width == 1, height == 1
  let props = need(
    @ImageIO.cg_image_source_properties_at(src.raw(), 0UL),
    "properties at index 0",
  )
  let width_key = need(
    @ImageIO.k_cg_image_property_pixel_width(),
    "kCGImagePropertyPixelWidth",
  )
  let height_key = need(
    @ImageIO.k_cg_image_property_pixel_height(),
    "kCGImagePropertyPixelHeight",
  )
  let w_cf = need(
    @CoreFoundation.cf_dictionary_get(props.raw(), width_key),
    "pixelWidth value",
  )
  let h_cf = need(
    @CoreFoundation.cf_dictionary_get(props.raw(), height_key),
    "pixelHeight value",
  )
  assert_eq(
    @CoreFoundation.cf_number_get_i64(
      @CoreFoundation.CFNumber::from_cftype(w_cf),
    ),
    1L,
  )
  assert_eq(
    @CoreFoundation.cf_number_get_i64(
      @CoreFoundation.CFNumber::from_cftype(h_cf),
    ),
    1L,
  )

  let (dim_w, dim_h) = need(
    @ImageIO.cg_image_source_pixel_dimensions_at(src.raw(), 0UL),
    "pixel_dimensions_at",
  )
  assert_eq(dim_w, 1L)
  assert_eq(dim_h, 1L)

  // Decode CGImage wrapped in CFRetained[CGImage]
  let img = need(@ImageIO.cg_image_source_image_at(src.raw(), 0UL), "CGImage")

  // 2. Re-encode CGImage into CFMutableData as PNG via CGImageDestinationCreateWithData
  let out_png_data = need(
    @CoreFoundation.cf_data_create_mutable(0L),
    "CFMutableData",
  )
  let png_uti = need(
    @CoreFoundation.cfstring_from_string("public.png"),
    "public.png CFString",
  )
  let dest = need(
    @ImageIO.cg_image_destination_create_with_data(
      out_png_data.raw(),
      png_uti.raw(),
      1UL,
      None,
    ),
    "CGImageDestination",
  )
  @ImageIO.cg_image_destination_add_image(dest.raw(), img.raw(), None)
  assert_true(@ImageIO.cg_image_destination_finalize(dest.raw()))

  let encoded_png = @CoreFoundation.cf_data_to_bytes(out_png_data.raw())
  assert_true(encoded_png.length() > 8)
  // Verify PNG 8-byte signature (\x89PNG\r\n\x1a\n)
  assert_eq(encoded_png[0], b'\x89')
  assert_eq(encoded_png[1], b'P')
  assert_eq(encoded_png[2], b'N')
  assert_eq(encoded_png[3], b'G')

  // Re-decode the newly encoded PNG bytes and verify round-trip
  let rt_png_src = need(
    @ImageIO.cg_image_source_from_bytes(encoded_png),
    "re-decoded PNG source",
  )
  assert_eq(@ImageIO.cg_image_source_get_count(rt_png_src.raw()), 1UL)
  assert_eq(
    need(@ImageIO.cg_image_source_type_str(rt_png_src.raw()), "rt PNG UTI"),
    "public.png",
  )
  assert_eq(
    need(
      @ImageIO.cg_image_source_pixel_dimensions_at(rt_png_src.raw(), 0UL),
      "rt PNG dims",
    ),
    (1L, 1L),
  )
  let rt_png_img = need(
    @ImageIO.cg_image_source_image_at(rt_png_src.raw(), 0UL),
    "rt PNG CGImage",
  )

  // 3. Also round-trip transcode to TIFF via cg_image_encode_to_bytes
  let encoded_tiff = need(
    @ImageIO.cg_image_encode_to_bytes(rt_png_img.raw(), "public.tiff"),
    "encode TIFF",
  )
  assert_true(encoded_tiff.length() > 8)
  let rt_tiff_src = need(
    @ImageIO.cg_image_source_from_bytes(encoded_tiff),
    "re-decoded TIFF source",
  )
  assert_eq(@ImageIO.cg_image_source_get_count(rt_tiff_src.raw()), 1UL)
  assert_eq(
    need(@ImageIO.cg_image_source_type_str(rt_tiff_src.raw()), "rt TIFF UTI"),
    "public.tiff",
  )
  assert_eq(
    need(
      @ImageIO.cg_image_source_pixel_dimensions_at(rt_tiff_src.raw(), 0UL),
      "rt TIFF dims",
    ),
    (1L, 1L),
  )

  // Deterministic cleanup check
  rt_tiff_src.release()
  rt_png_img.release()
  rt_png_src.release()
  dest.release()
  out_png_data.release()
  img.release()
  props.release()
  src.release()
  cf_data.release()
}

///|
test "cg_image_source_create_thumbnail, decode_rgba, orientation, and frame_delay_ms" {
  let (w, h, rgba) = need(
    @ImageIO.cg_image_source_decode_rgba(png_1x1(), max_side=64),
    "decode_rgba",
  )
  assert_eq(w, 1)
  assert_eq(h, 1)
  assert_eq(rgba.length(), 4)

  let src = need(@ImageIO.cg_image_source_from_bytes(png_1x1()), "src")
  assert_eq(@ImageIO.cg_image_source_orientation_at(src.raw(), 0UL), 1)
  assert_eq(
    @ImageIO.cg_image_source_oriented_dimensions_at(src.raw(), 0UL),
    Some((1L, 1L)),
  )
  assert_eq(@ImageIO.cg_image_source_frame_delay_ms_at(src.raw(), 0UL), 100)

  let thumb = need(
    @ImageIO.cg_image_source_create_thumbnail(src.raw(), 0UL, 32),
    "thumbnail",
  )
  assert_eq(@CoreGraphics.cg_image_get_width(Some(thumb.raw())), 1UL)
  thumb.release()
  src.release()

  assert_true(@ImageIO.cg_image_source_decode_rgba(b"") is None)
  assert_true(@ImageIO.cg_image_source_decode_rgba(b"not-an-image") is None)
}

///|
#borrow(path)
extern "C" fn test_unlink(path : Bytes) -> Int32 = "unlink"

///|
test "cg_image_write_png and cg_image_write_to_file round-trip" {
  let src = need(@ImageIO.cg_image_source_from_bytes(png_1x1()), "src")
  let img = need(@ImageIO.cg_image_source_image_at(src.raw(), 0UL), "img")
  assert_false(@ImageIO.cg_image_write_png(img.raw(), ""))
  assert_false(@ImageIO.cg_image_write_to_file(img.raw(), "/tmp/a.png", uti=""))

  let out_path = "/tmp/objc2_imageio_write_test.png"
  assert_true(@ImageIO.cg_image_write_png(img.raw(), out_path))
  defer ignore(test_unlink(b"/tmp/objc2_imageio_write_test.png\x00"))

  let path_cf = need(@CoreFoundation.cfstring_from_string(out_path), "path cf")
  let url = need(
    path_cf.with_raw(fn(p) {
      @CoreFoundation.cfurl_create_with_file_system_path(
        p,
        @CoreFoundation.CFURLPathStyle::k_cfurlposix_path_style(),
        false,
      )
    }),
    "file url",
  )
  let read_src = need(
    url.with_raw(fn(u) { @ImageIO.cg_image_source_create_with_url(u, None) }),
    "read back source",
  )
  assert_eq(
    need(@ImageIO.cg_image_source_type_str(read_src.raw()), "uti"),
    "public.png",
  )
  assert_eq(
    need(
      @ImageIO.cg_image_source_pixel_dimensions_at(read_src.raw(), 0UL),
      "dims",
    ),
    (1L, 1L),
  )
  read_src.release()
  url.release()
  path_cf.release()
  img.release()
  src.release()
}
