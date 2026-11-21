///|
/// Idiomatic MoonBit helpers for `CIFilter` and `CIContext`.

///|
/// Look up a built-in `CIFilter` by MoonBit `String` name (`+[CIFilter filterWithName:]`).
pub fn CIFilter::named(name : String) -> CIFilter? {
  CIFilter::filter_with_name(@Foundation.NSString::of(name))
}

///|
/// Set an ObjC input parameter on `self` via Key-Value Coding (`-[NSObject setValue:forKey:]`).
pub fn[T : @Objc2Runtime.ObjCObject] CIFilter::set_input(
  self : CIFilter,
  key : String,
  value : T,
) -> Unit {
  self
  .as_nsobject()
  .set_value_for_key(
    Some(@Foundation.NSObject::from_object(value.as_object())),
    @Foundation.NSString::of(key),
  )
}

///|
/// Render `rect` of `image` into a GC-managed `CFRetained[CGImage]` (`-[CIContext createCGImage:fromRect:]`).
pub fn CIContext::create_cg_image_retained(
  self : CIContext,
  image : CIImage,
  rect : @CoreFoundation.CGRect,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]? {
  @Objc2Runtime.CFRetained::adopt(self.create_cg_image_from_rect(image, rect))
}
