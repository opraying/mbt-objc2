///|
/// - **Overlay**: c-procedural
///
/// Handwritten CoreGraphics entry points (objc2 `error.rs`, `image.rs`,
/// `lib.rs` window levels). Geometry lives in CoreFoundation.
/// Skip: `thread_safety.rs` Send/Sync, `pdf_context.rs` opaque types.

///|
pub const CG_ERROR_SUCCESS : Int32 = 0

///|
pub const CG_ERROR_FAILURE : Int32 = 1000

///|
pub const CG_ERROR_ILLEGAL_ARGUMENT : Int32 = 1001

///|
pub const CG_ERROR_INVALID_CONNECTION : Int32 = 1002

///|
pub const CG_ERROR_INVALID_CONTEXT : Int32 = 1003

///|
pub const CG_ERROR_CANNOT_COMPLETE : Int32 = 1004

///|
pub const CG_ERROR_NOT_IMPLEMENTED : Int32 = 1006

///|
pub const CG_ERROR_RANGE_CHECK : Int32 = 1007

///|
pub const CG_ERROR_TYPE_CHECK : Int32 = 1008

///|
pub const CG_ERROR_INVALID_OPERATION : Int32 = 1010

///|
pub const CG_ERROR_NONE_AVAILABLE : Int32 = 1011

///|
/// `kCGImageAlphaNoneSkipFirst`.
pub const CG_IMAGE_ALPHA_NONE_SKIP_FIRST : UInt32 = 6U

///|
/// `kCGImageByteOrder32Little` / `kCGBitmapByteOrder32Little`.
pub const CG_BITMAP_BYTE_ORDER_32_LITTLE : UInt32 = 8192U

///|
/// `kCGBitmapByteOrder32Host` on little-endian (all current Macs).
pub const CG_BITMAP_BYTE_ORDER_32_HOST : UInt32 = 8192U

///|
/// `kCGBitmapFloatComponents`.
pub const CG_BITMAP_FLOAT_COMPONENTS : UInt32 = 256U

///|
/// `CGBitmapInfoMake` analogue: OR of the four CGImage* fields.
pub fn cg_bitmap_info_new(
  alpha : UInt32,
  component : UInt32,
  byte_order : UInt32,
  pixel_format : UInt32,
) -> UInt32 {
  alpha | component | byte_order | pixel_format
}

///|
pub const CG_NUM_RESERVED_WINDOW_LEVELS : Int32 = 16

///|
pub const CG_NUM_RESERVED_BASE_WINDOW_LEVELS : Int32 = 5

///|
/// `kCGImageAlphaPremultipliedLast` (RGBA8).
pub const CG_IMAGE_ALPHA_PREMULTIPLIED_LAST : UInt32 = 1U

///|
/// GC-managed `CFRetained[CGColorSpace]` (`CGColorSpaceCreateDeviceRGB`).
pub fn cg_color_space_device_rgb() -> @Objc2Runtime.CFRetained[CGColorSpace]? {
  cg_color_space_create_device_rgb()
}

///|
/// GC-managed `CFRetained[CGColor]` (`CGColorCreateGenericRGB`).
pub fn cg_color_generic_rgb(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> @Objc2Runtime.CFRetained[CGColor]? {
  cg_color_create_generic_rgb(red, green, blue, alpha)
}

///|
/// GC-managed `CFRetained[CGColor]` (`CGColorCreateSRGB`).
pub fn cg_color_srgb(
  red : Double,
  green : Double,
  blue : Double,
  alpha : Double,
) -> @Objc2Runtime.CFRetained[CGColor]? {
  cg_color_create_srgb(red, green, blue, alpha)
}

///|
/// GC-managed `CFRetained[CGMutablePath]` (`CGPathCreateMutable`).
pub fn cg_path_mutable() -> @Objc2Runtime.CFRetained[CGMutablePath]? {
  cg_path_create_mutable()
}

///|
/// GC-managed `CFRetained[CGPath]` (`CGPathCreateWithRect`, `transform`
/// NULL).
pub fn cg_path_with_rect(rect : CGRect) -> @Objc2Runtime.CFRetained[CGPath]? {
  cg_path_create_with_rect(rect, None)
}

///|
/// GC-managed `CFRetained[CGPath]` for a rounded rectangle
/// (`CGPathCreateWithRoundedRect`, `transform` NULL).
///
/// Clamps `corner_width` and `corner_height` into `[0.0, rect.size / 2.0]` so
/// oversized radii never trigger CoreGraphics's abort assertion. Returns `None`
/// for negative rectangle dimensions.
pub fn cg_path_with_rounded_rect(
  rect : CGRect,
  corner_width : Double,
  corner_height : Double,
) -> @Objc2Runtime.CFRetained[CGPath]? {
  let x = rect.origin.x
  let y = rect.origin.y
  let w = rect.size.width
  let h = rect.size.height
  if x.is_nan() ||
    x.is_inf() ||
    y.is_nan() ||
    y.is_inf() ||
    w.is_nan() ||
    w.is_inf() ||
    h.is_nan() ||
    h.is_inf() ||
    w < 0.0 ||
    h < 0.0 {
    return None
  }
  let max_cw = w * 0.5
  let max_ch = h * 0.5
  let cw = if !(corner_width > 0.0) {
    0.0
  } else if corner_width > max_cw {
    max_cw
  } else {
    corner_width
  }
  let ch = if !(corner_height > 0.0) {
    0.0
  } else if corner_height > max_ch {
    max_ch
  } else {
    corner_height
  }
  cg_path_create_with_rounded_rect(rect, cw, ch, None)
}

///|
/// Offscreen 8-bpc RGBA premultiplied `CGBitmapContext` managed by MoonBit GC.
pub fn cg_bitmap_context_rgba8(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[CGContext]? {
  let space = match cg_color_space_device_rgb() {
    Some(s) => s
    None => return None
  }
  let info : @Objc2Runtime.Bitflags[CGBitmapInfo] = @Objc2Runtime.Bitflags::new(
    (CG_IMAGE_ALPHA_PREMULTIPLIED_LAST | CG_BITMAP_BYTE_ORDER_32_HOST).to_int64(),
  )
  space.with_raw(fn(raw_space) {
    cg_bitmap_context_create(
      b"", // NULL data: CoreGraphics allocates the bitmap
      width.to_uint64(),
      height.to_uint64(),
      8UL,
      (width * 4).to_uint64(),
      Some(raw_space),
      info,
    )
  })
}

///|
/// Save the graphics state of `self`, execute `f()`, and always restore it via
/// `defer` even if `f` raises.
pub fn[R] CGContext::with_gstate(
  self : CGContext,
  f : () -> R raise?,
) -> R raise? {
  cg_context_save_g_state(Some(self))
  defer cg_context_restore_g_state(Some(self))
  f()
}

///|
/// Snapshot a `CGBitmapContext` into a GC-managed `CFRetained[CGImage]`.
pub fn cg_bitmap_to_image(
  ctx : CGContext,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  cg_bitmap_context_create_image(Some(ctx))
}

///|
/// Safe `CGDataProvider` backed by a `CFData` copy of `bytes`
/// (`CFDataCreate` + `CGDataProviderCreateWithCFData`). Keeps pixel/PDF data
/// alive even after MoonBit GC collects `bytes`.
pub fn cg_data_provider_from_bytes(
  bytes : Bytes,
) -> @Objc2Runtime.CFRetained[CGDataProvider]? {
  match @CoreFoundation.cf_data_from_bytes(bytes) {
    None => None
    Some(data) =>
      data.with_raw(fn(raw) { cg_data_provider_create_with_cf_data(Some(raw)) })
  }
}

///|
/// Safe `CGDataProvider` backed by a `CFData` copy of `bytes`.
pub fn CGDataProvider::with_bytes(
  bytes : Bytes,
) -> @Objc2Runtime.CFRetained[CGDataProvider]? {
  cg_data_provider_from_bytes(bytes)
}

///|
/// Create a GC-managed 8-bpc RGBA `CGImage` (`DeviceRGB`) backed safely by a
/// `CFData` copy of `bytes`. Returns `None` if dimensions, stride, or byte
/// length are invalid.
pub fn CGImage::create_rgba8(
  width : Int32,
  height : Int32,
  bytes : Bytes,
  bytes_per_row? : Int32,
  premultiplied~ : Bool = true,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  if width <= 0 || height <= 0 {
    return None
  }
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  if bpr < width * 4 {
    return None
  }
  if bytes.length().to_int64() < bpr.to_int64() * height.to_int64() {
    return None
  }
  let cs = match cg_color_space_device_rgb() {
    Some(c) => c
    None => return None
  }
  let dp = match CGDataProvider::with_bytes(bytes) {
    Some(d) => d
    None => return None
  }
  let alpha = if premultiplied {
    CGImageAlphaInfo::premultiplied_last().to_raw()
  } else {
    CGImageAlphaInfo::last().to_raw()
  }
  let bitmap_info = CGBitmapInfo::byte_order_default() |
    @Objc2Runtime.Bitflags::new(alpha)
  cs.with_raw(fn(raw_cs) {
    dp.with_raw(fn(raw_dp) {
      cg_image_create(
        width.to_uint64(),
        height.to_uint64(),
        8UL,
        32UL,
        bpr.to_uint64(),
        Some(raw_cs),
        bitmap_info,
        Some(raw_dp),
        None,
        false,
        CGColorRenderingIntent::rendering_intent_default(),
      )
    })
  })
}

///|
priv struct CGSeqCallbacksBox {
  get_bytes : (FixedArray[Byte]) -> Int32
  skip_forward : ((Int64) -> Int64)?
  rewind : (() -> Unit)?
}

///|
#borrow(src)
extern "C" fn objc2_cg_copy_fixed_bytes(
  dst : @Objc2Runtime.Ptr,
  src : FixedArray[Byte],
  len : Int32,
) -> Unit = "objc2_cg_copy_fixed_bytes"

///|
#borrow(box)
extern "C" fn objc2_cg_data_provider_sequential(
  box : CGSeqCallbacksBox,
  get_bytes_fn : FuncRef[(CGSeqCallbacksBox, @Objc2Runtime.Ptr, Int64) -> Int64],
  skip_forward_fn : FuncRef[(CGSeqCallbacksBox, Int64) -> Int64],
  rewind_fn : FuncRef[(CGSeqCallbacksBox) -> Unit],
  has_skip : Bool,
  has_rewind : Bool,
) -> CGDataProvider = "objc2_cg_data_provider_sequential"

///|
/// GC-managed sequential `CGDataProvider` backed by MoonBit closures
/// (`CGDataProviderCreateSequential`). The C release callback frees the
/// closure box automatically when CoreGraphics releases the provider.
pub fn cg_data_provider_sequential(
  get_bytes~ : (FixedArray[Byte]) -> Int32,
  skip_forward? : (Int64) -> Int64,
  rewind? : () -> Unit,
) -> @Objc2Runtime.CFRetained[CGDataProvider]? {
  let box : CGSeqCallbacksBox = { get_bytes, skip_forward, rewind, }
  let dp = objc2_cg_data_provider_sequential(
    box,
    fn(b, dst, count) {
      if count <= 0L {
        return 0L
      }
      let n = count.to_int()
      let buf = FixedArray::make(n, b'\x00')
      let got = (b.get_bytes)(buf)
      let clamped = if got < 0 { 0 } else if got > n { n } else { got }
      if clamped > 0 {
        objc2_cg_copy_fixed_bytes(dst, buf, clamped)
      }
      clamped.to_int64()
    },
    fn(b, count) {
      match b.skip_forward {
        Some(f) => f(count)
        None => 0L
      }
    },
    fn(b) {
      match b.rewind {
        Some(f) => f()
        None => ()
      }
    },
    skip_forward is Some(_),
    rewind is Some(_),
  )
  @Objc2Runtime.CFRetained::adopt(dp)
}

///|
priv type CGEventTapHandle

///|
priv struct CGEventTapBox {
  handler : (CGEventTapProxy, CGEventType, CGEvent) -> CGEvent?
}

///|
#borrow(h)
extern "C" fn objc2_cg_event_tap_is_null(h : NullableObject) -> Bool = "objc2_is_null"

///|
#borrow(h)
extern "C" fn objc2_assume_cg_event_tap(h : NullableObject) -> CGEventTapHandle = "objc2_assume_object"

///|
#borrow(box)
extern "C" fn objc2_cg_event_tap_create_with_handler(
  tap : Int32,
  place : Int32,
  options : Int32,
  events_of_interest : Int64,
  box : CGEventTapBox,
  invoke : FuncRef[
    (CGEventTapBox, CGEventTapProxy, UInt32, CGEvent) -> @Objc2Runtime.Ptr,
  ],
) -> NullableObject = "objc2_cg_event_tap_create_with_handler"

///|
#borrow(handle)
extern "C" fn objc2_cg_event_tap_port(
  handle : CGEventTapHandle,
) -> @CoreFoundation.CFMachPort = "objc2_cg_event_tap_port"

///|
#borrow(handle)
extern "C" fn objc2_cg_event_tap_cancel(handle : CGEventTapHandle) -> Unit = "objc2_cg_event_tap_cancel"

///|
/// Create a macOS `CGEventTap` (`CGEventTapCreate`) driven by a MoonBit
/// `handler` closure, returning `(CFMachPort, Subscription)`. Calling
/// `Subscription::cancel()` disables the tap, invalidates the `CFMachPort`,
/// and releases the closure box. Returns `None` if tap creation is denied
/// or on non-macOS platforms.
pub fn cg_event_tap_create_with_handler(
  tap : CGEventTapLocation,
  place : CGEventTapPlacement,
  options : CGEventTapOptions,
  events_of_interest : UInt64,
  handler : (CGEventTapProxy, CGEventType, CGEvent) -> CGEvent?,
) -> (
  @Objc2Runtime.CFRetained[@CoreFoundation.CFMachPort],
  @Objc2Runtime.Subscription,
)? {
  let box : CGEventTapBox = { handler, }
  let raw_handle = objc2_cg_event_tap_create_with_handler(
    @Objc2Runtime.enum_to_i32(tap),
    @Objc2Runtime.enum_to_i32(place),
    @Objc2Runtime.enum_to_i32(options),
    events_of_interest.reinterpret_as_int64(),
    box,
    fn(b, proxy, ev_ty, ev) {
      match (b.handler)(proxy, CGEventType(ev_ty), ev) {
        Some(out_ev) => out_ev.as_ptr()
        None => @Objc2Runtime.Ptr::null()
      }
    },
  )
  if objc2_cg_event_tap_is_null(raw_handle) {
    return None
  }
  let handle = objc2_assume_cg_event_tap(raw_handle)
  let port = match
    @Objc2Runtime.CFRetained::adopt(objc2_cg_event_tap_port(handle)) {
    Some(p) => p
    None => {
      objc2_cg_event_tap_cancel(handle)
      return None
    }
  }
  let sub = @Objc2Runtime.Subscription::new(fn() {
    objc2_cg_event_tap_cancel(handle)
  })
  Some((port, sub))
}

///|
#borrow(image)
extern "C" fn objc2_cg_image_to_rgba_bytes(
  image : CGImage,
  target_w : Int32,
  target_h : Int32,
  premultiplied : Bool,
  use_srgb : Bool,
) -> Bytes = "objc2_cg_image_to_rgba_bytes"

///|
/// Extract tight-row 8-bpc RGBA (`[R, G, B, A]`) pixel bytes from `self`,
/// returning `(width, height, rgba_bytes)` or `None` if dimensions are empty or
/// invalid.
///
/// Defaults to straight alpha (`premultiplied = false`) in sRGB (`srgb = true`).
pub fn CGImage::to_rgba_bytes(
  self : CGImage,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> (Int32, Int32, Bytes)? {
  let w = cg_image_get_width(Some(self)).to_int()
  let h = cg_image_get_height(Some(self)).to_int()
  if w <= 0 || h <= 0 {
    return None
  }
  let bytes = objc2_cg_image_to_rgba_bytes(self, w, h, premultiplied, srgb)
  if bytes.length() != w * h * 4 {
    return None
  }
  Some((w, h, bytes))
}

///|
/// Render `self` into tight-row 8-bpc RGBA (`[R, G, B, A]`) pixel bytes at
/// explicit `(width, height)` dimensions.
pub fn CGImage::to_rgba_bytes_sized(
  self : CGImage,
  width : Int32,
  height : Int32,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> Bytes? {
  if width <= 0 || height <= 0 {
    return None
  }
  let bytes = objc2_cg_image_to_rgba_bytes(
    self, width, height, premultiplied, srgb,
  )
  if bytes.length() != width * height * 4 {
    return None
  }
  Some(bytes)
}

///|
/// Read the combined session keyboard modifier flags
/// (`CGEventSourceFlagsState(kCGEventSourceStateCombinedSessionState)`).
pub fn cg_held_modifiers() -> @Objc2Runtime.Bitflags[CGEventFlags] {
  let raw : UInt64 = cg_event_source_flags_state(
    CGEventSourceStateID::combined_session_state(),
  ) catch {
    _ => 0UL
  }
  @Objc2Runtime.Bitflags::from_bits(raw.reinterpret_as_int64())
}

///|
/// Synthesize a key-down followed by key-up `CGEvent` for `keycode` with
/// modifier `flags` on `kCGAnnotatedSessionEventTap`. Returns `true` if both
/// events were created and posted.
pub fn cg_post_key_combo(
  keycode : UInt16,
  flags : @Objc2Runtime.Bitflags[CGEventFlags],
) -> Bool {
  let src_opt = cg_event_source_create(
    CGEventSourceStateID::combined_session_state(),
  ) catch {
    _ => None
  }
  let raw_src : CGEventSource? = match src_opt {
    Some(s) => Some(s.raw())
    None => None
  }
  let mut posted = 0
  for key_down in [true, false] {
    let ev_opt = cg_event_create_keyboard_event(raw_src, keycode, key_down) catch {
      _ => None
    }
    match ev_opt {
      Some(ev) => {
        try {
          cg_event_set_flags(Some(ev.raw()), flags)
          cg_event_post(
            CGEventTapLocation::annotated_session_event_tap(),
            Some(ev.raw()),
          )
          posted += 1
        } catch {
          _ => ()
        }
        ev.release()
      }
      None => ()
    }
  }
  match src_opt {
    Some(s) => s.release()
    None => ()
  }
  posted == 2
}

///|
/// Return pixel dimensions `(width, height)` of `self`.
pub fn CGImage::size(self : CGImage) -> (Int32, Int32) {
  (
    cg_image_get_width(Some(self)).to_int(),
    cg_image_get_height(Some(self)).to_int(),
  )
}

///|
/// Downscale `self` with high-quality interpolation so its width does not
/// exceed `max_width` pixels while preserving aspect ratio. Returns `None` if
/// `max_width <= 0` or the image has zero dimensions.
pub fn CGImage::scaled_to_max_width(
  self : CGImage,
  max_width : Int32,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  let w = cg_image_get_width(Some(self)).to_int()
  let h = cg_image_get_height(Some(self)).to_int()
  if w <= 0 || h <= 0 || max_width <= 0 {
    return None
  }
  let (tw, th) = if w <= max_width {
    (w, h)
  } else {
    let nh = (h.to_double() * max_width.to_double() / w.to_double())
      .round()
      .to_int()
    (max_width, if nh < 1 { 1 } else { nh })
  }
  match cg_bitmap_context_rgba8(tw, th) {
    None => None
    Some(ctx) =>
      ctx.with_raw(fn(c) {
        cg_context_set_interpolation_quality(
          Some(c),
          CGInterpolationQuality::high(),
        )
        cg_context_draw_image(
          Some(c),
          CGRect::new(0.0, 0.0, tw.to_double(), th.to_double()),
          Some(self),
        )
        cg_bitmap_to_image(c)
      })
  }
}
