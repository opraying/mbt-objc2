///|
/// - **Overlay**: builder-values
///
/// C value structs declared by AppKit headers
/// (`NSCollectionViewCompositionalLayout.h`).
/// Field order is the C layout order.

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
