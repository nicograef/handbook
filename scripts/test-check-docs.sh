#!/usr/bin/env bash
# test-check-docs.sh – fixture test for plugin/scripts/check-docs.sh

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

CHECK="$REPO_ROOT/plugin/scripts/check-docs.sh"

# words <n>: a sentence of n words.
words() { printf 'Word %.0s' $(seq "$1"); printf 'end.\n'; }

# expect <name> <exit code> <output pattern or empty for none> <file content> [file name]
expect() {
  local name="$1" want="$2" pattern="$3" file="${5:-doc.md}" rc=0 out
  printf '%s' "$4" >"$FIX/$file"
  out="$(cd "$FIX" && "$CHECK" "$file" </dev/null)" || rc=$?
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

expect "21-word sentence" 1 '^doc\.md:1: sentence of 21 words .*; split the sentence$' "$(words 20)"
expect "20-word sentence" 0 '' "$(words 19)"
expect "4-line paragraph" 1 '^doc\.md:1: paragraph of 4 lines .*; split the paragraph$' $'One.\nTwo.\nThree.\nFour.\n'
expect "fenced code" 0 '' $'```bash\n'"$(words 30)"$'\n```\n'
expect "inline code" 0 '' "Run \`$(words 30)\` now."$'\n'
expect "previously" 1 '^doc\.md:1: history word "previously"; state the current state$' $'It previously ran.\n'
expect "is used to" 0 '' $'The flag is used to skip it.\n'
expect "awk-assignment file name" 1 '^x=y\.md:1: sentence of 21 words' "$(words 20)" 'x=y.md'
