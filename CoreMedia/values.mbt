///|
/// C value structs declared by CoreMedia headers (`CMTime.h`, `CMTimeRange.h`).
/// Field order is the C layout order.

///|
/// `CMTime`: `value / timescale` seconds.
#derive(Eq, Debug, Default)
pub(all) struct CMTime {
  value : Int64
  timescale : Int32
  flags : @Objc2Runtime.Bitflags[CMTimeFlags]
  epoch : Int64
}

///|
/// `CMTimeMake(value, timescale)`: a valid time (`kCMTimeFlags_Valid`).
pub fn CMTime::new(value : Int64, timescale : Int32) -> CMTime {
  { value, timescale, flags: CMTimeFlags::valid(), epoch: 0, }
}

///|
/// `CMTimeGetSeconds` (`NaN` for an invalid or indefinite time).
pub fn CMTime::seconds(self : CMTime) -> Double {
  if !self.flags.contains(CMTimeFlags::valid()) || self.timescale == 0 {
    return 0.0 / 0.0
  }
  self.value.to_double() / self.timescale.to_double()
}

///|
pub extend CMTime with Eq::{equal, not_equal}

///|
pub extend CMTime with Default::{default}

///|
pub extend CMTime with @debug.Debug::{to_repr}

///|
pub impl Show for CMTime with fn output(self, logger) {
  logger.write_string("CMTime { ")
  logger.write_string("value: ")
  logger.write_string(self.value.to_string())
  logger.write_string(", timescale: ")
  logger.write_string(self.timescale.to_string())
  logger.write_string(", flags: ")
  logger.write_string(self.flags.bits().to_string())
  logger.write_string(", epoch: ")
  logger.write_string(self.epoch.to_string())
  logger.write_string(" }")
}

///|
pub extend CMTime with Show::{output, to_string}

///|
/// `CMTimeRange`.
#derive(Eq, Debug, Default)
pub(all) struct CMTimeRange {
  start : CMTime
  duration : CMTime
}

///|
pub fn CMTimeRange::new(start : CMTime, duration : CMTime) -> CMTimeRange {
  { start, duration, }
}

///|
pub extend CMTimeRange with Eq::{equal, not_equal}

///|
pub extend CMTimeRange with Default::{default}

///|
pub extend CMTimeRange with @debug.Debug::{to_repr}

///|
pub impl Show for CMTimeRange with fn output(self, logger) {
  logger.write_string("CMTimeRange { ")
  logger.write_string("start: ")
  logger.write_string(self.start.to_string())
  logger.write_string(", duration: ")
  logger.write_string(self.duration.to_string())
  logger.write_string(" }")
}

///|
pub extend CMTimeRange with Show::{output, to_string}

///|
/// `CMVideoDimensions` (`width`, `height`).
#derive(Eq, Debug, Default)
pub(all) struct CMVideoDimensions {
  width : Int32
  height : Int32
}

///|
pub fn CMVideoDimensions::new(
  width : Int32,
  height : Int32,
) -> CMVideoDimensions {
  { width, height, }
}

///|
pub fn CMVideoDimensions::to_tuple(self : CMVideoDimensions) -> (Int32, Int32) {
  (self.width, self.height)
}

///|
pub fn CMVideoDimensions::from_tuple(t : (Int32, Int32)) -> CMVideoDimensions {
  { width: t.0, height: t.1, }
}

///|
pub extend CMVideoDimensions with Eq::{equal, not_equal}

///|
pub extend CMVideoDimensions with Default::{default}

///|
pub extend CMVideoDimensions with @debug.Debug::{to_repr}

///|
pub impl Show for CMVideoDimensions with fn output(self, logger) {
  logger.write_string("CMVideoDimensions { ")
  logger.write_string("width: ")
  logger.write_string(self.width.to_string())
  logger.write_string(", height: ")
  logger.write_string(self.height.to_string())
  logger.write_string(" }")
}

///|
pub extend CMVideoDimensions with Show::{output, to_string}
