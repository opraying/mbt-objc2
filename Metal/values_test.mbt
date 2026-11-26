///|
test "MTLRegion value struct" {
  let r = @Metal.MTLRegion::new_2d(1, 2, 3, 4)
  assert_eq(r.origin, @Metal.MTLOrigin::new(1, 2, 0))
  assert_eq(r.size, @Metal.MTLSize::new(3, 4, 1))
}

///|
test "OC-10: MTLClearColor, MTLViewport, MTLScissorRect structs" {
  let cc = @Metal.MTLClearColor::new(0.1, 0.2, 0.3, 1.0)
  assert_eq(cc.to_tuple(), (0.1, 0.2, 0.3, 1.0))
  assert_eq(@Metal.MTLClearColor::from_tuple((0.1, 0.2, 0.3, 1.0)), cc)
  assert_true(cc.to_string().contains("MTLClearColor"))

  let vp = @Metal.MTLViewport::new(0.0, 0.0, 640.0, 480.0, 0.0, 1.0)
  assert_eq(vp.to_tuple(), (0.0, 0.0, 640.0, 480.0, 0.0, 1.0))
  assert_eq(
    @Metal.MTLViewport::from_tuple((0.0, 0.0, 640.0, 480.0, 0.0, 1.0)),
    vp,
  )
  assert_true(vp.to_string().contains("MTLViewport"))

  let sr = @Metal.MTLScissorRect::new(10UL, 20UL, 100UL, 200UL)
  assert_eq(sr.to_tuple(), (10UL, 20UL, 100UL, 200UL))
  assert_eq(@Metal.MTLScissorRect::from_tuple((10UL, 20UL, 100UL, 200UL)), sr)
  assert_true(sr.to_string().contains("MTLScissorRect"))

  match @Metal.mtl_system_default_device() {
    None => ()
    Some(dev_obj) => {
      let dev = @Metal.MTLDevice::from_object(dev_obj)
      let queue = dev.new_command_queue().unwrap()
      let tex_desc = @Metal.MTLTextureDescriptor::texture2_d_descriptor_with_pixel_format(
        @Metal.MTL_PIXEL_FORMAT_RGBA8_UNORM,
        width=64UL,
        height=64UL,
        mipmapped=false,
      )
      tex_desc.set_usage(@Metal.MTLTextureUsage::render_target())
      let tex = dev.new_texture_with_descriptor(tex_desc).unwrap()
      let rpd = @Metal.MTLRenderPassDescriptor::new()
      let ca = rpd.color_attachments().object_at_indexed_subscript(0UL)
      ca.as_mtlrenderpassattachmentdescriptor().set_texture(Some(tex))
      let cmd = queue.command_buffer().unwrap()
      let enc = cmd.render_command_encoder_with_descriptor(rpd).unwrap()
      enc.set_viewport_struct(
        @Metal.MTLViewport::new(0.0, 0.0, 64.0, 64.0, 0.0, 1.0),
      )
      enc.set_scissor_rect_struct(
        @Metal.MTLScissorRect::new(0UL, 0UL, 32UL, 32UL),
      )
      enc.as_mtlcommandencoder().end_encoding()
    }
  }
}
