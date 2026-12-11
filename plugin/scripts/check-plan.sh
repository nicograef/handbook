#!/usr/bin/env bash
# check-plan.sh – plan skeleton check for the docs/plans files it is given
#
# Usage:
#   check-plan.sh <plan>...
#   check-plan.sh --ticks <base>    # in a programme lane's worktree, before it lands
#
# What it does:
#   1. Reads only the paths given, so it runs in any repo.
#   2. Prints one "<file>:<line>: <violation>" line per hit: a plan without a `## Phase`
#      heading, or a phase without `**Depends on**`, `**Files**` or `### Acceptance criteria`.
#      These are the lines the implement-plan skill parses. Fenced code is skipped.
#   3. Exits 1 on any hit, 2 on a missing path or no path.
#   With --ticks, checks the docs/plans changes from the merge-base with <base> to HEAD:
#   each is a `- [ ]` to `- [x]` flip in a plan-<slug>.md that a `Plan: <slug>` trailer
#   in the range names. Prints one "<file>: <violation>" line per hit; exits 1 on any,
#   2 on an unknown base.

set -euo pipefail

usage() {
  printf 'usage: %s <plan>... | --ticks <base>\n' "$0" >&2
  exit 2
}

if [[ "${1:-}" == --ticks ]]; then
  (( $# == 2 )) || usage
  base="$2"
  if ! git rev-parse -q --verify "$base^{commit}" >/dev/null; then
    printf 'check-plan: no such base: %s\n' "$base" >&2
    exit 2
  fi
  mapfile -t slugs < <(git log --format=%B "$base..HEAD" | sed -n 's/^Plan: \([^ ]*\) phase .*/\1/p' | sort -u)
  rc=0
  while IFS= read -r -d '' file; do
    own=0
    for slug in "${slugs[@]}"; do
      [[ "$file" == "docs/plans/plan-$slug.md" ]] && own=1
    done
    if (( ! own )); then
      printf "%s: not the lane's plan\n" "$file"
      rc=1
      continue
    fi
    # A removed `- [ ] t` and an added `- [x] t` cancel; any line left over is no tick.
    git diff -U0 --no-renames "$base...HEAD" -- "$file" | LC_ALL=C awk -v file="$file" '
      /^(diff|index|---|\+\+\+|@@|new file|deleted file|old mode|new mode)/ { next }
      /^-[ \t]*- \[ \] / { line = substr($0, 2); sub(/- \[ \] /, "- [x] ", line); n[line]++; next }
      /^\+[ \t]*- \[[xX]\] / { line = substr($0, 2); sub(/- \[X\] /, "- [x] ", line); n[line]--; added[line] = $0; next }
      { printf "%s: not a box tick: %s\n", file, $0; bad = 1 }
      END {
        for (line in n) if (n[line] != 0) {
          printf "%s: not a box tick: %s\n", file, (n[line] < 0 ? added[line] : "-" line); bad = 1
        }
        exit bad
      }
    ' || rc=1
  done < <(git diff --name-only -z --no-renames "$base...HEAD" -- docs/plans)
  exit "$rc"
fi

(( $# > 0 )) || usage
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
