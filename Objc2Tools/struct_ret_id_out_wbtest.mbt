///|
test "struct return with an id * out: tuple + Out[T], stashed after _pack" {
  let out = sp_out()
  inspect(out.c.contains("/* skip Host checkString:details:"), content="false")
  inspect(
    out.mbt.contains("/* skip Host checkString:details:"),
    content="false",
  )
  inspect(
    out.c.contains("objc2_stash_out_id(0, out_slot_0);\n  return"),
    content="true",
  )
  let sig = out.mbt
    .split("\n")
    .filter(fn(l) {
      l.contains("::check_string_details(") && l.has_prefix("pub fn")
    })
    .map(fn(l) { l.to_owned() })
    .collect()
  inspect(sig.length(), content="1")
  inspect(sig[0].contains("details : @Objc2Runtime.Out["), content="true")
  inspect(out.mbt.contains("take_out_id(0))\n  objc2_res"), content="true")
  // No per-field accessors (they would drop the out).
  inspect(out.mbt.contains("::check_string_details_location("), content="false")
}
