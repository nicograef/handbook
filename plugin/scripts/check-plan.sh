#!/usr/bin/env bash
# check-plan.sh – plan skeleton check for the docs/plans files it is given
#
# Usage:
#   check-plan.sh <plan>...
#
# What it does:
#   1. Reads only the paths given, so it runs in any repo.
#   2. Prints one "<file>:<line>: <violation>" line per hit: a plan without a `## Phase`
#      heading, or a phase without `**Depends on**`, `**Files**` or `### Acceptance criteria`.
#      These are the lines the implement-plan skill parses. Fenced code is skipped.
#   3. Exits 1 on any hit, 2 on a missing path or no path.

set -euo pipefail

if (( $# == 0 )); then
  printf 'usage: %s <plan>...\n' "$0" >&2
  exit 2
fi
for file; do
  if [[ ! -f "$file" ]]; then
    printf 'check-plan: no such file: %s\n' "$file" >&2
    exit 2
  fi
done

rc=0
for file; do
  LC_ALL=C awk -v file="$file" '
    function close_phase() {
      if (!phase) return
      if (!dep) { printf "%s:%d: phase without **Depends on**\n", file, phase; bad = 1 }
      if (!files) { printf "%s:%d: phase without **Files**; name its paths or \"none\"\n", file, phase; bad = 1 }
      if (!crit) { printf "%s:%d: phase without ### Acceptance criteria\n", file, phase; bad = 1 }
    }
    /^```/ { fence = !fence; next }
    fence { next }
    /^## / { close_phase(); phase = 0 }
    /^## Phase / { phase = NR; seen = 1; dep = files = crit = 0; next }
    phase && /^\*\*Depends on\*\*/ { dep = 1 }
    phase && /^\*\*Files\*\*/ { files = 1 }
    phase && /^### Acceptance criteria/ { crit = 1 }
    END {
      close_phase()
      if (!seen) { printf "%s:1: plan without a ## Phase heading\n", file; bad = 1 }
      exit bad
    }
  ' "$file" || rc=1
done
exit "$rc"
