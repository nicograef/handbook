#!/usr/bin/env bash
# report-health.sh – daily dead-man health ping for an unattended server
#
# Usage (installed as /usr/local/bin/report-health, run by cron):
#   report-health
#   report-health --check-only                                             # one line per check, no ping
#   DEFAULTS_FILE=/dev/null HEALTH_PING_URL=<heartbeat-url> report-health   # ad-hoc override
#
# What it does:
#   1. Reads HEALTH_PING_URL from /etc/default/report-health (env is the fallback).
#   2. Runs the built-in checks: reboot (no /var/run/reboot-required older than
#      REBOOT_GRACE_DAYS), upgrades (the latest unattended-upgrades run logged no
#      error) and oom (the kernel logged no OOM kill within OOM_WINDOW, beyond
#      kills at a limit set below a user manager).
#   3. Runs the drop-ins in /etc/report-health.d/: each executable regular file
#      named ^[a-z0-9-]+$, in name order, under `timeout 30`. A non-zero exit or
#      a timeout fails it; its first stdout line is the reason. No directory, no drop-ins.
#      A symlink, or a file or directory not owned by the running user or writable
#      by group or other, is skipped.
#   4. All pass → ping the URL once (curl). A failure → log
#      "UNHEALTHY: <name>: <reason>", post those lines to <URL>/fail, exit 1.
#      URL unset → run the checks, ping nothing.
#
# --check-only runs every check and prints "<name>\t<ok|fail>\t<reason>" per check.
# It exits 0 when all pass and 1 otherwise, reads no defaults file and pings nothing.
# Any other argument exits 2.

set -euo pipefail

# ── Configuration (env-var defaults; production paths are the real ones) ──────
DEFAULTS_FILE="${DEFAULTS_FILE:-/etc/default/report-health}"
REBOOT_REQUIRED_FILE="${REBOOT_REQUIRED_FILE:-/var/run/reboot-required}"
REBOOT_GRACE_DAYS="${REBOOT_GRACE_DAYS:-14}"  # a pending reboot fails the check only once its marker is older
UNATTENDED_UPGRADES_LOG="${UNATTENDED_UPGRADES_LOG:-/var/log/unattended-upgrades/unattended-upgrades.log}"
OOM_WINDOW="${OOM_WINDOW:-25 hours ago}"  # slightly over the daily cron interval, so no kill falls between runs
CHECKS_DIR="${CHECKS_DIR:-/etc/report-health.d}"
CHECK_TIMEOUT="${CHECK_TIMEOUT:-30}"  # seconds per drop-in
CHECK_KILL_AFTER="${CHECK_KILL_AFTER:-5}"  # seconds from a timed-out drop-in's TERM to its KILL
# ─────────────────────────────────────────────────────────────────────────────

log() { printf '\n\033[1;34m▸ %s\033[0m\n' "$1"; }

mode=ping
if [[ $# -eq 1 && "$1" == --check-only ]]; then
  mode=check
elif [[ $# -gt 0 ]]; then
  echo "usage: report-health [--check-only]" >&2
  exit 2
fi

HEALTH_PING_URL="${HEALTH_PING_URL:-}"
if [[ "$mode" == ping && -f "$DEFAULTS_FILE" ]]; then
  # shellcheck source=/dev/null
  . "$DEFAULTS_FILE"
fi

# ── Health checks ─────────────────────────────────────────────────────────────
# Each check sets $reason and returns 0 when it passes.
reason=""

# A pending reboot leaves kernel/library updates not yet live; the host still serves, so it fails only past the grace.
# The older of the marker's birth and mtime dates it: package hooks rewrite it without changing its birth.
check_reboot() {
  if [[ ! -e "$REBOOT_REQUIRED_FILE" ]]; then
    reason="no reboot required"
    return 0
  fi
  local born since
  read -r born since < <(stat -c '%W %Y' "$REBOOT_REQUIRED_FILE")
  (( born > 0 && born < since )) && since="$born"
  local age_days=$(( ($(date +%s) - since) / 86400 ))
  if (( age_days >= REBOOT_GRACE_DAYS )); then
    reason="reboot required for $age_days day(s), grace $REBOOT_GRACE_DAYS ($REBOOT_REQUIRED_FILE)"
    return 1
  fi
  reason="reboot required for $age_days day(s), within the $REBOOT_GRACE_DAYS-day grace"
}

# Inspect only the most recent unattended-upgrades run (the block after the last
# "Starting unattended upgrades script" marker) for an error line. Match the
# log's severity field (" ERROR ") and Python tracebacks case-sensitively —
# a substring match would false-alarm on package names like libgpg-error0.
check_upgrades() {
  if [[ ! -f "$UNATTENDED_UPGRADES_LOG" ]]; then
    reason="no unattended-upgrades log"
    return 0
  fi
  local last_run
  if ! last_run="$(awk '
    /Starting unattended upgrades script/ { buf = "" }
    { buf = buf $0 "\n" }
    END { printf "%s", buf }
  ' "$UNATTENDED_UPGRADES_LOG")"; then
    reason="cannot read $UNATTENDED_UPGRADES_LOG"
    return 1
  fi
  if printf '%s' "$last_run" | grep -qE ' ERROR |^Traceback'; then
    reason="last unattended-upgrades run logged an error"
    return 1
  fi
  reason="last unattended-upgrades run logged no error"
}

# An OOM kill leaves no failed unit, yet may have taken every session: guides/maintenance.md#after-an-oom-kill.
# The cgroup counters carry no timestamps, so a bounded journal window is the only reading that dates a kill.
# The kernel logs one `oom-kill:` line per kill, readable by root; systemd repeats a kill for every unit above it.
# A kill at a limit below a user manager (oom_memcg) is a job's own cap at work: the manager and every session survive it.
check_oom() {
  if ! command -v journalctl >/dev/null 2>&1; then
    reason="no journalctl"
    return 0
  fi
  local kills total contained
  # `|| true` absorbs grep's exit 1 on zero matches.
  kills="$(journalctl -k --since "$OOM_WINDOW" --no-pager --quiet 2>/dev/null | grep -F 'oom-kill:' || true)"
  total="$(grep -c . <<<"$kills" || true)"
  contained="$(grep -cE 'oom_memcg=/user\.slice/user-[0-9]+\.slice/user@[0-9]+\.service/' <<<"$kills" || true)"
  if (( total > contained )); then
    reason="the kernel logged $((total - contained)) OOM kill(s) within '$OOM_WINDOW'"
    return 1
  fi
  reason="the kernel logged no OOM kill within '$OOM_WINDOW'"
  if (( contained > 0 )); then
    reason+=", $contained at a limit below a user manager"
  fi
}

failed=0
failures=""
report() { # report <name> <ok|fail> <reason>
  local why="${3//$'\t'/ }"
  if [[ "$mode" == check ]]; then
    printf '%s\t%s\t%s\n' "$1" "$2" "$why"
  elif [[ "$2" == fail ]]; then
    log "UNHEALTHY: $1: $why"
    failures+="UNHEALTHY: $1: $why"$'\n'
  fi
  [[ "$2" == ok ]] || failed=1
}

for name in reboot upgrades oom; do
  if "check_$name"; then report "$name" ok "$reason"; else report "$name" fail "$reason"; fi
done

# Drop-ins run as the caller, root under sudo, so whoever else can write one would gain root.
owned_alone() { # owned_alone <path>: owned by the effective uid, writable by neither group nor other
  local mode
  [[ -O "$1" ]] && mode="$(stat -c %a "$1")" && (( (8#$mode & 8#022) == 0 ))
}

# Name order and the name pattern are byte-wise, whatever the caller's locale.
list_dropins() {
  local LC_ALL=C file
  dropins=()
  if [[ ! -d "$CHECKS_DIR" ]] || ! owned_alone "$CHECKS_DIR"; then return 0; fi
  for file in "$CHECKS_DIR"/*; do
    if [[ ! -L "$file" && -f "$file" && -x "$file" && "${file##*/}" =~ ^[a-z0-9-]+$ ]] && owned_alone "$file"; then
      dropins+=("$file")
    fi
  done
}
list_dropins

out_file="$(mktemp)"
trap 'rm -f "$out_file"' EXIT

for file in "${dropins[@]}"; do
  name="${file##*/}"
  # A KILL after TERM makes timeout exit 137. uutils timeout KILLs only its child, so the group
  # kill reaps what ignored TERM, and a file, unlike a pipe, waits for no survivor.
  timeout -k "$CHECK_KILL_AFTER" "$CHECK_TIMEOUT" "$file" </dev/null >"$out_file" &
  pid=$!
  rc=0
  wait "$pid" || rc=$?
  kill -KILL -- "-$pid" 2>/dev/null || true
  first="$(head -n 1 "$out_file")"
  if [[ "$rc" -eq 0 ]]; then
    report "$name" ok "$first"
  elif [[ "$rc" -eq 124 || "$rc" -eq 137 ]]; then
    report "$name" fail "timed out after ${CHECK_TIMEOUT}s"
  else
    report "$name" fail "${first:-exit $rc}"
  fi
done

if [[ "$mode" == check ]]; then
  exit "$failed"
fi

# ── Ping ──────────────────────────────────────────────────────────────────────
if [[ -z "$HEALTH_PING_URL" ]]; then
  log "HEALTH_PING_URL is unset — no ping attempted."
  exit "$failed"
fi

# A /fail alerts at once with the reasons, where a withheld ping alerts only after the missed window.
if [[ "$failed" -ne 0 ]]; then
  log "Unhealthy — reporting the failure to the heartbeat URL"
  curl -fsS --max-time 10 --retry 3 --data-binary "$failures" "$HEALTH_PING_URL/fail" >/dev/null || true
  exit 1
fi

log "Healthy — pinging the heartbeat URL"
curl -fsS --max-time 10 --retry 3 "$HEALTH_PING_URL" >/dev/null
