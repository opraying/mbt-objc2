///|
/// Handwritten class lookup. Generate is empty on macOS (iOS/visionOS
/// headers). `ARAnchor` is the stable root type.

///|
pub fn ar_anchor_is_nsobject_subclass() -> Bool {
  @Objc2Runtime.msg_send_bool_cls_class(
    @Objc2Runtime.class_get(b"ARAnchor"),
    @Objc2Runtime.sel_register(b"isSubclassOfClass:"),
    @Objc2Runtime.class_get(b"NSObject"),
  )
}
