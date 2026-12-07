///|
/// - **Overlay**: raii-async
///
/// Perceus-safe scoped borrow (`with_*`) and `+1` owned (`retained_*`) wrappers
/// for UIKit interior CoreGraphics pointers (`UIColor::cg_color`,
/// `UIImage::cg_image`, `UIBezierPath::cg_path`,
/// `UIGraphicsRendererContext::cg_context`).
///
/// Objective-C methods marked `OBJC_RETURNS_INNER_POINTER` return raw unretained
/// `CG*` pointers whose lifetime is tied to the owning Objective-C object. Under
/// MoonBit Perceus RC, calling `.cg_color()` / `.cg_image()` / `.cg_path()` on
/// a temporary or last-use receiver releases the owner before the outer call
/// consumes the pointer. Always prefer these scoped or retained helpers.

///|
/// Borrow `self`'s interior `CGColor` (`-[UIColor CGColor]`) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)` so Perceus
/// RC cannot deallocate temporary `UIColor` values before `f` completes.
/// On plain macOS without UIKit, passes `@CoreGraphics.null_cgcolor()`.
pub fn[T] UIColor::with_cg_color(
  self : UIColor,
  f : (@CoreGraphics.CGColor) -> T raise?,
) -> T raise? {
  let raw = if is_uikit_available() {
    self.cg_color()
  } else {
    @CoreGraphics.null_cgcolor()
  }
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGColor]` retained from
/// `-[UIColor CGColor]` while keeping `self` alive across `CFRetain`. Safe on
/// temporary `UIColor` expressions. Returns `None` on plain macOS without UIKit
/// or if `CGColor` is NULL.
pub fn UIColor::retained_cg_color(
  self : UIColor,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGColor]? {
  guard is_uikit_available() else { return None }
  let raw = self.cg_color()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgcolor(raw)
}

///|
/// Borrow `self`'s interior `CGImage` (`-[UIImage CGImage]`, `None` when NULL,
/// `CIImage`-backed, or on plain macOS without UIKit) safely across `f`,
/// keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
pub fn[T] UIImage::with_cg_image(
  self : UIImage,
  f : (@CoreGraphics.CGImage?) -> T raise?,
) -> T raise? {
  let raw_opt = if is_uikit_available() {
    @CoreGraphics.adopt_cgimage(self.cg_image())
  } else {
    None
  }
  defer @Objc2Runtime.keep_alive(self)
  f(raw_opt)
}

///|
/// Return an owned `+1` `CFRetained[CGImage]` retained from
/// `-[UIImage CGImage]` while keeping `self` alive across `CFRetain`.
/// Returns `None` when `CGImage` is NULL or UIKit is unavailable.
pub fn UIImage::retained_cg_image(
  self : UIImage,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGImage]? {
  guard is_uikit_available() else { return None }
  let raw = self.cg_image()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgimage(raw)
}

///|
/// Extract tight-row 8-bpc RGBA (`[R, G, B, A]`) pixel bytes from `self`,
/// returning `(width, height, rgba_bytes)` or `None` when UIKit is unavailable
/// or `self` contains no valid image data.
///
/// Keeps `self` alive across `CGImage` pixel extraction (Perceus-safe on
/// temporary `UIImage` values) and falls back to PNG rasterization for
/// `CIImage`-backed images whose `-[UIImage CGImage]` is NULL.
pub fn UIImage::to_rgba_bytes(
  self : UIImage,
  premultiplied~ : Bool = false,
  srgb~ : Bool = true,
) -> (Int32, Int32, Bytes)? {
  guard is_uikit_available() else { return None }
  let direct = self.with_cg_image(fn(cg_opt) {
    match cg_opt {
      Some(cg) => cg.to_rgba_bytes(premultiplied~, srgb~)
      None => None
    }
  })
  match direct {
    Some(res) => Some(res)
    None => {
      let png_opt : @Foundation.NSData? = ui_image_png_representation(self) catch {
        _ => None
      }
      match png_opt {
        Some(data) =>
          match UIImage::from_data(data) {
            Some(decoded) =>
              decoded.with_cg_image(fn(cg_opt) {
                match cg_opt {
                  Some(cg) => cg.to_rgba_bytes(premultiplied~, srgb~)
                  None => None
                }
              })
            None => None
          }
        None => None
      }
    }
  }
}

///|
/// Borrow `self`'s interior `CGPath` (`-[UIBezierPath CGPath]`) safely across
/// `f`, keeping `self` alive via `defer @Objc2Runtime.keep_alive(self)`.
/// On plain macOS without UIKit, passes `@CoreGraphics.null_cgpath()`.
pub fn[T] UIBezierPath::with_cg_path(
  self : UIBezierPath,
  f : (@CoreGraphics.CGPath) -> T raise?,
) -> T raise? {
  let raw = if is_uikit_available() && UIBezierPath::static_class() is Some(_) {
    self.cg_path()
  } else {
    @CoreGraphics.null_cgpath()
  }
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}

///|
/// Return an owned `+1` `CFRetained[CGPath]` retained from
/// `-[UIBezierPath CGPath]` while keeping `self` alive across `CFRetain`.
/// Returns `None` on plain macOS without UIKit or if `CGPath` is NULL.
pub fn UIBezierPath::retained_cg_path(
  self : UIBezierPath,
) -> @Objc2Runtime.CFRetained[@CoreGraphics.CGPath]? {
  guard is_uikit_available() && UIBezierPath::static_class() is Some(_) else {
    return None
  }
  let raw = self.cg_path()
  defer @Objc2Runtime.keep_alive(self)
  @CoreGraphics.retain_cgpath(raw)
}

///|
/// Borrow `self`'s interior `CGContext` (`-[UIGraphicsRendererContext CGContext]`)
/// safely across `f`, keeping `self` alive via
/// `defer @Objc2Runtime.keep_alive(self)`.
/// On plain macOS without UIKit, passes `@CoreGraphics.null_cgcontext()`.
pub fn[T] UIGraphicsRendererContext::with_cg_context(
  self : UIGraphicsRendererContext,
  f : (@CoreGraphics.CGContext) -> T raise?,
) -> T raise? {
  let raw = if is_uikit_available() &&
    UIGraphicsRendererContext::static_class() is Some(_) {
    self.cg_context()
  } else {
    @CoreGraphics.null_cgcontext()
  }
  defer @Objc2Runtime.keep_alive(self)
  f(raw)
}
