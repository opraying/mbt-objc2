///|
/// - **Overlay**: raii-async
///
/// Idiomatic MoonBit `async` covers for `AVAsset` asynchronous key-value
/// loading and `AVAssetImageGenerator` asynchronous `CGImage` extraction.
/// Completion blocks execute in pure C on AVFoundation's background media
/// threads via `@Objc2Runtime.AsyncBox` and wake the coroutine over a pipe.

///|
#borrow(obj, key)
extern "C" fn objc2_av_status_of_value_for_key_error(
  obj : Object,
  key : Object,
) -> Int64 = "objc2_av_status_of_value_for_key_error"

///|
/// Wrap a `CMTime` (`{value, timescale, flags, epoch}`, `@encode` = `{?=qiIq}`)
/// into an `@Foundation.NSValue`.
pub fn ns_value_with_cm_time(time : @CoreMedia.CMTime) -> @Foundation.NSValue? {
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
  Some(
    @Foundation.NSValue::value_with_bytes(
      Bytes::from_array(raw),
      obj_c_type="{?=qiIq}",
    ),
  )
}

///|
/// Query `-[AVAsynchronousKeyValueLoading statusOfValueForKey:error:]`,
/// returning `(AVKeyValueStatus, NSError?)`.
pub fn AVAsynchronousKeyValueLoading::status_of_value_for_key_error(
  self : AVAsynchronousKeyValueLoading,
  key : @Foundation.NSString,
) -> (Int64, @Foundation.NSError?) {
  let status = objc2_av_status_of_value_for_key_error(
    self.as_object(),
    key.as_object(),
  )
  let err_opt = match @Objc2Runtime.take_nserror() {
    Some(e) => Some(@Foundation.NSError::from_runtime(e))
    None => None
  }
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
  defer (if !box.is_ready() { self.cancel_loading() })
  AVAsynchronousKeyValueLoading::from_object(self.as_object()).load_values_asynchronously_for_keys_raw(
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
  self.generate_cg_images_asynchronously_for_times_raw(
    times,
    box.block_av_cgimage(),
  )
  let (cf, value, timescale) = box.wait_cf_i64_i32_error()
  let image = @Objc2Runtime.CFRetained::adopt(
    @CoreGraphics.CGImage::from_cftype(cf),
  ).unwrap()
  (image, @CoreMedia.CMTime::new(value, timescale))
}

///|
/// Query camera (`AVMediaTypeVideo`) authorization status via
/// `+[AVCaptureDevice authorizationStatusForMediaType:]`. Returns
/// `AVAuthorizationStatus::restricted()` when `AVCaptureDevice` is unavailable.
pub fn AVCaptureDevice::video_authorization_status() -> AVAuthorizationStatus {
  guard AVCaptureDevice::static_class() is Some(_) else {
    return AVAuthorizationStatus::restricted()
  }
  let media = av_media_type_video().unwrap_or("vide")
  AVCaptureDevice::authorization_status_for_media_type(media)
}

///|
/// Query microphone (`AVMediaTypeAudio`) authorization status via
/// `+[AVCaptureDevice authorizationStatusForMediaType:]`. Returns
/// `AVAuthorizationStatus::restricted()` when `AVCaptureDevice` is unavailable.
pub fn AVCaptureDevice::audio_authorization_status() -> AVAuthorizationStatus {
  guard AVCaptureDevice::static_class() is Some(_) else {
    return AVAuthorizationStatus::restricted()
  }
  let media = av_media_type_audio().unwrap_or("soun")
  AVCaptureDevice::authorization_status_for_media_type(media)
}

///|
/// Asynchronously request camera (`AVMediaTypeVideo`) capture permission via
/// `+[AVCaptureDevice requestAccessForMediaType:completionHandler:]`.
/// Returns `false` when `AVCaptureDevice` is unavailable.
pub async fn AVCaptureDevice::request_video_access_async() -> Bool raise @Objc2Runtime.CocoaError {
  guard AVCaptureDevice::static_class() is Some(_) else { return false }
  let media = av_media_type_video().unwrap_or("vide")
  AVCaptureDevice::request_access_for_media_type_async(media)
}

///|
/// Asynchronously request microphone (`AVMediaTypeAudio`) capture permission
/// via `+[AVCaptureDevice requestAccessForMediaType:completionHandler:]`.
/// Returns `false` when `AVCaptureDevice` is unavailable.
pub async fn AVCaptureDevice::request_audio_access_async() -> Bool raise @Objc2Runtime.CocoaError {
  guard AVCaptureDevice::static_class() is Some(_) else { return false }
  let media = av_media_type_audio().unwrap_or("soun")
  AVCaptureDevice::request_access_for_media_type_async(media)
}
