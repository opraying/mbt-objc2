///|
const DOC_H : String =
  #|@interface NSObject
  #|@end
  #|
  #|/*!
  #|  @abstract A documented widget.
  #|  @discussion Widgets hold things.
  #| */
  #|@interface DocWidget : NSObject
  #|/**
  #| * Resizes the widget.
  #| *
  #| * @param width New width.
  #| * @return YES on success.
  #| */
  #|- (int)resizeTo:(int)width;
  #|/// The widget's size.
  #|@property (readonly) int size;
  #|+ (instancetype)new;
  #|@end
  #|
  #|/// Adds two numbers.
  #|/// Saturates on overflow.
  #|int DocAdd(int a, int b);
  #|
  #|enum {
  #|  /// The first mode.
  #|  DocModeFirst = 1,
  #|  DocModeSecond = 2, ///< The second mode.
  #|};
  #|

///|
fn doc_of(ir : HeaderIr, key : String) -> String {
  ir.docs.get(key).unwrap_or("<none>")
}

///|
test "clean_doc: /** */ with gutters and common indent" {
  let raw =
    #|/**
    #|     * Draws the view.
    #|     *
    #|     *   Indented code
    #|     */
  inspect(
    clean_doc_text(raw),
    content=(
      #|Draws the view.
      #|
      #|  Indented code
    ),
  )
  inspect(clean_doc_text("/** One line. */"), content="One line.")
  inspect(clean_doc("/**\n */").length(), content="0")
}

///|
test "clean_doc: HeaderDoc tags" {
  let raw =
    #|/*!
    #|    @function CFDoThing
    #|    @abstract Does the thing.
    #|    @discussion Longer text
    #|        over two lines.
    #|    @param thing The thing
    #|        to do.
    #|    @param flags Flags.
    #|    @result A status.
    #|    @availability macOS 10.0
    #|    @deprecated Use CFDoOther.
    #|    @see CFDoOther
    #|*/
  inspect(
    clean_doc_text(raw),
    content=(
      #|Does the thing.
      #|
      #|Longer text
      #|    over two lines.
      #|
      #|Parameters:
      #|- `thing`: The thing
      #|  to do.
      #|- `flags`: Flags.
      #|
      #|Returns: A status.
      #|
      #|Deprecated: Use CFDoOther.
      #|CFDoOther
    ),
  )
}

///|
test "clean_doc: /// and trailing ///< lines, CR, blank runs, cap" {
  inspect(
    clean_doc_text("/// First.\r\n///\r\n///\r\n///\r\n/// Second."),
    content=(
      #|First.
      #|
      #|Second.
    ),
  )
  inspect(clean_doc_text("///< Trailing."), content="Trailing.")
  inspect(
    clean_doc_text("//! Bang.\n//!   indented"),
    content=(
      #|Bang.
      #|  indented
    ),
  )
  let long = StringBuilder()
  long.write_string("/**\n")
  for i in 0..<60 {
    long.write_string(" * line \{i}\n")
  }
  long.write_string(" */")
  let lines = clean_doc(long.to_string())
  inspect(lines.length(), content="41")
  inspect(lines[39], content="line 39")
  inspect(lines[40], content="…")
}

///|
test "with_doc: before the first public item, after extern stubs" {
  let chunk = "extern \"C\" fn stub(x : Int) -> Int = \"stub\"\n\n///|\n#borrow(x)\npub fn f(x : Int) -> Int {\n  stub(x)\n}\n"
  inspect(
    with_doc(chunk, Some("Line one.\n\nLine two.")),
    content=(
      #|extern "C" fn stub(x : Int) -> Int = "stub"
      #|
      #|///|
      #|/// Line one.
      #|///
      #|/// Line two.
      #|#borrow(x)
      #|pub fn f(x : Int) -> Int {
      #|  stub(x)
      #|}
      #|
    ),
  )
  inspect(with_doc(chunk, None) == chunk, content="true")
  let stub_only = "extern \"C\" fn s() = \"s\"\n"
  inspect(with_doc(stub_only, Some("x")) == stub_only, content="true")
}

///|
test "parse_header: docs for class, method, property, C function, enum constants" {
  let ir = parse_header("Doc.h", DOC_H).unwrap()
  inspect(
    doc_of(ir, "class:DocWidget"),
    content=(
      #|A documented widget.
      #|
      #|Widgets hold things.
    ),
  )
  inspect(
    doc_of(ir, "method:DocWidget -resizeTo:"),
    content=(
      #|Resizes the widget.
      #|
      #|Parameters:
      #|- `width`: New width.
      #|
      #|Returns: YES on success.
    ),
  )
  inspect(doc_of(ir, "method:DocWidget -size"), content="The widget's size.")
  inspect(doc_of(ir, "method:DocWidget +new"), content="<none>")
  inspect(doc_of(ir, "class:NSObject"), content="<none>")
  inspect(
    doc_of(ir, "fn:DocAdd"),
    content=(
      #|Adds two numbers.
      #|Saturates on overflow.
    ),
  )
  inspect(doc_of(ir, "const:DocModeFirst"), content="The first mode.")
  inspect(doc_of(ir, "const:DocModeSecond"), content="The second mode.")
  // HIR round-trip keeps docs.
  let back = HeaderIr::from_hir_bytes(ir.to_hir_bytes()).unwrap()
  assert_true(back == ir)
  inspect(doc_of(back, "fn:DocAdd") == doc_of(ir, "fn:DocAdd"), content="true")
}

///|
test "emit: doc lines sit right before the documented items" {
  let ir = parse_header("Doc.h", DOC_H).unwrap()
  let mbt = emit(ir, "doc.generated.m").unwrap().mbt
  assert_true(
    mbt.contains(
      "/// A documented widget.\n///\n/// Widgets hold things.\npub struct DocWidget(Object)",
    ),
  )
  assert_true(
    mbt.contains(
      "///\n/// Returns: YES on success.\npub fn DocWidget::resize_to(",
    ),
  )
  assert_true(
    mbt.contains("///|\n/// The widget's size.\npub fn DocWidget::size("),
  )
  assert_true(mbt.contains("///|\npub fn DocWidget::new("))
  assert_true(
    mbt.contains(
      "///|\n/// Adds two numbers.\n/// Saturates on overflow.\npub extern \"C\" fn doc_add(",
    ),
  )
  assert_true(mbt.contains("///|\n/// The first mode.\npub const DocModeFirst"))
  assert_true(
    mbt.contains("///|\n/// The second mode.\npub const DocModeSecond"),
  )
  // Every doc line is a plain `/// ` line; `///|` separators stay intact.
  for line in mbt.split("\n") {
    if line.has_prefix("///") && !line.has_prefix("///|") {
      assert_true(line == "///" || line.has_prefix("/// "))
    }
  }
}

///|
test "union: merge_slices keeps the first slice's docs, adds the rest" {
  let a : HeaderIr = {
    classes: [],
    functions: [],
    constants: [],
    docs: Map([("fn:F", "From A."), ("fn:G", "Only A.")]),
  }
  let b : HeaderIr = {
    classes: [],
    functions: [],
    constants: [],
    docs: Map([("fn:F", "From B."), ("fn:H", "Only B.")]),
  }
  let (m, _) = merge_slices(
    [{ target: MacOS, ir: a, }, { target: IOSSim, ir: b, }],
    "X",
  )
  inspect(doc_of(m, "fn:F"), content="From A.")
  inspect(doc_of(m, "fn:G"), content="Only A.")
  inspect(doc_of(m, "fn:H"), content="Only B.")
}
