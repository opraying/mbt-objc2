///|
/// - **Overlay**: builder-values

///|
/// Return the current user locale identifier (`NSLocale.currentLocale.localeIdentifier`).
pub fn current_locale_identifier() -> String {
  NSLocale::current_locale().locale_identifier()
}
