///|
/// Black-box OpenDirectory. No objc2 `src/tests`; read-only lookups on
/// the local node: default session node names, `/Local/Default` node by
/// name and by type, `root` user record attributes (UniqueID 0, primary
/// group 0), `ODQuery` exact match, unknown-record error path, constants
/// vs `CFOpenDirectoryConstants.h`. No authentication, no writes.
/// No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn local_node() -> @OpenDirectory.ODNode raise @Objc2Runtime.CocoaError {
  let session = need(@OpenDirectory.ODSession::default_session(), "session")
  need(
    @OpenDirectory.ODNode::node_with_session_name_error(
      session,
      @Foundation.NSString::of("/Local/Default"),
    ),
    "nodeWithSession:name:",
  )
}

///|
fn first_value(
  rec : @OpenDirectory.ODRecord,
  attr : @Foundation.NSString?,
) -> String raise @Objc2Runtime.CocoaError {
  let vals = need(
    rec.values_for_attribute_error(need(attr, "attr")),
    "valuesForAttribute",
  )
  @Foundation.NSString::from_object(need(vals.get(0L), "value[0]").as_object()).to_str()
}

///|
test "ODSession default node names" {
  let session = need(@OpenDirectory.ODSession::default_session(), "session")
  let names = need(session.node_names_and_return_error(), "node names nil")
  assert_true(names.count() > 0UL)
  let all = names.to_objects().map(fn(o) {
    @Foundation.NSString::from_object(o.as_object()).to_str()
  })
  assert_true(all.contains("/Local/Default"))
}

///|
test "ODNode by name and by local type" {
  let node = local_node()
  assert_eq(need(node.node_name(), "nodeName").to_str(), "/Local/Default")
  let session = need(@OpenDirectory.ODSession::default_session(), "session")
  let by_type = need(
    @OpenDirectory.ODNode::node_with_session_type_error(
      session,
      @OpenDirectory.kODNodeTypeLocalNodes,
    ),
    "nodeWithSession:type:",
  )
  assert_true(need(by_type.node_name(), "nodeName").length() > 0UL)
  let types = need(node.supported_record_types_and_return_error(), "supportedRecordTypes")
  assert_true(types.len() > 0L)
}

///|
test "ODRecord root user attributes" {
  let node = local_node()
  let rec = need(
    node.record_with_record_type_name_attributes_error(
      need(@OpenDirectory.k_od_record_type_users(), "users"),
      @Foundation.NSString::of("root"),
      need(@OpenDirectory.k_od_attribute_type_standard_only(), "std").as_nsobject(),
    ),
    "recordWithRecordType root",
  )
  assert_eq(need(rec.record_name(), "recordName").to_str(), "root")
  assert_eq(
    need(rec.record_type(), "recordType").to_str(),
    need(@OpenDirectory.k_od_record_type_users(), "users").to_str(),
  )
  assert_eq(first_value(rec, @OpenDirectory.k_od_attribute_type_unique_id()), "0")
  assert_eq(first_value(rec, @OpenDirectory.k_od_attribute_type_primary_group_id()), "0")
}

///|
test "ODRecord unknown user is nil, not a record" {
  let node = local_node()
  let found = try
    node.record_with_record_type_name_attributes_error(
      need(@OpenDirectory.k_od_record_type_users(), "users"),
      @Foundation.NSString::of("no-such-user-moonbit-objc2"),
      need(@OpenDirectory.k_od_attribute_type_standard_only(), "std").as_nsobject(),
    )
  catch {
    _ => None
  }
  assert_true(found is None, msg="unexpected record")
}

///|
test "ODQuery exact match on wheel group" {
  let node = local_node()
  let q = need(
    @OpenDirectory.ODQuery::query_with_node_for_record_types_attribute_match_type_query_values_return_attributes_maximum_results_error(
      node,
      need(@OpenDirectory.k_od_record_type_groups(), "groups").as_nsobject(),
      need(@OpenDirectory.k_od_attribute_type_record_name(), "RecordName"),
      @OpenDirectory.kODMatchEqualTo,
      @Foundation.NSString::of("wheel").as_nsobject(),
      need(@OpenDirectory.k_od_attribute_type_primary_group_id(), "gid").as_nsobject(),
      0L,
    ),
    "ODQuery",
  )
  let results = need(q.results_allowing_partial_error(false), "results")
  assert_eq(results.len(), 1L)
  let rec = @OpenDirectory.ODRecord::from_object(need(results.get(0L), "r0").as_object())
  assert_eq(need(rec.record_name(), "recordName").to_str(), "wheel")
  assert_eq(first_value(rec, @OpenDirectory.k_od_attribute_type_primary_group_id()), "0")
}

///|
test "OpenDirectory constants" {
  assert_eq(@OpenDirectory.kODNodeTypeLocalNodes, 0x2200U)
  assert_eq(@OpenDirectory.kODMatchEqualTo, 0x2001U)
  assert_eq(@OpenDirectory.kODMatchInsensitiveContains, 0x2104U)
  assert_eq(@OpenDirectory.kODErrorRecordAttributeNotFound, 4201U)
  assert_eq(
    need(@OpenDirectory.k_od_record_type_users(), "users").to_str(),
    "dsRecTypeStandard:Users",
  )
  assert_eq(
    need(@OpenDirectory.k_od_attribute_type_unique_id(), "uid").to_str(),
    "dsAttrTypeStandard:UniqueID",
  )
}