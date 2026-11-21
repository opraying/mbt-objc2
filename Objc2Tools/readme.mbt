///|
/// Human introduction for one Apple framework package. The generator
/// overwrites `<Pkg>/README.md`; do not hand-edit it.
pub fn package_readme(name : String) -> String {
  let body = match apple_doc_url(name) {
    Some(url) => "MoonBit bindings to the [\{name}](\{url}) framework."
    None => "MoonBit bindings to the \{name} framework."
  }
  "# \{name}\n\n\{body}\n\nPart of [objc2](../README.md).\n"
}

///|
/// `None` when developer.apple.com has no page for this framework.
fn apple_doc_url(name : String) -> String? {
  if name == "BusinessChat" ||
    name == "Carbon" ||
    name == "LinkSecurity" ||
    name == "OSAKit" ||
    name == "OpenGL" {
    return None
  }
  Some("https://developer.apple.com/documentation/\{ascii_lower(name)}")
}

///|
fn ascii_lower(s : String) -> String {
  let chars = s.to_array()
  let mut i = 0
  while i < chars.length() {
    let c = chars[i]
    if c >= 'A' && c <= 'Z' {
      chars[i] = (c.to_int() + 32).unsafe_to_char()
    }
    i = i + 1
  }
  String::from_array(chars)
}

///|
fn write_package_readme(pkg : String) -> Unit {
  match write_utf8_file("\{pkg}/README.md", package_readme(pkg)) {
    Err(e) => die(e)
    Ok(_) => ()
  }
}

///|
/// Refresh every framework package's README from its `translation-config.toml`.
pub fn write_package_readmes() -> Int {
  let mut n = 0
  for path in list_translation_configs() {
    write_package_readme(package_dir(path))
    n = n + 1
  }
  n
}
