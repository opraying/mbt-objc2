#!/bin/bash
# API freeze helper. Compares every package's public interface
# (`<Pkg>/pkg.generated.mbti`, written by moon check / moon info) against a
# saved baseline.
#
#   scripts/api-snapshot.sh save [DIR]   # copy current .mbti files to DIR
#   scripts/api-snapshot.sh diff [DIR]   # report removed (breaking) / added lines
#
# DIR defaults to /Users/kee/Workspace/mbt-platforms/api-baselines/objc2/0.2.0. For a release, save after
# `./scripts/objc2-build.sh check`; before the next release run `diff` against it.
# Exit 1 when any line was removed or changed (a breaking change), 0 when only additions.
set -euo pipefail
cd "$(dirname "$0")/.."
cmd="${1:-}"; dir="${2:-${OBJC2_API_BASELINE:-/Users/kee/Workspace/mbt-platforms/api-baselines/objc2/0.2.0}}"
pkgs() {
  for f in */pkg.generated.mbti; do
    local p="${f%%/*}"
    [[ "$p" == "Objc2Tools" ]] && continue
    echo "$p"
  done
}
case "$cmd" in
  save)
    rm -rf "$dir"; mkdir -p "$dir"
    n=0; for p in $(pkgs); do cp "$p/pkg.generated.mbti" "$dir/$p.mbti"; n=$((n + 1)); done
    git rev-parse HEAD > "$dir/REVISION" 2>/dev/null || true
    echo "saved $n package interfaces to $dir"
    ;;
  diff)
    [[ -d "$dir" ]] || { echo "no baseline at $dir (run: $0 save)" >&2; exit 2; }
    broke_file="$(mktemp)"
    rm -f "$broke_file"
    for p in $(pkgs) $(cd "$dir" && ls *.mbti 2>/dev/null | sed 's/\.mbti$//'); do
      [[ "$p" == "Objc2Tools" ]] && continue
      echo "$p"
    done | sort -u |
    while read -r p; do
      old="$dir/$p.mbti"; new="$p/pkg.generated.mbti"
      if [[ ! -f "$new" ]]; then echo "REMOVED package $p"; touch "$broke_file"; continue; fi
      if [[ ! -f "$old" ]]; then echo "added package $p"; continue; fi
      # `#deprecated` attribute lines come and go with the SDK: not an API break.
      rm_lines="$(comm -23 <(sort -u "$old") <(sort -u "$new") | grep -v '^\s*$' | grep -v '^#deprecated' || true)"
      add_n="$(comm -13 <(sort -u "$old") <(sort -u "$new") | grep -vc '^\s*$' || true)"
      rm_n="$(printf '%s' "$rm_lines" | grep -c . || true)"
      if [[ "$rm_n" != 0 ]]; then
        echo "BREAKING $p: -$rm_n +$add_n"; printf '%s\n' "$rm_lines" | sed -n '1,20s/^/  - /p'  # sed reads all: no SIGPIPE under pipefail
        touch "$broke_file"
      elif [[ "$add_n" != 0 ]]; then
        echo "additive $p: +$add_n"
      fi
    done
    if [[ -f "$broke_file" ]]; then rm -f "$broke_file"; exit 1; fi
    echo "no breaking API changes"
    ;;
  *) echo "usage: $0 save|diff [DIR]" >&2; exit 2 ;;
esac
