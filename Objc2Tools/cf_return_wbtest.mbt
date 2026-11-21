///|
test "CF Create/Copy returns are CFRetained; nullable Get returns are CFType?" {
  let out = sp_out()
  let has = fn(s : String) { out.mbt.contains(s) }
  inspect(has("pub fn sp_copy_power_info() -> @Objc2Runtime.CFRetained[CFType]? {"), content="true")
  inspect(has("@Objc2Runtime.CFRetained::adopt(objc2_ffi_sp_copy_power_info())"), content="true")
  inspect(has("pub fn sp_get_description(blob : CFType) -> CFType? {"), content="true")
  inspect(has("fn sp_get_value(blob : CFType) -> CFType"), content="true")
  // Carbon `New…UPP` and a `New`-named CF result are not Create / Copy.
  inspect(has("fn new_sp_hook_upp(p : @Objc2Runtime.Ptr) -> @Objc2Runtime.CFRetained"), content="false")
  inspect(has("fn sp_string_new_thing() -> @Objc2Runtime.CFRetained"), content="false")
}
