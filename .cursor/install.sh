#!/usr/bin/env bash
# Idempotent Cloud Agent install. Runs from the repo root after checkout.
set -euo pipefail

export PATH="${HOME}/.moon/bin:${PATH}"
export LIBCLANG_PATH="${LIBCLANG_PATH:-/usr/lib/llvm-18/lib}"

if ! command -v moon >/dev/null 2>&1; then
  curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
  export PATH="${HOME}/.moon/bin:${PATH}"
fi

moon version

# Typecheck only. Do not `moon run` / `moon build --target native` here:
# Cloud VMs are Linux and have no Foundation.framework.
moon check --target native
