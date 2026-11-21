///|
#borrow(p)
pub extern "C" fn lsmmap_as_cftype(p : LSMMap) -> CFType = "objc2_assume_object"

///|
#borrow(p)
pub extern "C" fn lsmtext_as_cftype(p : LSMText) -> CFType = "objc2_assume_object"
