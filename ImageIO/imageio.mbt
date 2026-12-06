///|
/// - **Overlay**: c-procedural
///
/// Handwritten ImageIO entry points. objc2 has no extra `src/*.rs`.
/// Create / Copy functions follow CoreFoundation +1 ownership (`CFRetained`).

///|
/// GC-managed `CGImageSource` over a `CFData` (`CGImageSourceCreateWithData`).
pub fn[D : @CoreFoundation.AsCFData] cg_image_source_from_data(
  data : D,
) -> CFRetained[CGImageSource]? {
  cg_image_source_create_with_data(data, None)
}

///|
/// Decode an in-memory `Bytes` buffer into a GC-managed `CFRetained[CGImageSource]`.
pub fn cg_image_source_from_bytes(bytes : Bytes) -> CFRetained[CGImageSource]? {
  match @CoreFoundation.cf_data_from_bytes(bytes) {
    None => None
    Some(data) =>
      data.with_raw(fn(raw) { cg_image_source_create_with_data(raw, None) })
  }
}

///|
/// Uniform Type Identifier (e.g. `"public.png"`, `"public.tiff"`) of `src`.
pub fn cg_image_source_type_str(src : CGImageSource) -> String? {
  match cg_image_source_get_type(src) {
    None => None
    Some(uti) => Some(@CoreFoundation.cfstring_to_string(uti))
  }
}

///|
/// Copy image properties dictionary at `index` into a GC-managed `CFRetained[CFDictionary]`.
pub fn cg_image_source_properties_at(
  src : CGImageSource,
  index : UInt64,
) -> CFRetained[@CoreFoundation.CFDictionary]? {
  cg_image_source_copy_properties_at_index(src, index, None)
}

///|
/// Read `(pixelWidth, pixelHeight)` at `index` from `CGImageSourceCopyPropertiesAtIndex`.
pub fn cg_image_source_pixel_dimensions_at(
  src : CGImageSource,
  index : UInt64,
) -> (Int64, Int64)? {
  match
    (
      cg_image_source_properties_at(src, index),
      k_cg_image_property_pixel_width(),
      k_cg_image_property_pixel_height(),
    ) {
    (Some(props), Some(w_key), Some(h_key)) =>
      props.with_raw(fn(p) {
        match
          (
            @CoreFoundation.cf_dictionary_get(p, w_key),
            @CoreFoundation.cf_dictionary_get(p, h_key),
          ) {
          (Some(w_num), Some(h_num)) =>
            Some(
              (
                @CoreFoundation.cf_number_get_i64(
                  @CoreFoundation.CFNumber::from_cftype(w_num),
                ),
                @CoreFoundation.cf_number_get_i64(
                  @CoreFoundation.CFNumber::from_cftype(h_num),
                ),
              ),
            )
          _ => None
        }
      })
    _ => None
  }
}

///|
/// Decode `CGImage` at `index` into a GC-managed `CFRetained[CGImage]`.
pub fn cg_image_source_image_at(
  src : CGImageSource,
  index : UInt64,
) -> CFRetained[CGImage]? {
  cg_image_source_create_image_at_index(src, index, None)
}

///|
/// Encode a `CGImage` into fresh MoonBit `Bytes` for the given `uti`
/// (e.g. `"public.png"`, `"public.tiff"`, `"public.jpeg"`) in memory.
pub fn cg_image_encode_to_bytes(image : CGImage, uti : String) -> Bytes? {
  let mut_data = match @CoreFoundation.cf_data_create_mutable(0L) {
    Some(d) => d
    None => return None
  }
  let uti_cf = match @CoreFoundation.cfstring_from_string(uti) {
    Some(s) => s
    None => return None
  }
  mut_data.with_raw(fn(md) {
    let dest = match
      uti_cf.with_raw(fn(u) {
        cg_image_destination_create_with_data(md, u, 1UL, None)
      }) {
      Some(d) => d
      None => return None
    }
    let ok = dest.with_raw(fn(d) {
      cg_image_destination_add_image(d, image, None)
      cg_image_destination_finalize(d)
    })
    if ok {
      Some(@CoreFoundation.cf_data_to_bytes(md))
    } else {
      None
    }
  })
}

///|
/// Encode `image` directly to `path` on disk using `CGImageDestinationCreateWithURL`
/// for the given Uniform Type Identifier (default `"public.png"`).
/// Returns `true` when the destination finalized successfully.
pub fn cg_image_write_to_file(
  image : CGImage,
  path : String,
  uti~ : String = "public.png",
) -> Bool {
  if @Objc2Runtime.cftype_is_null(image.as_cftype()) || path == "" || uti == "" {
    return false
  }
  let path_cf = match @CoreFoundation.cfstring_from_string(path) {
    Some(s) => s
    None => return false
  }
  let uti_cf = match @CoreFoundation.cfstring_from_string(uti) {
    Some(s) => s
    None => return false
  }
  let url = match
    path_cf.with_raw(fn(p) {
      @CoreFoundation.cfurl_create_with_file_system_path(
        p,
        @CoreFoundation.CFURLPathStyle::k_cfurlposix_path_style(),
        false,
      )
    }) {
    Some(u) => u
    None => return false
  }
  url.with_raw(fn(u) {
    let dest = match
      uti_cf.with_raw(fn(t) {
        cg_image_destination_create_with_url(u, t, 1UL, None)
      }) {
      Some(d) => d
      None => return false
    }
    dest.with_raw(fn(d) {
      cg_image_destination_add_image(d, image, None)
      cg_image_destination_finalize(d)
    })
  })
}

///|
/// Write `image` to `path` as PNG (`"public.png"`).
pub fn cg_image_write_png(image : CGImage, path : String) -> Bool {
  cg_image_write_to_file(image, path, uti="public.png")
}

///|
fn cf_dict_int(
  dict : @CoreFoundation.CFDictionary,
  key : @CoreFoundation.CFString,
) -> Int32? {
  match @CoreFoundation.cf_dictionary_get(dict, key) {
    Some(v) =>
      if @CoreFoundation.cf_get_type_id(v) ==
        @CoreFoundation.cf_number_get_type_id() {
        Some(
          @CoreFoundation.cf_number_get_i64(
            @CoreFoundation.CFNumber::from_cftype(v),
          ).to_int(),
        )
      } else {
        None
      }
    None => None
  }
}

///|
fn cf_dict_f64(
  dict : @CoreFoundation.CFDictionary,
  key : @CoreFoundation.CFString,
) -> Double? {
  match @CoreFoundation.cf_dictionary_get(dict, key) {
    Some(v) =>
      if @CoreFoundation.cf_get_type_id(v) ==
        @CoreFoundation.cf_number_get_type_id() {
        Some(
          @CoreFoundation.cf_number_get_f64(
            @CoreFoundation.CFNumber::from_cftype(v),
          ),
        )
      } else {
        None
      }
    None => None
  }
}

///|
fn cf_dict_subdict(
  dict : @CoreFoundation.CFDictionary,
  key : @CoreFoundation.CFString,
) -> @CoreFoundation.CFDictionary? {
  match @CoreFoundation.cf_dictionary_get(dict, key) {
    Some(v) =>
      if @CoreFoundation.cf_get_type_id(v) ==
        @CoreFoundation.cf_dictionary_get_type_id() {
        Some(@CoreFoundation.CFDictionary::from_cftype(v))
      } else {
        None
      }
    None => None
  }
}

///|
/// Read the EXIF/TIFF image orientation (`1..8`, defaulting to `1`) at `index`.
pub fn cg_image_source_orientation_at(
  src : CGImageSource,
  index : UInt64,
) -> Int32 {
  let props = match cg_image_source_properties_at(src, index) {
    Some(p) => p
    None => return 1
  }
  let ori = props.with_raw(fn(p) {
    let mut ori = match k_cg_image_property_orientation() {
      Some(k) => cf_dict_int(p, k).unwrap_or(0)
      None => 0
    }
    if ori == 0 {
      match
        (
          k_cg_image_property_tiff_dictionary(),
          k_cg_image_property_tiff_orientation(),
        ) {
        (Some(tiff_key), Some(ori_key)) =>
          match cf_dict_subdict(p, tiff_key) {
            Some(tiff) => ori = cf_dict_int(tiff, ori_key).unwrap_or(1)
            None => ()
          }
        _ => ()
      }
    }
    ori
  })
  if ori < 1 || ori > 8 {
    1
  } else {
    ori
  }
}

///|
/// Read `(width, height)` in pixels at `index` after applying EXIF orientation
/// (orientations `5..8` swap width and height).
pub fn cg_image_source_oriented_dimensions_at(
  src : CGImageSource,
  index : UInt64,
) -> (Int64, Int64)? {
  match cg_image_source_pixel_dimensions_at(src, index) {
    None => None
    Some((w, h)) => {
      let ori = cg_image_source_orientation_at(src, index)
      if ori >= 5 && ori <= 8 {
        Some((h, w))
      } else {
        Some((w, h))
      }
    }
  }
}

///|
/// Create a thumbnail `CGImage` at `index` bounded by `max_pixel_size`,
/// applying EXIF orientation when `transform` is `true` (default).
pub fn cg_image_source_create_thumbnail(
  src : CGImageSource,
  index : UInt64,
  max_pixel_size : Int32,
  transform~ : Bool = true,
  cache_immediately~ : Bool = true,
) -> CFRetained[CGImage]? {
  if max_pixel_size <= 0 {
    return None
  }
  let k_always = match k_cg_image_source_create_thumbnail_from_image_always() {
    Some(k) => k
    None => return None
  }
  let k_xform = match k_cg_image_source_create_thumbnail_with_transform() {
    Some(k) => k
    None => return None
  }
  let k_cache = match k_cg_image_source_should_cache_immediately() {
    Some(k) => k
    None => return None
  }
  let k_max = match k_cg_image_source_thumbnail_max_pixel_size() {
    Some(k) => k
    None => return None
  }
  let max_num = match @CoreFoundation.cf_number_i32(max_pixel_size) {
    Some(n) => n
    None => return None
  }
  let pairs : Array[(@CoreFoundation.CFString, CFType)] = [
    (k_always, @CoreFoundation.cf_boolean(true).as_cftype()),
    (k_xform, @CoreFoundation.cf_boolean(transform).as_cftype()),
    (k_cache, @CoreFoundation.cf_boolean(cache_immediately).as_cftype()),
    (k_max, max_num.as_cftype()),
  ]
  match @CoreFoundation.cf_dictionary_from_pairs(pairs) {
    Some(opts) =>
      opts.with_raw(fn(o) {
        cg_image_source_create_thumbnail_at_index(src, index, Some(o))
      })
    None => None
  }
}

///|
/// Decode image `bytes` via `CGImageSource` into `(width, height, rgba_bytes)`,
/// applying EXIF orientation and optionally downscaling so the longest side is
/// at most `max_side` (no upscaling).
pub fn cg_image_source_decode_rgba(
  bytes : Bytes,
  max_side~ : Int32 = 0,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> (Int32, Int32, Bytes)? {
  if bytes.length() == 0 {
    return None
  }
  let src = match cg_image_source_from_bytes(bytes) {
    Some(s) => s
    None => return None
  }
  src.with_raw(fn(s) {
    if cg_image_source_get_count(s) == 0UL {
      return None
    }
    let (nat_w, nat_h) = match cg_image_source_pixel_dimensions_at(s, 0UL) {
      Some((w, h)) => (w.to_int(), h.to_int())
      None => (0, 0)
    }
    let nat_longest = if nat_w > nat_h { nat_w } else { nat_h }
    let target_max = if max_side > 0 {
      if nat_longest > 0 && nat_longest < max_side {
        nat_longest
      } else {
        max_side
      }
    } else {
      nat_longest
    }
    let cg_img = if target_max > 0 {
      match cg_image_source_create_thumbnail(s, 0UL, target_max) {
        Some(img) => img
        None =>
          match cg_image_source_image_at(s, 0UL) {
            Some(img) => img
            None => return None
          }
      }
    } else {
      match cg_image_source_image_at(s, 0UL) {
        Some(img) => img
        None => return None
      }
    }
    cg_img.with_raw(fn(img) { img.to_rgba_bytes(premultiplied~, srgb~) })
  })
}

///|
/// Read animated frame delay in milliseconds at `index` for GIF, APNG, or WebP
/// sources (defaulting to `100` ms when absent or non-positive).
pub fn cg_image_source_frame_delay_ms_at(
  src : CGImageSource,
  index : UInt64,
) -> Int32 {
  let props = match cg_image_source_properties_at(src, index) {
    Some(p) => p
    None => return 100
  }
  let delay = props.with_raw(fn(p) {
    let mut delay = -1.0
    let read_pair = fn(
      dict_key : @CoreFoundation.CFString?,
      unclamped_key : @CoreFoundation.CFString?,
      clamped_key : @CoreFoundation.CFString?,
    ) {
      match (dict_key, unclamped_key, clamped_key) {
        (Some(dk), Some(uk), Some(ck)) =>
          match cf_dict_subdict(p, dk) {
            Some(sub) =>
              match cf_dict_f64(sub, uk) {
                Some(d) => delay = d
                None =>
                  match cf_dict_f64(sub, ck) {
                    Some(d) => delay = d
                    None => ()
                  }
              }
            None => ()
          }
        _ => ()
      }
    }
    read_pair(
      k_cg_image_property_gif_dictionary(),
      k_cg_image_property_gif_unclamped_delay_time(),
      k_cg_image_property_gif_delay_time(),
    )
    if delay < 0.0 {
      read_pair(
        k_cg_image_property_png_dictionary(),
        k_cg_image_property_apng_unclamped_delay_time(),
        k_cg_image_property_apng_delay_time(),
      )
    }
    if delay < 0.0 {
      match
        (
          @CoreFoundation.cfstring_from_string("{WebP}"),
          @CoreFoundation.cfstring_from_string("UnclampedDelayTime"),
          @CoreFoundation.cfstring_from_string("DelayTime"),
        ) {
        (Some(wk), Some(uk), Some(ck)) =>
          wk.with_raw(fn(w_raw) {
            uk.with_raw(fn(u_raw) {
              ck.with_raw(fn(c_raw) {
                read_pair(Some(w_raw), Some(u_raw), Some(c_raw))
              })
            })
          })
        _ => ()
      }
    }
    delay
  })
  if delay < 0.0 {
    return 100
  }
  let ms = (delay * 1000.0 + 0.5).to_int()
  if ms <= 0 {
    100
  } else {
    ms
  }
}
