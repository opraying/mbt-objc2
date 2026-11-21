///|
/// Black-box OpenGL (CGL). No objc2 `src/tests` (lib.rs only adds GL type
/// aliases). The GL / GL3 headers are skipped by design (left to `gl` /
/// `gl_generator`), so this is the CGL surface: version, error strings,
/// global options, renderer info, and a full pixel-format -> context
/// lifecycle with parameter round-trips. Uses the generic float (software)
/// renderer so it needs no GPU and no window server.
// port-status: accepted

///|
fn le32(values : Array[Int]) -> Bytes {
  let out : Array[Byte] = []
  for v in values {
    out.push((v & 0xFF).to_byte())
    out.push(((v >> 8) & 0xFF).to_byte())
    out.push(((v >> 16) & 0xFF).to_byte())
    out.push(((v >> 24) & 0xFF).to_byte())
  }
  Bytes::from_array(out)
}

///|
fn read32(b : Bytes, i : Int) -> Int {
  b[i * 4].to_int() |
  (b[i * 4 + 1].to_int() << 8) |
  (b[i * 4 + 2].to_int() << 16) |
  (b[i * 4 + 3].to_int() << 24)
}

///|
fn[T : AsPtr] is_null(h : T) -> Bool {
  @Objc2Runtime.ptr_is_null(h.as_ptr())
}

///|
/// CGL handles are named opaques (`CGLContextObj`, …), not `CFType`.
trait AsPtr {
  as_ptr(Self) -> @Objc2Runtime.Ptr
}

///|
impl AsPtr for @OpenGL.CGLContextObj with as_ptr(self) { self.as_ptr() }

///|
impl AsPtr for @OpenGL.CGLPixelFormatObj with as_ptr(self) { self.as_ptr() }

///|
impl AsPtr for @OpenGL.CGLRendererInfoObj with as_ptr(self) { self.as_ptr() }

///|
fn utf8(b : Bytes) -> String {
  // CGLErrorString is plain ASCII.
  let sb = StringBuilder()
  for byte in b {
    if byte == b'\x00' {
      break
    }
    sb.write_char(byte.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
test "CGLSetOption" {
  // kCGLGOUseErrorHandler = 505; disable the global error handler.
  let err = @OpenGL.cgl_set_option(505, 0)
  assert_eq(err, 0)
}

///|
test "CGLGetVersion and CGLErrorString" {
  let major = Bytes::make(4, b'\x00')
  let minor = Bytes::make(4, b'\x00')
  @OpenGL.cgl_get_version(major, minor)
  assert_true(read32(major, 0) >= 1)
  assert_eq(utf8(@OpenGL.cgl_error_string(@OpenGL.kCGLNoError.reinterpret_as_int())), "no error")
  assert_eq(
    utf8(@OpenGL.cgl_error_string(@OpenGL.kCGLBadAttribute.reinterpret_as_int())),
    "invalid pixel format attribute",
  )
}

///|
test "CGLSetOption / CGLGetOption round-trip" {
  let opt = @OpenGL.kCGLGOUseErrorHandler.reinterpret_as_int()
  let out = Ref(-1)
  assert_eq(@OpenGL.cgl_set_option(opt, 1), 0)
  assert_eq(@OpenGL.cgl_get_option(opt, out), 0)
  assert_eq(out.val, 1)
  assert_eq(@OpenGL.cgl_set_option(opt, 0), 0)
  assert_eq(@OpenGL.cgl_get_option(opt, out), 0)
  assert_eq(out.val, 0)
}

///|
test "CGLQueryRendererInfo describes every renderer" {
  let nrend = Ref(0)
  let info = @OpenGL.cgl_query_renderer_info(0xFFFFFFFFU, nrend)
  assert_false(is_null(info))
  let n = nrend.val
  assert_true(n >= 1)
  for i in 0..<n {
    let id = Ref(0)
    assert_eq(
      @OpenGL.cgl_describe_renderer(info, i, @OpenGL.kCGLRPRendererID.reinterpret_as_int(), Some(id)),
      0,
    )
    // Renderer IDs carry a vendor in the 0x00FF0000 bits.
    assert_true((id.val & 0x00FF0000) != 0)
  }
  // Out-of-range renderer index is a CGL error, not a crash.
  let junk = Ref(0)
  assert_true(
    @OpenGL.cgl_describe_renderer(info, n + 5, @OpenGL.kCGLRPRendererID.reinterpret_as_int(), Some(junk)) !=
    0,
  )
  assert_eq(@OpenGL.cgl_destroy_renderer_info(info), 0)
}

///|
test "pixel format -> context lifecycle and parameter round-trip" {
  let attribs = le32([
    @OpenGL.kCGLPFARendererID.reinterpret_as_int(),
    @OpenGL.kCGLRendererGenericFloatID.reinterpret_as_int(),
    @OpenGL.kCGLPFAColorSize.reinterpret_as_int(),
    24,
    @OpenGL.kCGLPFADepthSize.reinterpret_as_int(),
    16,
    0,
  ])
  let npix = Ref(0)
  let pix = @OpenGL.cgl_choose_pixel_format(attribs, npix)
  // The CGLError the struct-out wrapper drops is kept in last_status().
  assert_eq(@Objc2Runtime.last_status(), 0)
  assert_false(is_null(pix))
  assert_true(npix.val >= 1)
  let color = Ref(0)
  assert_eq(
    @OpenGL.cgl_describe_pixel_format(pix, 0, @OpenGL.kCGLPFAColorSize.reinterpret_as_int(), color),
    0,
  )
  assert_true(color.val >= 24)
  let depth = Ref(0)
  assert_eq(
    @OpenGL.cgl_describe_pixel_format(pix, 0, @OpenGL.kCGLPFADepthSize.reinterpret_as_int(), depth),
    0,
  )
  assert_true(depth.val >= 16)

  let ctx = @OpenGL.cgl_create_context(
    pix,
    @OpenGL.adopt_cglcontextobj(@OpenGL.cgl_get_current_context()),
  )
  assert_eq(@Objc2Runtime.last_status(), 0)
  assert_false(is_null(ctx))
  assert_eq(@OpenGL.cgl_get_context_retain_count(ctx), 1)
  let _ = @OpenGL.cgl_retain_context(ctx)
  assert_eq(@OpenGL.cgl_get_context_retain_count(ctx), 2)
  @OpenGL.cgl_release_context(ctx)
  assert_eq(@OpenGL.cgl_get_context_retain_count(ctx), 1)

  assert_eq(@OpenGL.cgl_set_current_context(Some(ctx)), 0)
  let cur = @OpenGL.cgl_get_current_context()
  assert_eq(
    cur == ctx,
    true,
  )
  let swap = @OpenGL.kCGLCPSwapInterval.reinterpret_as_int()
  assert_eq(@OpenGL.cgl_set_parameter(ctx, swap, le32([1])), 0)
  let got = Bytes::make(4, b'\xFF')
  assert_eq(@OpenGL.cgl_get_parameter(ctx, swap, got), 0)
  assert_eq(read32(got, 0), 1)
  assert_eq(@OpenGL.cgl_set_parameter(ctx, swap, le32([0])), 0)
  assert_eq(@OpenGL.cgl_get_parameter(ctx, swap, got), 0)
  assert_eq(read32(got, 0), 0)
  assert_eq(@OpenGL.cgl_lock_context(ctx), 0)
  assert_eq(@OpenGL.cgl_unlock_context(ctx), 0)

  assert_eq(@OpenGL.cgl_set_current_context(None), 0)
  assert_true(is_null(@OpenGL.cgl_get_current_context()))
  assert_eq(@OpenGL.cgl_destroy_context(ctx), 0)
  assert_eq(@OpenGL.cgl_destroy_pixel_format(pix), 0)
}

///|
test "CGL constants match CGLTypes.h" {
  assert_eq(@OpenGL.kCGLPFAColorSize, 8U)
  assert_eq(@OpenGL.kCGLPFAOpenGLProfile, 99U)
  assert_eq(@OpenGL.kCGLOGLPVersion_Legacy, 0x1000U)
  assert_eq(@OpenGL.kCGLCPSwapInterval, 222U)
  assert_eq(@OpenGL.kCGLBadAttribute, 10000U)
  assert_eq(@OpenGL.kCGLRendererGenericFloatID, 0x00020400U)
}