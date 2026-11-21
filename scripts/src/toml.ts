/** Pull a few keys from objc2 translation-config.toml without a full TOML parse. */

export type TomlFields = {
  framework: string;
  crate: string;
  requiredCrates: string[];
  flags: string[];
  customLibRs: boolean;
  link: boolean;
  skipCount: number;
};

export function parseTranslationConfig(text: string): TomlFields {
  return {
    framework: stringValue(text, "framework") ?? "",
    crate: stringValue(text, "crate") ?? "",
    requiredCrates: stringArray(text, "required-crates"),
    flags: stringArray(text, "flags"),
    customLibRs: boolValue(text, "custom-lib-rs") ?? false,
    link: boolValue(text, "link") ?? true,
    skipCount: countSkipped(text),
  };
}

function stringValue(text: string, key: string): string | undefined {
  const m = text.match(new RegExp(`^${escape(key)}\\s*=\\s*"([^"]*)"`, "m"));
  return m?.[1];
}

function boolValue(text: string, key: string): boolean | undefined {
  const m = text.match(new RegExp(`^${escape(key)}\\s*=\\s*(true|false)\\b`, "m"));
  if (!m) return undefined;
  return m[1] === "true";
}

function stringArray(text: string, key: string): string[] {
  const re = new RegExp(`^${escape(key)}\\s*=\\s*\\[([^\\]]*)\\]`, "ms");
  const m = text.match(re);
  if (!m) return [];
  const inner = m[1] ?? "";
  return [...inner.matchAll(/"([^"]*)"/g)].map((x) => x[1]!);
}

function countSkipped(text: string): number {
  let n = 0;
  for (const line of text.split("\n")) {
    if (/\.skipped\s*=\s*true\b/.test(line)) n++;
  }
  return n;
}

function escape(key: string): string {
  return key.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
