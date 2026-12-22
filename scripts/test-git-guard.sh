#!/usr/bin/env bash
# test-git-guard.sh – fixture test for plugin/scripts/git-guard.sh and the pre-commit hook it asks for.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

GUARD="$REPO_ROOT/plugin/scripts/git-guard.sh"
export GIT_CONFIG_GLOBAL="$FIX/gitconfig"
git config --global user.name test
git config --global user.email test@example.com

WORK="$FIX/work"
BARE="$FIX/no hook"
git init -q --template="$REPO_ROOT/plugin/git-template" "$WORK"
git init -q --template= "$BARE"

OUT="$FIX/out"
expect() { # expect <rc> <command> [cwd]
  local rc=0
  jq -n --arg c "$2" --arg d "${3:-$WORK}" '{tool_input: {command: $c}, cwd: $d}' | "$GUARD" >"$OUT" 2>&1 || rc=$?
  if [[ "$rc" -eq "$1" ]]; then log "$2 -> exit $1"; else fail "expected exit $1, got $rc: $2: $(cat "$OUT")"; fi
}

# 1. Blocked: force pushes, skipped hooks, discarded work.
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in \
  'git push --force' 'git push -f origin main' 'git push -uf origin x' 'git push --force-with-lease' \
  'git -C x push origin +main' 'git push --mirror' 'git push origin HEAD:$(git branch --show-current) --force' \
  'make check && git push -f' 'timeout 60 git push -f' 'if true; then git push -f; fi' "bash -c 'git push --force'" \
  'out="$(git push -f 2>&1)"' $'git push \\\n  -f' $'# don\'t\ngit push -f' \
  'git push --no-verify' 'git commit --no-verify -m x' 'git commit -n -m x' 'git commit -an -m x' \
  'git rebase --no-verify main' 'git -c core.hooksPath=/dev/null commit -m x' \
  'git config core.hooksPath /dev/null' 'git config --unset core.hooksPath' \
  'git reset --hard' 'git -C "$r" reset -q --hard HEAD~1' 'for r in a b; do git -C $r reset --hard; done' \
  'git checkout -- .' 'git checkout .' 'git checkout -f main' 'git switch --discard-changes main' 'git restore .' \
  'git restore :/' 'git restore --staged --worktree .' "git checkout -- '*'" 'git clean -fd' 'git clean -xdf' \
  'git stash' 'git stash push' 'git stash pop' 'git stash drop' 'git worktree remove --force ../x'; do
  expect 2 "$cmd"
done

# 2. Allowed.
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in \
  'git add -A && git commit -m x' 'f=a.txt; git add "$f"; git commit -m "$f"' \
  'for r in a b; do git -C $r status --short; done' 'git checkout -- "$f"' 'git push origin "$b"' \
  'git push -u origin x' 'git commit --amend --no-edit' 'git commit -m "-n: git push --force; git stash"' \
  $'git commit -m "$(cat <<\'EOF\'\ndon\'t git push -f\ngit reset --hard\nEOF\n)"' $'cat >x <<EOF\ngit push -f\nEOF' \
  'echo "git push -f"' 'git log --grep="reset --hard"' 'git config core.hooksPath 2>&1' 'git config --get core.hooksPath' \
  'git reset HEAD~1' 'git checkout main' 'git checkout -b x' 'git restore a.txt' 'git restore --staged .' \
  'git clean -n' 'git stash list' 'git worktree remove ../x' 'ls -la'; do
  expect 0 "$cmd"
done

# 3. A commit needs a repo whose pre-commit hook runs gitleaks.
expect 2 'git commit -m x' "$BARE"
expect 2 "git -C '$BARE' commit -m x"
expect 2 "cd '$BARE' && git add -A && git commit -m x"
if ! grep -qF "init --template='$REPO_ROOT/plugin/git-template'" "$OUT"; then fail "no install command: $(cat "$OUT")"; fi
# shellcheck disable=SC2016 # the guard sees the unexpanded $r
expect 0 'git -C "$r" commit -m x'
if ! jq -e '.hookSpecificOutput.additionalContext' "$OUT" >/dev/null; then fail "hidden repo passed without a note: $(cat "$OUT")"; fi
printf '#!/bin/sh\nexit 0\n' >"$BARE/.git/hooks-own"
mkdir -p "$BARE/.git/hooks"
install -m 755 "$BARE/.git/hooks-own" "$BARE/.git/hooks/pre-commit"
expect 2 'git commit -m x' "$BARE"

# 4. The hook installs into an existing repo from a linked worktree, keeps the repo's own hooks,
# and blocks a planted secret in both trees, for a staged file and for commit -a.
if ! command -v gitleaks >/dev/null 2>&1; then
  fail "gitleaks not installed"
  exit
fi
REPO="$FIX/repo"
git init -q --template= "$REPO"
mkdir -p "$REPO/.git/hooks"
echo own >"$REPO/.git/hooks/pre-push"
echo one >"$REPO/a.txt"
git -C "$REPO" add a.txt
git -C "$REPO" commit -qm one
git -C "$REPO" worktree add -q "$FIX/tree"
git -C "$FIX/tree" init -q --template="$REPO_ROOT/plugin/git-template"
if [[ "$(cat "$REPO/.git/hooks/pre-push")" != own ]]; then fail "init replaced the repo's own hook"; fi
expect 0 'git commit -m x' "$FIX/tree"
# Built at run time, so this file holds no secret-shaped string.
secret="ghp_$(printf 'a1B2c3D4e5F6g7H8i9J0' | cat - <(printf 'k1L2m3N4o5P6q7R8'))"
for tree in "$REPO" "$FIX/tree"; do
  echo two >>"$tree/a.txt"
  if git -C "$tree" commit -qam clean >"$OUT" 2>&1; then log "clean commit passes"; else fail "clean commit: $(cat "$OUT")"; fi
  echo "token = \"$secret\"" >>"$tree/a.txt"
  if git -C "$tree" commit -qam leak >"$OUT" 2>&1; then fail "commit -a of a secret passed"; else log "commit -a of a secret -> blocked"; fi
  git -C "$tree" add a.txt
  if git -C "$tree" commit -qm leak >"$OUT" 2>&1; then fail "a staged secret passed"; else log "staged secret -> blocked"; fi
  if ! grep -q Finding "$OUT" || grep -qF "$secret" "$OUT"; then fail "want a redacted finding: $(cat "$OUT")"; fi
done
