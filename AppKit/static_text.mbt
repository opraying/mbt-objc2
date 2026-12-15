///|
/// - **Overlay**: higher-order
///
/// Display-only text: an `NSView` that draws one `NSAttributedString` with the
/// string-drawing engine `NSTextFieldCell` uses for non-editable labels, and a
/// matching measurement call. Far cheaper than an `NSTextField` label to
/// create, mount and measure (no cell, no KVO, no visual-provider refresh),
/// at the cost of selection and editing.

///|
extern "C" fn objc2_appkit_static_text_view_new() -> @Objc2Runtime.NullableObject = "objc2_appkit_static_text_view_new"

///|
#borrow(view)
extern "C" fn objc2_appkit_static_text_view_is(
  view : @Objc2Runtime.Object,
) -> Int32 = "objc2_appkit_static_text_view_is"

///|
#borrow(view, attr)
extern "C" fn objc2_appkit_static_text_view_set(
  view : @Objc2Runtime.Object,
  attr : @Objc2Runtime.Object,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  truncates : Int32,
) -> Unit = "objc2_appkit_static_text_view_set"

///|
#borrow(attr, out)
extern "C" fn objc2_appkit_static_text_measure(
  attr : @Objc2Runtime.Object,
  width : Double,
  truncates : Int32,
  out : FixedArray[Double],
) -> Unit = "objc2_appkit_static_text_measure"

///|
#borrow(view, attr, out)
extern "C" fn objc2_appkit_static_text_view_measure(
  view : @Objc2Runtime.Object,
  attr : @Objc2Runtime.Object,
  width : Double,
  truncates : Int32,
  out : FixedArray[Double],
) -> Unit = "objc2_appkit_static_text_view_measure"

///|
#borrow(view, attr, out)
extern "C" fn objc2_appkit_static_text_view_measure_bracket(
  view : @Objc2Runtime.Object,
  attr : @Objc2Runtime.Object,
  width : Double,
  truncates : Int32,
  out : FixedArray[Double],
) -> Unit = "objc2_appkit_static_text_view_measure_bracket"

///|
/// A new top-left-origin (`isFlipped`) display-only text view with no text.
/// It is not opaque, never moves the window on mouse-down, and reports the
/// static-text accessibility role with the string as its value.
pub fn NSView::static_text() -> NSView {
  match @Objc2Runtime.adopt_object(objc2_appkit_static_text_view_new()) {
    Some(obj) => NSView::from_object(obj)
    None => NSView::new()
  }
}

///|
/// Whether `self` was made by `NSView::static_text`.
pub fn NSView::is_static_text(self : NSView) -> Bool {
  objc2_appkit_static_text_view_is(self.as_object()) != 0
}

///|
/// Show `text` inside `rect` (view coordinates, top-left origin): lines wrap
/// at `rect.size.width` per the paragraph style and start at the top of
/// `rect`. `truncates_last_line` ends the last line that fits in `rect` with
/// an ellipsis (CSS `line-clamp`). `None` clears the view. Redraws only when
/// the string object, the rect or the flag changed. No-op on a view that is
/// not a static text view.
pub fn NSView::set_static_text(
  self : NSView,
  text : @Foundation.NSAttributedString?,
  rect : @CoreFoundation.CGRect,
  truncates_last_line~ : Bool = false,
) -> Unit {
  // Borrowed handle; None is the nil sentinel. (Cloning the handle into a
  // NullableObject leaked one attributed string per call.)
  let attr = @Objc2Runtime.object_or_none(text.map(fn(t) { t.as_object() }))
  objc2_appkit_static_text_view_set(
    self.as_object(),
    attr,
    rect.origin.x,
    rect.origin.y,
    rect.size.width,
    rect.size.height,
    if truncates_last_line {
      1
    } else {
      0
    },
  )
}

///|
/// Layout size of `text` as `NSView::set_static_text` draws it: wrapped at
/// `width` (`None`: unconstrained). Unrounded; the height covers every line,
/// so divide by the line height for a line count.
pub fn static_text_size(
  text : @Foundation.NSAttributedString,
  width? : Double,
  truncates_last_line~ : Bool = false,
) -> @CoreFoundation.CGSize {
  let out : FixedArray[Double] = [0.0, 0.0]
  objc2_appkit_static_text_measure(
    text.as_object(),
    width.unwrap_or(0.0),
    if truncates_last_line {
      1
    } else {
      0
    },
    out,
  )
  @CoreFoundation.CGSize::new(out[0], out[1])
}

///|
/// Layout size of `text` using per-view cached single-line `CTLine` width/height
/// measurement on `self` (`NSView::static_text`), temporary `CTTypesetter`
/// line stepping for eligible word-wrapped paragraphs, and TextKit
/// `boundingRectWithSize:` fallback for truncating or complex text. Falls back
/// to `static_text_size` if `self` is not a static text view.
pub fn NSView::static_text_measure(
  self : NSView,
  text : @Foundation.NSAttributedString,
  width? : Double,
  truncates_last_line~ : Bool = false,
) -> @CoreFoundation.CGSize {
  let out : FixedArray[Double] = [0.0, 0.0]
  objc2_appkit_static_text_view_measure(
    self.as_object(),
    text.as_object(),
    width.unwrap_or(0.0),
    if truncates_last_line {
      1
    } else {
      0
    },
    out,
  )
  @CoreFoundation.CGSize::new(out[0], out[1])
}

///|
/// Two-sided measurement returning `(width, height, upper_bound)`, where
/// `upper_bound` is a conservative exclusive upper width at which the next word
/// from the following line could merge onto its preceding line (matching
/// `static_text_measure` when wrapped line breaks stay invariant).
pub fn NSView::static_text_measure_bracket(
  self : NSView,
  text : @Foundation.NSAttributedString,
  width? : Double,
  truncates_last_line~ : Bool = false,
) -> (Double, Double, Double) {
  let w = width.unwrap_or(0.0)
  let out : FixedArray[Double] = [0.0, 0.0, if w > 0.0 { w } else { 0.0 }]
  objc2_appkit_static_text_view_measure_bracket(
    self.as_object(),
    text.as_object(),
    w,
    if truncates_last_line {
      1
    } else {
      0
    },
    out,
  )
  (out[0], out[1], out[2])
}
