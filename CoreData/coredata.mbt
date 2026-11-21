///|
/// Idiomatic MoonBit covers for CoreData model construction, in-memory /
/// URL-backed persistent stores, and KVC attribute access on NSManagedObject.

///|
///|
/// Create an `NSAttributeDescription` configured with `name`, `attribute_type`,
/// and `optional` flag.
pub fn NSAttributeDescription::new_attribute(
  name : String,
  attribute_type : UInt64,
  optional~ : Bool = true,
) -> NSAttributeDescription? {
  match NSAttributeDescription::new() {
    None => None
    Some(attr) => {
      let prop = attr.as_nspropertydescription()
      prop.set_name(@Foundation.NSString::of(name))
      prop.set_optional(optional)
      attr.set_attribute_type(attribute_type)
      Some(attr)
    }
  }
}

///|
/// Allocate and initialize an `NSPersistentStoreCoordinator` with `model`.
pub fn NSPersistentStoreCoordinator::new_with_model(
  model : NSManagedObjectModel,
) -> NSPersistentStoreCoordinator? {
  match NSPersistentStoreCoordinator::alloc() {
    None => None
    Some(raw) => raw.init_with_managed_object_model(model)
  }
}

///|
/// Add a persistent store with optional `configuration`, `url`, and `options`
/// (passing ObjC `nil` when omitted, as required by `NSInMemoryStoreType`).
pub fn NSPersistentStoreCoordinator::add_persistent_store(
  self : NSPersistentStoreCoordinator,
  store_type : @Foundation.NSString,
  configuration~ : @Foundation.NSString? = None,
  url~ : @Foundation.NSURL? = None,
  options~ : @Foundation.NSDictionary? = None,
) -> NSPersistentStore? raise @Objc2Runtime.CocoaError {
  self.add_persistent_store_with_type_configuration_url_options_error(
    store_type,
    configuration,
    url,
    options,
  )
}

///|
/// Attach an `NSInMemoryStoreType` persistent store with zero disk I/O.
pub fn NSPersistentStoreCoordinator::add_in_memory_store(
  self : NSPersistentStoreCoordinator,
) -> NSPersistentStore? raise @Objc2Runtime.CocoaError {
  let store_type = match ns_in_memory_store_type() {
    Some(t) => t
    None => @Foundation.NSString::of("InMemory")
  }
  self.add_persistent_store(store_type)
}

///|
/// Insert a new `NSManagedObject` for `entity_name` into `context` using the
/// coordinator's compiled entity description.
pub fn NSManagedObject::insert_into(
  entity_name : String,
  context : NSManagedObjectContext,
) -> NSManagedObject? {
  NSEntityDescription::insert_new_object_for_entity_for_name_in_managed_object_context(
    @Foundation.NSString::of(entity_name),
    context,
  )
}

///|
/// Set a string attribute on `self` via Key-Value Coding (`setValue:forKey:`).
pub fn NSManagedObject::set_str(
  self : NSManagedObject,
  key : String,
  val : String,
) -> Unit {
  self.set_value_for_key(
    Some(@Foundation.NSString::of(val).as_nsobject()),
    @Foundation.NSString::of(key),
  )
}

///|
/// Read a string attribute from `self` via Key-Value Coding (`valueForKey:`).
pub fn NSManagedObject::get_str(
  self : NSManagedObject,
  key : String,
) -> String? {
  match self.value_for_key(@Foundation.NSString::of(key)) {
    None => None
    Some(obj) =>
      match (@Objc2Runtime.cast(obj) : @Foundation.NSString?) {
        Some(s) => Some(s.to_str())
        None => None
      }
  }
}

///|
/// Set a 64-bit integer attribute on `self` via Key-Value Coding.
pub fn NSManagedObject::set_i64(
  self : NSManagedObject,
  key : String,
  val : Int64,
) -> Unit {
  match @Foundation.NSNumber::new_i64(val) {
    Some(num) =>
      self.set_value_for_key(Some(num.as_nsobject()), @Foundation.NSString::of(key))
    None => abort("NSNumber::new_i64 returned nil")
  }
}

///|
/// Read a 64-bit integer attribute from `self` via Key-Value Coding.
pub fn NSManagedObject::get_i64(self : NSManagedObject, key : String) -> Int64? {
  match self.value_for_key(@Foundation.NSString::of(key)) {
    None => None
    Some(obj) =>
      match (@Objc2Runtime.cast(obj) : @Foundation.NSNumber?) {
        Some(num) => Some(num.as_i64())
        None => None
      }
  }
}

///|
/// Create an `NSFetchRequest` targeting `entity_name`.
pub fn NSFetchRequest::for_entity(entity_name : String) -> NSFetchRequest? {
  NSFetchRequest::fetch_request_with_entity_name(
    @Foundation.NSString::of(entity_name),
  )
}