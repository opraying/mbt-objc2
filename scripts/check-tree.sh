#!/usr/bin/env bash
# Verify repository tree invariants:
#   (a) Every */*.generated.{m,mbt} symlink resolves to an existing file under generated/.
#   (b) Every @Pkg. reference in hand-written *.mbt (excluding *.generated.mbt,
#       *_test.mbt, and *_wbtest.mbt) has a matching moon.pkg import.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

python3 - <<'PY'
import glob
import os
import re
import sys

root = os.path.abspath(".")
generated_root = os.path.join(root, "generated")
errors = []

# (a) Verify every */*.generated.{m,mbt} symlink resolves to an existing file under generated/.
symlink_count = 0
for pattern in ("*/*.generated.m", "*/*.generated.mbt"):
    for path in sorted(glob.glob(pattern)):
        if not os.path.islink(path):
            continue
        symlink_count += 1
        real = os.path.realpath(path)
        if not os.path.isfile(real):
            errors.append(f"broken generated symlink: {path} -> {os.readlink(path)}")
            continue
        try:
            rel = os.path.relpath(real, generated_root)
        except ValueError:
            rel = ".."
        if rel.startswith("..") or os.path.isabs(rel):
            errors.append(f"generated symlink escapes generated/: {path} -> {real}")

# (b) Verify every @Pkg. reference in hand-written *.mbt (excluding *.generated.mbt,
#     *_test.mbt, *_wbtest.mbt) has a matching moon.pkg import.
def parse_moon_pkg_aliases(pkg_file):
    aliases = set()
    with open(pkg_file, "r", encoding="utf-8") as f:
        text = f.read()
    # Match non-test `import { ... }` blocks (skip `import { ... } for "test"` / `for "wbtest"`).
    for m in re.finditer(r'import\s*\{(.*?)\}(\s*for\s*"[^"]+")?', text, re.S):
        if m.group(2):
            continue
        body = m.group(1)
        for line in body.splitlines():
            line = re.sub(r'//.*', '', line).strip()
            if not line:
                continue
            # Handle `"path/to/pkg" as @alias,` or `"path/to/pkg",`
            am = re.match(r'"([^"]+)"\s+as\s+@?([A-Za-z_][A-Za-z0-9_]*)', line)
            if am:
                aliases.add(am.group(2))
                continue
            pm = re.match(r'"([^"]+)"', line)
            if pm:
                pkg_path = pm.group(1)
                aliases.add(pkg_path.rsplit("/", 1)[-1])
    return aliases

def strip_comments_and_strings(src):
    out = []
    for line in src.splitlines():
        stripped = line.lstrip()
        # Skip MoonBit multiline string literals (#| or $|) and line comments.
        if stripped.startswith("#|") or stripped.startswith("$|") or stripped.startswith("//"):
            continue
        # Remove // comments and string/char literals, tracking nested \{...}
        # interpolations inside double-quoted MoonBit strings.
        res = []
        i = 0
        n = len(line)
        # Stack of open brace depths for active \{...} string interpolations.
        interp_stack = []
        in_string = False
        while i < n:
            c = line[i]
            if in_string:
                if c == '\\' and i + 1 < n:
                    if line[i + 1] == '{':
                        interp_stack.append(1)
                        in_string = False
                        res.append(' ')
                        i += 2
                        continue
                    i += 2
                    continue
                if c == '"':
                    in_string = False
                    res.append(' ')
                    i += 1
                    continue
                i += 1
                continue
            if c == '/' and i + 1 < n and line[i + 1] == '/':
                break
            if c == '"':
                in_string = True
                res.append(' ')
                i += 1
                continue
            if c == "'":
                i += 1
                while i < n:
                    if line[i] == '\\':
                        i += 2
                        continue
                    if line[i] == "'":
                        i += 1
                        break
                    i += 1
                res.append(' ')
                continue
            if interp_stack:
                if c == '{':
                    interp_stack[-1] += 1
                elif c == '}':
                    interp_stack[-1] -= 1
                    if interp_stack[-1] == 0:
                        interp_stack.pop()
                        in_string = True
                        res.append(' ')
                        i += 1
                        continue
            res.append(c)
            i += 1
        out.append("".join(res))
    return "\n".join(out)

pkg_files = sorted(glob.glob("*/moon.pkg") + glob.glob("examples/*/moon.pkg"))
checked_mbt = 0
for pkg_file in pkg_files:
    pkg_dir = os.path.dirname(pkg_file)
    aliases = parse_moon_pkg_aliases(pkg_file)
    for mbt in sorted(glob.glob(os.path.join(pkg_dir, "*.mbt"))):
        base = os.path.basename(mbt)
        if base.endswith(".generated.mbt") or base.endswith("_test.mbt") or base.endswith("_wbtest.mbt"):
            continue
        checked_mbt += 1
        with open(mbt, "r", encoding="utf-8") as f:
            cleaned = strip_comments_and_strings(f.read())
        refs = set(re.findall(r'(?<![A-Za-z0-9_])@([A-Za-z_][A-Za-z0-9_]*)\.', cleaned))
        for ref in sorted(refs):
            if ref not in aliases:
                errors.append(f"missing moon.pkg import for @{ref}. in {mbt} (imports: {sorted(aliases)})")

# (c) Frameworks dropped because Apple deprecated them wholesale (0.3.0).
#     Do not re-add them as packages or under generated/.
REMOVED_FRAMEWORKS = {
    "Accounts": "macOS 10.13 / iOS 15; use a vendor SDK",
    "BusinessChat": "macOS 13",
    "ClockKit": "watchOS 9; use WidgetKit",
    "ExposureNotification": "no longer supported",
    "GLKit": "macOS 10.14 / iOS 12; use MetalKit",
    "MLCompute": "macOS 14.3 / iOS 17.4; use MPSGraph or BNNS",
    "NotificationCenter": "macOS 11 / iOS 14; use WidgetKit",
    "AVRouting": "iOS 27; use AVSystemRouting",
    "MultipeerConnectivity": "macOS / iOS / tvOS 27; use Network",
    "OpenGL": "macOS 10.14; use Metal",
    "OpenGLES": "iOS / tvOS 12; use Metal",
    "Social": "macOS 10.13 / iOS 11; use a vendor SDK",
    "TVMLKit": "tvOS 18; use SwiftUI or UIKit",
}
for name, why in sorted(REMOVED_FRAMEWORKS.items()):
    for path in (name, os.path.join("generated", name)):
        if os.path.exists(path):
            errors.append(f"removed framework is back: {path} (deprecated by Apple: {why})")

if errors:
    for e in errors:
        print(f"error: {e}", file=sys.stderr)
    sys.exit(1)

print(f"check-tree: ok ({symlink_count} generated symlinks, {checked_mbt} hand-written .mbt files across {len(pkg_files)} packages)")
PY
