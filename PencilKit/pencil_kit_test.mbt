///|
/// Black-box PencilKit. No objc2 `src/tests` (lib.rs only). Offline model
/// objects: `PKStrokePoint` / `PKStrokePath` construction and
/// interpolation, `PKInk` / `PKStroke` / `PKDrawing` assembly,
/// `dataRepresentation` -> `initWithData:error:` round-trip, drawing
/// transforms and appends, tool objects, and the ink-type constants.
/// Drawings with strokes are built on iOS, and on macOS only when the
/// process has a bundle id (a bare macOS test binary traps inside PencilKit).
/// Colors are `NSColor` on macOS and `UIColor` on iOS (test-only AppKit
/// import).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn black() -> @Foundation.NSObject {
  if @AppKit.NSColor::static_class() is Some(_) {
    need(@AppKit.NSColor::black_color(), "NSColor black").as_nsobject()
  } else {
    need(@UIKit.UIColor::black_color(), "UIColor black").as_nsobject()
  }
}

///|
fn point(x : Double, y : Double, t : Double) -> @PencilKit.PKStrokePoint {
  need(
    need(@PencilKit.PKStrokePoint::alloc(), "PKStrokePoint::alloc").init_with_location_time_offset_size_opacity_force_azimuth_altitude(
      @CoreFoundation.CGPoint::new(x, y),
      t,
      @CoreFoundation.CGSize::new(4.0, 4.0),
      1.0,
      1.0,
      0.0,
      1.5707963267948966,
    ),
    "PKStrokePoint",
  )
}

///|
fn sample_path() -> @PencilKit.PKStrokePath {
  need(
    need(@PencilKit.PKStrokePath::alloc(), "PKStrokePath::alloc").init_with_control_points_creation_date(
      @Foundation.NSArrayOf::from_array([
        point(0.0, 0.0, 0.0),
        point(50.0, 0.0, 0.1),
        point(100.0, 0.0, 0.2),
      ]),
      need(@Foundation.NSDate::new(), "NSDate"),
    ),
    "PKStrokePath",
  )
}

///|
fn sample_stroke() -> @PencilKit.PKStroke {
  let ink = need(
    need(@PencilKit.PKInk::alloc(), "PKInk::alloc").init_with_ink_type_color(
      need(@PencilKit.pk_ink_type_pen(), "PKInkTypePen"),
      black(),
    ),
    "PKInk",
  )
  need(
    need(@PencilKit.PKStroke::alloc(), "PKStroke::alloc").init_with_ink_stroke_path_transform_mask(
      ink,
      sample_path(),
      @CoreFoundation.CGAffineTransform::identity(),
      None,
    ),
    "PKStroke",
  )
}

///|
/// `-[PKDrawing initWithStrokes:]` checks out a replica UUID and saves it to
/// CFPreferences under the main bundle id; on macOS a bare test binary has
/// no bundle id and CoreFoundation traps (`CFEqual` on NULL). iOS
/// PencilKit does not need one.
fn can_build_stroke_drawings() -> Bool {
  if @AppKit.NSColor::static_class() is None {
    return true
  }
  match @Foundation.NSBundle::main_bundle() {
    Some(b) => b.bundle_identifier() is Some(_)
    None => false
  }
}

///|
test "PKDrawing empty strokes" {
  let drawing = need(@PencilKit.PKDrawing::new(), "PKDrawing")
  match drawing.strokes() {
    None => abort("strokes")
    Some(arr) => assert_eq(arr.count(), 0UL)
  }
}

///|
test "PKStrokePoint and PKStrokePath properties and interpolation" {
  let p = point(12.5, -3.0, 0.25)
  assert_eq(p.location(), @CoreFoundation.CGPoint::new(12.5, -3.0))
  assert_eq(p.time_offset(), 0.25)
  assert_eq(p.size(), @CoreFoundation.CGSize::new(4.0, 4.0))
  assert_true((p.opacity() - 1.0).abs() < 0.001) // stored at reduced precision
  let path = sample_path()
  assert_eq(path.count(), 3UL)
  let mid = need(path.point_at_index(1UL), "pointAtIndex:")
  assert_eq(mid.location(), @CoreFoundation.CGPoint::new(50.0, 0.0))
  let last = need(path.object_at_indexed_subscript(2UL), "objectAtIndexedSubscript:")
  assert_eq(last.location().x, 100.0)
  // Parametric values run over control-point indices.
  let p0 = path.interpolated_location_at(0.0)
  assert_true(p0.x.abs() < 0.001 && p0.y.abs() < 0.001)
  let p2 = path.interpolated_location_at(2.0)
  assert_true((p2.x - 100.0).abs() < 0.001)
  let p1 = path.interpolated_location_at(1.0)
  assert_true(p1.x > 0.0 && p1.x < 100.0)
  assert_true(p1.y.abs() < 0.001)
  assert_true(path.parametric_value_offset_by_distance(0.0, 25.0) > 0.0)
}

///|
test "PKStroke and PKDrawing data representation round-trip" {
  guard can_build_stroke_drawings() else { return }
  let stroke = sample_stroke()
  let ink = need(stroke.ink(), "stroke.ink")
  let ink_type : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(ink.ink_type(), "inkType")),
    "cast inkType",
  )
  assert_eq(ink_type.to_str(), "com.apple.ink.pen")
  assert_eq(need(stroke.path(), "stroke.path").count(), 3UL)
  assert_eq(stroke.transform(), @CoreFoundation.CGAffineTransform::identity())
  let drawing = need(
    need(@PencilKit.PKDrawing::alloc(), "PKDrawing::alloc").init_with_strokes(
      @Foundation.NSArrayOf::from_array([stroke]),
    ),
    "initWithStrokes:",
  )
  assert_eq(need(drawing.strokes(), "strokes").count(), 1UL)
  let bounds = drawing.bounds()
  assert_true(bounds.size.width >= 100.0 && bounds.size.height > 0.0)
  assert_true(bounds.origin.x <= 0.0)
  let data = need(drawing.data_representation(), "dataRepresentation")
  assert_true(data.len() > 0L)
  let back = need(
    need(@PencilKit.PKDrawing::alloc(), "alloc").init_with_data_error(data),
    "initWithData:error:",
  )
  let strokes = need(back.strokes(), "decoded strokes")
  assert_eq(strokes.count(), 1UL)
  let decoded : @PencilKit.PKStroke = need(strokes.get_as(0), "decoded stroke")
  assert_eq(need(decoded.path(), "decoded path").count(), 3UL)
  // Garbage is rejected with an NSError, not a crash.
  let junk = need(@Foundation.NSData::from_bytes(b"not a drawing"), "junk")
  let rejected = try
    need(@PencilKit.PKDrawing::alloc(), "alloc").init_with_data_error(junk)
  catch {
    @Objc2Runtime.Failed(_) => true
    _ => false
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "PKDrawing transform and append" {
  guard can_build_stroke_drawings() else { return }
  let drawing = need(
    need(@PencilKit.PKDrawing::alloc(), "alloc").init_with_strokes(
      @Foundation.NSArrayOf::from_array([sample_stroke()]),
    ),
    "drawing",
  )
  let moved = need(
    drawing.drawing_by_applying_transform({
      ..@CoreFoundation.CGAffineTransform::identity(),
      tx: 200.0,
      ty: 50.0,
    }),
    "drawingByApplyingTransform:",
  )
  let o0 = drawing.bounds().origin
  let o1 = moved.bounds().origin
  assert_true((o1.x - o0.x - 200.0).abs() < 0.001)
  assert_true((o1.y - o0.y - 50.0).abs() < 0.001)
  let both = need(drawing.drawing_by_appending_drawing(moved), "appendingDrawing")
  assert_eq(need(both.strokes(), "both strokes").count(), 2UL)
  let three = need(
    both.drawing_by_appending_strokes(@Foundation.NSArrayOf::from_array([sample_stroke()])),
    "appendingStrokes",
  )
  assert_eq(need(three.strokes(), "three strokes").count(), 3UL)
}

///|
test "PKInkingTool, PKEraserTool, and ink-type constants" {
  let pen = need(@PencilKit.pk_ink_type_pen(), "PKInkTypePen")
  assert_eq(pen.to_str(), "com.apple.ink.pen")
  assert_eq(need(@PencilKit.pk_ink_type_pencil(), "pencil").to_str(), "com.apple.ink.pencil")
  assert_eq(need(@PencilKit.pk_ink_type_marker(), "marker").to_str(), "com.apple.ink.marker")
  let tool = need(
    need(@PencilKit.PKInkingTool::alloc(), "alloc").init_with_ink_type_color_width(
      pen,
      black(),
      7.0,
    ),
    "PKInkingTool",
  )
  assert_eq(tool.width(), 7.0)
  let min_w = @PencilKit.PKInkingTool::minimum_width_for_ink_type(pen)
  let max_w = @PencilKit.PKInkingTool::maximum_width_for_ink_type(pen)
  let def_w = @PencilKit.PKInkingTool::default_width_for_ink_type(pen)
  assert_true(min_w <= def_w && def_w <= max_w && min_w > 0.0)
  let eraser = need(
    need(@PencilKit.PKEraserTool::alloc(), "alloc").init_with_eraser_type(
      @PencilKit.PKEraserTypeBitmap,
    ),
    "PKEraserTool",
  )
  assert_eq(eraser.eraser_type(), 1L)
  assert_eq(@PencilKit.PKEraserTypeFixedWidthBitmap, 2L)
  assert_true(@PencilKit.PKLassoTool::new() is Some(_))
}