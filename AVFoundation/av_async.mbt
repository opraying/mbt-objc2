///|
/// Idiomatic MoonBit `async` covers for `AVAsset` asynchronous key-value
/// loading and `AVAssetImageGenerator` asynchronous `CGImage` extraction.
/// Completion blocks execute in pure C on AVFoundation's background media
/// threads via `@Objc2Runtime.AsyncBox` and wake the coroutine over a pipe.

///|
#borrow(pointer)
extern "C" fn av_nsvalue_with_pointer_ffi(
  pointer : @Objc2Runtime.Ptr,
) -> NullableObject = "objc2_NSValue_valueWithPointer_"

///|
#borrow(obj, sel, dst)
extern "C" fn av_msg_send_void_ptr_i64_ffi(
  obj : Object,
  sel : Sel,
  dst : @Objc2Runtime.Ptr,
  size : Int64,
) -> Unit = "objc2_msg_send_void_ptr_i64"

///|
#borrow(obj, sel, key, err_holder)
extern "C" fn av_msg_send_i64_id_holder_ffi(
  obj : Object,
  sel : Sel,
  key : Object,
  err_holder : @Objc2Runtime.Ptr,
) -> Int64 = "objc2_msg_send_i64_id_id"

///|
#borrow(slot)
extern "C" fn av_read_ptr_slot_ffi(
  slot : @Objc2Runtime.Ptr,
) -> @Objc2Runtime.Ptr = "objc2_unwrap"

///|
#borrow(raw_err)
extern "C" fn av_nserror_take_ffi(
  raw_err : @Objc2Runtime.Ptr,
) -> NullableObject = "objc2_nserror_take"

///|
/// Wrap a `CMTime` (`{value, timescale, flags, epoch}`, `@encode` = `{?=qiIq}`)
/// into an `@Foundation.NSValue`.
pub fn ns_value_with_cm_time(
  time : @CoreMedia.CMTime,
) -> @Foundation.NSValue? {
  let raw : Array[Byte] = Array(capacity=24)
  let u_val = time.value.reinterpret_as_uint64()
  for i in 0..<8 {
    raw.push(((u_val >> (i * 8)) & 0xFFUL).to_byte())
  }
  let u_scale = time.timescale.reinterpret_as_uint()
  for i in 0..<4 {
    raw.push(((u_scale >> (i * 8)) & 0xFFU).to_byte())
  }
  let u_flags = time.flags.bits().to_int().reinterpret_as_uint()
  for i in 0..<4 {
    raw.push(((u_flags >> (i * 8)) & 0xFFU).to_byte())
  }
  let u_epoch = time.epoch.reinterpret_as_uint64()
  for i in 0..<8 {
    raw.push(((u_epoch >> (i * 8)) & 0xFFUL).to_byte())
  }
  @Foundation.NSValue::value_with_bytes_obj_c_type(
    Bytes::from_array(raw),
    "{?=qiIq}",
  )
}

///|
/// Query `-[AVAsynchronousKeyValueLoading statusOfValueForKey:error:]`,
/// returning `(AVKeyValueStatus, NSError?)`.
pub fn AVAsynchronousKeyValueLoading::status_of_value_for_key_error(
  self : AVAsynchronousKeyValueLoading,
  key : @Foundation.NSString,
) -> (Int64, @Foundation.NSError?) {
  let slot_data = match @Foundation.NSMutableData::data_with_length(8UL) {
    Some(d) => d
    None =>
      abort(
        "AVAsynchronousKeyValueLoading::status_of_value_for_key_error failed to allocate slot",
      )
  }
  let holder_data = match @Foundation.NSMutableData::data_with_length(8UL) {
    Some(d) => d
    None =>
      abort(
        "AVAsynchronousKeyValueLoading::status_of_value_for_key_error failed to allocate holder",
      )
  }
  let mutable_bytes_sel = @Objc2Runtime.sel_register(b"mutableBytes")
  let slot_ptr = @Objc2Runtime.msg_send_ptr(
    slot_data.as_object(),
    mutable_bytes_sel,
  )
  let holder_ptr = @Objc2Runtime.msg_send_ptr(
    holder_data.as_object(),
    mutable_bytes_sel,
  )
  let ptr_val = match
    @Foundation.NSValue::adopt(av_nsvalue_with_pointer_ffi(slot_ptr)) {
    Some(v) => v
    None =>
      abort(
        "AVAsynchronousKeyValueLoading::status_of_value_for_key_error failed to wrap pointer",
      )
  }
  av_msg_send_void_ptr_i64_ffi(
    ptr_val.as_object(),
    @Objc2Runtime.sel_register(b"getValue:size:"),
    holder_ptr,
    8L,
  )
  let status = av_msg_send_i64_id_holder_ffi(
    self.as_object(),
    @Objc2Runtime.sel_register(b"statusOfValueForKey:error:"),
    key.as_object(),
    holder_ptr,
  )
  let raw_err = av_read_ptr_slot_ffi(slot_ptr)
  let err_opt = match @Objc2Runtime.adopt_nserror(av_nserror_take_ffi(raw_err)) {
    Some(e) => Some(@Foundation.NSError::from_runtime(e))
    None => None
  }
  ignore(slot_data.as_nsdata().len())
  ignore(holder_data.as_nsdata().len())
  (status, err_opt)
}

///|
/// Query `-[AVAsset statusOfValueForKey:error:]`, returning
/// `(AVKeyValueStatus, NSError?)`.
pub fn AVAsset::status_of_value_for_key_error(
  self : AVAsset,
  key : String,
) -> (Int64, @Foundation.NSError?) {
  AVAsynchronousKeyValueLoading::from_object(self.as_object()).status_of_value_for_key_error(
    @Foundation.NSString::of(key),
  )
}

///|
/// Asynchronously load the given property keys on `self` via
/// `loadValuesAsynchronouslyForKeys:completionHandler:`.
pub async fn AVAsset::load_values_for_keys_async(
  self : AVAsset,
  keys : Array[String],
) -> Unit {
  let key_array = @Foundation.NSArrayOf::from_array(
    keys.map(k => @Foundation.NSString::of(k)),
  )
  let box = @Objc2Runtime.AsyncBox::new()
  defer {
    if !box.is_ready() {
      self.cancel_loading()
    }
  }
  AVAsynchronousKeyValueLoading::from_object(self.as_object()).load_values_asynchronously_for_keys_completion_handler_raw(
    key_array,
    box.block_void(),
  )
  box.wait_void()
}

///|
/// Generate a single `CGImage` near `time` asynchronously on AVFoundation's
/// background media queue.
///
/// Returns `(cg_image, actual_time)` (`actual_time` carries the reported
/// value and timescale, flagged valid); raises
/// `@Objc2Runtime.CocoaError` on failure or cancellation.
pub async fn AVAssetImageGenerator::generate_cg_image_async(
  self : AVAssetImageGenerator,
  time : @CoreMedia.CMTime,
) -> (@Objc2Runtime.CFRetained[@CoreGraphics.CGImage], @CoreMedia.CMTime) {
  let cm_val = match ns_value_with_cm_time(time) {
    Some(v) => v
    None =>
      abort(
        "AVAssetImageGenerator::generate_cg_image_async failed to create CMTime NSValue",
      )
  }
  let times = @Foundation.NSArrayOf::from_array([cm_val])
  let box = @Objc2Runtime.AsyncBox::new()
  defer self.cancel_all_cg_image_generation()
  self.generate_cg_images_asynchronously_for_times_completion_handler_raw(
    times,
    box.block_av_cgimage(),
  )
  let (cf, value, timescale) = box.wait_cf_i64_i32_error()
  let image = @Objc2Runtime.CFRetained::adopt(@CoreGraphics.CGImage::from_cftype(cf)).unwrap()
  (image, @CoreMedia.CMTime::new(value, timescale))
}
