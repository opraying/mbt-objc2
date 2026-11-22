///|
/// Unique associated-object key holding a control/menu-item's `Obc2AppKitActionTarget`
/// instance alive as long as the control/menu-item itself.
fn action_assoc_key() -> @Objc2Runtime.Ptr {
  @Objc2Runtime.Ptr::from_addr(0x4F424A3241435401L)
}

///|
/// Register a closure action on `self`, returning a `Subscription` whose
/// `cancel()` clears `target`/`action` and detaches the closure.
pub fn NSControl::on_action(
  self : NSControl,
  handler : (NSControl) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target = @Objc2Runtime.ClassDecl::new("Obc2AppKitActionTarget")
    .action("invokeAction:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(NSControl::from_object(obj))
        None =>
          match weak_self.get() {
            Some(ctrl) => handler(ctrl)
            None => ()
          }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::new(fn() { () })
    Some(target_obj) => {
      let key = action_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_target(Some(@Foundation.NSObject::from_object(target_obj)))
      self.set_action(Some(@Objc2Runtime.sel_register(b"invokeAction:")))
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(ctrl) => {
            ctrl.set_action(None)
            ctrl.set_target(None)
            @Objc2Runtime.set_associated_object(
              ctrl,
              key,
              None,
              @Objc2Runtime.RetainNonatomic,
            )
          }
          None => ()
        }
      })
    }
  }
}

///|
/// Register a closure action on `self`, returning a `Subscription` whose
/// `cancel()` clears `target`/`action` and detaches the closure.
pub fn NSMenuItem::on_action(
  self : NSMenuItem,
  handler : (NSMenuItem) -> Unit,
) -> @Objc2Runtime.Subscription {
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let target = @Objc2Runtime.ClassDecl::new("Obc2AppKitActionTarget")
    .action("invokeAction:", fn(_me, sender) {
      match sender {
        Some(obj) => handler(NSMenuItem::from_object(obj))
        None =>
          match weak_self.get() {
            Some(item) => handler(item)
            None => ()
          }
      }
    })
    .instance()
  match target {
    None => @Objc2Runtime.Subscription::new(fn() { () })
    Some(target_obj) => {
      let key = action_assoc_key()
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(target_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_target(Some(@Foundation.NSObject::from_object(target_obj)))
      self.set_action(Some(@Objc2Runtime.sel_register(b"invokeAction:")))
      @Objc2Runtime.Subscription::new(fn() {
        match weak_self.get() {
          Some(item) => {
            item.set_action(None)
            item.set_target(None)
            @Objc2Runtime.set_associated_object(
              item,
              key,
              None,
              @Objc2Runtime.RetainNonatomic,
            )
          }
          None => ()
        }
      })
    }
  }
}
