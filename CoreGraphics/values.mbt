///|
/// - **Overlay**: builder-values
///
/// The CG geometry value types are declared in CoreFoundation
/// (`CFCGTypes.h`); CoreGraphics re-exports them, as its headers do.
pub using @CoreFoundation {
  type CGPoint,
  type CGSize,
  type CGRect,
  type CGVector,
  type CGAffineTransform,
}
