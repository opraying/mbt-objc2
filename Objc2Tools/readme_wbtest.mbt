///|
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

///|
test "readme_hand_section keeps the hand-written tail" {
  let old = package_readme("Network") +
    "\n" +
    README_HAND_MARKER +
    "\n## Typed handles\n"
  assert_eq(
    readme_hand_section(old),
    "\n" + README_HAND_MARKER + "\n## Typed handles\n",
  )
  assert_eq(readme_hand_section(package_readme("Network")), "")
}
