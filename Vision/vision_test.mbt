///|
/// Black-box Vision. VNDetectFaceRectanglesRequest, VNDetectRectanglesRequest,
/// VNDetectBarcodesRequest symbologies, and offline VNImageRequestHandler execution.
/// Skip `VNRecognizedText boundingBoxForRange:error:` (NSRange+NSError from observation.rs) — not emitted.
/// Skips: boundingBoxForRange:error:; NSZone, IMP `^?`, Blocks `@?`.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
/// Build a deterministic 64x64 24-bit uncompressed BMP in memory containing a
/// crisp white rectangle (x: 12..52, y: 16..48) on a solid black background.
fn make_test_rectangle_bmp() -> @Foundation.NSData {
  let width = 64
  let height = 64
  let row_bytes = width * 3
  let pixel_bytes = row_bytes * height
  let header_bytes = 54
  let file_size = header_bytes + pixel_bytes
  let buf = FixedArray::make(file_size, b'\x00')
  // BITMAPFILEHEADER (14 bytes)
  buf[0] = b'B'
  buf[1] = b'M'
  buf[2] = (file_size & 0xFF).to_byte()
  buf[3] = ((file_size >> 8) & 0xFF).to_byte()
  buf[4] = ((file_size >> 16) & 0xFF).to_byte()
  buf[5] = ((file_size >> 24) & 0xFF).to_byte()
  buf[10] = header_bytes.to_byte()
  // BITMAPINFOHEADER (40 bytes)
  buf[14] = (40).to_byte()
  buf[18] = width.to_byte()
  buf[22] = height.to_byte()
  buf[26] = (1).to_byte()
  buf[28] = (24).to_byte()
  buf[34] = (pixel_bytes & 0xFF).to_byte()
  buf[35] = ((pixel_bytes >> 8) & 0xFF).to_byte()
  buf[38] = (0x13).to_byte()
  buf[39] = (0x0B).to_byte()
  buf[42] = (0x13).to_byte()
  buf[43] = (0x0B).to_byte()
  // Pixel array (bottom-up BGR)
  let mut y = 0
  while y < height {
    let mut x = 0
    while x < width {
      if x >= 12 && x < 52 && y >= 16 && y < 48 {
        let off = header_bytes + y * row_bytes + x * 3
        buf[off] = b'\xFF'
        buf[off + 1] = b'\xFF'
        buf[off + 2] = b'\xFF'
      }
      x = x + 1
    }
    y = y + 1
  }
  need(
    @Foundation.NSData::from_bytes(Bytes::from_array(buf[:])),
    "BMP NSData",
  )
}

///|
test "VNDetectFaceRectanglesRequest new" {
  let req = need(
    @Vision.VNDetectFaceRectanglesRequest::new(),
    "VNDetectFaceRectanglesRequest",
  )
  assert_true(req.as_vnrequest().revision() >= 0UL)
  let point = need(@Vision.VNPoint::new(), "VNPoint")
  let desc = need(point.as_nsobject().description(), "description")
  assert_true(desc.len() > 0L)
}

///|
test "VNDetectRectanglesRequest configuration and offline VNImageRequestHandler perform" {
  let req = need(
    @Vision.VNDetectRectanglesRequest::new(),
    "VNDetectRectanglesRequest",
  )
  req.set_minimum_aspect_ratio(0.25)
  req.set_maximum_aspect_ratio(1.0)
  req.set_minimum_size(0.1)
  req.set_minimum_confidence(0.5)
  req.set_quadrature_tolerance(20.0)
  req.set_maximum_observations(4UL)
  req.as_vnrequest().set_uses_cpu_only(true)

  assert_eq(req.minimum_aspect_ratio(), 0.25)
  assert_eq(req.maximum_aspect_ratio(), 1.0)
  assert_true(req.minimum_size() > 0.09 && req.minimum_size() < 0.11)
  assert_eq(req.minimum_confidence(), 0.5)
  assert_eq(req.quadrature_tolerance(), 20.0)
  assert_eq(req.maximum_observations(), 4UL)
  assert_true(req.as_vnrequest().uses_cpu_only())

  let revisions = need(
    @Vision.VNDetectRectanglesRequest::supported_revisions(),
    "supported_revisions",
  )
  assert_true(revisions.count() > 0UL)

  if @Objc2Runtime.target_os() is WatchOS {
    // VNImageRequestHandler fails every request there without an error.
    println("skip: Vision image requests do not run on watchOS")
    return
  }
  let bmp_data = make_test_rectangle_bmp()
  let handler = need(
    @Vision.VNImageRequestHandler::from_data(bmp_data),
    "VNImageRequestHandler",
  )
  handler.perform([req.as_vnrequest()])
  let results = need(req.results(), "VNDetectRectanglesRequest results")
  assert_true(results.len() >= 1)
  let obs : @Vision.VNRectangleObservation = need(
    results.get_as(0),
    "VNRectangleObservation",
  )
  assert_true(obs.as_vnobservation().confidence() >= 0.5)
  let bbox = obs.as_vndetectedobjectobservation().bounding_box()
  assert_true(bbox.size.width > 0.3 && bbox.size.height > 0.2)
}

///|
test "VNDetectBarcodesRequest symbologies and VNGenerateImageFeaturePrintRequest revisions" {
  let barcode_req = need(
    @Vision.VNDetectBarcodesRequest::new(),
    "VNDetectBarcodesRequest",
  )
  let supported = need(
    barcode_req.supported_symbologies_and_return_error(),
    "supported_symbologies returned nil",
  )
  assert_true(supported.len() > 0)

  let qr = need(@Vision.vn_barcode_symbology_qr(), "VNBarcodeSymbologyQR")
  barcode_req.set_symbologies(@Foundation.NSArrayOf::from_array([qr]))
  let active = need(barcode_req.symbologies(), "symbologies")
  assert_eq(active.len(), 1)
  let first_sym : @Foundation.NSString = need(active.get_as(0), "QR symbology")
  assert_eq(first_sym.to_str(), qr.to_str())

  if @Objc2Runtime.target_os() is WatchOS {
    println("skip: VNGenerateImageFeaturePrintRequest has no revisions on watchOS")
    return
  }
  let fp_req = need(
    @Vision.VNGenerateImageFeaturePrintRequest::new(),
    "VNGenerateImageFeaturePrintRequest",
  )
  fp_req.set_image_crop_and_scale_option(@Vision.VNImageCropAndScaleOptionScaleFit)
  assert_eq(
    fp_req.image_crop_and_scale_option(),
    @Vision.VNImageCropAndScaleOptionScaleFit,
  )
  let fp_revisions = need(
    @Vision.VNGenerateImageFeaturePrintRequest::supported_revisions(),
    "feature print revisions",
  )
  assert_true(fp_revisions.count() > 0UL)
}

///|
test "VNImageRequestHandler perform_async runs 4 concurrent vision pipelines and propagates corrupt-image NSError" {
  if @Objc2Runtime.target_os() is WatchOS {
    println("skip: Vision image requests do not run on watchOS")
    return
  }
  @Objc2Runtime.run_async(() => {
    let tasks : Array[async () -> Int64] = []
    let mut i = 0
    while i < 4 {
      tasks.push(() => {
        let bmp_data = make_test_rectangle_bmp()
        let handler = need(
          @Vision.VNImageRequestHandler::from_data(bmp_data),
          "VNImageRequestHandler",
        )
        let req = need(
          @Vision.VNDetectRectanglesRequest::new(),
          "VNDetectRectanglesRequest",
        )
        req.set_minimum_aspect_ratio(0.25)
        req.set_maximum_aspect_ratio(1.0)
        req.set_minimum_size(0.1)
        req.set_minimum_confidence(0.5)
        req.set_quadrature_tolerance(20.0)
        req.set_maximum_observations(4UL)
        req.as_vnrequest().set_uses_cpu_only(true)
        handler.perform_async([req.as_vnrequest()])
        let results = need(req.results(), "VNDetectRectanglesRequest async results")
        assert_true(results.len() >= 1)
        let obs : @Vision.VNRectangleObservation = need(
          results.get_as(0),
          "VNRectangleObservation",
        )
        assert_true(obs.as_vnobservation().confidence() >= 0.5)
        let bbox = obs.as_vndetectedobjectobservation().bounding_box()
        assert_true(bbox.size.width > 0.3 && bbox.size.height > 0.2)
        results.len().to_int64()
      })
      i = i + 1
    }
    let counts = @Objc2Runtime.all_async(tasks[:])
    assert_eq(counts.length(), 4)
    for c in counts {
      assert_true(c >= 1L)
    }

    // Verify empty/corrupt NSData raises Failed(NSError) cleanly from background GCD worker thread
    let empty = need(@Foundation.NSData::from_bytes(b"corrupt-not-an-image"), "corrupt NSData")
    let bad_handler = need(
      @Vision.VNImageRequestHandler::from_data(empty),
      "VNImageRequestHandler from corrupt NSData",
    )
    let bad_req = need(
      @Vision.VNDetectRectanglesRequest::new(),
      "VNDetectRectanglesRequest for corrupt NSData",
    )
    bad_req.as_vnrequest().set_uses_cpu_only(true)
    try bad_handler.perform_async([bad_req.as_vnrequest()]) catch {
      @Objc2Runtime.Failed(_) as e => {
        assert_true(e.domain().length() > 0)
        assert_true(e.message().length() > 0)
      }
      e => fail("unexpected \{e}")
    } noraise {
      _ => fail("expected an NSError from perform_async on corrupt NSData")
    }
  })
}