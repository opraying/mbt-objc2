///|
/// Black-box OpenGLES. The ES1/ES2/ES3 / gltypes C modules are skipped by
/// the toml (by design, as upstream); `EAGL.h` / `EAGLDrawable.h` emit.
/// iOS-family only: on macOS `EAGLContext` is absent and the live tests
/// return early. On the iOS Simulator: `EAGLGetVersion`, ES2 / ES3 context
/// create, api, ES2 sharegroup sharing, debug labels, multithreaded flag, and
/// current-context set / get. `unsigned int *` outs are `Bytes` (4-byte
/// little-endian buffers). No `/* skip */`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn has_eagl() -> Bool {
  @OpenGLES.EAGLContext::static_class() is Some(_)
}

///|
test "using Class" {
  let cls : @OpenGLES.Class = @Foundation.NSObject::class_cls()
  assert_true(@Foundation.NSObject::is_subclass_of_class(cls))
}

///|
test "EAGL constants" {
  assert_eq(@OpenGLES.kEAGLRenderingAPIOpenGLES1, 1UL)
  assert_eq(@OpenGLES.kEAGLRenderingAPIOpenGLES2, 2UL)
  assert_eq(@OpenGLES.kEAGLRenderingAPIOpenGLES3, 3UL)
  assert_eq(@OpenGLES.EAGL_MAJOR_VERSION, 1L)
  guard has_eagl() else { return }
  assert_eq(
    need(@OpenGLES.k_eagl_color_format_rgba8(), "kEAGLColorFormatRGBA8").to_str(),
    "EAGLColorFormat8888",
  )
  assert_eq(
    need(@OpenGLES.k_eagl_drawable_property_color_format(), "kEAGLDrawablePropertyColorFormat").to_str(),
    "EAGLDrawablePropertyColorFormat",
  )
}

///|
test "EAGLGetVersion writes major / minor" {
  guard has_eagl() else { return }
  let (major, minor) = @OpenGLES.eagl_get_version()
  assert_eq(major, @OpenGLES.EAGL_MAJOR_VERSION.to_int().reinterpret_as_uint())
  assert_eq(minor, @OpenGLES.EAGL_MINOR_VERSION.to_int().reinterpret_as_uint())
}

///|
test "EAGLContext ES2 / ES3 create, sharegroup, labels, current context" {
  guard has_eagl() else { return }
  let ctx = need(
    need(@OpenGLES.EAGLContext::alloc(), "alloc").init_with_api(
      @OpenGLES.kEAGLRenderingAPIOpenGLES2,
    ),
    "EAGLContext ES2",
  )
  assert_eq(ctx.api(), @OpenGLES.kEAGLRenderingAPIOpenGLES2)
  let group = need(ctx.sharegroup(), "sharegroup")
  group.set_debug_label(Some(@Foundation.NSString::of("moon group")))
  assert_eq(need(group.debug_label(), "group label").to_str(), "moon group")
  ctx.set_debug_label(Some(@Foundation.NSString::of("moon ctx")))
  assert_eq(need(ctx.debug_label(), "ctx label").to_str(), "moon ctx")
  ctx.set_multi_threaded(true)
  assert_true(ctx.is_multi_threaded())
  ctx.set_multi_threaded(false)
  assert_false(ctx.is_multi_threaded())

  // A second context in the same sharegroup.
  let ctx_b = need(
    need(@OpenGLES.EAGLContext::alloc(), "alloc").init_with_api_sharegroup(
      @OpenGLES.kEAGLRenderingAPIOpenGLES2,
      group,
    ),
    "EAGLContext ES2 shared",
  )
  assert_true(ctx_b != ctx)
  assert_true(need(ctx_b.sharegroup(), "sharegroup b") == group)
  assert_eq(need(need(ctx_b.sharegroup(), "sharegroup b").debug_label(), "label").to_str(), "moon group")
  // ES3 on its own.
  let ctx3 = need(
    need(@OpenGLES.EAGLContext::alloc(), "alloc").init_with_api(
      @OpenGLES.kEAGLRenderingAPIOpenGLES3,
    ),
    "EAGLContext ES3",
  )
  assert_eq(ctx3.api(), @OpenGLES.kEAGLRenderingAPIOpenGLES3)
  assert_true(need(ctx3.sharegroup(), "sharegroup3") != group)

  // An invalid API value is refused (nil).
  assert_true(
    need(@OpenGLES.EAGLContext::alloc(), "alloc").init_with_api(99UL) is None,
  )

  assert_true(@OpenGLES.EAGLContext::set_current_context(Some(ctx)))
  assert_true(need(@OpenGLES.EAGLContext::current_context(), "current") == ctx)
  assert_true(@OpenGLES.EAGLContext::set_current_context(None))
  assert_true(@OpenGLES.EAGLContext::current_context() is None)
}