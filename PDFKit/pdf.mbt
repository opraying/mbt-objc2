///|
/// Idiomatic MoonBit helpers for `PDFDocument`, `PDFPage`, and `PDFSelection`.

///|
/// Construct a `PDFDocument` from serialized PDF `NSData` (`alloc` + `initWithData:`).
pub fn PDFDocument::from_data(data : @Foundation.NSData) -> PDFDocument? {
  match PDFDocument::alloc() {
    None => None
    Some(doc) => doc.init_with_data(data)
  }
}

///|
/// Construct a `PDFDocument` from an `NSURL` (`alloc` + `initWithURL:`).
pub fn PDFDocument::from_url(url : @Foundation.NSURL) -> PDFDocument? {
  match PDFDocument::alloc() {
    None => None
    Some(doc) => doc.init_with_url(url)
  }
}

///|
/// Extract the full plain-text string of `self` (`-[PDFDocument string]`).
pub fn PDFDocument::text(self : PDFDocument) -> String? {
  match self.string() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Extract the display label of `self` (`-[PDFPage label]`).
pub fn PDFPage::label_str(self : PDFPage) -> String? {
  match self.label() {
    Some(s) => Some(s.to_str())
    None => None
  }
}

///|
/// Extract the plain-text string of `self` (`-[PDFSelection string]`).
pub fn PDFSelection::text(self : PDFSelection) -> String? {
  match self.string() {
    Some(s) => Some(s.to_str())
    None => None
  }
}
