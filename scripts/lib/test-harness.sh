# shellcheck shell=bash
# test-harness.sh – shared setup and verdict for the scripts/test-*.sh fixture tests

# shellcheck disable=SC2034 # REPO_ROOT and FIX are for the sourcing test
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FIX="$(mktemp -d)"
FAILED=0

# A test redefines cleanup to release what it holds beyond FIX.
cleanup() { :; }

# The verdict: a test that died exits with its own code, one with a fail exits 1.
harness_exit() {
  local rc=$? name
  name="$(basename "$0" .sh)"
  cleanup || FAILED=1
  rm -rf "$FIX" || FAILED=1
  if [[ "$rc" -ne 0 ]]; then
    printf '\033[1;31m%s: FAILED\033[0m\n' "$name" >&2
    exit "$rc"
  fi
  if [[ "$FAILED" -ne 0 ]]; then
    printf '\033[1;31m%s: FAILED\033[0m\n' "$name" >&2
    exit 1
  fi
  printf '\033[1;32m%s: all checks passed\033[0m\n' "$name"
}
trap harness_exit EXIT

log() { printf '\033[1;34m▸ %s\033[0m\n' "$*"; }
fail() { printf '\033[1;31mFAIL: %s\033[0m\n' "$*" >&2; FAILED=1; }
