#!/usr/bin/env bash
# test-report-health.sh – fixture test for scripts/report-health.sh.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

SCRIPT="$REPO_ROOT/scripts/report-health.sh"
mkdir -p "$FIX/bin"

CALLS="$FIX/curl-calls"
JOURNAL="$FIX/journal"
OUT="$FIX/stdout"
ERR="$FIX/stderr"
URL="https://example.com/heartbeat-secret"

# Only the kernel's lines (-k) are the journal fixture; every other unit's lines stay out.
cat > "$FIX/bin/journalctl" <<EOF
#!/usr/bin/env bash
if [[ " \$* " == *" -k "* ]]; then cat "$JOURNAL" 2>/dev/null || true; fi
EOF
cat > "$FIX/bin/curl" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$CALLS"
EOF
chmod +x "$FIX/bin/journalctl" "$FIX/bin/curl"
export PATH="$FIX/bin:$PATH"

unset HEALTH_PING_URL
export DEFAULTS_FILE="$FIX/defaults"
export REBOOT_REQUIRED_FILE="$FIX/reboot-required"
export UNATTENDED_UPGRADES_LOG="$FIX/unattended-upgrades.log"
export CHECKS_DIR="$FIX/checks"
export CHECK_TIMEOUT=1
export CHECK_KILL_AFTER=1

echo "HEALTH_PING_URL=\"$URL\"" > "$DEFAULTS_FILE"
cat > "$UNATTENDED_UPGRADES_LOG" <<'EOF'
2026-01-01 06:00:00,000 INFO Starting unattended upgrades script
2026-01-01 06:00:01,000 INFO Packages that will be upgraded: libgpg-error0
EOF
: > "$JOURNAL"

run() { # run [args...]; sets rc, stdout in $OUT, stderr in $ERR
  : > "$CALLS"
  rc=0
  bash "$SCRIPT" "$@" > "$OUT" 2> "$ERR" || rc=$?
}

pinged() { grep -qF "$URL" "$CALLS"; }

expect_ping() { # expect_ping <label>
  if [[ "$rc" -eq 0 ]] && pinged; then log "$1 -> exit 0, ping sent"; else fail "$1: rc $rc, curl calls: $(cat "$CALLS")"; fi
}

expect_no_ping() { # expect_no_ping <rc> <label>
  if [[ "$rc" -eq "$1" && ! -s "$CALLS" ]]; then
    log "$2 -> exit $1, no ping"
  else
    fail "$2: expected exit $1 and no curl, got rc $rc, curl calls: $(cat "$CALLS")"
  fi
}

expect_fail_ping() { # expect_fail_ping <label> <reason>: exit 1, one curl to <URL>/fail carrying the reason
  if [[ "$rc" -eq 1 && "$(grep -cF "$URL" "$CALLS")" -eq 1 ]] && grep -qF "$URL/fail" "$CALLS" && grep -qF "$2" "$CALLS"; then
    log "$1 -> exit 1, /fail sent with '$2'"
  else
    fail "$1: expected exit 1 and one /fail carrying '$2', got rc $rc, curl calls: $(cat "$CALLS")"
  fi
}

expect_log() { # expect_log <label> <text>
  if grep -qF "$2" "$OUT"; then log "$1 -> logs '$2'"; else fail "$1: no '$2' in: $(cat "$OUT")"; fi
}

# Explicit modes: report-health skips a drop-in or directory that group or other can write.
dropin() { # dropin <name> <body>; an executable drop-in, mode 755
  mkdir -p "$CHECKS_DIR"
  chmod 755 "$CHECKS_DIR"
  printf '#!/usr/bin/env bash\n%s\n' "$2" > "$CHECKS_DIR/$1"
  chmod 755 "$CHECKS_DIR/$1"
}

# 1. Without the drop-in directory, the ping form runs the built-in checks only.
run
expect_ping "healthy, no directory"

touch "$REBOOT_REQUIRED_FILE"
run
expect_ping "reboot required within the grace"
touch -d "15 days ago" "$REBOOT_REQUIRED_FILE"
run
expect_fail_ping "reboot required past the grace" "UNHEALTHY: reboot: reboot required for 15 day(s)"
rm "$REBOOT_REQUIRED_FILE"

echo "2026-01-01 06:00:02,000 ERROR Installing the upgrades failed!" >> "$UNATTENDED_UPGRADES_LOG"
run
expect_fail_ping "unattended-upgrades error" "UNHEALTHY: upgrades:"
expect_log "unattended-upgrades error" "UNHEALTHY: upgrades:"
echo "2026-01-02 06:00:00,000 INFO Starting unattended upgrades script" >> "$UNATTENDED_UPGRADES_LOG"
run
expect_ping "error in an earlier upgrades run only"

kill_line() { # kill_line <constraint> <oom_memcg or global_oom>: the kernel's summary line of one OOM kill
  echo "kernel: oom-kill:constraint=$1,nodemask=(null),cpuset=/,mems_allowed=0,$2,task_memcg=/user.slice/user-1000.slice/user@1000.service/app.slice/tmux-spawn-1.scope,task=node,pid=1234,uid=1000"
}

kill_line CONSTRAINT_NONE global_oom > "$JOURNAL"
run
expect_fail_ping "host-wide OOM kill" "UNHEALTHY: oom:"
expect_log "host-wide OOM kill" "UNHEALTHY: oom:"

kill_line CONSTRAINT_MEMCG oom_memcg=/user.slice/user-1000.slice/user@1000.service > "$JOURNAL"
run
expect_fail_ping "OOM kill at the user manager's limit" "UNHEALTHY: oom:"

kill_line CONSTRAINT_MEMCG oom_memcg=/user.slice/user-1000.slice/user@1000.service/jobs.slice/run-p1.scope > "$JOURNAL"
run
expect_ping "OOM kill at a job's own limit below the user manager"
: > "$JOURNAL"

DEFAULTS_FILE="$FIX/absent" run
expect_no_ping 0 "URL unset"

# 2. A passing drop-in lets the ping go.
dropin disk-free 'echo "12% used"'
run
expect_ping "passing drop-in"

# 3. A failing drop-in sends /fail and logs its name and first stdout line.
dropin queue-depth 'echo "queue at 900"; echo "second line"; exit 1'
run
expect_fail_ping "failing drop-in" "UNHEALTHY: queue-depth: queue at 900"
expect_log "failing drop-in" "UNHEALTHY: queue-depth: queue at 900"
if grep -qF "second line" "$OUT"; then fail "failing drop-in: reason holds more than the first line"; fi

# 4. A non-executable file, a name outside ^[a-z0-9-]+$, a symlink and a
#    group- or world-writable file are skipped; a writable directory runs no drop-in.
rm "$CHECKS_DIR/queue-depth"
printf '#!/usr/bin/env bash\nexit 1\n' > "$CHECKS_DIR/not-executable"
chmod 644 "$CHECKS_DIR/not-executable"
dropin check.sh 'exit 1'
dropin Upper 'exit 1'
mkdir -p "$CHECKS_DIR/subdir"
run
expect_ping "non-executable, bad names, subdirectory"

utf8="$(locale -a 2>/dev/null | grep -ixE 'en_GB\.utf-?8' | head -n 1 || true)"
utf8="${utf8:-C.UTF-8}"
dropin café 'exit 1'
LANG="$utf8" LC_ALL="$utf8" run
expect_ping "non-ASCII name under $utf8"
rm "$CHECKS_DIR/café"

printf '#!/usr/bin/env bash\nexit 1\n' > "$FIX/link-target"
chmod 755 "$FIX/link-target"
ln -s "$FIX/link-target" "$CHECKS_DIR/linked"
run
expect_ping "symlinked drop-in"
rm "$CHECKS_DIR/linked"

for mode in 775 757; do
  dropin writable 'exit 1'
  chmod "$mode" "$CHECKS_DIR/writable"
  run
  expect_ping "drop-in with mode $mode"
  rm "$CHECKS_DIR/writable"
done

dropin queue-depth 'echo "queue at 900"; exit 1'
for mode in 775 757; do
  chmod "$mode" "$CHECKS_DIR"
  run --check-only
  if [[ "$rc" -eq 0 && "$(cut -f1 "$OUT" | tr '\n' ' ')" == "reboot upgrades oom " ]]; then
    log "directory with mode $mode -> no drop-in runs"
  else
    fail "directory with mode $mode: rc $rc: $(cat "$OUT")"
  fi
done
chmod 755 "$CHECKS_DIR"

# 5. --check-only prints one line per check in name order, calls no curl, prints no URL.
dropin a-first 'exit 0'
export HEALTH_PING_URL="$URL"
run --check-only
expect_no_ping 1 "--check-only with a failing drop-in"
# The built-ins' reason wording is no contract; a drop-in's first stdout line is.
expected="$(printf '%s\n' "reboot	ok" "upgrades	ok" "oom	ok" "a-first	ok" "disk-free	ok" "queue-depth	fail")"
if [[ "$(cut -f1,2 "$OUT")" == "$expected" ]]; then
  log "--check-only -> one tab line per built-in and drop-in"
else
  fail "--check-only: expected:"$'\n'"$expected"$'\n'"got:"$'\n'"$(cat "$OUT")"
fi
expected="$(printf '%s\n' "a-first	ok	" "disk-free	ok	12% used" "queue-depth	fail	queue at 900")"
if [[ "$(tail -n 3 "$OUT")" == "$expected" ]]; then
  log "--check-only -> a drop-in's first stdout line as its reason"
else
  fail "--check-only drop-in reasons: expected:"$'\n'"$expected"$'\n'"got:"$'\n'"$(cat "$OUT")"
fi
if grep -qF "$URL" "$OUT" "$ERR"; then fail "--check-only printed the URL"; else log "--check-only -> no URL"; fi

rm "$CHECKS_DIR/queue-depth"
echo "exit 3" > "$FIX/defaults-exits"
DEFAULTS_FILE="$FIX/defaults-exits" run --check-only
expect_no_ping 0 "--check-only, all pass, defaults file unread"

touch -d "15 days ago" "$REBOOT_REQUIRED_FILE"
run --check-only
expect_no_ping 1 "--check-only, built-in fails"
if grep -q $'^reboot\tfail\t' "$OUT"; then log "--check-only -> reboot fail line"; else fail "--check-only: no reboot fail line: $(cat "$OUT")"; fi
rm "$REBOOT_REQUIRED_FILE"
unset HEALTH_PING_URL

# 6. A hung drop-in fails at the timeout.
dropin hung 'sleep 30'
start=$SECONDS
run --check-only
elapsed=$((SECONDS - start))
if [[ "$rc" -eq 1 && "$elapsed" -lt 10 ]] && grep -qx $'hung\tfail\ttimed out after 1s' "$OUT"; then
  log "hung drop-in -> fails at the timeout"
else
  fail "hung drop-in: rc $rc after ${elapsed}s: $(cat "$OUT")"
fi
run
expect_fail_ping "hung drop-in, ping" "timed out"
expect_log "hung drop-in, ping" "UNHEALTHY: hung: timed out after 1s"
rm "$CHECKS_DIR/hung"

# The odd sleep length marks the drop-in's child, so a survivor of the KILL shows in pgrep.
dropin stubborn 'echo "partial"; trap "" TERM; sleep 47.5'
start=$SECONDS
run --check-only
elapsed=$((SECONDS - start))
if [[ "$rc" -eq 1 && "$elapsed" -lt 15 ]] && grep -qx $'stubborn\tfail\ttimed out after 1s' "$OUT"; then
  log "drop-in ignoring TERM -> KILLed, fails at the timeout"
else
  fail "drop-in ignoring TERM: rc $rc after ${elapsed}s: $(cat "$OUT")"
fi
if pgrep -f '^sleep 47\.5$' >/dev/null; then
  fail "drop-in ignoring TERM: its child survived"
  pkill -f '^sleep 47\.5$' || true
else
  log "drop-in ignoring TERM -> no process left behind"
fi
rm "$CHECKS_DIR/stubborn"

# 7. Any other argument exits 2.
for args in "--bogus" "--check-only extra"; do
  # shellcheck disable=SC2086 # split on purpose: each case is an argument list
  run $args
  expect_no_ping 2 "argument '$args'"
done
