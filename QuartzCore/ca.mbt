///|
/// - **Overlay**: builder-values

///|
/// Runtime `Object` so generated stubs typecheck in this package.
pub using @Objc2Runtime {type Object, type NullableObject, type Class, type Sel}

///|
/// `drawableSize` of a `CAMetalLayer` given as a plain `Object`.
pub fn cametallayer_drawable_size(layer : Object) -> @CoreFoundation.CGSize {
  CAMetalLayer::from_object(layer).drawable_size()
}

///|
/// `setDrawableSize:` on a `CAMetalLayer` given as a plain `Object`.
pub fn cametallayer_set_drawable_size(
  layer : Object,
  size : @CoreFoundation.CGSize,
) -> Unit {
  CAMetalLayer::from_object(layer).set_drawable_size(size)
}
