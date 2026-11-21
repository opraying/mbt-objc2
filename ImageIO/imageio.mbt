///|
/// Handwritten ImageIO entry points. objc2 has no extra `src/*.rs`.
/// Create / Copy functions follow CoreFoundation +1 ownership (`CFRetained`).

///|
/// GC-managed `CGImageSource` over a `CFData` (`CGImageSourceCreateWithData`).
pub fn cg_image_source_from_data(data : CFType) -> CFRetained[CGImageSource]? {
  CFRetained::adopt(cg_image_source_create_with_data(data, None))
}

///|
/// Decode an in-memory `Bytes` buffer into a GC-managed `CFRetained[CGImageSource]`.
pub fn cg_image_source_from_bytes(bytes : Bytes) -> CFRetained[CGImageSource]? {
  match @CoreFoundation.cf_data_from_bytes(bytes) {
    None => None
    Some(data) =>
      CFRetained::adopt(
        cg_image_source_create_with_data(data.raw(), None),
      )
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
/// Copy image properties dictionary at `index` into a GC-managed `CFRetained[CFType]`.
pub fn cg_image_source_properties_at(
  src : CGImageSource,
  index : UInt64,
) -> CFRetained[CFType]? {
  cg_image_source_copy_properties_at_index(
      src,
      index,
      None,
    )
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
      match
        (
          @CoreFoundation.cf_dictionary_get(props.raw(), w_key),
          @CoreFoundation.cf_dictionary_get(props.raw(), h_key),
        ) {
        (Some(w_num), Some(h_num)) =>
          Some(
            (
              @CoreFoundation.cf_number_get_i64(w_num),
              @CoreFoundation.cf_number_get_i64(h_num),
            ),
          )
        _ => None
      }
    _ => None
  }
}

///|
/// Decode `CGImage` at `index` into a GC-managed `CFRetained[CGImage]`.
pub fn cg_image_source_image_at(
  src : CGImageSource,
  index : UInt64,
) -> CFRetained[CGImage]? {
  CFRetained::adopt(
    cg_image_source_create_image_at_index(src, index, None),
  )
}

///|
/// Encode a `CGImage` into fresh MoonBit `Bytes` for the given `uti`
/// (e.g. `"public.png"`, `"public.tiff"`, `"public.jpeg"`) in memory.
pub fn cg_image_encode_to_bytes(image : CGImage, uti : String) -> Bytes? {
  let mut_data = match
    @CoreFoundation.cf_data_create_mutable(@CoreFoundation.cf_null(), 0L) {
    Some(d) => d
    None => return None
  }
  let uti_cf = match @CoreFoundation.cfstring_from_string(uti) {
    Some(s) => s
    None => return None
  }
  let dest = match
    CFRetained::adopt(
      cg_image_destination_create_with_data(
        mut_data.raw(),
        uti_cf.raw(),
        1UL,
        None,
      ),
    ) {
    Some(d) => d
    None => return None
  }
  cg_image_destination_add_image(dest.raw(), image, None)
  if cg_image_destination_finalize(dest.raw()) {
    Some(@CoreFoundation.cf_data_to_bytes(mut_data.raw()))
  } else {
    None
  }
}