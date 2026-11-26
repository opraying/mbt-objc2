///|
test "generic NSArray returns are NSArrayOf" {
  let out = sp_out()
  let i = out.mbt.find("pub fn Host::names(").unwrap_or(-1)
  inspect(i >= 0, content="true")
  let body = out.mbt[i:]
    .to_owned()
    .split("\n")
    .take(9)
    .map(x => x.to_owned())
    .collect()
    .join("\n")
  inspect(
    body,
    content=(
      #|pub fn Host::names(self : Host) -> NSArrayOf[SPString]? {
      #|  let objc2_untyped : NSArray? = {
      #|    match @Objc2Runtime.msg_send_id_object(self.as_object(), @Objc2Runtime.sel_register(b"names"), @Objc2Runtime.Other) {
      #|      None => None
      #|      Some(o) => Some(NSArray::from_object(o))
      #|    }
      #|  }
      #|  objc2_untyped.map(fn(a) { NSArrayOf::from_nsarray(a) })
      #|}
    ),
  )
  inspect(
    out.mbt.contains("pub fn Host::untyped_names(self : Host) -> NSArray?"),
    content="true",
  )
}

///|
test "generic_collection_args" {
  let show = fn(s : String) {
    match generic_collection_args(s) {
      None => "-"
      Some((b, a)) => "\{b}:\{a.join(",")}"
    }
  }
  inspect(show("NSArray<NSString *> *"), content="NSArray:NSString")
  inspect(
    show("NSDictionary<NSString *, NSNumber *> * _Nullable"),
    content="NSDictionary:NSString,NSNumber",
  )
  inspect(show("NSArray<id<NSCopying>> *"), content="NSArray:id")
  inspect(show("NSArray *"), content="-")
  inspect(
    show("NSSet<__kindof NSView *> *"),
    content=(
      #|NSSet:NSView
    ),
  )
  inspect(
    show("NSArray<id<MTLDevice>> * _Nullable"),
    content=(
      #|NSArray:MTLDevice
    ),
  )
  inspect(
    show("NSArray<NSArray<NSString *> *> *"),
    content=(
      #|-
    ),
  )
  inspect(
    show("NSDictionary<NSString *, id> *"),
    content=(
      #|NSDictionary:NSString,id
    ),
  )
  inspect(
    show("NSMutableArray<NSString *> *"),
    content=(
      #|NSMutableArray:NSString
    ),
  )
  inspect(
    show("NSMutableDictionary<NSString *, NSNumber *> *"),
    content=(
      #|NSMutableDictionary:NSString,NSNumber
    ),
  )
}

///|
/// The function starting at `head` in the fixture's MoonBit output.
fn sp_fn(head : String) -> String {
  let mbt = sp_out().mbt
  let i = match mbt.find(head) {
    Some(i) => i
    None => return "<missing \{head}>"
  }
  let rest = mbt[i:].to_owned()
  let end = match rest.find("\n}\n") {
    Some(k) => k + 2
    None => rest.length()
  }
  rest[:end].to_owned()
}

///|
test "generic arguments take NSArrayOf / NSDictionaryOf / NSSetOf" {
  inspect(
    sp_fn("pub fn Host::set_names("),
    content=(
      #|pub fn Host::set_names(self : Host, names : NSArrayOf[SPString]) -> Unit {
      #|  let names : NSArray = names.as_nsarray()
      #|  @Objc2Runtime.msg_send_void_id(self.as_object(), @Objc2Runtime.sel_register(b"setNames:"), names.as_object())
      #|}
    ),
  )
  inspect(
    sp_fn("pub fn Host::use_keys("),
    content=(
      #|pub fn Host::use_keys(self : Host, keys : NSArrayOf[SPString]?) -> Unit {
      #|  let keys : NSArray? = keys.map(fn(a) { a.as_nsarray() })
      #|  @Objc2Runtime.msg_send_void_id(self.as_object(), @Objc2Runtime.sel_register(b"useKeys:"), @Objc2Runtime.object_or_none(match keys {
      #|    None => None
      #|    Some(v) => Some(v.as_object())
      #|  }))
      #|}
    ),
  )
  inspect(
    sp_fn("pub fn Host::use_table("),
    content=(
      #|pub fn Host::use_table(self : Host, table : NSDictionaryOf[SPString, SPString]) -> Unit {
      #|  let table : NSDictionary = table.as_nsdictionary()
      #|  @Objc2Runtime.msg_send_void_id(self.as_object(), @Objc2Runtime.sel_register(b"useTable:"), table.as_object())
      #|}
    ),
  )
  inspect(
    sp_fn("pub fn Host::use_tags("),
    content=(
      #|pub fn Host::use_tags(self : Host, tags : NSSetOf[SPString]?) -> Unit {
      #|  let tags : NSSet? = tags.map(fn(a) { a.as_nsset() })
      #|  @Objc2Runtime.msg_send_void_id(self.as_object(), @Objc2Runtime.sel_register(b"useTags:"), @Objc2Runtime.object_or_none(match tags {
      #|    None => None
      #|    Some(v) => Some(v.as_object())
      #|  }))
      #|}
    ),
  )
  inspect(
    sp_fn("pub fn Host::use_devices("),
    content=(
      #|pub fn Host::use_devices(self : Host, devices : NSArrayOf[SPDevice]) -> Unit {
      #|  let devices : NSArray = devices.as_nsarray()
      #|  @Objc2Runtime.msg_send_void_id(self.as_object(), @Objc2Runtime.sel_register(b"useDevices:"), devices.as_object())
      #|}
    ),
  )
}

///|
test "generic arguments stay untyped when an element cannot be named" {
  inspect(
    sp_fn("pub fn Host::use_loose(").split("\n").next().unwrap(),
    content=(
      #|pub fn Host::use_loose(self : Host, loose : NSDictionary) -> Unit {
    ),
  )
  inspect(
    sp_fn("pub fn Host::use_nested(").split("\n").next().unwrap(),
    content=(
      #|pub fn Host::use_nested(self : Host, nested : NSArray) -> Unit {
    ),
  )
}

///|
test "generic NSSet returns are NSSetOf" {
  inspect(
    sp_fn("pub fn Host::tags("),
    content=(
      #|pub fn Host::tags(self : Host) -> NSSetOf[SPString]? {
      #|  let objc2_untyped : NSSet? = {
      #|    match @Objc2Runtime.msg_send_id_object(self.as_object(), @Objc2Runtime.sel_register(b"tags"), @Objc2Runtime.Other) {
      #|      None => None
      #|      Some(o) => Some(NSSet::from_object(o))
      #|    }
      #|  }
      #|  objc2_untyped.map(fn(a) { NSSetOf::from_nsset(a) })
      #|}
    ),
  )
}

///|
test "generic arguments with Block forms and async companions" {
  inspect(
    sp_fn("pub fn Host::load_keys_completion_handler("),
    content=(
      #|pub fn Host::load_keys_completion_handler(self : Host, keys : NSArrayOf[SPString], completion_handler : (SPString?) -> Unit) -> Unit {
      #|  Host::load_keys_completion_handler_raw(self, keys, @Objc2Runtime.block_main_id(fn(objc2_b0) { completion_handler(objc2_b0.map(fn(o) { SPString::from_object(o) })) }).unwrap())
      #|}
    ),
  )
  inspect(
    sp_fn("pub fn Host::load_keys_completion_handler_raw("),
    content=(
      #|pub fn Host::load_keys_completion_handler_raw(self : Host, keys : NSArrayOf[SPString], completion_handler : @Objc2Runtime.Block) -> Unit {
      #|  let keys : NSArray = keys.as_nsarray()
      #|  @Objc2Runtime.msg_send_void_id_id(self.as_object(), @Objc2Runtime.sel_register(b"loadKeys:completionHandler:"), keys.as_object(), @Objc2Runtime.block_as_object(completion_handler))
      #|}
    ),
  )
  inspect(
    sp_fn("pub async fn Host::load_keys"),
    content=(
      #|pub async fn Host::load_keys_async(self : Host, keys : NSArrayOf[SPString]) -> SPString? raise @Objc2Runtime.CocoaError {
      #|  let objc2_box = @Objc2Runtime.AsyncBox::new()
      #|  Host::load_keys_completion_handler_raw(self, keys, objc2_box.block_id())
      #|  objc2_box.raise_if_thrown()
      #|  match objc2_box.wait_id() {
      #|    None => None
      #|    Some(o) => Some(SPString::from_object(o))
      #|  }
      #|}
    ),
  )
}

///|
test "generic C function arguments and returns" {
  inspect(
    sp_fn("pub fn sp_copy_names("),
    content=(
      #|pub fn sp_copy_names(input : NSSetOf[SPString]) -> NSArrayOf[SPString]? {
      #|  let objc2_untyped : NSArray? = {
      #|    let input : NSSet = input.as_nsset()
      #|    NSArray::adopt(objc2_ffi_sp_copy_names(input.as_object()))
      #|  }
      #|  objc2_untyped.map(fn(a) { NSArrayOf::from_nsarray(a) })
      #|}
    ),
  )
}

///|
test "id-valued collection returns use the root class; arguments stay untyped" {
  let out = sp_out()
  // The fixture configures no root class, so `info` stays untyped here;
  // with Foundation's root it is `NSDictionaryOf[SPString, NSObject]?`.
  inspect(
    out.mbt.contains("pub fn Host::info(self : Host) -> NSDictionary? {"),
    content="true",
  )
  inspect(
    out.mbt.contains(
      "pub fn Host::use_loose(self : Host, loose : NSDictionary) -> Unit {",
    ),
    content="true",
  )
}
