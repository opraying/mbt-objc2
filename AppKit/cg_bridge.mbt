///|
/// - **Overlay**: raii-async
///
/// Perceus-safe scoped borrow (`with_*`) and `+1` owned (`retained_*`) wrappers
/// for AppKit interior CoreGraphics pointers (`NSColor::cg_color`,
/// `NSImage::cg_image_for_proposed_rect_context_hints`,
/// `NSBitmapImageRep::cg_image`, `NSBitmapImageRep::bitmap_data`,
/// `NSBezierPath::cg_path`, `NSColorSpace::cg_color_space`,
/// `NSGraphicsContext::cg_context`).

///|
/// Borrow `self`'s interior `CGColor` (`-[NSColor CGColor]`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)` so Perceus
/// RC cannot deallocate temporary `NSColor` values before `f` completes.
pub fn[T] NSColor::with_cg_color(
  self : NSColor,
  f : (@CoreGraphics.CGColor) -> T raise?,
) -> T raise? {
  let raw = self.cg_color()
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `-[NSColor CGColor]` while keeping `self` alive across `CFRetain`. Safe on
/// temporary `NSColor` expressions. Returns `None` if `CGColor` is NULL.
pub fn NSColor::retained_cg_color(
  self : NSColor,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  let raw = self.cg_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self`'s interior `CGImage`
/// (`-[NSImage CGImageForProposedRect:context:hints:]`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] NSImage::with_cg_image(
  self : NSImage,
  reference_context? : NSGraphicsContext,
  hints? : @Foundation.NSDictionary,
  f : (@CoreGraphics.CGImage?) -> T raise?,
) -> T raise? {
  let (raw, _) = self.cg_image_for_proposed_rect_context_hints(
    reference_context?,
    hints?,
  )
  defer @Objc2Runtime.keep_alive(self)
  f(@CoreGraphics.adopt_cgimage(raw))
}

///|
/// Return an owned `+1` `CFRetained[CGImage]` retained from
/// `-[NSImage CGImageForProposedRect:context:hints:]` while keeping `self`
/// alive across `CFRetain`. Returns `None` if `CGImage` is NULL.
pub fn NSImage::retained_cg_image(
  self : NSImage,
  reference_context? : NSGraphicsContext,
  hints? : @Foundation.NSDictionary,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]? {
  let (raw, _) = self.cg_image_for_proposed_rect_context_hints(
    reference_context?,
    hints?,
  )
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgimage(raw)
}

///|
/// Extract tight-row 8-bpc RGBA (`[R, G, B, A]`) pixel bytes from `self`,
/// returning `(width, height, rgba_bytes)` or `None` if `self` has no backing
/// `CGImage` or empty dimensions. Perceus-safe on temporary `NSImage` values.
pub fn NSImage::to_rgba_bytes(
  self : NSImage,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> (Int32, Int32, Bytes)? {
  self.with_cg_image(fn(cg_opt) {
    match cg_opt {
      Some(cg) => cg.to_rgba_bytes(premultiplied~, srgb~)
      None => None
    }
  })
}

///|
/// Borrow `self`'s interior `CGImage` (`-[NSBitmapImageRep CGImage]`) safely
/// across `f`, keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] NSBitmapImageRep::with_cg_image(
  self : NSBitmapImageRep,
  f : (@CoreGraphics.CGImage?) -> T raise?,
) -> T raise? {
  let raw_opt = @CoreGraphics.adopt_cgimage(self.cg_image())
  defer @Objc2Runtime.keep_alive(self)
  f(raw_opt)
}

///|
/// Return an owned `+1` `CFRetained[CGImage]` retained from
/// `-[NSBitmapImageRep CGImage]` while keeping `self` alive across `CFRetain`.
/// Returns `None` if `CGImage` is NULL.
pub fn NSBitmapImageRep::retained_cg_image(
  self : NSBitmapImageRep,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]? {
  let raw = self.cg_image()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgimage(raw)
}

///|
/// Extract tight-row 8-bpc RGBA (`[R, G, B, A]`) pixel bytes from `self`,
/// returning `(width, height, rgba_bytes)` or `None` if dimensions are empty or
/// invalid. Perceus-safe on temporary `NSBitmapImageRep` values.
pub fn NSBitmapImageRep::to_rgba_bytes(
  self : NSBitmapImageRep,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> (Int32, Int32, Bytes)? {
  self.with_cg_image(fn(cg_opt) {
    match cg_opt {
      Some(cg) => cg.to_rgba_bytes(premultiplied~, srgb~)
      None => None
    }
  })
}

///|
/// Borrow `self`'s interior pixel buffer `(ptr, bytes_per_plane)`
/// (`-[NSBitmapImageRep bitmapData]`) safely across `f`, keeping `self` alive
/// via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] NSBitmapImageRep::with_bitmap_data_raw(
  self : NSBitmapImageRep,
  f : (@Objc2Runtime.Ptr, Int64) -> T raise?,
) -> T raise? {
  let len = self.bytes_per_plane()
  let ptr = self.bitmap_data()
  defer @Objc2Runtime.keep_alive(self)
  f(ptr, len)
}

///|
/// Borrow `self`'s interior `CGPath` (`-[NSBezierPath CGPath]`) safely across
/// `f`, keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] NSBezierPath::with_cg_path(
  self : NSBezierPath,
  f : (@CoreGraphics.CGPath) -> T raise?,
) -> T raise? {
  let raw = self.cg_path()
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGPath]` retained from
/// `-[NSBezierPath CGPath]` while keeping `self` alive across `CFRetain`.
/// Returns `None` if `CGPath` is NULL.
pub fn NSBezierPath::retained_cg_path(
  self : NSBezierPath,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGPath]? {
  let raw = self.cg_path()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgpath(raw)
}

///|
/// Borrow `self`'s interior `CGColorSpace` (`-[NSColorSpace CGColorSpace]`)
/// safely across `f`, keeping `self` alive via
/// `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] NSColorSpace::with_cg_color_space(
  self : NSColorSpace,
  f : (@CoreGraphics.CGColorSpace?) -> T raise?,
) -> T raise? {
  let raw_opt = @CoreGraphics.adopt_cgcolorspace(self.cg_color_space())
  defer @Objc2Runtime.keep_alive(self)
  f(raw_opt)
}

///|
/// Return an owned `+1` `CFRetained[CGColorSpace]` retained from
/// `-[NSColorSpace CGColorSpace]` while keeping `self` alive across `CFRetain`.
/// Returns `None` if `CGColorSpace` is NULL.
pub fn NSColorSpace::retained_cg_color_space(
  self : NSColorSpace,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColorSpace]? {
  let raw = self.cg_color_space()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolorspace(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGContext]` retained from
/// `-[NSGraphicsContext CGContext]` while keeping `self` alive across
/// `CFRetain`. Returns `None` if `CGContext` is NULL.
pub fn NSGraphicsContext::retained_cg_context(
  self : NSGraphicsContext,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGContext]? {
  let raw = self.cg_context()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcontext(raw)
}
