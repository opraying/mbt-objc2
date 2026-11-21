///|
/// Cross-package class → package map for parallel workers.
/// Format: `ClassName\\tPkg\\n` (UTF-8).

///|
pub fn load_known_file(path : String, known : Map[String, String]) -> Unit {
  match read_utf8_file(path) {
    Err(_) => ()
    Ok(text) => {
      for line in text.split("\n") {
        let line = line.trim()
        if line.is_empty() {
          continue
        }
        match line.split_once("\t") {
          None => ()
          Some((cls, pkg)) => {
            let c = cls.trim().to_owned()
            let p = pkg.trim().to_owned()
            if !c.is_empty() && !p.is_empty() {
              known_add(known, c, p)
            }
          }
        }
      }
    }
  }
}

///|
pub fn write_known_file(path : String, known : Map[String, String]) -> Unit {
  let keys : Array[String] = []
  for k, _ in known {
    keys.push(k)
  }
  // Insertion order is fine; sort for stability.
  let mut i = 0
  while i < keys.length() {
    let mut j = i + 1
    while j < keys.length() {
      if keys[j] < keys[i] {
        let t = keys[i]
        keys[i] = keys[j]
        keys[j] = t
      }
      j = j + 1
    }
    i = i + 1
  }
  let buf = StringBuilder()
  for k in keys {
    match known.get(k) {
      None => ()
      Some(pkg) => {
        buf.write_string(known_base(k))
        buf.write_char('\t')
        buf.write_string(pkg)
        buf.write_char('\n')
      }
    }
  }
  match write_utf8_file(path, buf.to_string()) {
    Err(e) => println("warn: write known file \{path}: \{e}")
    Ok(_) => ()
  }
}

///|
/// Scan every SDK unit's existing `.mbt` into `known`.
pub fn fill_known_from_generated(known : Map[String, String]) -> Unit {
  for u in translate_units() {
    if !u.sdk {
      continue
    }
    let pkg = pkg_of(u)
    match read_utf8_file(u.mbt_out) {
      Err(_) => ()
      Ok(text) => {
        for name in generated_owned_classes(text) {
          known_add(known, name, pkg)
        }
      }
    }
  }
}
///|
/// Record that `pkg` owns class `name`. A name owned by several packages
/// (`NSLayoutConstraint` in AppKit and UIKit) keeps its first owner under
/// `name` and every other owner under `name\tpkg`, so each unit can pick
/// the owner in its own dependency closure (serial and `-j` agree).
pub fn known_add(known : Map[String, String], name : String, pkg : String) -> Unit {
  match known.get(name) {
    None => known.set(name, pkg)
    Some(p) if p == pkg => ()
    Some(_) => known.set("\{name}\t\{pkg}", pkg)
  }
}

///|
/// Class name of a `known` key (`name` or `name\tpkg`).
pub fn known_base(key : String) -> String {
  match key.split_once("\t") {
    None => key
    Some((b, _)) => b.to_owned()
  }
}

///|
/// Owner of each class for a unit: a package in `closure` first, else one in
/// `earlier` (strictly earlier topo wave); classes with neither are dropped.
pub fn known_owners_for(
  known : Map[String, String],
  closure : Map[String, Bool],
  earlier : (String) -> Bool,
) -> Map[String, String] {
  let best : Map[String, String] = Map([])
  let rank : Map[String, Int] = Map([])
  for k, v in known {
    let r = if closure.contains(v) { 0 } else if earlier(v) { 1 } else { 2 }
    if r == 2 {
      continue
    }
    let base = known_base(k)
    let better = match rank.get(base) {
      None => true
      // Ties keep the primary owner (`name` key, not `name\tpkg`).
      Some(old) => r < old || (r == old && k == base)
    }
    if better {
      best.set(base, v)
      rank.set(base, r)
    }
  }
  best
}
