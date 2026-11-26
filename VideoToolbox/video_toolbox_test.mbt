///|
/// Black-box VideoToolbox. No objc2 `src/tests`. Encoder discovery
/// (`VTCopyVideoEncoderList`, `VTCopySupportedPropertyDictionaryForEncoder`
/// two-out tuple), an H.264 compression session configured through the
/// `VTSession` property API and prepared (no frames: CoreVideo is not
/// imported here), pixel transfer / rotation sessions, and error codes.
/// Not covered: `VTSessionCopyProperty` (its `void *propertyValueOut` is
/// emitted as a plain pointer, so MoonBit cannot supply the out slot).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
const AVC1 : UInt32 = 0x61766331 // kCMVideoCodecType_H264

///|
fn key(
  k : @CoreFoundation.CFString?,
  what : String,
) -> @CoreFoundation.CFString {
  need(k, what)
}

///|
test "VTCopyVideoEncoderList" {
  let list = need(
    @VideoToolbox.vt_copy_video_encoder_list(None),
    "VTCopyVideoEncoderList",
  )
  let n = @CoreFoundation.cf_array_get_count(list.raw())
  assert_true(n > 0L)
  let codec_key = key(
    @VideoToolbox.k_vt_video_encoder_list_codec_type(),
    "CodecType",
  )
  let id_key = key(
    @VideoToolbox.k_vt_video_encoder_list_encoder_id(),
    "EncoderID",
  )
  let mut h264 = false
  for i in 0L..<n {
    let entry = @CoreFoundation.CFDictionary::from_cftype(
      need(@CoreFoundation.cf_array_get_value(list.raw(), i), "entry"),
    )
    let codec = need(
      @CoreFoundation.cf_dictionary_get(entry, codec_key),
      "codec",
    )
    let id = need(@CoreFoundation.cf_dictionary_get(entry, id_key), "id")
    assert_true(
      @CoreFoundation.cfstring_length(@CoreFoundation.CFString::from_cftype(id)) >
      0L,
    )
    if @CoreFoundation.cf_number_get_i64(
        @CoreFoundation.CFNumber::from_cftype(codec),
      ) ==
      AVC1.to_int64() {
      h264 = true
    }
  }
  assert_true(h264)
  list.release()
}

///|
test "VTCopySupportedPropertyDictionaryForEncoder returns both outs" {
  let (id_opt, props_opt) = @VideoToolbox.vt_copy_supported_property_dictionary_for_encoder(
    640,
    480,
    AVC1,
    None,
  )
  let id = need(id_opt, "encoderID")
  let props = need(props_opt, "supportedProperties")
  assert_true(@CoreFoundation.cfstring_to_string(id.raw()).length() > 0)
  assert_true(
    @CoreFoundation.cf_dictionary_get(
      props.raw(),
      key(
        @VideoToolbox.k_vt_compression_property_key_average_bit_rate(),
        "AverageBitRate",
      ),
    )
    is Some(_),
  )
  props.release()
  id.release()
  // Unknown codec: both outs come back empty.
  let (bad_id, bad_props) = @VideoToolbox.vt_copy_supported_property_dictionary_for_encoder(
    640,
    480,
    0x7a7a7a7a,
    None,
  )
  assert_true(bad_id is None)
  assert_true(bad_props is None)
}

///|
test "VTCompressionSession configure and prepare" {
  let session_owned = need(
    @VideoToolbox.vt_compression_session_create(
      @CoreFoundation.cf_null(),
      640,
      480,
      AVC1,
      None,
      None,
      @CoreFoundation.cf_null(),
      @Objc2Runtime.Ptr::null(),
      @Objc2Runtime.Ptr::null(),
    ),
    "VTCompressionSessionCreate",
  )
  let session = session_owned.raw()
  let cf = @Objc2Runtime.CFType::from_ptr(session.as_ptr())
  assert_eq(
    @CoreFoundation.cf_get_type_id(cf),
    @VideoToolbox.vt_compression_session_get_type_id(),
  )
  let vt = @VideoToolbox.VTSession::from_ptr(session.as_ptr())
  let supported = need(
    @VideoToolbox.vt_session_copy_supported_property_dictionary(vt),
    "supported",
  )
  let realtime = key(
    @VideoToolbox.k_vt_compression_property_key_real_time(),
    "RealTime",
  )
  assert_true(
    @CoreFoundation.cf_dictionary_get(supported.raw(), realtime) is Some(_),
  )
  supported.release()

  @VideoToolbox.vt_session_set_property(
    vt,
    realtime,
    Some(@CoreFoundation.cf_boolean(true).as_cftype()),
  )
  let rate = need(@CoreFoundation.cf_number_i32(1_000_000), "rate")
  @VideoToolbox.vt_session_set_property(
    vt,
    key(
      @VideoToolbox.k_vt_compression_property_key_average_bit_rate(),
      "AverageBitRate",
    ),
    Some(rate.raw().as_cftype()),
  )
  // A read-only / unknown key is rejected with a VT error code.
  let pending = key(
    @VideoToolbox.k_vt_compression_property_key_number_of_pending_frames(),
    "NumberOfPendingFrames",
  )
  let status = @VideoToolbox.vt_session_set_property_status(
    vt,
    pending,
    Some(rate.raw().as_cftype()),
  )
  assert_true(
    status == @VideoToolbox.kVTPropertyReadOnlyErr ||
    status == @VideoToolbox.kVTPropertyNotSupportedErr,
  )
  @VideoToolbox.vt_compression_session_prepare_to_encode_frames(session)
  assert_true(
    @Objc2Runtime.CFType::from_ptr(
      @VideoToolbox.vt_compression_session_get_pixel_buffer_pool(session).as_ptr(),
    ) !=
    @CoreFoundation.cf_null(),
  )
  @VideoToolbox.vt_compression_session_invalidate(session)
  session_owned.release()
}

///|
test "VTPixelTransferSession create" {
  let session = need(
    @VideoToolbox.vt_pixel_transfer_session_create(@CoreFoundation.cf_null()),
    "VTPixelTransferSessionCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(
      @VideoToolbox.vtpixeltransfersession_as_cftype(session.raw()),
    ),
    @VideoToolbox.vt_pixel_transfer_session_get_type_id(),
  )
  @VideoToolbox.vt_pixel_transfer_session_invalidate(session.raw())
  session.release()
}

///|
test "VTPixelRotationSession create" {
  let session = need(
    @VideoToolbox.vt_pixel_rotation_session_create(@CoreFoundation.cf_null()),
    "VTPixelRotationSessionCreate",
  )
  let cf = @Objc2Runtime.CFType::from_ptr(session.raw().as_ptr())
  assert_eq(
    @CoreFoundation.cf_get_type_id(cf),
    @VideoToolbox.vt_pixel_rotation_session_get_type_id(),
  )
  assert_true(
    @VideoToolbox.vt_pixel_rotation_session_get_type_id() !=
    @VideoToolbox.vt_pixel_transfer_session_get_type_id(),
  )
  @VideoToolbox.vt_pixel_rotation_session_invalidate(session.raw())
  session.release()
}

///|
test "error codes and domain" {
  assert_eq(@VideoToolbox.kVTParameterErr, -12902)
  assert_eq(
    @VideoToolbox.kVTPixelRotationNotSupportedErr, @VideoToolbox.kVTImageRotationNotSupportedErr,
  )
  assert_eq(@VideoToolbox.kVTUnlimitedFrameDelayCount, -1)
  match @VideoToolbox.vt_frame_processor_error_domain() {
    Some(d) => assert_eq(d, "VTFrameProcessorErrorDomain")
    None => ()
  }
  // A codec that does not exist has no hardware decoder.
  assert_false(@VideoToolbox.vt_is_hardware_decode_supported(0x7a7a7a7a))
}
