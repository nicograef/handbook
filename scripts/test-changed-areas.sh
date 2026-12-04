#!/usr/bin/env bash
# test-changed-areas.sh – fixture test for templates/changed-areas.sh and templates/areas.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

SCRIPT="$REPO_ROOT/templates/changed-areas.sh"
REPO="$FIX/repo"
OUT="$FIX/stdout"
EVERY="docs ci backend frontend database images"

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

# areas runs the script in REPO with the given arguments; its output, one line, lands in OUT.
areas() {
  local rc=0
  (cd "$REPO" && "$SCRIPT" "$@") > "$OUT.raw" || rc=$?
  paste -sd' ' "$OUT.raw" > "$OUT"
  return "$rc"
}

# expect <label> <areas> <args...>: the script exits 0 and prints exactly <areas>.
expect() {
  local label="$1" want="$2"
  shift 2
  areas "$@" || { fail "$label: exited non-zero"; return; }
  [[ "$(cat "$OUT")" == "$want" ]] || fail "$label: expected '$want'; got '$(cat "$OUT")'"
}

# commit <path...>: writes and commits each path on the current branch.
commit() {
  local path
  for path; do
    mkdir -p "$REPO/$(dirname "$path")"
    echo "$RANDOM" >> "$REPO/$path"
  done
  git -C "$REPO" add -A
  git -C "$REPO" commit -q -m "change $*"
}

git init -q -b main --bare "$FIX/origin.git"
git init -q -b main "$REPO"
mkdir -p "$REPO/scripts"
cp "$REPO_ROOT/templates/areas" "$REPO/scripts/areas"
commit README.md backend/main.go frontend/app.ts database/001.sql
git -C "$REPO" remote add origin "$FIX/origin.git"
git -C "$REPO" push -q -u origin main
git -C "$REPO" remote set-head origin main
git -C "$REPO" checkout -q -b feature

log "--all and --list print every area of the map"
expect "--all" "$EVERY" --all
expect "--list" "$EVERY" --list

log "a clean branch selects nothing"
expect "clean" ""

log "a docs-only change selects docs"
commit docs/guide.md
expect "docs-only" "docs"

log "a non-ASCII path matches unquoted"
commit "docs/über.md"
expect "non-ASCII" "docs"

log "a path in two areas selects both"
commit backend/README.md
expect "backend doc" "docs backend images"

log "a none path alone selects nothing"
git -C "$REPO" reset -q --hard origin/main
commit .vscode/settings.json LICENSE
expect "none" ""

log "a shared path selects every area"
commit Makefile
expect "shared" "$EVERY"

log "an unmapped path selects every area"
git -C "$REPO" reset -q --hard origin/main
commit tools/gen.sh
expect "unmapped" "$EVERY"

log "a reverse-proxy path selects images"
git -C "$REPO" reset -q --hard origin/main
commit reverse-proxy/Caddyfile
expect "reverse-proxy" "images"

log "an untracked file and a dirty tree count"
git -C "$REPO" reset -q --hard origin/main
mkdir -p "$REPO/frontend/src"
echo new > "$REPO/frontend/src/new.ts"
expect "untracked" "frontend images"
echo dirty >> "$REPO/database/001.sql"
expect "dirty" "frontend database images"
git -C "$REPO" checkout -q -- database/001.sql
rm "$REPO/frontend/src/new.ts"

log "a rename counts its old and new path"
git -C "$REPO" mv backend/main.go frontend/main.go
git -C "$REPO" commit -q -m rename
expect "rename local" "backend frontend images"
expect "rename base" "backend frontend images" --base "$(git -C "$REPO" rev-parse HEAD~1)"

log "--base diffs the base to HEAD"
git -C "$REPO" reset -q --hard origin/main
commit database/002.sql
base="$(git -C "$REPO" rev-parse HEAD)"
commit docs/next.md
expect "--base" "docs" --base "$base"

log "a zero or unreachable base on a branch falls back to the merge-base"
expect "zero base, branch" "docs database images" --base 0000000000000000000000000000000000000000
expect "unreachable base, branch" "docs database images" --base 1234567890abcdef1234567890abcdef12345678

log "a zero or unreachable base on the default branch selects every area"
git -C "$REPO" checkout -q main
expect "zero base, main" "$EVERY" --base 0000000000000000000000000000000000000000
expect "unreachable base, main" "$EVERY" --base 1234567890abcdef1234567890abcdef12345678

log "a missing remote selects every area"
git -C "$REPO" checkout -q feature
git -C "$REPO" remote remove origin
expect "no remote, local" "$EVERY"
expect "no remote, zero base" "$EVERY" --base 0000000000000000000000000000000000000000

log "a git error exits non-zero"
if (cd "$FIX" && "$SCRIPT" --list) > /dev/null 2>&1; then
  fail "outside a repository: exited 0"
fi
tree="$(git -C "$REPO" rev-parse "HEAD^{tree}")"
rm -f "$REPO/.git/objects/${tree:0:2}/${tree:2}"
if areas --base "$base" 2>/dev/null; then
  fail "missing tree object: exited 0 with '$(cat "$OUT")'"
fi

log "a bad argument exits 2"
rc=0
areas --base > /dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "--base without SHA: exit $rc, expected 2"
