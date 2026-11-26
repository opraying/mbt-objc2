///|
/// - **Overlay**: builder-values
///
/// C value structs declared by UIKit headers (`UIGeometry.h`).
/// Field order is the C layout order.

///|
/// `UIEdgeInsets`.
#derive(Eq, Debug, Default)
pub(all) struct UIEdgeInsets {
  top : Double
  left : Double
  bottom : Double
  right : Double
}

///|
pub fn UIEdgeInsets::new(
  top : Double,
  left : Double,
  bottom : Double,
  right : Double,
) -> UIEdgeInsets {
  { top, left, bottom, right, }
}

///|
pub extend UIEdgeInsets with Eq::{equal, not_equal}

///|
pub extend UIEdgeInsets with Default::{default}

///|
pub extend UIEdgeInsets with @debug.Debug::{to_repr}

///|
pub impl Show for UIEdgeInsets with fn output(self, logger) {
  logger.write_string("UIEdgeInsets { ")
  logger.write_string("top: ")
  logger.write_string(self.top.to_string())
  logger.write_string(", left: ")
  logger.write_string(self.left.to_string())
  logger.write_string(", bottom: ")
  logger.write_string(self.bottom.to_string())
  logger.write_string(", right: ")
  logger.write_string(self.right.to_string())
  logger.write_string(" }")
}

///|
pub extend UIEdgeInsets with Show::{output, to_string}

///|
/// `UIOffset`.
#derive(Eq, Debug, Default)
pub(all) struct UIOffset {
  horizontal : Double
  vertical : Double
}

///|
pub extend UIOffset with Eq::{equal, not_equal}

///|
pub extend UIOffset with Default::{default}

///|
pub extend UIOffset with @debug.Debug::{to_repr}

///|
pub impl Show for UIOffset with fn output(self, logger) {
  logger.write_string("UIOffset { ")
  logger.write_string("horizontal: ")
  logger.write_string(self.horizontal.to_string())
  logger.write_string(", vertical: ")
  logger.write_string(self.vertical.to_string())
  logger.write_string(" }")
}

///|
pub extend UIOffset with Show::{output, to_string}

///|
pub fn UIOffset::new(horizontal : Double, vertical : Double) -> UIOffset {
  { horizontal, vertical, }
}

///|
/// `NSDirectionalEdgeInsets`.
#derive(Eq, Debug, Default)
pub(all) struct NSDirectionalEdgeInsets {
  top : Double
  leading : Double
  bottom : Double
  trailing : Double
}

///|
pub extend NSDirectionalEdgeInsets with Eq::{equal, not_equal}

///|
pub extend NSDirectionalEdgeInsets with Default::{default}

///|
pub extend NSDirectionalEdgeInsets with @debug.Debug::{to_repr}

///|
pub impl Show for NSDirectionalEdgeInsets with fn output(self, logger) {
  logger.write_string("NSDirectionalEdgeInsets { ")
  logger.write_string("top: ")
  logger.write_string(self.top.to_string())
  logger.write_string(", leading: ")
  logger.write_string(self.leading.to_string())
  logger.write_string(", bottom: ")
  logger.write_string(self.bottom.to_string())
  logger.write_string(", trailing: ")
  logger.write_string(self.trailing.to_string())
  logger.write_string(" }")
}

///|
pub extend NSDirectionalEdgeInsets with Show::{output, to_string}

///|
pub fn NSDirectionalEdgeInsets::new(
  top : Double,
  leading : Double,
  bottom : Double,
  trailing : Double,
) -> NSDirectionalEdgeInsets {
  { top, leading, bottom, trailing, }
}
