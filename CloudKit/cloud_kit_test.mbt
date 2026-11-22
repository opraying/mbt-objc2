///|
/// Black-box CloudKit. Offline `CKRecordZoneID`, `CKRecordZone`, `CKRecordID`,
/// `CKRecord` key-value storage & parent `CKReference`, `CKQuery`,
/// `CKNotificationInfo`, `CKQuerySubscription`, `CKOperationConfiguration`,
/// `CKAsset`, `CKShare`, unexecuted record operations, `CKSyncEngine` pending
/// changes, and the CloudKit string constants. No objc2 `src/tests`; no
/// container / database calls (they need entitlements and network).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CKRecordZoneID, CKRecordZone, CKRecordID, CKRecord, and CKReference round-trip" {
  let def_zone = @CloudKit.CKRecordZone::default_record_zone()
  let def_zid = def_zone.zone_id()
  assert_true(def_zid.zone_name().length() > 0)

  let zid_alloc = @CloudKit.CKRecordZoneID::alloc()
  let zid = zid_alloc.init_with_zone_name(
      @Foundation.NSString::of("NotesZone"),
      owner_name=@Foundation.NSString::of("__defaultOwner__"),
    )
  assert_eq(zid.zone_name(), "NotesZone")
  assert_eq(
    zid.owner_name(),
    "__defaultOwner__",
  )

  let zone_alloc = @CloudKit.CKRecordZone::alloc()
  let zone = zone_alloc.init_with_zone_id(zid)
  assert_eq(
    zone.zone_id().zone_name(),
    "NotesZone",
  )

  let rid_alloc = @CloudKit.CKRecordID::alloc()
  let rid = rid_alloc.init_with_record_name_zone_id(
      @Foundation.NSString::of("note-001"),
      zid,
    )
  assert_eq(rid.record_name(), "note-001")
  assert_eq(
    rid.zone_id().zone_name(),
    "NotesZone",
  )

  let rec_alloc = @CloudKit.CKRecord::alloc()
  let rec = rec_alloc.init_with_record_type_record_id(
      @Foundation.NSString::of("Note"),
      rid,
    )
  assert_eq(rec.record_type(), "Note")

  let title_key = @Foundation.NSString::of("title").as_nsobject()
  let title_val = @Foundation.NSString::of("Hello CloudKit").as_nsobject()
  rec.set_object_for_key(Some(title_val), @Foundation.NSString::from_object(title_key.as_object()))

  let count_key = @Foundation.NSString::of("wordCount").as_nsobject()
  let count_val = @Foundation.NSNumber::new_i64(42L).as_nsobject()
  rec.set_object_for_keyed_subscript(Some(count_val), @Foundation.NSString::from_object(count_key.as_object()))

  let got_title : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(rec.object_for_key(@Foundation.NSString::from_object(title_key.as_object())), "object_for_key")),
    "cast got_title",
  )
  assert_eq(got_title.to_string(), "Hello CloudKit")

  let got_count : @Foundation.NSNumber = need(
    @Objc2Runtime.cast(
      need(rec.object_for_keyed_subscript(@Foundation.NSString::from_object(count_key.as_object())), "object_for_keyed_subscript"),
    ),
    "cast got_count",
  )
  assert_eq(got_count.as_i64(), 42L)
  assert_eq(rec.all_keys().count(), 2UL)
  assert_eq(rec.changed_keys().count(), 2UL)

  // Parent reference (CKReferenceActionNone == 0, CKReferenceActionDeleteSelf == 1)
  let folder_rid_alloc = @CloudKit.CKRecordID::alloc()
  let folder_rid = folder_rid_alloc.init_with_record_name_zone_id(
      @Foundation.NSString::of("folder-root"),
      zid,
    )
  rec.set_parent_reference_from_record_id(Some(folder_rid))
  let parent_ref = need(rec.parent(), "rec.parent")
  assert_eq(
    parent_ref.record_id().record_name(),
    "folder-root",
  )

  let ref_alloc = @CloudKit.CKReference::alloc()
  let del_ref = ref_alloc.init_with_record_id(folder_rid, action=1UL)
  assert_eq(del_ref.reference_action(), 1UL)
}

///|
test "CKQuery, CKNotificationInfo, CKQuerySubscription, and CKOperationConfiguration" {
  let pred = @Foundation.NSPredicate::predicate_with_value(true)
  let q_alloc = @CloudKit.CKQuery::alloc()
  let query = q_alloc.init_with_record_type(
      @Foundation.NSString::of("Note"),
      predicate=pred,
    )
  assert_eq(query.record_type(), "Note")
  ignore(query.predicate())

  let sort_alloc = @Foundation.NSSortDescriptor::alloc()
  let sort = sort_alloc.init_with_key(
      Some(@Foundation.NSString::of("creationDate")),
      ascending=false,
    )
  query.set_sort_descriptors(Some(@Foundation.NSArrayOf::from_array([sort])))
  assert_eq(need(query.sort_descriptors(), "sort_descriptors").count(), 1UL)

  // CKNotificationInfo + CKQuerySubscription
  let info = @CloudKit.CKNotificationInfo::new()
  info.set_title(Some(@Foundation.NSString::of("Cloud Sync")))
  info.set_subtitle(Some(@Foundation.NSString::of("Notes Updated")))
  info.set_alert_body(Some(@Foundation.NSString::of("A new note was added.")))
  info.set_sound_name(Some(@Foundation.NSString::of("default")))
  info.set_should_badge(true)
  info.set_should_send_content_available(true)
  info.set_category(Some(@Foundation.NSString::of("NOTE_SYNC")))

  assert_eq(need(info.title(), "info.title"), "Cloud Sync")
  assert_eq(need(info.subtitle(), "info.subtitle"), "Notes Updated")
  assert_eq(
    need(info.alert_body(), "info.alert_body"),
    "A new note was added.",
  )
  assert_true(info.should_badge())
  assert_true(info.should_send_content_available())
  assert_eq(need(info.category(), "info.category"), "NOTE_SYNC")

  let sub_alloc = @CloudKit.CKQuerySubscription::alloc()
  // CKQuerySubscriptionOptionsFiresOnRecordCreation == 1
  let sub = sub_alloc.init_with_record_type_predicate(
      @Foundation.NSString::of("Note"),
      pred,
      subscription_id=@Foundation.NSString::of("sub-notes-create"),
      options=@CloudKit.CKQuerySubscriptionOptions::fires_on_record_creation(),
    )
  assert_eq(
    sub.query_subscription_options(),
    @CloudKit.CKQuerySubscriptionOptions::fires_on_record_creation(),
  )
  sub.as_cksubscription().set_notification_info(Some(info))
  let got_info = need(
    sub.as_cksubscription().notification_info(),
    "sub.notification_info",
  )
  assert_eq(need(got_info.title(), "got_info.title"), "Cloud Sync")

  // CKOperationConfiguration
  let cfg = @CloudKit.CKOperationConfiguration::new()
  cfg.set_allows_cellular_access(false)
  cfg.set_long_lived(true)
  cfg.set_timeout_interval_for_request(30.0)
  cfg.set_timeout_interval_for_resource(120.0)
  assert_false(cfg.allows_cellular_access())
  assert_true(cfg.is_long_lived())
  assert_eq(cfg.timeout_interval_for_request(), 30.0)
  assert_eq(cfg.timeout_interval_for_resource(), 120.0)
}

///|
fn zone_id(name : String) -> @CloudKit.CKRecordZoneID {
  @CloudKit.CKRecordZoneID::alloc().init_with_zone_name(
      @Foundation.NSString::of(name),
      owner_name=need(@CloudKit.ck_current_user_default_name(), "CKCurrentUserDefaultName"),
    )
}

///|
fn record_id(name : String, zid : @CloudKit.CKRecordZoneID) -> @CloudKit.CKRecordID {
  @CloudKit.CKRecordID::alloc().init_with_record_name_zone_id(
      @Foundation.NSString::of(name),
      zid,
    )
}

///|
test "CKAsset, CKShare, and unexecuted CKModifyRecordsOperation / CKFetchRecordsOperation" {
  let url = @Foundation.NSURL::file_path("/tmp/objc2-cloudkit-asset.bin")
  let asset = @CloudKit.CKAsset::alloc().init_with_file_url(url)
  assert_eq(
    need(need(asset.file_url(), "fileURL").path_str(), "path"),
    "/tmp/objc2-cloudkit-asset.bin",
  )

  let zid = zone_id("ShareZone")
  let root = @CloudKit.CKRecord::alloc().init_with_record_type_record_id(
      @Foundation.NSString::of("Album"),
      record_id("album-1", zid),
    )
  let share = @CloudKit.CKShare::alloc().init_with_root_record(root)
  assert_eq(
    share.as_ckrecord().record_type(),
    need(@CloudKit.ck_record_type_share(), "CKRecordTypeShare"),
  )
  // CKShareParticipantPermissionNone == 1, ReadOnly == 2
  share.set_public_permission(2L)
  assert_eq(share.public_permission(), 2L)
  assert_true(root.share() is Some(_))

  let a = record_id("a", zid)
  let b = record_id("b", zid)
  let modify = @CloudKit.CKModifyRecordsOperation::alloc().init_with_records_to_save(
      records=@Foundation.NSArrayOf::from_array([root]),
      record_ids_to_delete=@Foundation.NSArrayOf::from_array([a, b]),
    )
  assert_eq(need(modify.records_to_save(), "recordsToSave").count(), 1UL)
  assert_eq(need(modify.record_ids_to_delete(), "recordIDsToDelete").count(), 2UL)
  assert_eq(modify.save_policy(), 0L) // CKRecordSaveIfServerRecordUnchanged
  modify.set_save_policy(2L) // CKRecordSaveAllKeys
  assert_eq(modify.save_policy(), 2L)
  modify.set_atomic(false)
  assert_false(modify.atomic_())
  modify.set_client_change_token_data(Some(@Foundation.NSData::from_bytes(b"tok")))
  assert_eq(need(modify.client_change_token_data(), "token").to_bytes(), b"tok")

  let fetch = @CloudKit.CKFetchRecordsOperation::alloc().init_with_record_ids(
      @Foundation.NSArrayOf::from_array([a]),
    )
  assert_eq(need(fetch.record_ids(), "recordIDs").count(), 1UL)
  fetch.set_desired_keys(Some(@Foundation.NSArrayOf::from_array([@Foundation.NSString::of("title")])))
  assert_eq(need(fetch.desired_keys(), "desiredKeys").count(), 1UL)
}

///|
test "CKSyncEngine pending changes, zone subscription, and CloudKit constants" {
  let zid = zone_id("SyncZone")
  let change = @CloudKit.CKSyncEnginePendingRecordZoneChange::alloc().init_with_record_id(
      record_id("note-9", zid),
      type_=1L, // CKSyncEnginePendingRecordZoneChangeTypeDeleteRecord
    )
  assert_eq(change.type_(), 1L)
  assert_eq(
    change.record_id().record_name(),
    "note-9",
  )
  let zone = @CloudKit.CKRecordZone::alloc().init_with_zone_id(zid)
  let save = @CloudKit.CKSyncEnginePendingZoneSave::alloc().init_with_zone(zone)
  let db_change = save.as_cksyncenginependingdatabasechange()
  assert_eq(db_change.type_(), 0L) // CKSyncEnginePendingDatabaseChangeTypeSaveZone
  assert_eq(
    db_change.zone_id().zone_name(),
    "SyncZone",
  )

  let zsub = @CloudKit.CKRecordZoneSubscription::alloc().init_with_zone_id_subscription_id(
      zid,
      @Foundation.NSString::of("zone-sub"),
    )
  assert_eq(
    zsub.zone_id().zone_name(),
    "SyncZone",
  )
  zsub.set_record_type(Some(@Foundation.NSString::of("Note")))
  assert_true(zsub.record_type() is Some(_))

  assert_eq(need(@CloudKit.ck_error_domain(), "CKErrorDomain"), "CKErrorDomain")
  assert_eq(
    need(@CloudKit.ck_record_zone_default_name(), "CKRecordZoneDefaultName"),
    "_defaultZone",
  )
  assert_eq(
    need(@CloudKit.ck_current_user_default_name(), "CKCurrentUserDefaultName"),
    "__defaultOwner__",
  )
  assert_eq(
    need(@CloudKit.ck_record_type_share(), "CKRecordTypeShare"),
    "cloudkit.share",
  )
  assert_eq(@CloudKit.CKErrorNetworkUnavailable, 3L)
  assert_eq(@CloudKit.CKErrorServerRecordChanged, 14L)
  assert_eq(@CloudKit.CKErrorZoneNotFound, 26L)
}