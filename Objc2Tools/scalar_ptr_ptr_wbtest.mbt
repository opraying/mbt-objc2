///|
test "float * const * returns are a raw Ptr" {
  let out = sp_out()
  inspect(out.mbt.contains("/* skip Host floatChannelData"), content="false")
  inspect(out.c.contains("/* skip Host floatChannelData"), content="false")
  inspect(
    out.mbt.contains("::float_channel_data(self : Host) -> @Objc2Runtime.Ptr"),
    content="true",
  )
}
