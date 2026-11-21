///|
/// Idiomatic MoonBit helpers for `MTKView` and `MTKMeshBufferAllocator`
/// (including `MDLMeshBufferAllocator` protocol selectors skipped in `translation-config.toml`).

///|
/// `MDLMeshBufferTypeVertex` (`1`).
pub const MDLMeshBufferTypeVertex : UInt64 = 1UL

///|
/// `MDLMeshBufferTypeIndex` (`2`).
pub const MDLMeshBufferTypeIndex : UInt64 = 2UL

///|
/// `MDLMeshBufferTypeCustom` (`3`).
pub const MDLMeshBufferTypeCustom : UInt64 = 3UL

///|
/// Construct an `MTKView` with `frame` and a Metal device (`alloc` + `initWithFrame:device:`).
pub fn MTKView::with_frame_device(
  frame : @CoreFoundation.CGRect,
  device : Object,
) -> MTKView? {
  match MTKView::alloc() {
    None => None
    Some(v) =>
      v.init_with_frame_device(
        frame,
        device=@Metal.MTLDevice::from_object(device),
      )
  }
}

///|
/// Construct an `MTKMeshBufferAllocator` backed by `device` (`alloc` + `initWithDevice:`).
pub fn MTKMeshBufferAllocator::with_device(
  device : Object,
) -> MTKMeshBufferAllocator? {
  match MTKMeshBufferAllocator::alloc() {
    None => None
    Some(a) => a.init_with_device(@Metal.MTLDevice::from_object(device))
  }
}

///|
/// Allocate an `MTKMeshBuffer` of `length` bytes and `MDLMeshBufferType` (`-[MTKMeshBufferAllocator newBuffer:type:]`).
pub fn MTKMeshBufferAllocator::new_buffer_with_length_type(
  self : MTKMeshBufferAllocator,
  length : UInt64,
  buffer_type : UInt64,
) -> MTKMeshBuffer? {
  match
    @Objc2Runtime.msg_send_id_i64_i64(
      self.as_object(),
      @Objc2Runtime.sel_register(b"newBuffer:type:"),
      length.reinterpret_as_int64(),
      buffer_type.reinterpret_as_int64(),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(MTKMeshBuffer::from_object(o))
  }
}

///|
/// Allocate an `MTKMeshBuffer` initialized from `data` (`-[MTKMeshBufferAllocator newBufferWithData:type:]`).
pub fn MTKMeshBufferAllocator::new_buffer_with_data_type(
  self : MTKMeshBufferAllocator,
  data : @Foundation.NSData,
  buffer_type : UInt64,
) -> MTKMeshBuffer? {
  match
    @Objc2Runtime.msg_send_id_id_i64(
      self.as_object(),
      @Objc2Runtime.sel_register(b"newBufferWithData:type:"),
      data.as_object(),
      buffer_type.reinterpret_as_int64(),
      @Objc2Runtime.New,
    ) {
    None => None
    Some(o) => Some(MTKMeshBuffer::from_object(o))
  }
}