///|
/// Black-box CoreData. Spec: `tests/generics.rs` construct plus entity name,
/// and full offline in-memory CoreData stack round-trip.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "NSFetchRequest new" {
  let _ = need(@CoreData.NSFetchRequest::new(), "NSFetchRequest")
}

///|
test "NSEntityDescription name" {
  let entity = need(@CoreData.NSEntityDescription::new(), "NSEntityDescription")
  let name = need(@Foundation.NSString::from_str(b"Person"), "Person")
  entity.set_name(Some(name))
  let got = need(entity.name(), "name")
  assert_true(got.is_equal(name))
}

///|
test "in-memory CoreData stack: model, store, insert, save, and fetch round-trip" {
  // 1. Construct NSEntityDescription ("Person") with "name" (String) and "age" (Integer64)
  let person_entity = need(
    @CoreData.NSEntityDescription::new(),
    "Person NSEntityDescription",
  )
  person_entity.set_name(Some(@Foundation.NSString::of("Person")))
  person_entity.set_managed_object_class_name(
    @Foundation.NSString::of("NSManagedObject"),
  )

  let name_attr = need(
    @CoreData.NSAttributeDescription::new_attribute(
      "name",
      @CoreData.NSStringAttributeType,
      optional=false,
    ),
    "name attribute",
  )
  let age_attr = need(
    @CoreData.NSAttributeDescription::new_attribute(
      "age",
      @CoreData.NSInteger64AttributeType,
      optional=false,
    ),
    "age attribute",
  )
  assert_eq(name_attr.attribute_type(), @CoreData.NSStringAttributeType)
  assert_eq(age_attr.attribute_type(), @CoreData.NSInteger64AttributeType)

  person_entity.set_properties(@Foundation.NSArrayOf::from_array([name_attr.as_nspropertydescription(), age_attr.as_nspropertydescription()]))

  let model = need(
    @CoreData.NSManagedObjectModel::new(),
    "NSManagedObjectModel",
  )
  model.set_entities(@Foundation.NSArrayOf::from_array([person_entity]))
  let entities = need(model.entities(), "model.entities")
  assert_eq(entities.count(), 1UL)

  // 2. Create NSPersistentStoreCoordinator and attach NSInMemoryStoreType
  let store_type = need(
    @CoreData.ns_in_memory_store_type(),
    "NSInMemoryStoreType",
  )
  assert_eq(store_type.to_str(), "InMemory")

  let psc = need(
    @CoreData.NSPersistentStoreCoordinator::new_with_model(model),
    "NSPersistentStoreCoordinator",
  )
  let store = need(psc.add_persistent_store(store_type), "NSPersistentStore")
  let stores = need(psc.persistent_stores(), "persistent_stores")
  assert_eq(stores.count(), 1UL)
  let _ = store

  // 3. Create NSManagedObjectContext, insert two Person records, and save
  let ctx = need(
    @CoreData.NSManagedObjectContext::new_with_concurrency_type(
      @CoreData.NSMainQueueConcurrencyType,
    ),
    "NSManagedObjectContext",
  )
  ctx.set_persistent_store_coordinator(Some(psc))
  assert_eq(ctx.concurrency_type(), @CoreData.NSMainQueueConcurrencyType)

  let alice = need(
    @CoreData.NSEntityDescription::insert_new_object_for_entity_for_name_in_managed_object_context(
      @Foundation.NSString::of("Person"),
      ctx,
    ),
    "insert Alice",
  )
  alice.set_value_for_key(
    Some(@Foundation.NSString::of("Alice").as_nsobject()),
    @Foundation.NSString::of("name"),
  )
  let age_30 = need(@Foundation.NSNumber::new_i64(30L), "30")
  alice.set_value_for_key(Some(age_30.as_nsobject()), @Foundation.NSString::of("age"))

  let bob = need(
    @CoreData.NSManagedObject::insert_into("Person", ctx),
    "insert Bob",
  )
  bob.set_str("name", "Bob")
  bob.set_i64("age", 42L)

  assert_true(ctx.has_changes())
  ctx.save()
  assert_false(ctx.has_changes())

  // 4. Reset context and also query from a fresh context sharing the coordinator
  ctx.reset()
  let reader_ctx = need(
    @CoreData.NSManagedObjectContext::new_with_concurrency_type(
      @CoreData.NSMainQueueConcurrencyType,
    ),
    "reader NSManagedObjectContext",
  )
  reader_ctx.set_persistent_store_coordinator(Some(psc))

  let req = need(
    @CoreData.NSFetchRequest::fetch_request_with_entity_name(
      @Foundation.NSString::of("Person"),
    ),
    "NSFetchRequest",
  )
  let results = need(
    reader_ctx.execute_fetch_request_error(req),
    "fetch results array",
  )
  assert_eq(results.count(), 2UL)

  let fetched : Array[@CoreData.NSManagedObject] = results.to_array()
  assert_eq(fetched.length(), 2)

  let mut saw_alice = false
  let mut saw_bob = false
  for record in fetched {
    let name = need(record.get_str("name"), "record.name")
    let age = need(record.get_i64("age"), "record.age")
    if name == "Alice" {
      assert_eq(age, 30L)
      saw_alice = true
    } else if name == "Bob" {
      assert_eq(age, 42L)
      saw_bob = true
    } else {
      abort("unexpected Person record: \{name}")
    }
  }
  assert_true(saw_alice)
  assert_true(saw_bob)
}