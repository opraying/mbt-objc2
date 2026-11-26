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
  @OpenDirectory.ODNode::node_with_session_name(
    session,
    @Foundation.NSString::of("/Local/Default"),
  )
}

///|
fn first_value(
  rec : @OpenDirectory.ODRecord,
  attr : String?,
) -> String raise @Objc2Runtime.CocoaError {
  let vals = rec.values_for_attribute(need(attr, "attr"))
  @Foundation.NSString::from_object(need(vals.get(0L), "value[0]").as_object()).to_string()
}

///|
test "ODSession default node names" {
  let session = need(@OpenDirectory.ODSession::default_session(), "session")
  let names = session.node_names()
  assert_true(names.count() > 0UL)
  let all = names
    .to_objects()
    .map(fn(o) { @Foundation.NSString::from_object(o.as_object()).to_string() })
  assert_true(all.contains("/Local/Default"))
}

///|
test "ODNode by name and by local type" {
  let node = local_node()
  assert_eq(need(node.node_name(), "nodeName"), "/Local/Default")
  let session = need(@OpenDirectory.ODSession::default_session(), "session")
  let by_type = @OpenDirectory.ODNode::node_with_session_type(
    session, @OpenDirectory.kODNodeTypeLocalNodes,
  )
  assert_true(need(by_type.node_name(), "nodeName").length() > 0)
  let types = node.supported_record_types()
  assert_true(types.len() > 0L)
}

///|
test "ODRecord root user attributes" {
  let node = local_node()
  let rec = node.record_with_record_type(
    need(@OpenDirectory.k_od_record_type_users(), "users"),
    name=@Foundation.NSString::of("root"),
    attributes=@Foundation.NSString::of(
      need(@OpenDirectory.k_od_attribute_type_standard_only(), "std"),
    ).as_nsobject(),
  )
  assert_eq(need(rec.record_name(), "recordName"), "root")
  assert_eq(
    need(rec.record_type(), "recordType"),
    need(@OpenDirectory.k_od_record_type_users(), "users"),
  )
  assert_eq(
    first_value(rec, @OpenDirectory.k_od_attribute_type_unique_id()),
    "0",
  )
  assert_eq(
    first_value(rec, @OpenDirectory.k_od_attribute_type_primary_group_id()),
    "0",
  )
}

///|
test "ODRecord unknown user is nil, not a record" {
  let node = local_node()
  let found = try
    node.record_with_record_type(
      need(@OpenDirectory.k_od_record_type_users(), "users"),
      name=@Foundation.NSString::of("no-such-user-moonbit-objc2"),
      attributes=@Foundation.NSString::of(
        need(@OpenDirectory.k_od_attribute_type_standard_only(), "std"),
      ).as_nsobject(),
    )
  catch {
    _ => None
  } noraise {
    r => Some(r)
  }
  assert_true(found is None, msg="unexpected record")
}

///|
test "ODQuery exact match on wheel group" {
  let node = local_node()
  let q = @OpenDirectory.ODQuery::query_with_node(
    node,
    for_record_types=@Foundation.NSString::of(
      need(@OpenDirectory.k_od_record_type_groups(), "groups"),
    ).as_nsobject(),
    attribute=need(
      @OpenDirectory.k_od_attribute_type_record_name(),
      "RecordName",
    ),
    match_type=@OpenDirectory.kODMatchEqualTo,
    query_values=@Foundation.NSString::of("wheel").as_nsobject(),
    return_attributes=@Foundation.NSString::of(
      need(@OpenDirectory.k_od_attribute_type_primary_group_id(), "gid"),
    ).as_nsobject(),
    maximum_results=0L,
  )
  let results = q.results_allowing_partial(false)
  assert_eq(results.len(), 1L)
  let rec = @OpenDirectory.ODRecord::from_object(
    need(results.get(0L), "r0").as_object(),
  )
  assert_eq(need(rec.record_name(), "recordName"), "wheel")
  assert_eq(
    first_value(rec, @OpenDirectory.k_od_attribute_type_primary_group_id()),
    "0",
  )
}

///|
test "OpenDirectory constants" {
  assert_eq(@OpenDirectory.kODNodeTypeLocalNodes, 0x2200U)
  assert_eq(@OpenDirectory.kODMatchEqualTo, 0x2001U)
  assert_eq(@OpenDirectory.kODMatchInsensitiveContains, 0x2104U)
  assert_eq(@OpenDirectory.kODErrorRecordAttributeNotFound, 4201U)
  assert_eq(
    need(@OpenDirectory.k_od_record_type_users(), "users"),
    "dsRecTypeStandard:Users",
  )
  assert_eq(
    need(@OpenDirectory.k_od_attribute_type_unique_id(), "uid"),
    "dsAttrTypeStandard:UniqueID",
  )
}
