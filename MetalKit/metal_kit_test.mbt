///|
/// Black-box MetalKit. No objc2 `src/tests`; MTKView class plus
/// vertex-format helper. `MTKTextureLoader initWithDevice:` SIGSEGV in
/// this process (no AppKit UI). Skipped: Blocks (`@?`), CGImage,
/// CGColorSpace, ModelIO vertex-descriptor C args, NSZone, IMP.
// port-status: accepted

///|
test "MTKView class and vertex format" {
  match @Objc2Runtime.adopt_class(@Objc2Runtime.class_get(b"MTKView")) {
    None => abort("MTKView")
    Some(_) => ()
  }
  match @Objc2Runtime.adopt_class(
    @Objc2Runtime.class_get(b"MTKTextureLoader"),
  ) {
    None => abort("MTKTextureLoader")
    Some(_) => ()
  }
  ignore(@MetalKit.mtk_model_io_vertex_format_from_metal(0UL))
}

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "MTKView configuration with default Metal device" {
  match @Metal.mtl_system_default_device() {
    None => ()
    Some(dev_obj) => {
      let dev_ns = @Metal.MTLDevice::from_object(dev_obj)
      let raw_view = need(@MetalKit.MTKView::alloc(), "MTKView::alloc")
      let view = need(
        raw_view.init_with_frame_device(
          @CoreFoundation.CGRect::new(0.0, 0.0, 256.0, 128.0),
          device=dev_ns,
        ),
        "MTKView::init_with_frame_device",
      )
      assert_eq(view.as_nsview().frame().size, @CoreFoundation.CGSize::new(256.0, 128.0))
      assert_eq(view.color_pixel_format(), @Metal.MTL_PIXEL_FORMAT_BGRA8_UNORM)
      view.set_color_pixel_format(@Metal.MTL_PIXEL_FORMAT_RGBA8_UNORM)
      assert_eq(view.color_pixel_format(), @Metal.MTL_PIXEL_FORMAT_RGBA8_UNORM)

      // The default (60) depends on an active screen; it reads 0 while the
      // display sleeps, so only the round-trips below are asserted.
      view.set_preferred_frames_per_second(30L)
      assert_eq(view.preferred_frames_per_second(), 30L)
      view.set_preferred_frames_per_second(120L)
      assert_eq(view.preferred_frames_per_second(), 120L)

      view.set_clear_color((0.25, 0.5, 0.75, 1.0))
      assert_eq(view.clear_color(), (0.25, 0.5, 0.75, 1.0))

      view.set_paused(true)
      assert_true(view.is_paused())
    }
  }
}

///|
test "MTKMeshBufferAllocator vertex buffer allocation" {
  match @Metal.mtl_system_default_device() {
    None => ()
    Some(dev_obj) => {
      let alloc = need(
        @MetalKit.MTKMeshBufferAllocator::with_device(dev_obj),
        "MTKMeshBufferAllocator",
      )
      let vbuf = need(
        alloc.new_buffer_with_length_type(
          1024UL,
          @MetalKit.MDLMeshBufferTypeVertex,
        ),
        "new_buffer_with_length_type",
      )
      assert_eq(vbuf.length(), 1024UL)
      assert_eq(vbuf.type_(), @MetalKit.MDLMeshBufferTypeVertex)
      assert_eq(vbuf.offset(), 0UL)
      let got_alloc = need(vbuf.allocator(), "vbuf.allocator")
      assert_true(got_alloc == alloc)
    }
  }
}