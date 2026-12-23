#!/usr/bin/env bash
# test-pre-push.sh – fixture test for templates/pre-push.sh and the check stamp of templates/Makefile

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

REPO="$FIX/repo"
GATE_LOG="$FIX/gate.log"
ZERO=0000000000000000000000000000000000000000

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

git init -q -b main "$REPO"
mkdir -p "$REPO/scripts"
cp "$REPO_ROOT/templates/pre-push.sh" "$REPO/scripts/pre-push.sh"
# A stub gate: it logs each run and exits with GATE_RC.
# shellcheck disable=SC2016 # $${GATE_RC} is for make, not this shell
printf 'check:\n\t@echo ran >> "%s"; exit $${GATE_RC:-0}\n' "$GATE_LOG" > "$REPO/Makefile"
git -C "$REPO" add -A
git -C "$REPO" commit -q -m init
SHA="$(git -C "$REPO" rev-parse HEAD)"

# expect <name> <exit code> <gate runs> <pushed lines>: env vars before the call reach the hook.
expect() {
  local name="$1" want="$2" runs="$3" rc=0 got
  rm -f "$GATE_LOG"
  (cd "$REPO" && printf '%s' "$4" | scripts/pre-push.sh origin "$FIX/origin.git") >/dev/null 2>&1 || rc=$?
  got="$( [[ -f "$GATE_LOG" ]] && wc -l < "$GATE_LOG" || echo 0)"
  if [[ "$rc" -ne "$want" ]]; then
    fail "$name: expected exit $want, got $rc"
  elif [[ "$got" -ne "$runs" ]]; then
    fail "$name: expected $runs gate runs, got $got"
  else
    log "$name -> exit $rc, $got gate runs"
  fi
}

line() { printf 'refs/heads/x %s %s %s\n' "$1" "$2" "$ZERO"; }

expect "lane branch" 0 0 "$(line "$SHA" refs/heads/lane)"$'\n'
expect "tag" 0 0 "refs/tags/v1 $SHA refs/tags/v1 $ZERO"$'\n'
expect "delete main" 0 0 "$(line "$ZERO" refs/heads/main)"$'\n'
expect "main, gate green" 0 1 "$(line "$SHA" refs/heads/main)"$'\n'
GATE_RC=1 expect "main, gate red" 2 1 "$(line "$SHA" refs/heads/main)"$'\n'
expect "release branch" 0 1 "$(line "$SHA" refs/heads/release/1.0)"$'\n'
expect "lane and main, one gate" 0 1 "$(line "$SHA" refs/heads/lane)"$'\n'"$(line "$SHA" refs/heads/main)"$'\n'
PROTECTED="refs/heads/trunk" expect "PROTECTED names trunk" 0 1 "$(line "$SHA" refs/heads/trunk)"$'\n'
PROTECTED="refs/heads/trunk" expect "PROTECTED drops main" 0 0 "$(line "$SHA" refs/heads/main)"$'\n'

stamp="$(git -C "$REPO" rev-parse --git-path check-stamp)"
echo "$SHA" > "$REPO/$stamp"
GATE_RC=1 expect "main, stamp for its sha" 0 0 "$(line "$SHA" refs/heads/main)"$'\n'
echo "$ZERO" > "$REPO/$stamp"
expect "main, stamp for another sha" 0 1 "$(line "$SHA" refs/heads/main)"$'\n'
rm -f "$REPO/$stamp"

# The template's check recipe stamps HEAD only on a clean tree, untracked files included.
cp "$REPO_ROOT/templates/Makefile" "$REPO/Makefile"
printf '#!/bin/sh\n' > "$REPO/scripts/changed-areas.sh"
chmod +x "$REPO/scripts/changed-areas.sh"
git -C "$REPO" add -A
git -C "$REPO" commit -q -m "template Makefile"
HEAD_SHA="$(git -C "$REPO" rev-parse HEAD)"
touch "$REPO/untracked"
make -s -C "$REPO" check >/dev/null || fail "check on an untracked file: exited non-zero"
[[ ! -e "$REPO/$stamp" ]] || fail "check stamped a tree with an untracked file"
rm "$REPO/untracked"
make -s -C "$REPO" check >/dev/null || fail "check on a clean tree: exited non-zero"
if [[ "$(cat "$REPO/$stamp" 2>/dev/null)" == "$HEAD_SHA" ]]; then
  log "check stamps HEAD on a clean tree only"
else
  fail "check on a clean tree: no stamp for HEAD"
fi

# A dry run checks nothing, and a commit made while the checks run was not checked: neither gets a stamp.
rm -f "$REPO/$stamp"
make -n -C "$REPO" check >/dev/null || fail "make -n check: exited non-zero"
make -n -C "$REPO" check-all >/dev/null || fail "make -n check-all: exited non-zero"
[[ ! -e "$REPO/$stamp" ]] || fail "a dry run stamped HEAD"
printf '#!/bin/sh\ngit commit -q --allow-empty -m "made during the checks"\n' > "$REPO/scripts/changed-areas.sh"
git -C "$REPO" commit -q -am "a selector that moves HEAD"
make -s -C "$REPO" check >/dev/null || fail "check with a moving HEAD: exited non-zero"
[[ ! -e "$REPO/$stamp" ]] || fail "check stamped a commit made while it ran"
log "check stamps neither a dry run nor a commit made while it ran"

# A red area check fails `make check` and leaves no stamp.
rm -f "$REPO/$stamp"
printf '#!/bin/sh\necho missing\n' > "$REPO/scripts/changed-areas.sh"
git -C "$REPO" commit -q -am "an area with no check target"
if make -s -C "$REPO" check >/dev/null 2>&1; then
  fail "check with a red area: exited zero"
elif [[ -e "$REPO/$stamp" ]]; then
  fail "check with a red area: stamped HEAD"
else
  log "check with a red area fails and stamps nothing"
fi
