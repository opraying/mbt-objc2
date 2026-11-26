///|
/// Status-code error model for C APIs. Generated bindings of C functions
/// whose declared return type is a status code (`OSStatus` / `OSErr`,
/// `CVReturn`, `IOReturn`, `kern_return_t`, `CGError`, `CGLError`) raise
/// `StatusError` on a non-zero result; the `<name>_status` form keeps the raw
/// code. C functions with a `CFErrorRef *` out-parameter raise
/// `CocoaError::Failed` with the (toll-free bridged) `NSError`.

///|
/// Which C status convention a code comes from. Zero is success in all of
/// them.
#derive(Eq, Hash, Debug)
pub(all) enum StatusKind {
  /// `OSStatus` / `OSErr` (Security, AudioToolbox, CoreMedia, Carbon, …).
  OSStatus
  /// `CVReturn` (CoreVideo).
  CVReturn
  /// `IOReturn` (IOKit).
  IOReturn
  /// `kern_return_t` (Mach).
  KernReturn
  /// `CGError` (CoreGraphics display services).
  CGError
  /// `CGLError` (OpenGL).
  CGLError
}

///|
pub extend StatusKind with Eq::{equal, not_equal}

///|
pub extend StatusKind with Hash::{hash, hash_combine}

///|
pub extend StatusKind with @debug.Debug::{to_repr}

///|
pub impl Show for StatusKind with fn output(self, logger) {
  logger.write_string(
    match self {
      OSStatus => "OSStatus"
      CVReturn => "CVReturn"
      IOReturn => "IOReturn"
      KernReturn => "kern_return_t"
      CGError => "CGError"
      CGLError => "CGLError"
    },
  )
}

///|
pub extend StatusKind with Show::{output, to_string}

///|
/// A non-zero status code returned by a C API. `Show` prints the kind, the
/// code and the platform's message for it (`SecCopyErrorMessageString` for
/// `OSStatus`, `mach_error_string` for `IOReturn` / `kern_return_t`,
/// the header names for `CVReturn` / `CGError` / `CGLError`).
#derive(Eq)
pub(all) suberror StatusError {
  StatusError(StatusKind, Int32)
}

///|
pub extend StatusError with Eq::{equal, not_equal}

///|
/// The status code.
pub fn StatusError::code(self : StatusError) -> Int32 {
  let StatusError(_, code) = self
  code
}

///|
/// The status convention the code belongs to.
pub fn StatusError::kind(self : StatusError) -> StatusKind {
  let StatusError(kind, _) = self
  kind
}

///|
/// Human-readable description of the code (empty when none is known).
pub fn StatusError::message(self : StatusError) -> String {
  let StatusError(kind, code) = self
  status_message(kind, code)
}

///|
pub impl Show for StatusError with fn output(self, logger) {
  let StatusError(kind, code) = self
  logger.write_string("\{kind} \{code}")
  let fourcc = fourcc_of(code)
  if fourcc != "" {
    logger.write_string(" ('\{fourcc}')")
  }
  let msg = status_message(kind, code)
  if msg != "" {
    logger.write_string(": ")
    logger.write_string(msg)
  }
}

///|
pub extend StatusError with Show::{output, to_string}

///|
/// Raises `StatusError(kind, code)` when `code` is non-zero.
pub fn check_status(kind : StatusKind, code : Int32) -> Unit raise StatusError {
  if code != 0 {
    raise StatusError(kind, code)
  }
}

///|
#borrow(code)
extern "C" fn objc2_sec_error_message(code : Int32) -> String = "objc2_sec_error_message"

///|
extern "C" fn objc2_mach_error_text(code : Int32) -> String = "objc2_mach_error_text"

///|
/// `'abcd'` four-character code spelled by `code` when all four bytes are
/// printable ASCII (AudioToolbox / CoreMedia statuses such as `'fmt?'`),
/// else `""`.
fn fourcc_of(code : Int32) -> String {
  let buf = StringBuilder()
  for shift in [24, 16, 8, 0] {
    let b = (code >> shift) & 0xff
    if b < 0x20 || b > 0x7e {
      return ""
    }
    buf.write_char(Int32::unsafe_to_char(b))
  }
  buf.to_string()
}

///|
fn status_message(kind : StatusKind, code : Int32) -> String {
  match kind {
    OSStatus => {
      let m = objc2_sec_error_message(code)
      // Security answers "OSStatus <n>" for codes it does not know.
      if m == "OSStatus \{code}" {
        ""
      } else {
        m
      }
    }
    IOReturn | KernReturn => {
      let m = objc2_mach_error_text(code)
      if m.has_prefix("unknown error code") {
        ""
      } else {
        m
      }
    }
    CVReturn => cv_return_name(code)
    CGError => cg_error_name(code)
    CGLError => cgl_error_name(code)
  }
}

///|
fn cv_return_name(code : Int32) -> String {
  match code {
    -6660 => "kCVReturnError"
    -6661 => "kCVReturnInvalidArgument"
    -6662 => "kCVReturnAllocationFailed"
    -6663 => "kCVReturnUnsupported"
    -6670 => "kCVReturnInvalidDisplay"
    -6671 => "kCVReturnDisplayLinkAlreadyRunning"
    -6672 => "kCVReturnDisplayLinkNotRunning"
    -6673 => "kCVReturnDisplayLinkCallbacksNotSet"
    -6680 => "kCVReturnInvalidPixelFormat"
    -6681 => "kCVReturnInvalidSize"
    -6682 => "kCVReturnInvalidPixelBufferAttributes"
    -6683 => "kCVReturnPixelBufferNotOpenGLCompatible"
    -6684 => "kCVReturnPixelBufferNotMetalCompatible"
    -6689 => "kCVReturnWouldExceedAllocationThreshold"
    -6690 => "kCVReturnPoolAllocationFailed"
    -6691 => "kCVReturnInvalidPoolAttributes"
    -6692 => "kCVReturnRetry"
    _ => ""
  }
}

///|
fn cg_error_name(code : Int32) -> String {
  match code {
    1000 => "kCGErrorFailure"
    1001 => "kCGErrorIllegalArgument"
    1002 => "kCGErrorInvalidConnection"
    1003 => "kCGErrorInvalidContext"
    1004 => "kCGErrorCannotComplete"
    1006 => "kCGErrorNotImplemented"
    1007 => "kCGErrorRangeCheck"
    1008 => "kCGErrorTypeCheck"
    1010 => "kCGErrorInvalidOperation"
    1011 => "kCGErrorNoneAvailable"
    _ => ""
  }
}

///|
fn cgl_error_name(code : Int32) -> String {
  match code {
    10000 => "kCGLBadAttribute"
    10001 => "kCGLBadProperty"
    10002 => "kCGLBadPixelFormat"
    10003 => "kCGLBadRendererInfo"
    10004 => "kCGLBadContext"
    10005 => "kCGLBadDrawable"
    10006 => "kCGLBadDisplay"
    10007 => "kCGLBadState"
    10008 => "kCGLBadValue"
    10009 => "kCGLBadMatch"
    10010 => "kCGLBadEnumeration"
    10011 => "kCGLBadOffScreen"
    10012 => "kCGLBadFullScreen"
    10013 => "kCGLBadWindow"
    10014 => "kCGLBadAddress"
    10015 => "kCGLBadCodeModule"
    10016 => "kCGLBadAlloc"
    10017 => "kCGLBadConnection"
    _ => ""
  }
}

///|
extern "C" fn objc2_take_cferror() -> NullableObject = "objc2_take_cferror"

///|
/// The `CFErrorRef` left by the last generated C call with a `CFErrorRef *`
/// out-parameter on this thread, as an `NSError` (toll-free bridged); drains
/// the slot.
pub fn take_cferror() -> NSError? {
  adopt_nserror(objc2_take_cferror())
}

///|
/// Raises `CocoaError::Failed` when the last `CFErrorRef *` call on this
/// thread reported an error (used by generated bindings).
pub fn check_cferror() -> Unit raise CocoaError {
  match take_cferror() {
    Some(err) => raise Failed(err)
    None => ()
  }
}
