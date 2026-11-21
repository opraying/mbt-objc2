import { existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));

export const scriptsDir = resolve(here, "..");
export const promptTemplatePath = join(scriptsDir, "prompts", "port-package.md");

export function moonbitSkillPath(repoRoot: string): string {
  return join(repoRoot, ".cursor", "skills", "moonbit", "SKILL.md");
}

export function findRepoRoot(start = process.cwd()): string {
  for (const candidate of [...walkUp(start), ...walkUp(here)]) {
    if (existsSync(join(candidate, "moon.mod")) && existsSync(join(candidate, "BUILD.md"))) {
      return candidate;
    }
  }
  throw new Error(`could not find objc2 repo root from ${start} (looked for moon.mod + BUILD.md)`);
}

function walkUp(start: string): string[] {
  const out: string[] = [];
  let dir = resolve(start);
  for (let i = 0; i < 8; i++) {
    out.push(dir);
    const parent = dirname(dir);
    if (parent === dir) break;
    dir = parent;
  }
  return out;
}

export function moonPackageName(pkg: string): string {
  return `opraying/objc2/${pkg}`;
}

/** Package-scoped. Never omit the path / `-p` — bare moon check/test is the whole module. */
export function moonCheckArgs(dir: string): string[] {
  return ["check", "--target", "native", dir];
}

export function moonTestArgs(dir: string): string[] {
  return ["test", "--target", "native", "-p", moonPackageName(dir)];
}

export function moonCheckCommand(dir: string): string {
  return `moon ${moonCheckArgs(dir).join(" ")}`;
}

export function moonTestCommand(dir: string): string {
  return `moon ${moonTestArgs(dir).join(" ")}`;
}

export function kebabFromCrate(crate: string): string {
  if (crate === "objc2") return "Objc2Runtime";
  if (crate === "objc2-encode") return "Objc2Encode";
  if (crate.startsWith("objc2-")) return crate.slice("objc2-".length);
  return crate;
}

/** @deprecated use kebabFromCrate */
export const crateToPackage = kebabFromCrate;

export function defaultStubName(p: { pkg: string; crate: string; framework: string }): string {
  const fw = p.framework || p.pkg;
  if (fw === "CoreFoundation" || p.pkg === "CoreFoundation" || kebabFromCrate(p.crate) === "core-foundation") {
    return "cf.generated";
  }
  if (fw === "CoreVideo" || kebabFromCrate(p.crate) === "core-video") return "cv.generated";
  if (fw === "IOSurface" || kebabFromCrate(p.crate) === "io-surface") return "iosurface.generated";
  return `${kebabFromCrate(p.crate)}.generated`;
}

/** MoonBit package dirs that are not Apple frameworks. */
export const RUNTIME_CAPABILITIES = new Set([
  "Objc2Runtime",
  "Objc2Encode",
  "Objc2Tools",
  "bitflags",
  "block2",
  "dispatch2",
  "libc",
]);
