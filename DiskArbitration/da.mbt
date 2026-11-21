///|
#borrow(p)
pub extern "C" fn dasession_as_cftype(p : DASession) -> CFType = "objc2_assume_object"

///|
#borrow(p)
pub extern "C" fn dadissenter_as_cftype(p : DADissenter) -> CFType = "objc2_assume_object"
