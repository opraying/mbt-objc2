///|
test "CMTime value struct" {
  assert_eq(@CoreMedia.CMTime::new(3, 2).seconds(), 1.5)
  assert_true(@CoreMedia.CMTime::default().seconds().is_nan())
  let range = @CoreMedia.CMTimeRange::new(
    @CoreMedia.CMTime::new(0, 600),
    @CoreMedia.CMTime::new(1200, 600),
  )
  assert_eq(range.duration.seconds(), 2.0)
}

///|
test "OC-10: CMVideoDimensions value struct" {
  let dims = @CoreMedia.CMVideoDimensions::new(1920, 1080)
  assert_eq(dims.to_tuple(), (1920, 1080))
  assert_eq(@CoreMedia.CMVideoDimensions::from_tuple((1920, 1080)), dims)
  assert_true(dims.to_string().contains("CMVideoDimensions"))
}
