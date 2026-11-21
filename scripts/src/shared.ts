import { createHash } from "node:crypto";
import { existsSync, lstatSync, readdirSync } from "node:fs";
import { join, relative } from "node:path";
import type { SharedDelta, SharedFingerprint } from "./types.ts";

/** Layers that, if changed, invalidate every already-ported package. */
export const SHARED_DIRS = ["Objc2Tools", "Objc2Runtime", "Objc2Encode", "generated"] as const;

const SKIP_DIR = new Set(["_build", ".moon", "target", "node_modules", ".direnv", ".git"]);

export function fingerprintShared(repoRoot: string): SharedFingerprint {
  const parts: SharedFingerprint["parts"] = {};
  for (const dir of SHARED_DIRS) {
    parts[dir] = hashTree(join(repoRoot, dir), repoRoot);
  }
  return { hash: joinHashes(parts), parts };
}

export function diffShared(before: SharedFingerprint, after: SharedFingerprint): SharedDelta {
  const changed: string[] = [];
  for (const dir of SHARED_DIRS) {
    if (before.parts[dir] !== after.parts[dir]) changed.push(dir);
  }
  return {
    changed: changed.length > 0,
    tools: changed.includes("Objc2Tools"),
    runtime: changed.includes("Objc2Runtime"),
    encode: changed.includes("Objc2Encode"),
    generated: changed.includes("generated"),
    paths: changed,
  };
}

function hashTree(root: string, repoRoot: string): string {
  const h = createHash("sha256");
  if (!existsSync(root)) {
    h.update("missing");
    return h.digest("hex");
  }
  const files: string[] = [];
  walk(root, files);
  files.sort();
  for (const path of files) {
    let st;
    try {
      st = lstatSync(path);
    } catch {
      continue;
    }
    h.update(relative(repoRoot, path));
    h.update("\0");
    h.update(String(st.size));
    h.update("\0");
    h.update(String(Math.trunc(st.mtimeMs)));
    h.update("\n");
  }
  return h.digest("hex");
}

function walk(dir: string, out: string[]): void {
  let names: string[];
  try {
    names = readdirSync(dir);
  } catch {
    return;
  }
  for (const name of names) {
    if (name === ".DS_Store" || name === "README.md" || name.endsWith(".o") || name.endsWith(".mbti")) continue;
    if (SKIP_DIR.has(name)) continue;
    const path = join(dir, name);
    let st;
    try {
      st = lstatSync(path);
    } catch {
      continue;
    }
    if (st.isDirectory()) walk(path, out);
    else out.push(path);
  }
}

function joinHashes(parts: Record<string, string>): string {
  const h = createHash("sha256");
  for (const dir of SHARED_DIRS) {
    h.update(dir);
    h.update(":");
    h.update(parts[dir] ?? "");
    h.update("\n");
  }
  return h.digest("hex");
}
