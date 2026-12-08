///|
/// Outer inventory: every Apple crate is a generate+test slot.
/// Directory / `@` alias is the Apple framework name (`AppKit` / `@AppKit`).

///|
test "every copied crate has translation-config.toml" {
  let cfgs = list_translation_configs()
  inspect(
    cfgs.length(),
    content=(
      #|198
    ),
  )
}

///|
test "translate_units includes all 198 SDK packages" {
  let units = translate_units()
  let mut nsdk = 0
  for u in units {
    if u.sdk {
      nsdk = nsdk + 1
    }
  }
  inspect(
    nsdk,
    content=(
      #|198
    ),
  )
}

///|
test "every Apple package has moon.pkg and *_test.mbt" {
  let mut n = 0
  for path in list_translation_configs() {
    let pkg = package_dir(path)
    inspect(pkg_has_moon_pkg(pkg), content="true")
    inspect(pkg_has_test_mbt(pkg), content="true")
    n = n + 1
  }
  inspect(
    n,
    content=(
      #|198
    ),
  )
}
