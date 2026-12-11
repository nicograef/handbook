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
