#!/usr/bin/env bash
# §25.3 #2 / #3 million-iteration affinity stress under ThreadSanitizer, plus
# §22.2 R3 ClassDecl IMP hops (OBJC2_STRESS_IMP_ITERS per thread, default
# iters / 100) and background deallocs (OBJC2_STRESS_DEALLOCS, default
# iters / 10).
# Not part of the default unit tests.
#
#   ./scripts/stress-affinity.sh              # TSan, 8 threads x 1,000,000
#   OBJC2_STRESS_ITERS=100000 ./scripts/stress-affinity.sh
#   OBJC2_SANITIZE=none ./scripts/stress-affinity.sh   # plain build
#
# Fails on a non-zero exit, a missing "stress-affinity: ok", or any
# ThreadSanitizer report.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
san="${OBJC2_SANITIZE:-thread}"
export OBJC2_STRESS_ITERS="${OBJC2_STRESS_ITERS:-1000000}"
export OBJC2_STRESS_THREADS="${OBJC2_STRESS_THREADS:-8}"
export OBJC2_AFFINITY_ABORT=1
if [[ "$san" == none ]]; then
  out="$(moon run --target native stress/affinity 2>&1)"
else
  export TSAN_OPTIONS="${TSAN_OPTIONS:-halt_on_error=0 report_signal_unsafe=0}"
  out="$(OBJC2_SANITIZE=$san MOON_CC="$PWD/scripts/sanitize-cc/cc" \
    moon run --target native --target-dir "_build/san-$san" stress/affinity 2>&1)"
fi
code=$?
echo "$out" | grep -E '^(abort_probe|registry|main_only_rc|class_imp|class_dealloc|stress-affinity):'
reports="$(echo "$out" | grep -cE 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer')"
echo "sanitizer=$san exit=$code reports=$reports"
if [[ $code -ne 0 || "$reports" != 0 || "$out" != *"stress-affinity: ok"* ]]; then
  echo "$out" | grep -E -A30 'WARNING: ThreadSanitizer|ERROR: AddressSanitizer|FAILED|Error' | head -80
  exit 1
fi
