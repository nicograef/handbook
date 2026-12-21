#!/usr/bin/env bash
# test-report-repo-status.sh – fixture test for scripts/report-repo-status.sh.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

SCRIPT="$REPO_ROOT/scripts/report-repo-status.sh"
ROOT="$FIX/root"
OUT="$FIX/stdout"

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

# pushed_repo creates <path> with one commit on main, pushed to its own bare remote.
pushed_repo() {
  git init -q -b main --bare "$FIX/remotes/$(basename "$1").git"
  git init -q -b main "$1"
  git -C "$1" commit -q --allow-empty -m init
  git -C "$1" remote add origin "$FIX/remotes/$(basename "$1").git"
  git -C "$1" push -q -u origin main
}

# run_status runs the script on the root with colours stripped into OUT; returns its exit code.
run_status() {
  local rc=0
  "$SCRIPT" "$@" 2>&1 | sed 's/\x1b\[[0-9;]*m//g' > "$OUT" || rc=$?
  return "$rc"
}

expect_line() {
  grep -qxF "$1" "$OUT" || fail "expected line '$1'; got: $(cat "$OUT")"
}

log "pushed repo with a clean linked worktree is clean"
mkdir -p "$ROOT"
pushed_repo "$ROOT/clean"
git -C "$ROOT/clean" worktree add -q "$ROOT/clean-wt" -b side
git -C "$ROOT/clean-wt" push -q origin side
# A commit the remote holds only under a tag is not unpushed.
git -C "$ROOT/clean" checkout -q --detach
git -C "$ROOT/clean" commit -q --allow-empty -m release
git -C "$ROOT/clean" tag v1
git -C "$ROOT/clean" push -q origin v1
git -C "$ROOT/clean" checkout -q main
# A lane dir counts as held when a worktree sits anywhere below it.
pushed_repo "$ROOT/nested"
mkdir -p "$ROOT/nested-wt/w4"
git -C "$ROOT/nested" worktree add -q "$ROOT/nested-wt/w4/lane" -b lane
git -C "$ROOT/nested-wt/w4/lane" push -q origin lane
run_status "$ROOT" || fail "clean root exited non-zero"
expect_line "All repos under $ROOT are pushed and clean."

log "each kind of unsaved work is reported"
pushed_repo "$ROOT/dirty"
touch "$ROOT/dirty/new-file"

pushed_repo "$ROOT/wt"
git -C "$ROOT/wt" worktree add -q "$ROOT/wt-linked" -b feature
git -C "$ROOT/wt-linked" push -q origin feature
touch "$ROOT/wt-linked/new-file"

pushed_repo "$ROOT/ahead"
git -C "$ROOT/ahead" commit -q --allow-empty -m one
git -C "$ROOT/ahead" commit -q --allow-empty -m two

pushed_repo "$ROOT/detached"
git -C "$ROOT/detached" worktree add -q --detach "$ROOT/detached-wt" HEAD
git -C "$ROOT/detached-wt" commit -q --allow-empty -m detached-only

pushed_repo "$ROOT/stashed"
echo change > "$ROOT/stashed/file"
git -C "$ROOT/stashed" add file
git -C "$ROOT/stashed" stash -q

pushed_repo "$ROOT/both"
echo change > "$ROOT/both/file"
git -C "$ROOT/both" add file
git -C "$ROOT/both" stash -q
touch "$ROOT/both/new-file"

git init -q -b main "$ROOT/local"
git -C "$ROOT/local" commit -q --allow-empty -m init

mkdir -p "$ROOT/a/b"
git init -q -b main "$ROOT/a/b/deep"
git -C "$ROOT/a/b/deep" commit -q --allow-empty -m init

pushed_repo "$ROOT/broken"
echo garbage > "$ROOT/broken/.git/index"

run_status "$ROOT" || fail "dirty root exited non-zero"
expect_line "dirty: uncommitted changes"
expect_line "wt-linked: uncommitted changes"
expect_line "ahead: 2 unpushed commit(s)"
expect_line "detached: 1 unpushed commit(s)"
expect_line "stashed: stashed work"
expect_line "both: uncommitted changes, stashed work"
expect_line "local: no remote"
expect_line "a/b/deep: no remote"
grep -qF "broken: git status failed" "$OUT" || fail "unreadable repo not reported; got: $(cat "$OUT")"
grep -q '^clean' "$OUT" && fail "clean repo or worktree reported: $(grep '^clean' "$OUT")"
grep -qF "pushed and clean" "$OUT" && fail "dirty root reported clean"

log "non-repos and leftovers are reported"
LEFT="$FIX/leftover"
mkdir -p "$LEFT/notes" "$LEFT/x-wt" "$LEFT/pad-wt" "$LEFT/mixed-wt"
touch "$LEFT/pad-wt/lead-a.md" "$LEFT/mixed-wt/lead-a.md" "$LEFT/mixed-wt/notes.txt"
pushed_repo "$LEFT/done"
mkdir -p "$LEFT/done/docs/plans"
printf -- '- [x] one\n' > "$LEFT/done/docs/plans/plan-done.md"
printf -- '- [x] one\n- [ ] two\n' > "$LEFT/done/docs/plans/plan-open.md"
git -C "$LEFT/done" add docs
git -C "$LEFT/done" commit -q -m plans
git -C "$LEFT/done" push -q
run_status "$LEFT" || fail "leftover root exited non-zero"
expect_line "notes: not a repository"
expect_line "Leftovers:"
expect_line "done/docs/plans/plan-done.md: fully ticked plan"
expect_line "x-wt: no linked worktree"
expect_line "mixed-wt: no linked worktree"
grep -qF "pad-wt" "$OUT" && fail "scratchpad-only dir reported: $(cat "$OUT")"
grep -qF "plan-open" "$OUT" && fail "open plan reported: $(cat "$OUT")"
grep -qF "pushed and clean" "$OUT" && fail "leftover root reported clean"

log "a stamped repo reports template drift and stays clean"
HB="$FIX/handbook"
git init -q -b main "$HB"
mkdir -p "$HB/templates" "$HB/docs"
for file in templates/a docs/b templates/c templates/d; do
  touch "$HB/$file"
  git -C "$HB" add "$file"
  git -C "$HB" commit -q -m "$file"
done
STAMPED="$FIX/stamped"
mkdir -p "$STAMPED"
pushed_repo "$STAMPED/app"
git -C "$HB" rev-parse HEAD~3 > "$STAMPED/app/.handbook-rev"
git -C "$STAMPED/app" add .handbook-rev
git -C "$STAMPED/app" commit -q -m stamp
git -C "$STAMPED/app" push -q
HANDBOOK="$HB" run_status "$STAMPED" || fail "stamped root exited non-zero"
expect_line "app: templates: 2 commits behind"
expect_line "All repos under $STAMPED are pushed and clean."

log "a missing root exits 1"
if run_status "$FIX/missing"; then
  fail "missing root exited 0"
fi
if grep -qF "pushed and clean" "$OUT"; then fail "missing root reported clean"; fi
