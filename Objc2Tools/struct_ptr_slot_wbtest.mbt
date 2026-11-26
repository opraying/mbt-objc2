///|
test "struct pointer out plus one pointer out with a status: (slot, struct)" {
  let out = sp_out()
  inspect(out.c.contains("/* skip GetNodeInfoLike"), content="false")
  // Lanes are published before the status check; the slot is the result.
  inspect(
    out.c.contains(
      "int32_t os_status = GetNodeInfoLike(graph, node, (void *)&out_rect, &out_color);\n  objc2_set_lane_f64(0, out_rect.f0);",
    ),
    content="true",
  )
  let sig = out.mbt
    .split("\n")
    .filter(fn(l) { l.contains("pub fn get_node_info_like(") })
    .map(fn(l) { l.to_owned() })
    .collect()
  inspect(sig.length(), content="1")
  inspect(sig[0].contains("@CoreFoundation.CGRect)"), content="true")
  // Scalar outs before the slot: typed locals, `&` in the call.
  inspect(out.c.contains("} objc2_struct_scalar_u32;"), content="true")
  inspect(
    out.c.contains(
      "GetOwnerLike(access, (void *)&user_id, (void *)&group_id, &acl_list);",
    ),
    content="true",
  )
}
