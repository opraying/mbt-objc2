///|
/// - **Overlay**: higher-order

///|
/// Register `observeValueForKeyPath:ofObject:change:context:` on `decl` as an
/// `NSInvocation`-backed Key-Value Observing override (`void *context` crosses
/// as `@Objc2Runtime.Ptr`).
pub fn NSObject::on_observe_value_for_key_path(
  decl : @Objc2Runtime.ClassDecl,
  f : (NSObject, NSString?, NSObject?, NSDictionary?, @Objc2Runtime.Ptr) -> Unit,
) -> @Objc2Runtime.ClassDecl {
  decl.with_methods(fn(m) {
    m.add_invocation(
      "observeValueForKeyPath:ofObject:change:context:",
      b"v@:@@@^v",
      fn(me, inv) {
        let key_path = inv.arg_object(0).map(fn(o) { NSString::from_object(o) })
        let obj = inv.arg_object(1).map(fn(o) { NSObject::from_object(o) })
        let change = inv
          .arg_object(2)
          .map(fn(o) { NSDictionary::from_object(o) })
        let ctx = inv.arg_ptr(3)
        f(NSObject::from_object(me), key_path, obj, change, ctx)
      },
    )
  })
}

///|
let kvo_next_id : Ref[Int64] = Ref(1L)

///|
let kvo_handlers : Map[Int64, (NSObject?) -> Unit] = Map([])

///|
let kvo_shared_observer : Ref[NSObject?] = Ref(None)

///|
fn kvo_trampoline_observer() -> NSObject {
  match kvo_shared_observer.val {
    Some(obs) => obs
    None => {
      let decl = @Objc2Runtime.ClassDecl::new("Obc2FoundationSharedKvoObserver")
        |> NSObject::on_observe_value_for_key_path(fn(
          _me,
          _key_path,
          _obj,
          change,
          ctx,
        ) {
          let id = @Objc2Runtime.ptr_addr(ctx)
          match kvo_handlers.get(id) {
            None => ()
            Some(handler) => {
              let val = match change {
                None => None
                Some(d) =>
                  match d.get_str("new") {
                    None => None
                    Some(v) =>
                      if NSNull::cast(v) is Some(_) {
                        None
                      } else {
                        Some(v)
                      }
                  }
              }
              handler(val)
            }
          }
        })
      let obs = NSObject::from_object(decl.instance().unwrap())
      kvo_shared_observer.val = Some(obs)
      obs
    }
  }
}

///|
/// Observe `key_path` on `self` with a MoonBit closure and return an idempotent
/// `@Objc2Runtime.Subscription` whose `cancel()` calls
/// `removeObserver:forKeyPath:context:` and releases the handler.
///
/// The handler receives the new value (`NSKeyValueChangeNewKey`), with `NSNull`
/// mapped to `None`. Set `initial=true` to fire once immediately with the
/// current value.
pub fn[S : ToNSString] NSObject::observe_key_path(
  self : NSObject,
  key_path : S,
  initial~ : Bool = false,
  handler : (NSObject?) -> Unit,
) -> @Objc2Runtime.Subscription {
  let kp = key_path.to_nsstring()
  let id = kvo_next_id.val
  kvo_next_id.val = id + 1L
  let ctx = @Objc2Runtime.ptr_from_addr(id)
  let observer = kvo_trampoline_observer()
  kvo_handlers.set(id, handler)
  let opts = if initial {
    NSKeyValueObservingOptions::new() | NSKeyValueObservingOptions::initial()
  } else {
    NSKeyValueObservingOptions::new()
  }
  self.add_observer(observer, for_key_path=kp, options=opts, context=ctx)
  @Objc2Runtime.Subscription::new(fn() {
    kvo_handlers.remove(id)
    self.remove_observer_for_key_path_context(observer, kp, ctx)
  })
}
