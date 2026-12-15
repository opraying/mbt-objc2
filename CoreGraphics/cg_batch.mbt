///|
/// - **Overlay**: c-procedural
///
/// Zero-copy RGBA8 image/bitmap upload helpers and batched 2D draw command-list
/// replay (`CGDrawBatch`) over a flat little-endian `Bytes` buffer.

///|
pub const CG_BATCH_OP_SAVE : Byte = b'\x01'

///|
pub const CG_BATCH_OP_RESTORE : Byte = b'\x02'

///|
pub const CG_BATCH_OP_CLIP_RECT : Byte = b'\x03'

///|
pub const CG_BATCH_OP_CLIP_ROUNDED_RECT : Byte = b'\x04'

///|
pub const CG_BATCH_OP_SET_ALPHA : Byte = b'\x05'

///|
pub const CG_BATCH_OP_TRANSLATE : Byte = b'\x06'

///|
pub const CG_BATCH_OP_SCALE : Byte = b'\x07'

///|
pub const CG_BATCH_OP_ROTATE : Byte = b'\x08'

///|
pub const CG_BATCH_OP_FILL_RECT : Byte = b'\x09'

///|
pub const CG_BATCH_OP_STROKE_RECT : Byte = b'\x0A'

///|
pub const CG_BATCH_OP_FILL_ROUNDED_RECT : Byte = b'\x0B'

///|
pub const CG_BATCH_OP_STROKE_ROUNDED_RECT : Byte = b'\x0C'

///|
pub const CG_BATCH_OP_DRAW_LINE : Byte = b'\x0D'

///|
pub const CG_BATCH_OP_FILL_ELLIPSE : Byte = b'\x0E'

///|
pub const CG_BATCH_OP_STROKE_ELLIPSE : Byte = b'\x0F'

///|
pub const CG_BATCH_OP_LINEAR_GRADIENT : Byte = b'\x10'

///|
pub const CG_BATCH_OP_BLIT_RGBA8 : Byte = b'\x11'

///|
pub const CG_BATCH_OP_DRAW_IMAGE : Byte = b'\x12'

///|
pub const CG_BATCH_OP_CLEAR_RECT : Byte = b'\x13'

///|
pub const CG_BATCH_OP_BEGIN_PATH : Byte = b'\x14'

///|
pub const CG_BATCH_OP_MOVE_TO : Byte = b'\x15'

///|
pub const CG_BATCH_OP_LINE_TO : Byte = b'\x16'

///|
pub const CG_BATCH_OP_QUAD_TO : Byte = b'\x17'

///|
pub const CG_BATCH_OP_CURVE_TO : Byte = b'\x18'

///|
pub const CG_BATCH_OP_CLOSE_PATH : Byte = b'\x19'

///|
pub const CG_BATCH_OP_FILL_PATH : Byte = b'\x1A'

///|
pub const CG_BATCH_OP_STROKE_PATH : Byte = b'\x1B'

///|
const CG_BATCH_OP_FILL_BAND : Byte = b'\x1C'

///|
#borrow(bytes)
extern "C" fn objc2_cg_image_create_rgba8_zero_copy(
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset : Int32,
  bytes_per_row : Int32,
  premultiplied : Bool,
  use_srgb : Bool,
) -> CGImage = "objc2_cg_image_create_rgba8_zero_copy"

///|
extern "C" fn objc2_cg_bitmap_context_rgba8_detachable(
  width : Int32,
  height : Int32,
  premultiplied : Bool,
) -> CGContext = "objc2_cg_bitmap_context_rgba8_detachable"

///|
extern "C" fn objc2_cg_bitmap_context_rgba8_detachable_from(
  width : Int32,
  height : Int32,
  premultiplied : Bool,
  base : CGImage,
) -> CGContext = "objc2_cg_bitmap_context_rgba8_detachable_from"

///|
extern "C" fn objc2_cg_bitmap_context_bgra8_detachable(
  width : Int32,
  height : Int32,
  premultiplied : Bool,
) -> CGContext = "objc2_cg_bitmap_context_bgra8_detachable"

///|
extern "C" fn objc2_cg_bitmap_context_bgra8_detachable_from(
  width : Int32,
  height : Int32,
  premultiplied : Bool,
  base : CGImage,
) -> CGContext = "objc2_cg_bitmap_context_bgra8_detachable_from"

///|
extern "C" fn objc2_cg_bitmap_context_detach_image(ctx : CGContext) -> CGImage = "objc2_cg_bitmap_context_detach_image"

///|
/// Draw into a fresh sRGB 8-bpc RGBA bitmap (`[R, G, B, A]`, cleared) and
/// return it as a `CGImage` that takes over the pixels. Unlike
/// `cg_bitmap_context_rgba8_srgb` + `cg_bitmap_to_image` the bitmap is
/// never copied, which matters for full-canvas frames. `draw` must not keep
/// the context.
///
/// With `base` (an image of the same size, usually the previous frame) the
/// bitmap starts as a copy of its pixels instead, for frames that repaint
/// only part of it. A base of another size is ignored.
pub fn cg_render_rgba8_image(
  width : Int32,
  height : Int32,
  draw : (CGContext) -> Unit,
  premultiplied~ : Bool = true,
  base~ : @Objc2Runtime.CFRetained[CGImage]? = None,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  let raw_ctx = match base {
    Some(img) =>
      img.with_raw(fn(raw) {
        objc2_cg_bitmap_context_rgba8_detachable_from(
          width, height, premultiplied, raw,
        )
      })
    None =>
      objc2_cg_bitmap_context_rgba8_detachable(width, height, premultiplied)
  }
  guard adopt_cgcontext(raw_ctx) is Some(ctx) else { return None }
  draw(ctx)
  @Objc2Runtime.CFRetained::adopt(objc2_cg_bitmap_context_detach_image(ctx))
}

///|
/// Draw into a fresh sRGB 8-bpc native BGRA bitmap (`kCGBitmapByteOrder32Little |
/// kCGImageAlphaPremultipliedFirst`, cleared) and return it as a `CGImage`
/// that takes over the pixels without copying.
pub fn cg_render_bgra8_image(
  width : Int32,
  height : Int32,
  draw : (CGContext) -> Unit,
  premultiplied~ : Bool = true,
  base~ : @Objc2Runtime.CFRetained[CGImage]? = None,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  let raw_ctx = match base {
    Some(img) =>
      img.with_raw(fn(raw) {
        objc2_cg_bitmap_context_bgra8_detachable_from(
          width, height, premultiplied, raw,
        )
      })
    None =>
      objc2_cg_bitmap_context_bgra8_detachable(width, height, premultiplied)
  }
  guard adopt_cgcontext(raw_ctx) is Some(ctx) else { return None }
  draw(ctx)
  @Objc2Runtime.CFRetained::adopt(objc2_cg_bitmap_context_detach_image(ctx))
}

///|
extern "C" fn objc2_cg_bitmap_context_rgba8_srgb(
  width : Int32,
  height : Int32,
  premultiplied : Bool,
) -> CGContext = "objc2_cg_bitmap_context_rgba8_srgb"

///|
#borrow(bytes)
extern "C" fn objc2_cg_bitmap_context_upload_rgba8(
  ctx : CGContext,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset : Int32,
  bytes_per_row : Int32,
  dst_x : Int32,
  dst_y : Int32,
) -> Bool = "objc2_cg_bitmap_context_upload_rgba8"

///|
extern "C" fn objc2_cg_bitmap_context_read_rgba8(ctx : CGContext) -> Bytes = "objc2_cg_bitmap_context_read_rgba8"

///|
#borrow(commands, images)
extern "C" fn objc2_cg_replay_batch(
  ctx : CGContext,
  commands : Bytes,
  images : FixedArray[CGImage],
  image_count : Int32,
) -> Int32 = "objc2_cg_replay_batch"

///|
extern "C" fn objc2_cg_image_from_iosurface(
  surface : @IOSurface.IOSurface,
  premultiplied : Bool,
  use_srgb : Bool,
) -> CGImage = "objc2_cg_image_from_iosurface"

///|
extern "C" fn objc2_cg_context_copy_to_iosurface(
  ctx : CGContext,
  surface : @IOSurface.IOSurface,
) -> Bool = "objc2_cg_context_copy_to_iosurface"

///|
extern "C" fn objc2_cg_iosurface_create_bgra8_srgb(
  width : Int32,
  height : Int32,
) -> @IOSurface.IOSurface = "objc2_cg_iosurface_create_bgra8_srgb"

///|
extern "C" fn objc2_cg_iosurface_render_begin(
  surface : @IOSurface.IOSurface,
  clear : Bool,
  copy_from : @Objc2Runtime.Ptr,
) -> CGContext = "objc2_cg_iosurface_render_begin"

///|
extern "C" fn objc2_cg_iosurface_render_end(
  ctx : CGContext,
  surface : @IOSurface.IOSurface,
) -> Unit = "objc2_cg_iosurface_render_end"

///|
/// Create a GC-managed 8-bpc RGBA `CGImage` directly backed by MoonBit `bytes`
/// without copying pixel memory (`CGDataProviderCreateWithData`).
///
/// The C `CGDataProvider` release callback holds a reference to `bytes` until
/// CoreGraphics frees the provider.
pub fn CGImage::create_rgba8_zero_copy(
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset~ : Int32 = 0,
  bytes_per_row? : Int32,
  premultiplied~ : Bool = true,
  srgb~ : Bool = true,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  if width <= 0 || height <= 0 || offset < 0 {
    return None
  }
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  let raw = objc2_cg_image_create_rgba8_zero_copy(
    width, height, bytes, offset, bpr, premultiplied, srgb,
  )
  @Objc2Runtime.CFRetained::adopt(raw)
}

///|
/// Create an offscreen sRGB 8-bpc RGBA `CGBitmapContext` (`[R, G, B, A]` byte
/// order via `kCGBitmapByteOrder32Big`).
///
/// When `premultiplied` is `true` (default), uses `kCGImageAlphaPremultipliedLast`;
/// when `false`, uses `kCGImageAlphaNoneSkipLast` (opaque RGBX, as CoreGraphics
/// bitmap contexts do not support non-premultiplied `kCGImageAlphaLast`).
pub fn cg_bitmap_context_rgba8_srgb(
  width : Int32,
  height : Int32,
  premultiplied~ : Bool = true,
) -> @Objc2Runtime.CFRetained[CGContext]? {
  if width <= 0 || height <= 0 {
    return None
  }
  @Objc2Runtime.CFRetained::adopt(
    objc2_cg_bitmap_context_rgba8_srgb(width, height, premultiplied),
  )
}

///|
/// Upload tight or strided 8-bpc RGBA pixel bytes directly into a 32-bpp
/// `CGBitmapContext`'s backing store (`CGBitmapContextGetData`) via `memcpy`.
pub fn CGContext::upload_rgba8(
  self : CGContext,
  width : Int32,
  height : Int32,
  bytes : Bytes,
  offset~ : Int32 = 0,
  bytes_per_row? : Int32,
  dst_x~ : Int32 = 0,
  dst_y~ : Int32 = 0,
) -> Bool {
  let bpr = match bytes_per_row {
    Some(v) => v
    None => width * 4
  }
  objc2_cg_bitmap_context_upload_rgba8(
    self, width, height, bytes, offset, bpr, dst_x, dst_y,
  )
}

///|
/// Read tight-row 8-bpc RGBA pixel bytes from a 32-bpp `CGBitmapContext`,
/// returning `(width, height, rgba_bytes)` or `None` if unavailable.
pub fn CGContext::read_rgba8(self : CGContext) -> (Int32, Int32, Bytes)? {
  let w = cg_bitmap_context_get_width(Some(self)).to_int()
  let h = cg_bitmap_context_get_height(Some(self)).to_int()
  if w <= 0 || h <= 0 {
    return None
  }
  let bytes = objc2_cg_bitmap_context_read_rgba8(self)
  if bytes.length() != w * h * 4 {
    return None
  }
  Some((w, h, bytes))
}

///|
/// Replay a flat binary 2D draw command buffer onto `ctx` in a single C FFI call.
///
/// Returns the number of executed commands (`>= 0`), or a negative error code
/// (`-1` truncated/invalid payload, `-2` unknown opcode).
pub fn cg_context_replay_batch(ctx : CGContext, commands : Bytes) -> Int32 {
  let empty : FixedArray[CGImage] = []
  objc2_cg_replay_batch(ctx, commands, empty, 0)
}

///|
/// Replay a flat binary 2D draw command buffer onto `self` in a single C FFI call.
pub fn CGContext::replay_batch(self : CGContext, commands : Bytes) -> Int32 {
  cg_context_replay_batch(self, commands)
}

///|
/// Replay a flat binary 2D draw command buffer referencing pre-uploaded `images`
/// onto `ctx` in a single C FFI call.
pub fn cg_context_replay_batch_with_images(
  ctx : CGContext,
  commands : Bytes,
  images : Array[CGImage],
) -> Int32 {
  let arr = FixedArray::from_array(images)
  objc2_cg_replay_batch(ctx, commands, arr, arr.length())
}

///|
/// Replay a flat binary 2D draw command buffer referencing pre-uploaded `images`
/// onto `self` in a single C FFI call.
pub fn CGContext::replay_batch_with_images(
  self : CGContext,
  commands : Bytes,
  images : Array[CGImage],
) -> Int32 {
  cg_context_replay_batch_with_images(self, commands, images)
}

///|
/// Zero-boxing builder for batched CoreGraphics 2D draw commands.
///
/// Commands are encoded into a flat little-endian `Bytes` stream and replayed
/// in C with a single FFI crossing via `CGDrawBatch::replay(ctx)`.
pub struct CGDrawBatch {
  priv buf : Array[Byte]
  priv images : Array[CGImage]
  priv mut count : Int32
}

///|
/// Create a new `CGDrawBatch` with optional initial byte capacity.
pub fn CGDrawBatch::new(capacity~ : Int32 = 256) -> CGDrawBatch {
  let cap = if capacity < 0 { 0 } else { capacity }
  { buf: Array(capacity=cap), images: [], count: 0, }
}

///|
/// Reset all recorded commands and referenced images.
pub fn CGDrawBatch::clear(self : CGDrawBatch) -> Unit {
  self.buf.clear()
  self.images.clear()
  self.count = 0
}

///|
/// Number of draw commands currently recorded.
pub fn CGDrawBatch::len(self : CGDrawBatch) -> Int32 {
  self.count
}

///|
/// Encoded command buffer size in bytes.
pub fn CGDrawBatch::byte_len(self : CGDrawBatch) -> Int32 {
  self.buf.length()
}

///|
/// Materialize the flat binary command stream.
pub fn CGDrawBatch::to_bytes(self : CGDrawBatch) -> Bytes {
  Bytes::from_array(self.buf[:])
}

///|
/// Replay all recorded commands onto `ctx` in a single C FFI call.
pub fn CGDrawBatch::replay(self : CGDrawBatch, ctx : CGContext) -> Int32 {
  let cmds = self.to_bytes()
  if self.images.is_empty() {
    cg_context_replay_batch(ctx, cmds)
  } else {
    cg_context_replay_batch_with_images(ctx, cmds, self.images)
  }
}

///|
#borrow(commands, images)
extern "C" fn objc2_cg_replay_batch_session(
  ctx : CGContext,
  commands : Bytes,
  images : FixedArray[CGImage],
  image_count : Int32,
) -> Int32 = "objc2_cg_replay_batch_session"

///|
extern "C" fn objc2_cg_replay_end(ctx : CGContext) = "objc2_cg_replay_end"

///|
/// Replay onto `ctx` and leave the batch's open `save`s (and the clips,
/// alpha and transforms inside them) in effect, so the caller can draw on
/// `ctx` directly (text, for one) before the next `replay_continue`, which
/// continues from them. `cg_context_replay_end` restores what is still open.
/// Unlike drawing between plain `replay`s under `cg_context_save_g_state`,
/// the replay keeps modelling the state, so bands and strokes in a
/// `cg_render_rgba8_image` bitmap stay on the direct path.
pub fn CGDrawBatch::replay_continue(
  self : CGDrawBatch,
  ctx : CGContext,
) -> Int32 {
  let arr = FixedArray::from_array(self.images)
  objc2_cg_replay_batch_session(ctx, self.to_bytes(), arr, arr.length())
}

///|
/// End the `replay_continue` session on `ctx`, restoring the saves it left
/// open.
pub fn cg_context_replay_end(ctx : CGContext) -> Unit {
  objc2_cg_replay_end(ctx)
}

///|
fn CGDrawBatch::push_u32(self : CGDrawBatch, v : UInt32) -> Unit {
  self.buf.push((v & 0xFFU).to_byte())
  self.buf.push(((v >> 8) & 0xFFU).to_byte())
  self.buf.push(((v >> 16) & 0xFFU).to_byte())
  self.buf.push(((v >> 24) & 0xFFU).to_byte())
}

///|
fn CGDrawBatch::push_f32(self : CGDrawBatch, v : Double) -> Unit {
  let bits = Float::from_double(v).reinterpret_as_uint()
  self.push_u32(bits)
}

///|
/// Save the current graphics state (`CGContextSaveGState`).
pub fn CGDrawBatch::save(self : CGDrawBatch) -> Unit {
  self.buf.push(CG_BATCH_OP_SAVE)
  self.count = self.count + 1
}

///|
/// Restore the most recently saved graphics state (`CGContextRestoreGState`).
pub fn CGDrawBatch::restore(self : CGDrawBatch) -> Unit {
  self.buf.push(CG_BATCH_OP_RESTORE)
  self.count = self.count + 1
}

///|
/// Intersect the current clipping region with `(x, y, w, h)`.
pub fn CGDrawBatch::clip_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_CLIP_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.count = self.count + 1
}

///|
/// Intersect the current clipping region with a rounded rectangle.
pub fn CGDrawBatch::clip_rounded_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  rx : Double,
  ry : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_CLIP_ROUNDED_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(rx)
  self.push_f32(ry)
  self.count = self.count + 1
}

///|
/// Set context global alpha (`CGContextSetAlpha`).
pub fn CGDrawBatch::set_alpha(self : CGDrawBatch, alpha : Double) -> Unit {
  self.buf.push(CG_BATCH_OP_SET_ALPHA)
  self.push_f32(alpha)
  self.count = self.count + 1
}

///|
/// Translate the context CTM (`CGContextTranslateCTM`).
pub fn CGDrawBatch::translate(
  self : CGDrawBatch,
  tx : Double,
  ty : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_TRANSLATE)
  self.push_f32(tx)
  self.push_f32(ty)
  self.count = self.count + 1
}

///|
/// Scale the context CTM (`CGContextScaleCTM`).
pub fn CGDrawBatch::scale(self : CGDrawBatch, sx : Double, sy : Double) -> Unit {
  self.buf.push(CG_BATCH_OP_SCALE)
  self.push_f32(sx)
  self.push_f32(sy)
  self.count = self.count + 1
}

///|
/// Rotate the context CTM by `radians` (`CGContextRotateCTM`).
pub fn CGDrawBatch::rotate(self : CGDrawBatch, radians : Double) -> Unit {
  self.buf.push(CG_BATCH_OP_ROTATE)
  self.push_f32(radians)
  self.count = self.count + 1
}

///|
/// Clear `(x, y, w, h)` to transparent black (`CGContextClearRect`).
pub fn CGDrawBatch::clear_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_CLEAR_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.count = self.count + 1
}

///|
/// Fill rectangle `(x, y, w, h)` with RGBA color `(r, g, b, a)` in `[0, 1]`.
pub fn CGDrawBatch::fill_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_FILL_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Stroke rectangle `(x, y, w, h)` with line width `line_width` and RGBA color.
pub fn CGDrawBatch::stroke_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_STROKE_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(line_width)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Fill rounded rectangle `(x, y, w, h)` with corner radii `(rx, ry)` and RGBA.
pub fn CGDrawBatch::fill_rounded_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  rx : Double,
  ry : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_FILL_ROUNDED_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(rx)
  self.push_f32(ry)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Stroke rounded rectangle `(x, y, w, h)` with radii `(rx, ry)`, `line_width`,
/// and RGBA color.
pub fn CGDrawBatch::stroke_rounded_rect(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  rx : Double,
  ry : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_STROKE_ROUNDED_RECT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(rx)
  self.push_f32(ry)
  self.push_f32(line_width)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Stroke a line segment `(x1, y1) -> (x2, y2)` with `line_width` and RGBA color.
pub fn CGDrawBatch::draw_line(
  self : CGDrawBatch,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_DRAW_LINE)
  self.push_f32(x1)
  self.push_f32(y1)
  self.push_f32(x2)
  self.push_f32(y2)
  self.push_f32(line_width)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Fill an axis-aligned ellipse inside `(x, y, w, h)`.
pub fn CGDrawBatch::fill_ellipse(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_FILL_ELLIPSE)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Stroke an axis-aligned ellipse inside `(x, y, w, h)`.
pub fn CGDrawBatch::stroke_ellipse(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_STROKE_ELLIPSE)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(line_width)
  self.push_f32(r)
  self.push_f32(g)
  self.push_f32(b)
  self.push_f32(a)
  self.count = self.count + 1
}

///|
/// Fill a circle centered at `(cx, cy)` with `radius`.
pub fn CGDrawBatch::fill_circle(
  self : CGDrawBatch,
  cx : Double,
  cy : Double,
  radius : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.fill_ellipse(
    cx - radius,
    cy - radius,
    radius * 2.0,
    radius * 2.0,
    r,
    g,
    b,
    a,
  )
}

///|
/// Stroke a circle centered at `(cx, cy)` with `radius` and `line_width`.
pub fn CGDrawBatch::stroke_circle(
  self : CGDrawBatch,
  cx : Double,
  cy : Double,
  radius : Double,
  line_width : Double,
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Unit {
  self.stroke_ellipse(
    cx - radius,
    cy - radius,
    radius * 2.0,
    radius * 2.0,
    line_width,
    r,
    g,
    b,
    a,
  )
}

///|
/// Fill `(x, y, w, h)` with a linear gradient from `(x0, y0)` to `(x1, y1)`.
///
/// Each stop is `(location, r, g, b, a)` with at least 2 and at most 256 stops.
pub fn CGDrawBatch::fill_linear_gradient(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
  stops : Array[(Double, Double, Double, Double, Double)],
  extends_before~ : Bool = true,
  extends_after~ : Bool = true,
) -> Unit {
  let n = stops.length()
  if n < 2 || n > 256 {
    return
  }
  self.buf.push(CG_BATCH_OP_LINEAR_GRADIENT)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_f32(x0)
  self.push_f32(y0)
  self.push_f32(x1)
  self.push_f32(y1)
  self.push_u32(n.reinterpret_as_uint())
  let flags = (if extends_before { 1U } else { 0U }) |
    (if extends_after { 2U } else { 0U })
  self.push_u32(flags)
  for stop in stops {
    let (loc, r, g, b, a) = stop
    self.push_f32(loc)
    self.push_f32(r)
    self.push_f32(g)
    self.push_f32(b)
    self.push_f32(a)
  }
  self.count = self.count + 1
}

///|
/// Inline-blit an 8-bpc RGBA image from `pixels` into `(x, y, w, h)`.
pub fn CGDrawBatch::blit_rgba8(
  self : CGDrawBatch,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  img_w : Int32,
  img_h : Int32,
  pixels : Bytes,
  bytes_per_row? : Int32,
  premultiplied~ : Bool = true,
  srgb~ : Bool = true,
) -> Unit {
  if img_w <= 0 || img_h <= 0 {
    return
  }
  let bpr = match bytes_per_row {
    Some(v) => v
    None => img_w * 4
  }
  if bpr < img_w * 4 {
    return
  }
  let needed = bpr.to_int64() * (img_h - 1).to_int64() + (img_w * 4).to_int64()
  if needed <= 0L || pixels.length().to_int64() < needed {
    return
  }
  let byte_len = needed.to_int()
  self.buf.push(CG_BATCH_OP_BLIT_RGBA8)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_u32(img_w.reinterpret_as_uint())
  self.push_u32(img_h.reinterpret_as_uint())
  self.push_u32(bpr.reinterpret_as_uint())
  let flags = (if premultiplied { 1U } else { 0U }) |
    (if srgb { 2U } else { 0U })
  self.push_u32(flags)
  self.push_u32(byte_len.reinterpret_as_uint())
  for i in 0..<byte_len {
    self.buf.push(pixels[i])
  }
  self.count = self.count + 1
}

///|
/// Draw a pre-uploaded `CGImage` into `(x, y, w, h)` during batch replay.
pub fn CGDrawBatch::draw_image(
  self : CGDrawBatch,
  img : CGImage,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
) -> Unit {
  let idx = self.images.length()
  self.images.push(img)
  self.buf.push(CG_BATCH_OP_DRAW_IMAGE)
  self.push_f32(x)
  self.push_f32(y)
  self.push_f32(w)
  self.push_f32(h)
  self.push_u32(idx.reinterpret_as_uint())
  self.count = self.count + 1
}

///|
/// Snapshot a 32-bpp `'BGRA'` or `'RGBA'` `IOSurface` into a GC-managed
/// `CFRetained[CGImage]` (returns `None` on watchOS or incompatible surfaces).
pub fn CGImage::from_iosurface(
  surface : @IOSurface.IOSurface,
  premultiplied~ : Bool = true,
  srgb~ : Bool = true,
) -> @Objc2Runtime.CFRetained[CGImage]? {
  @Objc2Runtime.CFRetained::adopt(
    objc2_cg_image_from_iosurface(surface, premultiplied, srgb),
  )
}

///|
/// Copy pixels from a 32-bpp `CGBitmapContext` directly into `surface`,
/// auto-swizzling `RGBA -> BGRA` when needed.
pub fn CGContext::copy_to_iosurface(
  self : CGContext,
  surface : @IOSurface.IOSurface,
) -> Bool {
  objc2_cg_context_copy_to_iosurface(self, surface)
}

///|
/// Allocate a 32-bpp `'BGRA'` `IOSurface` tagged with `kCGColorSpaceSRGB`.
pub fn cg_create_bgra8_srgb_iosurface(
  width : Int32,
  height : Int32,
) -> @Objc2Runtime.CFRetained[@IOSurface.IOSurface]? {
  if width <= 0 || height <= 0 {
    return None
  }
  @Objc2Runtime.CFRetained::adopt(
    objc2_cg_iosurface_create_bgra8_srgb(width, height),
  )
}

///|
/// Lock `surf`, create a direct sRGB BGRA8 `CGBitmapContext` over its pixels,
/// run `draw(ctx)`, flush/release the context, and unlock `surf`.
///
/// When `copy_from` is `Some(prev)` (of matching dimensions), `prev`'s pixels
/// are `memcpy`'d into `surf` before drawing so partial-damage repaints avoid
/// `CGContextDrawImage`.
pub fn cg_render_into_iosurface(
  surf : @Objc2Runtime.CFRetained[@IOSurface.IOSurface],
  draw : (CGContext) -> Unit,
  clear~ : Bool = true,
  copy_from~ : @Objc2Runtime.CFRetained[@IOSurface.IOSurface]? = None,
) -> Bool {
  surf.with_raw(fn(raw_surf) {
    let raw_ctx = match copy_from {
      Some(src) =>
        src.with_raw(fn(raw_src) {
          objc2_cg_iosurface_render_begin(
            raw_surf,
            clear,
            raw_src.as_cftype().as_ptr(),
          )
        })
      None =>
        objc2_cg_iosurface_render_begin(
          raw_surf,
          clear,
          @Objc2Runtime.null_ptr(),
        )
    }
    guard adopt_cgcontext(raw_ctx) is Some(ctx) else { return false }
    draw(ctx)
    objc2_cg_iosurface_render_end(ctx, raw_surf)
    true
  })
}

///|
/// Paint of `fill_path` / `stroke_path`.
#derive(Eq, Debug)
pub(all) enum CGBatchPaint {
  /// Straight-alpha sRGB components in `[0, 1]`.
  Solid(Double, Double, Double, Double)
  /// Linear gradient from `(x0, y0)` to `(x1, y1)` with
  /// `(offset, r, g, b, a)` stops, padded past both ends.
  Linear(
    Double,
    Double,
    Double,
    Double,
    Array[(Double, Double, Double, Double, Double)],
  )
}

///|
#derive(Eq, Debug)
pub(all) enum CGBatchLineCap {
  Butt
  Round
  Square
}

///|
#derive(Eq, Debug)
pub(all) enum CGBatchLineJoin {
  Miter
  Round
  Bevel
}

///|
fn CGDrawBatch::push_paint(self : CGDrawBatch, paint : CGBatchPaint) -> Unit {
  match paint {
    Solid(r, g, b, a) => {
      self.buf.push(b'\x00')
      self.push_f32(r)
      self.push_f32(g)
      self.push_f32(b)
      self.push_f32(a)
    }
    Linear(x0, y0, x1, y1, stops) => {
      let n = stops.length().min(256)
      if n == 0 {
        self.push_paint(Solid(0.0, 0.0, 0.0, 0.0))
        return
      }
      self.buf.push(b'\x01')
      self.push_f32(x0)
      self.push_f32(y0)
      self.push_f32(x1)
      self.push_f32(y1)
      self.push_u32(n.reinterpret_as_uint())
      for i in 0..<n {
        let (o, r, g, b, a) = stops[i]
        self.push_f32(o)
        self.push_f32(r)
        self.push_f32(g)
        self.push_f32(b)
        self.push_f32(a)
      }
    }
  }
}

///|
/// Start a new current path (discarding any unfinished one).
pub fn CGDrawBatch::begin_path(self : CGDrawBatch) -> Unit {
  self.buf.push(CG_BATCH_OP_BEGIN_PATH)
  self.count = self.count + 1
}

///|
pub fn CGDrawBatch::move_to(self : CGDrawBatch, x : Double, y : Double) -> Unit {
  self.buf.push(CG_BATCH_OP_MOVE_TO)
  self.push_f32(x)
  self.push_f32(y)
  self.count = self.count + 1
}

///|
pub fn CGDrawBatch::line_to(self : CGDrawBatch, x : Double, y : Double) -> Unit {
  self.buf.push(CG_BATCH_OP_LINE_TO)
  self.push_f32(x)
  self.push_f32(y)
  self.count = self.count + 1
}

///|
pub fn CGDrawBatch::quad_to(
  self : CGDrawBatch,
  cx : Double,
  cy : Double,
  x : Double,
  y : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_QUAD_TO)
  self.push_f32(cx)
  self.push_f32(cy)
  self.push_f32(x)
  self.push_f32(y)
  self.count = self.count + 1
}

///|
pub fn CGDrawBatch::curve_to(
  self : CGDrawBatch,
  c1x : Double,
  c1y : Double,
  c2x : Double,
  c2y : Double,
  x : Double,
  y : Double,
) -> Unit {
  self.buf.push(CG_BATCH_OP_CURVE_TO)
  self.push_f32(c1x)
  self.push_f32(c1y)
  self.push_f32(c2x)
  self.push_f32(c2y)
  self.push_f32(x)
  self.push_f32(y)
  self.count = self.count + 1
}

///|
pub fn CGDrawBatch::close_path(self : CGDrawBatch) -> Unit {
  self.buf.push(CG_BATCH_OP_CLOSE_PATH)
  self.count = self.count + 1
}

///|
/// Fill (and consume) the current path.
pub fn CGDrawBatch::fill_path(
  self : CGDrawBatch,
  paint : CGBatchPaint,
  even_odd~ : Bool = false,
) -> Unit {
  self.buf.push(CG_BATCH_OP_FILL_PATH)
  self.buf.push(if even_odd { b'\x01' } else { b'\x00' })
  self.push_paint(paint)
  self.count = self.count + 1
}

///|
extern "C" fn objc2_cg_set_fast_paths(enabled : Bool) = "objc2_cg_set_fast_paths"

///|
/// Turn the batch replay's own rasterizers (`fill_band` per device column,
/// solid round-joined strokes as capsule unions) on or off process-wide; off
/// sends everything through CoreGraphics' path fill and stroke. On by
/// default; for A/B comparisons and tests.
pub fn cg_batch_set_fast_paths(enabled : Bool) -> Unit {
  objc2_cg_set_fast_paths(enabled)
}

///|
/// Fill the region between two piecewise-linear curves sampled at
/// `x0 + i * dx` (`tops[i]`, `bots[i]`; either order). NaN in either curve
/// breaks the band. Equivalent to filling, per NaN-free run, the polygon
/// through the tops left to right and the bottoms back. Under an
/// axis-aligned transform it rasterizes per device column without the
/// general path rasterizer, which makes dense chart areas and ranges cheap.
/// Does not touch the current path.
pub fn CGDrawBatch::fill_band(
  self : CGDrawBatch,
  x0 : Double,
  dx : Double,
  tops : ArrayView[Double],
  bots : ArrayView[Double],
  paint : CGBatchPaint,
) -> Unit {
  let n = tops.length().min(bots.length())
  if n < 2 {
    return
  }
  self.buf.push(CG_BATCH_OP_FILL_BAND)
  self.push_f32(x0)
  self.push_f32(dx)
  self.push_u32(n.reinterpret_as_uint())
  for i in 0..<n {
    self.push_f32(tops[i])
  }
  for i in 0..<n {
    self.push_f32(bots[i])
  }
  self.push_paint(paint)
  self.count = self.count + 1
}

///|
/// Stream a `fill_band` command whose `tops` and `bots` arrays are already
/// packed little-endian 32-bit floats at `tops_off` / `bots_off` inside `src`.
pub fn CGDrawBatch::fill_band_f32_bytes(
  self : CGDrawBatch,
  x0 : Double,
  dx : Double,
  n : Int32,
  src : Bytes,
  tops_off : Int32,
  bots_off : Int32,
  paint : CGBatchPaint,
) -> Unit {
  if n < 2 || tops_off < 0 || bots_off < 0 {
    return
  }
  let bytes_n = n.to_int64() * 4L
  let src_len = src.length().to_int64()
  if tops_off.to_int64() + bytes_n > src_len ||
    bots_off.to_int64() + bytes_n > src_len {
    return
  }
  let nb = n * 4
  self.buf.push(CG_BATCH_OP_FILL_BAND)
  self.push_f32(x0)
  self.push_f32(dx)
  self.push_u32(n.reinterpret_as_uint())
  for i in 0..<nb {
    self.buf.push(src[tops_off + i])
  }
  for i in 0..<nb {
    self.buf.push(src[bots_off + i])
  }
  self.push_paint(paint)
  self.count = self.count + 1
}

///|
/// Stroke (and consume) the current path; `dash` alternates on / off
/// lengths (empty: solid).
pub fn CGDrawBatch::stroke_path(
  self : CGDrawBatch,
  paint : CGBatchPaint,
  line_width~ : Double,
  cap~ : CGBatchLineCap = Butt,
  join~ : CGBatchLineJoin = Miter,
  miter_limit~ : Double = 10.0,
  dash~ : ArrayView[Double] = [],
  dash_offset~ : Double = 0.0,
) -> Unit {
  self.buf.push(CG_BATCH_OP_STROKE_PATH)
  self.push_f32(line_width)
  self.buf.push(
    match cap {
      Butt => b'\x00'
      Round => b'\x01'
      Square => b'\x02'
    },
  )
  self.buf.push(
    match join {
      Miter => b'\x00'
      Round => b'\x01'
      Bevel => b'\x02'
    },
  )
  self.push_f32(miter_limit)
  self.push_f32(dash_offset)
  let nd = dash.length().min(64)
  self.push_u32(nd.reinterpret_as_uint())
  for i in 0..<nd {
    self.push_f32(dash[i])
  }
  self.push_paint(paint)
  self.count = self.count + 1
}
