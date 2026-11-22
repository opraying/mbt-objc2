#!/bin/bash
# API freeze helper. Compares every package's public interface
# (`<Pkg>/pkg.generated.mbti`, written by moon check / moon info) against a
# saved baseline.
#
#   scripts/api-snapshot.sh save [DIR]   # copy current .mbti files to DIR
#   scripts/api-snapshot.sh diff [DIR]   # report removed (breaking) / added lines
#
# DIR defaults to _build/api-baseline. For a release, save after
# `./scripts/objc2-build.sh check` and archive DIR (tar) with the release;
# before the next release run `diff` against it. Exit 1 when any line was
# removed or changed (a breaking change), 0 when only additions.
set -euo pipefail
cd "$(dirname "$0")/.."
cmd="${1:-}"; dir="${2:-_build/api-baseline}"
pkgs() { for f in */pkg.generated.mbti; do echo "${f%%/*}"; done; }
case "$cmd" in
  save)
    rm -rf "$dir"; mkdir -p "$dir"
    n=0; for p in $(pkgs); do cp "$p/pkg.generated.mbti" "$dir/$p.mbti"; n=$((n + 1)); done
    git rev-parse HEAD > "$dir/REVISION" 2>/dev/null || true
    echo "saved $n package interfaces to $dir"
    ;;
  diff)
    [[ -d "$dir" ]] || { echo "no baseline at $dir (run: $0 save)" >&2; exit 2; }
    broke=0; tot_add=0; tot_rm=0
    for p in $(pkgs) $(cd "$dir" && ls *.mbti 2>/dev/null | sed 's/\.mbti$//'); do echo "$p"; done | sort -u |
    while read -r p; do
      old="$dir/$p.mbti"; new="$p/pkg.generated.mbti"
      if [[ ! -f "$new" ]]; then echo "REMOVED package $p"; echo 1 > "$dir/.broke"; continue; fi
      if [[ ! -f "$old" ]]; then echo "added package $p"; continue; fi
      rm_lines="$(comm -23 <(sort -u "$old") <(sort -u "$new") | grep -v '^\s*$' || true)"
      add_n="$(comm -13 <(sort -u "$old") <(sort -u "$new") | grep -vc '^\s*$' || true)"
      rm_n="$(printf '%s' "$rm_lines" | grep -c . || true)"
      if [[ "$rm_n" != 0 ]]; then
        echo "BREAKING $p: -$rm_n +$add_n"; printf '%s\n' "$rm_lines" | sed -n '1,20s/^/  - /p'  # sed reads all: no SIGPIPE under pipefail
        echo 1 > "$dir/.broke"
      elif [[ "$add_n" != 0 ]]; then
        echo "additive $p: +$add_n"
      fi
    done
    if [[ -f "$dir/.broke" ]]; then rm -f "$dir/.broke"; exit 1; fi
    echo "no breaking API changes"
    ;;
  *) echo "usage: $0 save|diff [DIR]" >&2; exit 2 ;;
esac
