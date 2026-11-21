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
  let def_zone = need(
    @CloudKit.CKRecordZone::default_record_zone(),
    "defaultRecordZone",
  )
  let def_zid = need(def_zone.zone_id(), "default zoneID")
  assert_true(need(def_zid.zone_name(), "default zoneName").length() > 0UL)

  let zid_alloc = need(
    @CloudKit.CKRecordZoneID::alloc(),
    "CKRecordZoneID::alloc",
  )
  let zid = need(
    zid_alloc.init_with_zone_name_owner_name(
      @Foundation.NSString::of("NotesZone"),
      @Foundation.NSString::of("__defaultOwner__"),
    ),
    "init_with_zone_name_owner_name",
  )
  assert_eq(need(zid.zone_name(), "zone_name").to_str(), "NotesZone")
  assert_eq(
    need(zid.owner_name(), "owner_name").to_str(),
    "__defaultOwner__",
  )

  let zone_alloc = need(@CloudKit.CKRecordZone::alloc(), "CKRecordZone::alloc")
  let zone = need(zone_alloc.init_with_zone_id(zid), "init_with_zone_id")
  assert_eq(
    need(need(zone.zone_id(), "zone.zone_id").zone_name(), "zone.zone_name").to_str(),
    "NotesZone",
  )

  let rid_alloc = need(@CloudKit.CKRecordID::alloc(), "CKRecordID::alloc")
  let rid = need(
    rid_alloc.init_with_record_name_zone_id(
      @Foundation.NSString::of("note-001"),
      zid,
    ),
    "init_with_record_name_zone_id",
  )
  assert_eq(need(rid.record_name(), "record_name").to_str(), "note-001")
  assert_eq(
    need(need(rid.zone_id(), "rid.zone_id").zone_name(), "rid.zone_name").to_str(),
    "NotesZone",
  )

  let rec_alloc = need(@CloudKit.CKRecord::alloc(), "CKRecord::alloc")
  let rec = need(
    rec_alloc.init_with_record_type_record_id(
      @Foundation.NSString::of("Note"),
      rid,
    ),
    "init_with_record_type_record_id",
  )
  let rtype : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(rec.record_type(), "record_type")),
    "cast record_type",
  )
  assert_eq(rtype.to_str(), "Note")

  let title_key = @Foundation.NSString::of("title").as_nsobject()
  let title_val = @Foundation.NSString::of("Hello CloudKit").as_nsobject()
  rec.set_object_for_key(Some(title_val), @Foundation.NSString::from_object(title_key.as_object()))

  let count_key = @Foundation.NSString::of("wordCount").as_nsobject()
  let count_val = need(@Foundation.NSNumber::new_i64(42L), "42").as_nsobject()
  rec.set_object_for_keyed_subscript(Some(count_val), @Foundation.NSString::from_object(count_key.as_object()))

  let got_title : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(rec.object_for_key(@Foundation.NSString::from_object(title_key.as_object())), "object_for_key")),
    "cast got_title",
  )
  assert_eq(got_title.to_str(), "Hello CloudKit")

  let got_count : @Foundation.NSNumber = need(
    @Objc2Runtime.cast(
      need(rec.object_for_keyed_subscript(@Foundation.NSString::from_object(count_key.as_object())), "object_for_keyed_subscript"),
    ),
    "cast got_count",
  )
  assert_eq(got_count.as_i64(), 42L)
  assert_eq(need(rec.all_keys(), "all_keys").count(), 2UL)
  assert_eq(need(rec.changed_keys(), "changed_keys").count(), 2UL)

  // Parent reference (CKReferenceActionNone == 0, CKReferenceActionDeleteSelf == 1)
  let folder_rid_alloc = need(
    @CloudKit.CKRecordID::alloc(),
    "CKRecordID::alloc folder",
  )
  let folder_rid = need(
    folder_rid_alloc.init_with_record_name_zone_id(
      @Foundation.NSString::of("folder-root"),
      zid,
    ),
    "init folder_rid",
  )
  rec.set_parent_reference_from_record_id(Some(folder_rid))
  let parent_ref = need(rec.parent(), "rec.parent")
  assert_eq(
    need(need(parent_ref.record_id(), "parent.record_id").record_name(), "name").to_str(),
    "folder-root",
  )

  let ref_alloc = need(@CloudKit.CKReference::alloc(), "CKReference::alloc")
  let del_ref = need(
    ref_alloc.init_with_record_id_action(folder_rid, 1UL),
    "init_with_record_id_action",
  )
  assert_eq(del_ref.reference_action(), 1UL)
}

///|
test "CKQuery, CKNotificationInfo, CKQuerySubscription, and CKOperationConfiguration" {
  let pred = need(
    @Foundation.NSPredicate::predicate_with_value(true),
    "predicate_with_value(true)",
  )
  let q_alloc = need(@CloudKit.CKQuery::alloc(), "CKQuery::alloc")
  let query = need(
    q_alloc.init_with_record_type_predicate(
      @Foundation.NSString::of("Note"),
      pred,
    ),
    "init_with_record_type_predicate",
  )
  let q_type : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(query.record_type(), "query.record_type")),
    "cast q_type",
  )
  assert_eq(q_type.to_str(), "Note")
  assert_true(query.predicate() is Some(_))

  let sort_alloc = need(
    @Foundation.NSSortDescriptor::alloc(),
    "NSSortDescriptor::alloc",
  )
  let sort = need(
    sort_alloc.init_with_key_ascending(
      Some(@Foundation.NSString::of("creationDate")),
      false,
    ),
    "init_with_key_ascending",
  )
  query.set_sort_descriptors(Some(@Foundation.NSArrayOf::from_array([sort])))
  assert_eq(need(query.sort_descriptors(), "sort_descriptors").count(), 1UL)

  // CKNotificationInfo + CKQuerySubscription
  let info = need(@CloudKit.CKNotificationInfo::new(), "CKNotificationInfo")
  info.set_title(Some(@Foundation.NSString::of("Cloud Sync")))
  info.set_subtitle(Some(@Foundation.NSString::of("Notes Updated")))
  info.set_alert_body(Some(@Foundation.NSString::of("A new note was added.")))
  info.set_sound_name(Some(@Foundation.NSString::of("default")))
  info.set_should_badge(true)
  info.set_should_send_content_available(true)
  info.set_category(Some(@Foundation.NSString::of("NOTE_SYNC")))

  assert_eq(need(info.title(), "info.title").to_str(), "Cloud Sync")
  assert_eq(need(info.subtitle(), "info.subtitle").to_str(), "Notes Updated")
  assert_eq(
    need(info.alert_body(), "info.alert_body").to_str(),
    "A new note was added.",
  )
  assert_true(info.should_badge())
  assert_true(info.should_send_content_available())
  assert_eq(need(info.category(), "info.category").to_str(), "NOTE_SYNC")

  let sub_alloc = need(
    @CloudKit.CKQuerySubscription::alloc(),
    "CKQuerySubscription::alloc",
  )
  // CKQuerySubscriptionOptionsFiresOnRecordCreation == 1
  let sub = need(
    sub_alloc.init_with_record_type_predicate_subscription_id_options(
      @Foundation.NSString::of("Note"),
      pred,
      @Foundation.NSString::of("sub-notes-create"),
      query_subscription_options=@CloudKit.CKQuerySubscriptionOptions::fires_on_record_creation(),
    ),
    "init_with_record_type_predicate_subscription_id_options",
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
  assert_eq(need(got_info.title(), "got_info.title").to_str(), "Cloud Sync")

  // CKOperationConfiguration
  let cfg = need(
    @CloudKit.CKOperationConfiguration::new(),
    "CKOperationConfiguration",
  )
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
  need(
    need(@CloudKit.CKRecordZoneID::alloc(), "CKRecordZoneID::alloc").init_with_zone_name_owner_name(
      @Foundation.NSString::of(name),
      need(@CloudKit.ck_current_user_default_name(), "CKCurrentUserDefaultName"),
    ),
    "zone id",
  )
}

///|
fn record_id(name : String, zid : @CloudKit.CKRecordZoneID) -> @CloudKit.CKRecordID {
  need(
    need(@CloudKit.CKRecordID::alloc(), "CKRecordID::alloc").init_with_record_name_zone_id(
      @Foundation.NSString::of(name),
      zid,
    ),
    "record id",
  )
}

///|
test "CKAsset, CKShare, and unexecuted CKModifyRecordsOperation / CKFetchRecordsOperation" {
  let url = need(@Foundation.NSURL::file_path("/tmp/objc2-cloudkit-asset.bin"), "url")
  let asset = need(
    need(@CloudKit.CKAsset::alloc(), "CKAsset::alloc").init_with_file_url(url),
    "initWithFileURL:",
  )
  assert_eq(
    need(need(asset.file_url(), "fileURL").path_str(), "path"),
    "/tmp/objc2-cloudkit-asset.bin",
  )

  let zid = zone_id("ShareZone")
  let root = need(
    need(@CloudKit.CKRecord::alloc(), "CKRecord::alloc").init_with_record_type_record_id(
      @Foundation.NSString::of("Album"),
      record_id("album-1", zid),
    ),
    "root record",
  )
  let share = need(
    need(@CloudKit.CKShare::alloc(), "CKShare::alloc").init_with_root_record(root),
    "initWithRootRecord:",
  )
  let share_type : @Foundation.NSString = need(
    @Objc2Runtime.cast(need(share.as_ckrecord().record_type(), "share recordType")),
    "cast share recordType",
  )
  assert_eq(
    share_type.to_str(),
    need(@CloudKit.ck_record_type_share(), "CKRecordTypeShare").to_str(),
  )
  // CKShareParticipantPermissionNone == 1, ReadOnly == 2
  share.set_public_permission(2L)
  assert_eq(share.public_permission(), 2L)
  assert_true(root.share() is Some(_))

  let a = record_id("a", zid)
  let b = record_id("b", zid)
  let modify = need(
    need(@CloudKit.CKModifyRecordsOperation::alloc(), "alloc").init_with_records_to_save_record_ids_to_delete(
      records=@Foundation.NSArrayOf::from_array([root]),
      record_ids=@Foundation.NSArrayOf::from_array([a, b]),
    ),
    "CKModifyRecordsOperation",
  )
  assert_eq(need(modify.records_to_save(), "recordsToSave").count(), 1UL)
  assert_eq(need(modify.record_ids_to_delete(), "recordIDsToDelete").count(), 2UL)
  assert_eq(modify.save_policy(), 0L) // CKRecordSaveIfServerRecordUnchanged
  modify.set_save_policy(2L) // CKRecordSaveAllKeys
  assert_eq(modify.save_policy(), 2L)
  modify.set_atomic(false)
  assert_false(modify.atomic_())
  modify.set_client_change_token_data(Some(need(@Foundation.NSData::from_bytes(b"tok"), "tok")))
  assert_eq(need(modify.client_change_token_data(), "token").to_bytes(), b"tok")

  let fetch = need(
    need(@CloudKit.CKFetchRecordsOperation::alloc(), "alloc").init_with_record_ids(
      @Foundation.NSArrayOf::from_array([a]),
    ),
    "CKFetchRecordsOperation",
  )
  assert_eq(need(fetch.record_ids(), "recordIDs").count(), 1UL)
  fetch.set_desired_keys(Some(@Foundation.NSArrayOf::from_array([@Foundation.NSString::of("title")])))
  assert_eq(need(fetch.desired_keys(), "desiredKeys").count(), 1UL)
}

///|
test "CKSyncEngine pending changes, zone subscription, and CloudKit constants" {
  let zid = zone_id("SyncZone")
  let change = need(
    need(@CloudKit.CKSyncEnginePendingRecordZoneChange::alloc(), "alloc").init_with_record_id_type(
      record_id("note-9", zid),
      1L, // CKSyncEnginePendingRecordZoneChangeTypeDeleteRecord
    ),
    "pending change",
  )
  assert_eq(change.type_(), 1L)
  assert_eq(
    need(need(change.record_id(), "recordID").record_name(), "name").to_str(),
    "note-9",
  )
  let zone = need(
    need(@CloudKit.CKRecordZone::alloc(), "alloc").init_with_zone_id(zid),
    "zone",
  )
  let save = need(
    need(@CloudKit.CKSyncEnginePendingZoneSave::alloc(), "alloc").init_with_zone(zone),
    "zone save",
  )
  let db_change = save.as_cksyncenginependingdatabasechange()
  assert_eq(db_change.type_(), 0L) // CKSyncEnginePendingDatabaseChangeTypeSaveZone
  assert_eq(
    need(need(db_change.zone_id(), "zoneID").zone_name(), "zoneName").to_str(),
    "SyncZone",
  )

  let zsub = need(
    need(@CloudKit.CKRecordZoneSubscription::alloc(), "alloc").init_with_zone_id_subscription_id(
      zid,
      @Foundation.NSString::of("zone-sub"),
    ),
    "CKRecordZoneSubscription",
  )
  assert_eq(
    need(need(zsub.zone_id(), "zsub.zoneID").zone_name(), "name").to_str(),
    "SyncZone",
  )
  zsub.set_record_type(Some(@Foundation.NSString::of("Note")))
  assert_true(zsub.record_type() is Some(_))

  assert_eq(need(@CloudKit.ck_error_domain(), "CKErrorDomain").to_str(), "CKErrorDomain")
  assert_eq(
    need(@CloudKit.ck_record_zone_default_name(), "CKRecordZoneDefaultName").to_str(),
    "_defaultZone",
  )
  assert_eq(
    need(@CloudKit.ck_current_user_default_name(), "CKCurrentUserDefaultName").to_str(),
    "__defaultOwner__",
  )
  assert_eq(
    need(@CloudKit.ck_record_type_share(), "CKRecordTypeShare").to_str(),
    "cloudkit.share",
  )
  assert_eq(@CloudKit.CKErrorNetworkUnavailable, 3L)
  assert_eq(@CloudKit.CKErrorServerRecordChanged, 14L)
  assert_eq(@CloudKit.CKErrorZoneNotFound, 26L)
}