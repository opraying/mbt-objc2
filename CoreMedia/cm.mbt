///|
/// Handwritten CoreMedia entry points. Spec: `src/base.rs` is version
/// aliases only. `CMTime` / `CMTimeRange` are `@Objc2Runtime` value structs (`values.mbt`).

///|
#borrow(p)
pub extern "C" fn cmblockbuffer_as_cftype(p : CMBlockBuffer) -> CFType = "objc2_assume_object"


