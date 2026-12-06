///|
/// - **Overlay**: higher-order

///|
#borrow(view, blk)
extern "C" fn objc2_uikit_register_user_interface_style_change(
  view : Object,
  blk : @Objc2Runtime.Block,
) -> NullableObject = "objc2_uikit_register_user_interface_style_change"

///|
#borrow(view, reg)
extern "C" fn objc2_uikit_unregister_trait_changes(
  view : Object,
  reg : Object,
) -> Unit = "objc2_uikit_unregister_trait_changes"

///|
/// Observe `UITraitUserInterfaceStyle` trait changes on `self`
/// (`registerForTraitChanges:withHandler:` on iOS 17+ / tvOS 17+ / visionOS 1+).
/// Returns an idempotent `@Objc2Runtime.Subscription` whose `cancel()` calls
/// `unregisterForTraitChanges:`. Automatically binds to `self` via `on_dealloc`
/// so discarding the `Subscription` cleans up the registration state when
/// `self` deallocates. On macOS or unsupported OS versions, returns an inactive
/// subscription.
pub fn UIView::on_user_interface_style_change(
  self : UIView,
  handler : (UIView) -> Unit,
) -> @Objc2Runtime.Subscription {
  let blk = match
    @Objc2Runtime.block_id_id(fn(env_opt, _prev) {
      match env_opt {
        Some(o) => handler(UIView::from_object(o))
        None => ()
      }
    }) {
    Some(b) => b
    None => return @Objc2Runtime.Subscription::empty()
  }
  match
    @Objc2Runtime.adopt_object(
      objc2_uikit_register_user_interface_style_change(self.as_object(), blk),
    ) {
    Some(reg) => {
      let view_ref = @Objc2Runtime.WeakRef::new(self)
      let reg_slot : Ref[Object?] = { val: Some(reg), }
      let dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let teardown = fn() {
        match reg_slot.val {
          Some(r) => {
            reg_slot.val = None
            match view_ref.get() {
              Some(v) => objc2_uikit_unregister_trait_changes(v.as_object(), r)
              None => ()
            }
          }
          None => ()
        }
        match dealloc_slot.val {
          Some(d) => {
            dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
      }
      dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
      )
      @Objc2Runtime.Subscription::with_active(teardown, fn() {
        !(reg_slot.val is None)
      })
    }
    None => @Objc2Runtime.Subscription::empty()
  }
}
