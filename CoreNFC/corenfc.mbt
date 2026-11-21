///|
/// Handwritten class lookup. Generate is empty on macOS (iOS headers).
/// `NFCNDEFReaderSession` is the usual entry type.

///|
pub fn nfc_ndef_reader_session_is_nsobject_subclass() -> Bool {
  @Objc2Runtime.msg_send_bool_cls_class(
    @Objc2Runtime.class_get(b"NFCNDEFReaderSession"),
    @Objc2Runtime.sel_register(b"isSubclassOfClass:"),
    @Objc2Runtime.class_get(b"NSObject"),
  )
}
