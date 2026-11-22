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
  let _ = @CoreData.NSFetchRequest::new()
}

///|
test "NSEntityDescription name" {
  let entity = @CoreData.NSEntityDescription::new()
  let name = need(@Foundation.NSString::from_utf8(b"Person"), "Person")
  entity.set_name(Some(name))
  let got = need(entity.name(), "name")
  assert_eq(got, "Person")
}

///|
test "in-memory CoreData stack: model, store, insert, save, and fetch round-trip" {
  // 1. Construct NSEntityDescription ("Person") with "name" (String) and "age" (Integer64)
  let person_entity = @CoreData.NSEntityDescription::new()
  person_entity.set_name(Some(@Foundation.NSString::of("Person")))
  person_entity.set_managed_object_class_name(
    @Foundation.NSString::of("NSManagedObject"),
  )

  let name_attr = @CoreData.NSAttributeDescription::new_attribute(
      "name",
      @CoreData.NSStringAttributeType,
      optional=false,
    )
  let age_attr = @CoreData.NSAttributeDescription::new_attribute(
      "age",
      @CoreData.NSInteger64AttributeType,
      optional=false,
    )
  assert_eq(name_attr.attribute_type(), @CoreData.NSStringAttributeType)
  assert_eq(age_attr.attribute_type(), @CoreData.NSInteger64AttributeType)

  person_entity.set_properties(@Foundation.NSArrayOf::from_array([name_attr.as_nspropertydescription(), age_attr.as_nspropertydescription()]))

  let model = @CoreData.NSManagedObjectModel::new()
  model.set_entities(@Foundation.NSArrayOf::from_array([person_entity]))
  let entities = model.entities()
  assert_eq(entities.count(), 1UL)

  // 2. Create NSPersistentStoreCoordinator and attach NSInMemoryStoreType
  let store_type = need(
    @CoreData.ns_in_memory_store_type(),
    "NSInMemoryStoreType",
  )
  assert_eq(store_type, "InMemory")

  let psc = @CoreData.NSPersistentStoreCoordinator::new_with_model(model)
  let store = psc.add_persistent_store(@Foundation.NSString::of(store_type))
  let stores = psc.persistent_stores()
  assert_eq(stores.count(), 1UL)
  let _ = store

  // 3. Create NSManagedObjectContext, insert two Person records, and save
  let ctx = @CoreData.NSManagedObjectContext::new_with_concurrency_type(
      @CoreData.NSMainQueueConcurrencyType,
    )
  ctx.set_persistent_store_coordinator(Some(psc))
  assert_eq(ctx.concurrency_type(), @CoreData.NSMainQueueConcurrencyType)

  let alice = @CoreData.NSEntityDescription::insert_new_object_for_entity_for_name(
      @Foundation.NSString::of("Person"),
      in_managed_object_context=ctx,
    )
  alice.set_value(
    Some(@Foundation.NSString::of("Alice").as_nsobject()),
    for_key=@Foundation.NSString::of("name"),
  )
  let age_30 = @Foundation.NSNumber::new_i64(30L)
  alice.set_value(Some(age_30.as_nsobject()), for_key="age")

  let bob = @CoreData.NSManagedObject::insert_into("Person", ctx)
  bob.set_str("name", "Bob")
  bob.set_i64("age", 42L)

  assert_true(ctx.has_changes())
  ctx.save()
  assert_false(ctx.has_changes())

  // 4. Reset context and also query from a fresh context sharing the coordinator
  ctx.reset()
  let reader_ctx = @CoreData.NSManagedObjectContext::new_with_concurrency_type(
      @CoreData.NSMainQueueConcurrencyType,
    )
  reader_ctx.set_persistent_store_coordinator(Some(psc))

  let req = @CoreData.NSFetchRequest::fetch_request_with_entity_name(
      @Foundation.NSString::of("Person"),
    )
  let results = reader_ctx.execute_fetch_request(req)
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