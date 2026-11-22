///|
/// Ergonomic `NSView` local file-drop destination using `@Objc2Runtime.ClassDecl`
/// (`NSPasteboardTypeFileURL`).

///|
fn file_url_pasteboard_type() -> String {
  match ns_pasteboard_type_file_url() {
    Some(t) => t
    None => "public.file-url"
  }
}

///|
fn extract_local_file_paths(info : NSDraggingInfo) -> Array[String] {
  let out : Array[String] = []
  let ptype = file_url_pasteboard_type()
  let pb = info.dragging_pasteboard()
  match pb.pasteboard_items() {
    None => ()
    Some(items) =>
      for item in items.to_array() {
        match item.string_for_type(ptype) {
          None => ()
          Some(uri) =>
            match @Foundation.NSURL::parse(uri) {
              None => ()
              Some(url) =>
                if url.is_file_url() {
                  let local_host = match url.host() {
                    None => true
                    Some(h) => h == "" || h.to_lower() == "localhost"
                  }
                  if local_host {
                    match url.path() {
                      Some(p) => if p.has_prefix("/") { out.push(p) }
                      None => ()
                    }
                  }
                }
            }
        }
      }
  }
  out
}

///|
/// Register `self` as a local file-drop destination (`NSPasteboardTypeFileURL`),
/// invoking `handler(paths, local_point)` when local files are dropped.
///
/// Installs a bounds-tracking `NSView` subclass (`Obc2AppKitFileDropView_<image_id>`)
/// implementing `NSDraggingDestination` underneath existing subviews and returns
/// a `Subscription` whose `cancel()` unregisters dragged types and removes the
/// drop target view.
pub fn NSView::on_file_drop(
  self : NSView,
  handler : (Array[String], @CoreFoundation.CGPoint) -> Bool,
) -> @Objc2Runtime.Subscription {
  let active = Ref(true)
  let copy_op = NSDragOperation::copy()
  let none_op = NSDragOperation::none()
  let decl = NSView::subclass(
      "Obc2AppKitFileDropView_\{@Objc2Runtime.image_id()}",
    )
    .conform("NSDraggingDestination")
    |> NSDraggingDestination::on_dragging_entered(fn(_me, info) {
      if !active.val {
        return none_op
      }
      let mask = info.dragging_source_operation_mask()
      if (mask & copy_op) != none_op &&
        extract_local_file_paths(info).length() > 0 {
        copy_op
      } else {
        none_op
      }
    })
    |> NSDraggingDestination::on_dragging_updated(fn(_me, info) {
      if !active.val {
        return none_op
      }
      let mask = info.dragging_source_operation_mask()
      if (mask & copy_op) != none_op &&
        extract_local_file_paths(info).length() > 0 {
        copy_op
      } else {
        none_op
      }
    })
    |> NSDraggingDestination::on_prepare_for_drag_operation(fn(_me, info) {
      active.val && extract_local_file_paths(info).length() > 0
    })
    |> NSDraggingDestination::on_perform_drag_operation(fn(me, info) {
      if !active.val {
        return false
      }
      let paths = extract_local_file_paths(info)
      if paths.is_empty() {
        return false
      }
      let view = NSView::from_object(me.as_object())
      let local_pt = view.convert_point_from_view(info.dragging_location())
      handler(paths, local_pt)
    })
  let bounds = self.bounds()
  let drop_obj = decl.instance_with(fn(o) {
    Some(NSView::from_object(o).init_with_frame(bounds).as_object())
  })
  match drop_obj {
    None => @Objc2Runtime.Subscription::empty()
    Some(obj) => {
      let drop_view = NSView::from_object(obj)
      drop_view.set_autoresizing_mask(
        NSAutoresizingMaskOptions::view_width_sizable() |
        NSAutoresizingMaskOptions::view_height_sizable(),
      )
      drop_view.register_for_dragged_types(
        @Foundation.NSArrayOf::from_array([
          @Foundation.NSString::of(file_url_pasteboard_type()),
        ]),
      )
      self.add_subview_positioned(drop_view, NSWindowOrderingMode::below())
      let weak_drop = @Objc2Runtime.WeakRef::new(drop_view)
      @Objc2Runtime.Subscription::with_active(
        fn() {
          if active.val {
            active.val = false
            match weak_drop.get() {
              Some(v) => {
                v.unregister_dragged_types()
                v.remove_from_superview()
              }
              None => ()
            }
          }
        },
        fn() { active.val },
      )
    }
  }
}
