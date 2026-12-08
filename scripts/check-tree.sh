#!/usr/bin/env bash
# Verify repository tree invariants:
#   (a) Every */*.generated.{m,mbt} symlink resolves to an existing file under generated/.
#   (b) Every @Pkg. reference in hand-written *.mbt (excluding *.generated.mbt,
#       *_test.mbt, and *_wbtest.mbt) has a matching moon.pkg import.
#   (c) Frameworks Apple deprecated wholesale are not re-added.
# Implementation: scripts/lib/check-tree.mjs.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

node scripts/lib/check-tree.mjs
