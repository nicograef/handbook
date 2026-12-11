#!/usr/bin/env bash
# test-check-plan.sh – fixture test for plugin/scripts/check-plan.sh

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

CHECK="$REPO_ROOT/plugin/scripts/check-plan.sh"

# expect <name> <exit code> <output pattern or empty for none> <file content>
expect() {
  local name="$1" want="$2" pattern="$3" rc=0 out
  printf '%s' "$4" >"$FIX/plan-x.md"
  out="$(cd "$FIX" && "$CHECK" plan-x.md </dev/null)" || rc=$?
  if [[ "$rc" -ne "$want" ]]; then
    fail "$name: expected exit $want, got $rc: $out"
  elif [[ -n "$pattern" ]] && ! grep -qE "$pattern" <<<"$out"; then
    fail "$name: no line matching '$pattern' in: $out"
  elif [[ -z "$pattern" && -n "$out" ]]; then
    fail "$name: expected no output, got: $out"
  else
    log "$name -> exit $rc"
  fi
}

PHASE=$'## Phase 1: A\n\n**Depends on**: none\n\n**Files**: `a.py`\n\n### Acceptance criteria\n- [ ] x\n'

expect "full phase" 0 '' "$PHASE"
expect "no Files" 1 '^plan-x\.md:1: phase without \*\*Files\*\*' "${PHASE/\*\*Files\*\*: \`a.py\`/}"
expect "no Depends on" 1 '^plan-x\.md:1: phase without \*\*Depends on\*\*$' "${PHASE/\*\*Depends on\*\*: none/}"
expect "no criteria" 1 '^plan-x\.md:1: phase without ### Acceptance criteria$' "${PHASE/\#\#\# Acceptance criteria/}"
expect "second phase bare" 1 '^plan-x\.md:10: phase without \*\*Files\*\*' "$PHASE"$'\n## Phase 2: B\n\n**Depends on**: 1\n\n### Acceptance criteria\n'
expect "no phase" 1 '^plan-x\.md:1: plan without a ## Phase heading$' $'# Plan: X\n\n## Goal\n'
expect "skeleton in a fence" 0 '' "$PHASE"$'\n```markdown\n## Phase 9: quoted\n```\n'

# --ticks <base>: a lane's range may only flip boxes in the plans its `Plan:` trailers name.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
REPO="$FIX/repo"
git init -q -b main "$REPO"
mkdir -p "$REPO/docs/plans"
printf '%s' "$PHASE"$'- [ ] y\n' >"$REPO/docs/plans/plan-a.md"
printf '%s' "$PHASE" >"$REPO/docs/plans/plan-b.md"
git -C "$REPO" add -A
git -C "$REPO" commit -q -m init
BASE="$(git -C "$REPO" rev-parse HEAD)"

# range <name> <exit code> <output pattern or empty> <trailer or empty> <sed script> <plan file>:
# one code commit with the trailer, then one commit applying the sed script to the plan file.
range() {
  local name="$1" want="$2" pattern="$3" trailer="$4" rc=0 out
  git -C "$REPO" checkout -q -B lane "$BASE"
  echo "$name" >"$REPO/code.txt"
  git -C "$REPO" add code.txt
  git -C "$REPO" commit -q -m "feat: $name" ${trailer:+-m "$trailer"}
  if [[ -n "$5" ]]; then
    sed -i "$5" "$REPO/docs/plans/$6"
    git -C "$REPO" commit -q -am "docs: tick"
  fi
  out="$(cd "$REPO" && "$CHECK" --ticks "$BASE" 2>&1)" || rc=$?
  if [[ "$rc" -ne "$want" ]]; then
    fail "$name: expected exit $want, got $rc: $out"
  elif [[ -n "$pattern" ]] && ! grep -qE "$pattern" <<<"$out"; then
    fail "$name: no line matching '$pattern' in: $out"
  elif [[ -z "$pattern" && -n "$out" ]]; then
    fail "$name: expected no output, got: $out"
  else
    log "$name -> exit $rc"
  fi
}

TRAILER="Plan: a phase 1 criterion 1"
range "tick in its own plan" 0 '' "$TRAILER" 's/^- \[ \] x$/- [x] x/' plan-a.md
range "two ticks in its own plan" 0 '' "$TRAILER" 's/^- \[ \] /- [x] /' plan-a.md
range "non-tick edit" 1 '^docs/plans/plan-a\.md: not a box tick: \+- \[ \] z$' "$TRAILER" 's/^- \[ \] x$/- [ ] z/' plan-a.md
range "tick that rewrites its text" 1 '^docs/plans/plan-a\.md: not a box tick: \+- \[x\] xx$' "$TRAILER" 's/^- \[ \] x$/- [x] xx/' plan-a.md
range "tick in another slug's plan" 1 '^docs/plans/plan-b\.md: not the lane'"'"'s plan$' "$TRAILER" 's/^- \[ \] x$/- [x] x/' plan-b.md
range "no trailer, no plan edit" 0 '' '' '' ''
range "no trailer, a tick" 1 '^docs/plans/plan-a\.md: not the lane'"'"'s plan$' '' 's/^- \[ \] x$/- [x] x/' plan-a.md
out="$(cd "$REPO" && "$CHECK" --ticks no-such-ref 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 2 ]]; then
  log "--ticks on an unknown base -> exit 2"
else
  fail "--ticks on an unknown base: expected exit 2, got $rc: $out"
fi
