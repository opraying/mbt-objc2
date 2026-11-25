///|
/// - **Overlay**: higher-order

///|
/// Register `observeValueForKeyPath:ofObject:change:context:` on `decl` as an
/// `NSInvocation`-backed Key-Value Observing override (`void *context` crosses
/// as `@Objc2Runtime.Ptr`).
pub fn NSObject::on_observe_value_for_key_path(
  decl : @Objc2Runtime.ClassDecl,
  f : (
    NSObject,
    NSString?,
    NSObject?,
    NSDictionary?,
    @Objc2Runtime.Ptr,
  ) -> Unit,
) -> @Objc2Runtime.ClassDecl {
  decl.with_methods(fn(m) {
    m.add_invocation(
      "observeValueForKeyPath:ofObject:change:context:",
      b"v@:@@@^v",
      fn(me, inv) {
        let key_path = inv.arg_object(0).map(fn(o) { NSString::from_object(o) })
        let obj = inv.arg_object(1).map(fn(o) { NSObject::from_object(o) })
        let change = inv.arg_object(2).map(fn(o) {
          NSDictionary::from_object(o)
        })
        let ctx = inv.arg_ptr(3)
        f(NSObject::from_object(me), key_path, obj, change, ctx)
      },
    )
  })
}
