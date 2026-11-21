///|
/// Idiomatic MoonBit helpers for `VNImageRequestHandler`.

///|
/// Construct a `VNImageRequestHandler` from encoded image `NSData` with empty options.
pub fn VNImageRequestHandler::from_data(
  data : @Foundation.NSData,
) -> VNImageRequestHandler? {
  let empty_opts : Array[(@Foundation.NSString, @Foundation.NSObject)] = []
  let opts = @Foundation.NSDictionary::of_pairs(empty_opts)
  match VNImageRequestHandler::alloc() {
    None => None
    Some(h) => h.init_with_data_options(data, opts)
  }
}

///|
/// Construct a `VNImageRequestHandler` from a `CGImage` with empty options.
pub fn VNImageRequestHandler::from_cg_image(
  image : @CoreGraphics.CGImage,
) -> VNImageRequestHandler? {
  let empty_opts : Array[(@Foundation.NSString, @Foundation.NSObject)] = []
  let opts = @Foundation.NSDictionary::of_pairs(empty_opts)
  match VNImageRequestHandler::alloc() {
    None => None
    Some(h) => h.init_with_cg_image_options(image, opts)
  }
}

///|
/// Execute an array of `VNRequest` instances synchronously (`-[VNImageRequestHandler performRequests:error:]`).
pub fn VNImageRequestHandler::perform(
  self : VNImageRequestHandler,
  requests : Array[VNRequest],
) -> Unit raise @Objc2Runtime.CocoaError {
  self.perform_requests_error(@Foundation.NSArrayOf::from_array(requests))
}

///|
/// Offload `-[VNImageRequestHandler performRequests:error:]` onto a background GCD worker queue
/// and suspend the current coroutine until completion.
pub async fn VNImageRequestHandler::perform_async(
  self : VNImageRequestHandler,
  requests : Array[VNRequest],
) -> Unit {
  @Objc2Runtime.dispatch_bg_bool_id_error_async(
    self.as_object(),
    @Objc2Runtime.sel_register(b"performRequests:error:"),
    @Foundation.NSArray::of(requests).as_object(),
  )
}
