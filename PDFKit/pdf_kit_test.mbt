///|
/// Black-box PDFKit. No objc2 `src/tests`. PDFDocument page insertion,
/// bounds, and NSData serialization round-trip; text extraction / search /
/// selections from a hand-written one-page PDF; document attributes,
/// annotations surviving a save/reload; outline tree + destinations; PDFBorder.
/// Runs on macOS and ios-sim. No `/* skip */` in the emit.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "PDFDocument empty page count" {
  let doc = need(@PDFKit.PDFDocument::new(), "PDFDocument")
  assert_eq(doc.page_count(), 0UL)
}

///|
test "PDFDocument page insertion, bounds, and NSData round-trip" {
  let doc = need(@PDFKit.PDFDocument::new(), "PDFDocument")
  let page0 = need(@PDFKit.PDFPage::new(), "PDFPage 0")
  let page1 = need(@PDFKit.PDFPage::new(), "PDFPage 1")
  page1.set_bounds_for_box(@CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0), 0L)
  page1.set_rotation(90L)

  doc.insert_page_at_index(page0, 0UL)
  doc.insert_page_at_index(page1, 1UL)
  assert_eq(doc.page_count(), 2UL)
  assert_eq(doc.index_for_page(page0), 0UL)
  assert_eq(doc.index_for_page(page1), 1UL)

  let size0 = page0.bounds_for_box(0L).size
  assert_true(size0.width > 0.0)
  assert_true(size0.height > 0.0)

  assert_eq(page1.bounds_for_box(0L), @CoreFoundation.CGRect::new(0.0, 0.0, 400.0, 300.0))
  assert_eq(page1.rotation(), 90L)

  let sel_alloc = need(@PDFKit.PDFSelection::alloc(), "PDFSelection::alloc")
  let sel = need(sel_alloc.init_with_document(doc), "init_with_document")
  let sel_pages = need(sel.pages(), "selection pages")
  assert_eq(sel_pages.len(), 0)

  let data = need(doc.data_representation(), "data_representation")
  assert_true(data.len() > 8L)
  let raw = data.to_bytes()
  assert_eq(raw[0], b'%')
  assert_eq(raw[1], b'P')
  assert_eq(raw[2], b'D')
  assert_eq(raw[3], b'F')

  let reload_alloc = need(@PDFKit.PDFDocument::alloc(), "PDFDocument::alloc")
  let reloaded = need(reload_alloc.init_with_data(data), "init_with_data")
  assert_eq(reloaded.page_count(), 2UL)
  assert_false(reloaded.is_encrypted())
  assert_false(reloaded.is_locked())

  let rpage0 = need(reloaded.page_at_index(0UL), "reloaded page 0")
  let rpage1 = need(reloaded.page_at_index(1UL), "reloaded page 1")
  assert_eq(rpage0.bounds_for_box(0L).size, size0)
  assert_eq(rpage1.bounds_for_box(0L).size, @CoreFoundation.CGSize::new(400.0, 300.0))
  assert_eq(rpage1.rotation(), 90L)

  let reloaded2 = need(@PDFKit.PDFDocument::from_data(data), "from_data")
  assert_eq(reloaded2.page_count(), 2UL)
}
///|
/// One page, Helvetica 24pt "Hello PDFKit objc2" at (72, 700).
fn hello_pdf() -> @PDFKit.PDFDocument {
  let text =
    #|%PDF-1.4
    #|1 0 obj
    #|<< /Type /Catalog /Pages 2 0 R >>
    #|endobj
    #|2 0 obj
    #|<< /Type /Pages /Kids [3 0 R] /Count 1 >>
    #|endobj
    #|3 0 obj
    #|<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>
    #|endobj
    #|4 0 obj
    #|<< /Length 49 >>
    #|stream
    #|BT /F1 24 Tf 72 700 Td (Hello PDFKit objc2) Tj ET
    #|endstream
    #|endobj
    #|5 0 obj
    #|<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>
    #|endobj
    #|xref
    #|0 6
    #|0000000000 65535 f 
    #|0000000009 00000 n 
    #|0000000058 00000 n 
    #|0000000115 00000 n 
    #|0000000241 00000 n 
    #|0000000340 00000 n 
    #|trailer
    #|<< /Size 6 /Root 1 0 R >>
    #|startxref
    #|410
    #|%%EOF
  let bytes = @Foundation.NSString::of(text).to_bytes()
  let data = need(@Foundation.NSData::from_bytes(bytes), "NSData")
  need(@PDFKit.PDFDocument::from_data(data), "PDFDocument from hand-written PDF")
}

///|
fn case_insensitive() -> @Objc2Runtime.Bitflags[@Foundation.NSStringCompareOptions] {
  @Foundation.NSStringCompareOptions::case_insensitive_search()
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn reload(doc : @PDFKit.PDFDocument) -> @PDFKit.PDFDocument {
  let data = need(doc.data_representation(), "dataRepresentation")
  need(@PDFKit.PDFDocument::from_data(data), "reload")
}

///|
test "PDFDocument text extraction, search, and selections" {
  let doc = hello_pdf()
  assert_eq(doc.page_count(), 1UL)
  assert_eq(doc.major_version(), 1L)
  assert_eq(doc.minor_version(), 4L)
  assert_true(doc.allows_copying())
  let text = need(doc.text(), "string")
  assert_true(text.contains("Hello PDFKit objc2"))

  let page = need(doc.page_at_index(0UL), "page 0")
  assert_eq(page.bounds_for_box(0L).size, @CoreFoundation.CGSize::new(612.0, 792.0))
  assert_eq(page.number_of_characters(), 18UL)
  assert_eq(need(page.string(), "page.string").to_str(), "Hello PDFKit objc2")
  assert_true(need(page.document(), "page.document").page_count() == 1UL)

  // NSCaseInsensitiveSearch = 1
  let hits = need(doc.find_string_with_options(ns("pdfkit"), options=case_insensitive()), "findString")
  assert_eq(hits.len(), 1)
  let hit = @PDFKit.PDFSelection::from_object(need(hits.get(0), "hit").as_object())
  assert_eq(need(hit.text(), "hit.string"), "PDFKit")
  assert_eq(hit.range_at_index_on_page(0UL, page), @Foundation.NSRange::new(6UL, 6UL))
  let hit_bounds = hit.bounds_for_page(page)
  assert_true(hit_bounds.size.width > 0.0 && hit_bounds.size.height > 0.0)
  assert_true(hit_bounds.origin.y > 650.0 && hit_bounds.origin.y < 760.0)
  assert_eq(doc.find_string_with_options(ns("absent"), options=case_insensitive()).map(fn(a) { a.len() }).unwrap_or(0), 0)

  let range = need(page.selection_for_range(@Foundation.NSRange::new(13UL, 5UL)), "selectionForRange")
  assert_eq(need(range.text(), "range.string"), "objc2")
  let all = need(doc.selection_for_entire_document(), "selectionForEntireDocument")
  assert_true(need(all.text(), "all.string").contains("Hello"))
  let next = need(
    doc.find_string_from_selection_with_options(ns("objc2"), options=case_insensitive()),
    "findString:fromSelection:",
  )
  assert_eq(need(next.text(), "next.string"), "objc2")
}

///|
test "PDFDocument attributes round-trip; serializer stamps Producer" {
  let doc = hello_pdf()
  let title_key = need(@PDFKit.pdf_document_title_attribute(), "PDFDocumentTitleAttribute")
  let author_key = need(@PDFKit.pdf_document_author_attribute(), "PDFDocumentAuthorAttribute")
  let producer_key = need(
    @PDFKit.pdf_document_producer_attribute(),
    "PDFDocumentProducerAttribute",
  )
  assert_eq(title_key.to_str(), "Title")
  assert_eq(author_key.to_str(), "Author")
  assert_eq(producer_key.to_str(), "Producer")
  assert_eq(need(doc.document_attributes(), "documentAttributes").len(), 0L)
  let attrs = @Foundation.NSDictionary::of_pairs([
    (title_key, ns("Analytical Notes")),
    (author_key, ns("Ada Lovelace")),
  ])
  doc.set_document_attributes(Some(attrs))
  let got = need(doc.document_attributes(), "documentAttributes")
  assert_eq(got.len(), 2L)
  let title = @Foundation.NSString::from_object(
    need(got.get(title_key.as_nsobject()), "Title").as_object(),
  )
  assert_eq(title.to_str(), "Analytical Notes")
  // The Quartz serializer always writes /Producer into the info dictionary.
  // (On macOS 27 beta it drops Title / Author; a plain Objective-C probe
  // shows the same, so only Producer is asserted after reload.)
  let back = need(reload(doc).document_attributes(), "reloaded attributes")
  let producer = @Foundation.NSString::from_object(
    need(back.get(producer_key.as_nsobject()), "Producer").as_object(),
  )
  assert_true(producer.to_str().contains("PDF"))
}

///|
test "PDFAnnotation text note survives save and reload" {
  let doc = hello_pdf()
  let page = need(doc.page_at_index(0UL), "page 0")
  let subtype = need(@PDFKit.pdf_annotation_subtype_text(), "PDFAnnotationSubtypeText")
  // The subtype constant carries the PDF name slash; -type does not.
  assert_eq(subtype.to_str(), "/Text")
  let annot = need(
    need(@PDFKit.PDFAnnotation::alloc(), "alloc").init_with_bounds_for_type_with_properties(
      @CoreFoundation.CGRect::new(100.0, 500.0, 24.0, 24.0),
      subtype,
    ),
    "initWithBounds:forType:withProperties:",
  )
  annot.set_contents(Some(ns("Check the Bernoulli numbers")))
  let contents_key = need(@PDFKit.pdf_annotation_key_contents(), "PDFAnnotationKeyContents")
  assert_eq(
    @Foundation.NSString::from_object(
      need(annot.value_for_annotation_key(contents_key), "/Contents").as_object(),
    ).to_str(),
    "Check the Bernoulli numbers",
  )
  assert_eq(annot.bounds(), @CoreFoundation.CGRect::new(100.0, 500.0, 24.0, 24.0))
  page.add_annotation(annot)
  let has_annot = fn() {
    need(page.annotations(), "annotations")
    .as_nsarray().to_objects()
    .iter()
    .any(fn(o) { o.is_equal(@Foundation.NSObject::from_object(annot.as_object())) })
  }
  assert_true(has_annot())
  assert_true(need(annot.page(), "annot.page").as_object() == page.as_object())

  let back_page = need(reload(doc).page_at_index(0UL), "reloaded page")
  let annots = need(back_page.annotations(), "reloaded annotations")
  // The serializer may add a companion Popup annotation; pick the Text one.
  let texts = annots
    .as_nsarray().to_objects()
    .map(fn(o) { @PDFKit.PDFAnnotation::from_object(o.as_object()) })
    .filter(fn(a) { a.type_().map(fn(t) { t.to_str() }) == Some("Text") })
  assert_eq(texts.length(), 1)
  let back = texts[0]
  assert_eq(need(back.contents(), "contents").to_str(), "Check the Bernoulli numbers")
  assert_eq(back.bounds().origin, @CoreFoundation.CGPoint::new(100.0, 500.0))

  page.remove_annotation(annot)
  assert_false(has_annot())
}

///|
test "PDFOutline tree and PDFDestination" {
  let doc = hello_pdf()
  let page = need(doc.page_at_index(0UL), "page 0")
  let dest = need(
    need(@PDFKit.PDFDestination::alloc(), "alloc").init_with_page_at_point(page, @CoreFoundation.CGPoint::new(72.0, 700.0)),
    "initWithPage:atPoint:",
  )
  assert_eq(dest.point(), @CoreFoundation.CGPoint::new(72.0, 700.0))
  dest.set_zoom(2.0)
  assert_eq(dest.zoom(), 2.0)
  let lower = need(
    need(@PDFKit.PDFDestination::alloc(), "alloc").init_with_page_at_point(page, @CoreFoundation.CGPoint::new(72.0, 100.0)),
    "lower destination",
  )
  // Higher on the page (larger y) sorts first: NSOrderedAscending = -1.
  assert_eq(dest.compare(lower), -1L)
  assert_eq(lower.compare(dest), 1L)

  let root = need(@PDFKit.PDFOutline::new(), "PDFOutline root")
  let child = need(@PDFKit.PDFOutline::new(), "PDFOutline child")
  child.set_label(Some(ns("Greeting")))
  child.set_destination(Some(dest))
  root.insert_child_at_index(child, 0UL)
  assert_eq(root.number_of_children(), 1UL)
  assert_eq(child.index(), 0UL)
  assert_true(child.parent() is Some(_))
  doc.set_outline_root(Some(root))

  // The outline is not serialized by dataRepresentation / writeToFile on
  // macOS 27 beta (same in a plain Objective-C probe), so check it in memory.
  let got_root = need(doc.outline_root(), "outlineRoot")
  assert_eq(got_root.number_of_children(), 1UL)
  let got_child = need(got_root.child_at_index(0UL), "child 0")
  assert_eq(need(got_child.label(), "label").to_str(), "Greeting")
  let got_dest = need(got_child.destination(), "destination")
  assert_eq(got_dest.point(), @CoreFoundation.CGPoint::new(72.0, 700.0))
  let got_page = need(got_dest.page(), "destination page")
  assert_eq(doc.index_for_page(got_page), 0UL)

  child.remove_from_parent()
  assert_eq(root.number_of_children(), 0UL)
}

///|
test "PDFBorder style, width, dash pattern" {
  let border = need(@PDFKit.PDFBorder::new(), "PDFBorder")
  // kPDFBorderStyleDashed = 1
  border.set_style(1L)
  border.set_line_width(2.5)
  border.set_dash_pattern(
    Some(@Foundation.NSArray::of([
      need(@Foundation.NSNumber::new_f64(3.0), "3"),
      need(@Foundation.NSNumber::new_f64(1.0), "1"),
    ])),
  )
  assert_eq(border.style(), 1L)
  assert_eq(border.line_width(), 2.5)
  let dash = need(border.dash_pattern(), "dashPattern")
  assert_eq(dash.len(), 2L)
  assert_eq(
    @Foundation.NSNumber::from_object(need(dash.get(0L), "dash[0]").as_object()).as_f64(),
    3.0,
  )
  let kv = need(border.border_key_values(), "borderKeyValues")
  assert_true(kv.len() > 0L)
}