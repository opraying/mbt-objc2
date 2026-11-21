test "package readme links to Apple documentation when the page exists" {
  assert_eq(
    package_readme("Foundation"),
    "# Foundation\n\nMoonBit bindings to the [Foundation](https://developer.apple.com/documentation/foundation) framework.\n\nPart of [objc2](../README.md).\n",
  )
  assert_eq(
    package_readme("Carbon"),
    "# Carbon\n\nMoonBit bindings to the Carbon framework.\n\nPart of [objc2](../README.md).\n",
  )
  assert_eq(
    package_readme("iTunesLibrary"),
    "# iTunesLibrary\n\nMoonBit bindings to the [iTunesLibrary](https://developer.apple.com/documentation/ituneslibrary) framework.\n\nPart of [objc2](../README.md).\n",
  )
}
