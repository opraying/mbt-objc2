///|
/// Upcast traits for CoreFoundation's mutable subtypes. A generated
/// parameter of type `CFArray` (…) takes any `S : AsCFArray`, so a
/// `CFMutableArray` passes where C takes a `CFArrayRef` (the idiom pass
/// `rewrite_cftype_params` in `Objc2Tools/idiom.mbt`).

///|
/// `CFArray` or `CFMutableArray`: what a `CFArrayRef` parameter accepts.
pub(open) trait AsCFArray {
  fn as_cfarray(Self) -> CFArray
}

///|
pub impl AsCFArray for CFArray with fn as_cfarray(self) {
  self
}

///|
pub extend CFArray with AsCFArray::{as_cfarray}

///|
pub impl AsCFArray for CFMutableArray with fn as_cfarray(self) {
  CFMutableArray::as_cfarray(self)
}

///|
/// `CFBag` or `CFMutableBag`: what a `CFBagRef` parameter accepts.
pub(open) trait AsCFBag {
  fn as_cfbag(Self) -> CFBag
}

///|
pub impl AsCFBag for CFBag with fn as_cfbag(self) {
  self
}

///|
pub extend CFBag with AsCFBag::{as_cfbag}

///|
pub impl AsCFBag for CFMutableBag with fn as_cfbag(self) {
  CFMutableBag::as_cfbag(self)
}

///|
/// `CFSet` or `CFMutableSet`: what a `CFSetRef` parameter accepts.
pub(open) trait AsCFSet {
  fn as_cfset(Self) -> CFSet
}

///|
pub impl AsCFSet for CFSet with fn as_cfset(self) {
  self
}

///|
pub extend CFSet with AsCFSet::{as_cfset}

///|
pub impl AsCFSet for CFMutableSet with fn as_cfset(self) {
  CFMutableSet::as_cfset(self)
}

///|
/// `CFData` or `CFMutableData`: what a `CFDataRef` parameter accepts.
pub(open) trait AsCFData {
  fn as_cfdata(Self) -> CFData
}

///|
pub impl AsCFData for CFData with fn as_cfdata(self) {
  self
}

///|
pub extend CFData with AsCFData::{as_cfdata}

///|
pub impl AsCFData for CFMutableData with fn as_cfdata(self) {
  CFMutableData::as_cfdata(self)
}

///|
/// `CFString` or `CFMutableString`: what a `CFStringRef` parameter accepts.
pub(open) trait AsCFString {
  fn as_cfstring(Self) -> CFString
}

///|
pub impl AsCFString for CFString with fn as_cfstring(self) {
  self
}

///|
pub extend CFString with AsCFString::{as_cfstring}

///|
pub impl AsCFString for CFMutableString with fn as_cfstring(self) {
  CFMutableString::as_cfstring(self)
}

///|
/// `CFBitVector` or `CFMutableBitVector`: what a `CFBitVectorRef` parameter accepts.
pub(open) trait AsCFBitVector {
  fn as_cfbitvector(Self) -> CFBitVector
}

///|
pub impl AsCFBitVector for CFBitVector with fn as_cfbitvector(self) {
  self
}

///|
pub extend CFBitVector with AsCFBitVector::{as_cfbitvector}

///|
pub impl AsCFBitVector for CFMutableBitVector with fn as_cfbitvector(self) {
  CFMutableBitVector::as_cfbitvector(self)
}

///|
/// `CFDictionary` or `CFMutableDictionary`: what a `CFDictionaryRef` parameter accepts.
pub(open) trait AsCFDictionary {
  fn as_cfdictionary(Self) -> CFDictionary
}

///|
pub impl AsCFDictionary for CFDictionary with fn as_cfdictionary(self) {
  self
}

///|
pub extend CFDictionary with AsCFDictionary::{as_cfdictionary}

///|
pub impl AsCFDictionary for CFMutableDictionary with fn as_cfdictionary(self) {
  CFMutableDictionary::as_cfdictionary(self)
}

///|
/// `CFCharacterSet` or `CFMutableCharacterSet`: what a `CFCharacterSetRef` parameter accepts.
pub(open) trait AsCFCharacterSet {
  fn as_cfcharacterset(Self) -> CFCharacterSet
}

///|
pub impl AsCFCharacterSet for CFCharacterSet with fn as_cfcharacterset(self) {
  self
}

///|
pub extend CFCharacterSet with AsCFCharacterSet::{as_cfcharacterset}

///|
pub impl AsCFCharacterSet for CFMutableCharacterSet with fn as_cfcharacterset(
  self,
) {
  CFMutableCharacterSet::as_cfcharacterset(self)
}

///|
/// `CFAttributedString` or `CFMutableAttributedString`: what a `CFAttributedStringRef` parameter accepts.
pub(open) trait AsCFAttributedString {
  fn as_cfattributedstring(Self) -> CFAttributedString
}

///|
pub impl AsCFAttributedString for CFAttributedString with fn as_cfattributedstring(
  self,
) {
  self
}

///|
pub extend CFAttributedString with AsCFAttributedString::{as_cfattributedstring}

///|
pub impl AsCFAttributedString for CFMutableAttributedString with fn as_cfattributedstring(
  self,
) {
  CFMutableAttributedString::as_cfattributedstring(self)
}
