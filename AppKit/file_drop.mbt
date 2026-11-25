///|
/// - **Overlay**: higher-order
///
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
fn install_file_drop_view(
  host : NSView,
  on_entered : (Array[String], @CoreFoundation.CGPoint) -> Bool,
  on_updated : (Array[String], @CoreFoundation.CGPoint) -> Bool,
  on_exited : () -> Unit,
  on_perform : (Array[String], @CoreFoundation.CGPoint) -> Bool,
  on_ended : () -> Unit,
) -> @Objc2Runtime.Subscription {
  let active = Ref(true)
  let copy_op = NSDragOperation::copy()
  let none_op = NSDragOperation::none()
  let local_pt = fn(me : NSDraggingDestination, info : NSDraggingInfo) {
    NSView::from_object(me.as_object()).convert_point_from_view(
      info.dragging_location(),
    )
  }
  let decl = NSView::subclass(
      "Obc2AppKitFileDropView_\{@Objc2Runtime.image_id()}",
    )
    .conform("NSDraggingDestination")
    |> NSDraggingDestination::on_wants_periodic_dragging_updates(fn(_me) {
      false
    })
    |> NSDraggingDestination::on_dragging_entered(fn(me, info) {
      if !active.val {
        return none_op
      }
      let mask = info.dragging_source_operation_mask()
      let paths = extract_local_file_paths(info)
      if (mask & copy_op) != none_op &&
        paths.length() > 0 &&
        on_entered(paths, local_pt(me, info)) {
        copy_op
      } else {
        none_op
      }
    })
    |> NSDraggingDestination::on_dragging_updated(fn(me, info) {
      if !active.val {
        return none_op
      }
      let mask = info.dragging_source_operation_mask()
      let paths = extract_local_file_paths(info)
      if (mask & copy_op) != none_op &&
        paths.length() > 0 &&
        on_updated(paths, local_pt(me, info)) {
        copy_op
      } else {
        none_op
      }
    })
    |> NSDraggingDestination::on_dragging_exited(fn(_me, _info) {
      if active.val {
        on_exited()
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
      on_perform(paths, local_pt(me, info))
    })
    |> NSDraggingDestination::on_dragging_ended(fn(_me, _info) {
      if active.val {
        on_ended()
      }
    })
  let bounds = host.bounds()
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
      host.add_subview_positioned(drop_view, NSWindowOrderingMode::below())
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
  install_file_drop_view(
    self,
    fn(_paths, _pt) { true },
    fn(_paths, _pt) { true },
    fn() { () },
    handler,
    fn() { () },
  )
}

///|
/// Register `self` as a local file-drop destination with full drag lifecycle
/// callbacks (`on_entered`, `on_updated`, `on_exited`, `on_perform`, `on_ended`).
pub fn NSView::on_file_drop_events(
  self : NSView,
  on_entered? : (Array[String], @CoreFoundation.CGPoint) -> Bool = fn(_p, _pt) {
    true
  },
  on_updated? : (Array[String], @CoreFoundation.CGPoint) -> Bool = fn(_p, _pt) {
    true
  },
  on_exited? : () -> Unit = fn() { () },
  on_perform~ : (Array[String], @CoreFoundation.CGPoint) -> Bool,
  on_ended? : () -> Unit = fn() { () },
) -> @Objc2Runtime.Subscription {
  install_file_drop_view(
    self, on_entered, on_updated, on_exited, on_perform, on_ended,
  )
}

///|
fn normalize_drag_file_url(raw : String) -> @Foundation.NSURL? {
  if raw == "" {
    return None
  }
  if raw.has_prefix("file:") {
    match @Foundation.NSURL::parse(raw) {
      None => None
      Some(url) =>
        if !url.is_file_url() {
          None
        } else {
          match url.path() {
            Some(p) => if p.has_prefix("/") { Some(url) } else { None }
            None => None
          }
        }
    }
  } else if raw.has_prefix("/") {
    Some(@Foundation.NSURL::file_url_with_path(raw))
  } else {
    None
  }
}

///|
let active_drag_sources : Map[@Objc2Runtime.Object, Unit] = Map([])

///|
/// Start an outbound `NSDraggingSession` from `self` for local file paths or
/// `file://` URLs (`NSPasteboardTypeFileURL` + `NSDraggingItem` with workspace
/// file icon, and an `NSDraggingSource` subclass scoped with `image_id()`).
///
/// Returns `false` if `self` has no window, no valid absolute file paths/URLs
/// were provided, or AppKit declines to start the drag session.
pub fn NSView::begin_file_drag(
  self : NSView,
  paths : Array[String],
  event : NSEvent,
) -> Bool {
  if self.window() is None || paths.is_empty() {
    return false
  }
  let ptype = file_url_pasteboard_type()
  let at = self.convert_point_from_view(event.location_in_window())
  let side = 32.0
  let items : Array[NSDraggingItem] = []
  for raw in paths {
    match normalize_drag_file_url(raw) {
      None => ()
      Some(url) => {
        let file_path = match url.path() {
          Some(p) => p
          None => continue
        }
        let url_str = match url.absolute_string() {
          Some(s) => s
          None => continue
        }
        let pb_item = NSPasteboardItem::new()
        if !pb_item.set_string(url_str, for_type=ptype) {
          continue
        }
        ignore(
          pb_item.set_property_list(
            @Foundation.NSArrayOf::from_array([
              @Foundation.NSString::of(file_path),
            ])
            .as_nsarray()
            .as_nsobject(),
            for_type="NSFilenamesPboardType",
          ),
        )
        let drag_item = NSDraggingItem::alloc().init_with_pasteboard_writer(
          pb_item.as_nspasteboardwriting(),
        )
        let icon = NSWorkspace::shared_workspace().icon_for_file(file_path)
        icon.set_size(@CoreFoundation.CGSize::new(side, side))
        let i = items.length().to_double()
        let frame = @CoreFoundation.CGRect::new(
          at.x - side / 2.0 + i * 8.0,
          at.y - side / 2.0 - i * 8.0,
          side,
          side,
        )
        drag_item.set_dragging_frame_contents(
          frame,
          contents=icon.as_nsobject(),
        )
        items.push(drag_item)
      }
    }
  }
  if items.is_empty() {
    return false
  }
  let decl = @Objc2Runtime.ClassDecl::new(
      "Obc2AppKitFileDragSource_\{@Objc2Runtime.image_id()}",
    )
    .conform("NSDraggingSource")
    |> NSDraggingSource::on_source_operation_mask_for_dragging_context(fn(
      _me,
      _session,
      _ctx
    ) {
      NSDragOperation::copy()
    })
    |> NSDraggingSource::on_ended_at_point(fn(me, _session, _pt, _op) {
      active_drag_sources.remove(me.as_object())
    })
  let source_obj = match decl.instance() {
    Some(o) => o
    None => return false
  }
  active_drag_sources[source_obj] = ()
  let ns_items = @Foundation.NSArrayOf::from_array(items)
  let session_opt = @Objc2Runtime.msg_send_id_id_id_id(
    self.as_object(),
    @Objc2Runtime.sel_register(b"beginDraggingSessionWithItems:event:source:"),
    ns_items.as_nsarray().as_object(),
    event.as_object(),
    source_obj,
    @Objc2Runtime.Other,
  )
  match session_opt {
    None => {
      active_drag_sources.remove(source_obj)
      false
    }
    Some(session_obj) => {
      NSDraggingSession::from_object(session_obj).set_animates_to_starting_positions_on_cancel_or_fail(
        true,
      )
      true
    }
  }
}
