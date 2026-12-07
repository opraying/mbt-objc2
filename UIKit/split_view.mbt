///|
/// - **Overlay**: higher-order
///
/// Ergonomic instance-level Safe Area observation (`UIView` / `UIViewController`)
/// and minimal non-breaking `UISplitViewController` composition + weak-delegate
/// retention helpers for `UIKit`. All functions guard `is_uikit_available()` so
/// plain macOS host builds stay safe.

///|
let uikit_safe_area_probe_decl : Ref[@Objc2Runtime.ClassDecl?] = { val: None, }

///|
let uikit_safe_area_probe_handlers : Map[Int64, () -> Unit] = Map([])

///|
fn uikit_split_delegate_assoc_key() -> @Objc2Runtime.Ptr {
  @Objc2Runtime.Ptr::from_addr(0x4F42325549535643L)
}

///|
fn ensure_safe_area_probe_decl() -> @Objc2Runtime.ClassDecl {
  match uikit_safe_area_probe_decl.val {
    Some(d) => d
    None => {
      let d = @Objc2Runtime.ClassDecl::deriving(
          "Obc2UIKitSafeAreaProbeView_\{@Objc2Runtime.image_id()}",
          UIView::static_class(),
        )
        |> UIView::on_safe_area_insets_did_change(fn(probe) {
          let key = probe.as_object().raw_ptr().addr()
          match uikit_safe_area_probe_handlers.get(key) {
            Some(cb) => cb()
            None => ()
          }
        })
      uikit_safe_area_probe_decl.val = Some(d)
      d
    }
  }
}

///|
/// Observe `-safeAreaInsetsDidChange` on an already-allocated `UIView` by
/// attaching an invisible, non-interactive passthrough probe subview sharing a
/// single lazy `UIView` subclass (zero swizzling, zero per-view class growth).
///
/// Invokes `handler(insets)` whenever `self.safeAreaInsets` changes (rotation,
/// Dynamic Island orientation swap, Split View, `additionalSafeAreaInsets`).
/// Automatically detaches and releases `handler` when `Subscription::cancel()`
/// is called or `self` deallocates. On macOS without UIKit, returns
/// `Subscription::empty()`.
pub fn UIView::on_safe_area_change(
  self : UIView,
  handler : (UIEdgeInsets) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let decl = ensure_safe_area_probe_decl()
  let probe = match decl.instance() {
    Some(obj) => UIView::from_object(obj)
    None => return @Objc2Runtime.Subscription::empty()
  }
  probe.set_user_interaction_enabled(false)
  probe.set_background_color(Some(UIColor::clear_color()))
  probe.set_alpha(0.0)
  self.add_subview(probe)
  probe.fill_superview()

  let key = probe.as_object().raw_ptr().addr()
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let weak_probe = @Objc2Runtime.WeakRef::new(probe)
  let active : Ref[Bool] = { val: true, }
  let self_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
  let probe_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }

  uikit_safe_area_probe_handlers[key] = fn() {
    if active.val {
      match weak_self.get() {
        Some(owner) => handler(owner.safe_area_insets_or_zero())
        None => ()
      }
    }
  }

  let teardown = fn() {
    if !active.val {
      return
    }
    active.val = false
    uikit_safe_area_probe_handlers.remove(key)
    match self_dealloc_slot.val {
      Some(d) => {
        self_dealloc_slot.val = None
        d.cancel()
      }
      None => ()
    }
    match probe_dealloc_slot.val {
      Some(d) => {
        probe_dealloc_slot.val = None
        d.cancel()
      }
      None => ()
    }
    match weak_probe.get() {
      Some(p) => p.remove_from_superview()
      None => ()
    }
  }
  self_dealloc_slot.val = Some(
    @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
  )
  probe_dealloc_slot.val = Some(
    @Objc2Runtime.on_dealloc(probe.as_object(), fn() { teardown() }),
  )
  @Objc2Runtime.Subscription::with_active(teardown, fn() { active.val })
}

///|
/// Observe safe-area inset changes on `self`'s root view (`self.view()`).
/// Loads `self`'s view if needed and attaches `UIView::on_safe_area_change`.
/// On macOS without UIKit, returns `Subscription::empty()`.
pub fn UIViewController::on_safe_area_change(
  self : UIViewController,
  handler : (UIEdgeInsets) -> Unit,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  self.load_view_if_needed()
  match self.view() {
    Some(v) => v.on_safe_area_change(handler)
    None => @Objc2Runtime.Subscription::empty()
  }
}

///|
/// Construct a two-column (`UISplitViewControllerStyle::double_column()`)
/// `UISplitViewController` wired with `primary` (sidebar) and `secondary`
/// (detail) controllers plus optional split behavior, display mode, and primary
/// column width constraints.
///
/// Returns `None` on macOS host stubs or platforms where `UISplitViewController`
/// is unavailable.
pub fn UISplitViewController::double_column(
  primary : UIViewController,
  secondary : UIViewController,
  preferred_split_behavior~ : UISplitViewControllerSplitBehavior = UISplitViewControllerSplitBehavior::automatic(),
  preferred_display_mode~ : UISplitViewControllerDisplayMode = UISplitViewControllerDisplayMode::automatic(),
  min_primary_width~ : Double = 0.0,
  max_primary_width~ : Double = 0.0,
  preferred_primary_width~ : Double = 0.0,
) -> UISplitViewController? {
  guard is_uikit_available() else { return None }
  guard UISplitViewController::static_class() is Some(_) else { return None }
  let svc = UISplitViewController::new_with_style(
    UISplitViewControllerStyle::double_column(),
  )
  svc.set_view_controller(
    Some(primary),
    for_column=UISplitViewControllerColumn::primary(),
  )
  svc.set_view_controller(
    Some(secondary),
    for_column=UISplitViewControllerColumn::secondary(),
  )
  svc.set_preferred_split_behavior(preferred_split_behavior)
  svc.set_preferred_display_mode(preferred_display_mode)
  if min_primary_width > 0.0 {
    svc.set_minimum_primary_column_width(min_primary_width)
  }
  if max_primary_width > 0.0 {
    svc.set_maximum_primary_column_width(max_primary_width)
  }
  if preferred_primary_width > 0.0 {
    svc.set_preferred_primary_column_width(preferred_primary_width)
  }
  Some(svc)
}

///|
/// Attach a weak-delegate-safe `UISplitViewControllerDelegate` to `self`
/// observing column show/hide and collapse/expand transitions.
///
/// The delegate is retained on `self` via an associated object and cleaned up
/// automatically when `self` or the delegate deallocates, when replaced by a
/// newer `on_column_visibility_change`, or when `Subscription::cancel()` is
/// called. On macOS without UIKit, returns `Subscription::empty()`.
pub fn UISplitViewController::on_column_visibility_change(
  self : UISplitViewController,
  on_show? : (UISplitViewControllerColumn) -> Unit,
  on_hide? : (UISplitViewControllerColumn) -> Unit,
  on_collapse_change? : (Bool) -> Unit,
  collapse_top_column? : (UISplitViewControllerColumn) -> UISplitViewControllerColumn,
) -> @Objc2Runtime.Subscription {
  guard is_uikit_available() else { return @Objc2Runtime.Subscription::empty() }
  let weak_self = @Objc2Runtime.WeakRef::new(self)
  let show_slot : Ref[((UISplitViewControllerColumn) -> Unit)?] = {
    val: on_show,
  }
  let hide_slot : Ref[((UISplitViewControllerColumn) -> Unit)?] = {
    val: on_hide,
  }
  let collapse_slot : Ref[((Bool) -> Unit)?] = { val: on_collapse_change, }
  let top_col_slot : Ref[
    ((UISplitViewControllerColumn) -> UISplitViewControllerColumn)?,
  ] = { val: collapse_top_column, }
  let active : Ref[Bool] = { val: true, }
  let base_decl = @Objc2Runtime.ClassDecl::anonymous()
    |> UISplitViewControllerDelegate::on_will_show_column(fn(_me, _svc, col) {
      match show_slot.val {
        Some(f) => f(col)
        None => ()
      }
    })
    |> UISplitViewControllerDelegate::on_will_hide_column(fn(_me, _svc, col) {
      match hide_slot.val {
        Some(f) => f(col)
        None => ()
      }
    })
    |> UISplitViewControllerDelegate::on_split_view_controller_did_collapse(fn(
      _me,
      _svc,
    ) {
      match collapse_slot.val {
        Some(f) => f(true)
        None => ()
      }
    })
    |> UISplitViewControllerDelegate::on_split_view_controller_did_expand(fn(
      _me,
      _svc,
    ) {
      match collapse_slot.val {
        Some(f) => f(false)
        None => ()
      }
    })
  let final_decl = match collapse_top_column {
    Some(_) =>
      base_decl
      |> UISplitViewControllerDelegate::on_top_column_for_collapsing_to_proposed_top_column(fn(
          _me,
          _svc,
          proposed,
        ) {
          match top_col_slot.val {
            Some(f) => f(proposed)
            None => proposed
          }
        },
      )
    None => base_decl
  }
  match final_decl.instance() {
    None => @Objc2Runtime.Subscription::empty()
    Some(del_obj) => {
      let key = uikit_split_delegate_assoc_key()
      let weak_del = @Objc2Runtime.WeakRef::new(del_obj)
      let svc_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let del_dealloc_slot : Ref[@Objc2Runtime.Subscription?] = { val: None, }
      let teardown = fn() {
        active.val = false
        show_slot.val = None
        hide_slot.val = None
        collapse_slot.val = None
        top_col_slot.val = None
        match svc_dealloc_slot.val {
          Some(d) => {
            svc_dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
        match del_dealloc_slot.val {
          Some(d) => {
            del_dealloc_slot.val = None
            d.cancel()
          }
          None => ()
        }
        match (weak_self.get(), weak_del.get()) {
          (Some(svc), Some(d)) => {
            let d_ptr = d.raw_ptr()
            match svc.delegate() {
              Some(cur) if cur.as_object().raw_ptr() == d_ptr =>
                svc.set_delegate(None)
              _ => ()
            }
            match @Objc2Runtime.get_associated_object(svc, key) {
              Some(cur) if cur.raw_ptr() == d_ptr =>
                @Objc2Runtime.set_associated_object(
                  svc,
                  key,
                  None,
                  @Objc2Runtime.RetainNonatomic,
                )
              _ => ()
            }
          }
          _ => ()
        }
      }
      svc_dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(self.as_object(), fn() { teardown() }),
      )
      del_dealloc_slot.val = Some(
        @Objc2Runtime.on_dealloc(del_obj, fn() { teardown() }),
      )
      @Objc2Runtime.set_associated_object(
        self,
        key,
        Some(del_obj),
        @Objc2Runtime.RetainNonatomic,
      )
      self.set_delegate(
        Some(UISplitViewControllerDelegate::from_object(del_obj)),
      )
      @Objc2Runtime.Subscription::with_active(teardown, fn() { active.val })
    }
  }
}
