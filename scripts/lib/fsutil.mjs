// Small helpers that mirror the Python stdlib behaviour the shell scripts
// relied on (glob.glob ordering / hidden-file rules, str.splitlines,
// os.path.dirname / basename), so ported checks print the same output.
import fs from "node:fs";

/** Entries of `dir` in readdir order (like os.scandir; no sorting), hidden names skipped. */
export function listDir(dir) {
  const names = [];
  let d;
  try {
    d = fs.opendirSync(dir);
  } catch {
    return names;
  }
  try {
    for (let e = d.readSync(); e !== null; e = d.readSync()) {
      if (!e.name.startsWith(".")) names.push(e.name);
    }
  } finally {
    d.closeSync();
  }
  return names;
}

export function isDir(p) {
  try {
    return fs.statSync(p).isDirectory();
  } catch {
    return false;
  }
}

/** True when `p` exists, following symlinks (os.path.exists). */
export function exists(p) {
  try {
    fs.statSync(p);
    return true;
  } catch {
    return false;
  }
}

export function isFile(p) {
  try {
    return fs.statSync(p).isFile();
  } catch {
    return false;
  }
}

export function isLink(p) {
  try {
    return fs.lstatSync(p).isSymbolicLink();
  } catch {
    return false;
  }
}

/**
 * glob.glob("<dirGlob>/<name>") where `dirGlob` is a literal directory,
 * "*", or "<parent>/*", and `match` tests the (non-hidden) entry name.
 * Unsorted (readdir order), like glob.glob.
 */
export function glob2(dirGlob, match) {
  let dirs;
  if (dirGlob === "*") {
    dirs = listDir(".").filter(isDir);
  } else if (dirGlob.endsWith("/*")) {
    const parent = dirGlob.slice(0, -2);
    dirs = listDir(parent).map((n) => `${parent}/${n}`).filter(isDir);
  } else {
    dirs = isDir(dirGlob) ? [dirGlob] : [];
  }
  const out = [];
  for (const d of dirs) {
    for (const name of listDir(d)) {
      if (match(name)) out.push(`${d}/${name}`);
    }
  }
  return out;
}

/** str.splitlines() */
export function splitlines(s) {
  const parts = s.split(/\r\n|[\n\r\v\f\x1c\x1d\x1e\x85\u2028\u2029]/);
  if (parts.length > 0 && parts[parts.length - 1] === "") parts.pop();
  return parts;
}

/** Python's default sort order for str (code point order). */
export function pySort(xs) {
  return [...xs].sort((a, b) => {
    const A = [...a], B = [...b];
    for (let i = 0; i < Math.min(A.length, B.length); i++) {
      const x = A[i].codePointAt(0), y = B[i].codePointAt(0);
      if (x !== y) return x - y;
    }
    return A.length - B.length;
  });
}

/** os.path.basename */
export function pyBasename(p) {
  return p.slice(p.lastIndexOf("/") + 1);
}

/** os.path.dirname */
export function pyDirname(p) {
  const head = p.slice(0, p.lastIndexOf("/") + 1);
  return head && !/^\/+$/.test(head) ? head.replace(/\/+$/, "") : head;
}
