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
