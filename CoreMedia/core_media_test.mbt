///|
/// Black-box CoreMedia. Spec: `src/base.rs` is version aliases only.
/// Empty `CMBlockBuffer` create plus CMTime `{?=qiIq}` and sample
/// buffer type id (PORT leaking type).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
test "CMBlockBuffer empty create" {
  let buf = need(
    @CoreMedia.adopt_cmblockbuffer_retained(
      @CoreMedia.cm_block_buffer_create_empty(@CoreFoundation.cf_null(), 0, 0),
    ),
    "CMBlockBufferCreateEmpty",
  )
  assert_true(@CoreMedia.cm_block_buffer_is_empty(buf.raw()))
  assert_eq(@CoreMedia.cm_block_buffer_get_data_length(buf.raw()), 0UL)
  assert_eq(
    @CoreFoundation.cf_get_type_id(@CoreMedia.cmblockbuffer_as_cftype(buf.raw())),
    @CoreMedia.cm_block_buffer_get_type_id(),
  )
}

///|
test "CMTime make get seconds compare" {
  let one = @CoreMedia.CMTime::new(1L, (1 : Int32))
  assert_eq(one.value, 1L)
  assert_eq(one.timescale, (1 : Int32))
  assert_eq(one.flags, @CoreMedia.CMTimeFlags::valid())
  assert_eq(one.epoch, 0L)
  assert_true(one.seconds() == 1.0)
  let half = @CoreMedia.CMTime::new(1L, (2 : Int32))
  assert_true(half.seconds() == 0.5)
  // The pure-MoonBit helpers agree with CoreMedia's C functions.
  assert_eq(@CoreMedia.cm_time_make(1L, (2 : Int32)), half)
  assert_true(@CoreMedia.cm_time_get_seconds(half) == 0.5)
  assert_eq(@CoreMedia.cm_time_compare(one, one), (0 : Int32))
  assert_true(@CoreMedia.cm_time_compare(one, half) > (0 : Int32))
}

///|
test "CMSampleBuffer type id" {
  assert_true(@CoreMedia.cm_sample_buffer_get_type_id() > 0UL)
}
///|
/// `CMTag` fields spelled with an enum group are typed in the tuple.
test "CMTag tuple fields use the enum newtypes" {
  let tag = @CoreMedia.cm_tag_make_with_s_int64_value(
    @CoreMedia.CMTagCategory::track_id(),
    7L,
  )
  assert_eq(tag.0, @CoreMedia.CMTagCategory::track_id())
  assert_eq(tag.1, @CoreMedia.CMTagDataType::s_int64())
  assert_true(@CoreMedia.cm_tag_has_s_int64_value(tag))
  assert_eq(@CoreMedia.cm_tag_get_s_int64_value(tag), 7L)
}
