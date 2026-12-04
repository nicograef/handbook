#!/usr/bin/env bash
# host-audit.sh – read-only audit of the state setup-server.sh leaves on a host
#
# Usage (on the server; it expects the Configuration setup-server.sh recorded in /etc/handbook-host.env):
#   curl -fsSL https://raw.githubusercontent.com/nicograef/handbook/main/scripts/host-audit.sh -o host-audit.sh
#   sudo bash host-audit.sh | tee "audit-$(hostname)-$(date +%F).txt"
#   sudo EXTRA_UFW_PORTS= bash host-audit.sh   # a passed value overrides the recorded one
#
# What it does:
#   1. Prints one verdict per check: ok, FAIL or note, with what was expected and what was read.
#   2. Prints the raw reading beneath where a human judges it: authorized keys, login users, listeners.
#   3. Exits 1 if any check FAILs. Changes nothing. Prints key fingerprints and forced
#      commands, never a key blob or a secret value.
#   4. Expects /etc/handbook-role to say HOST_ROLE. On a prod host, credentials, private keys
#      and toolchains in USERNAME's home or /usr/local FAIL; on a dev host they are notes.
#   Without root, the checks that need it print "needs root" notes instead of verdicts.

# No -e: a failing reading is a verdict, not a reason to stop the audit.
set -u

# ── Recorded configuration ──────────────────────────────────────────────────
# setup-server.sh holds an identical copy from HOST_CONFIG_PATTERN to the function's end; check-repo compares them.
# Each Configuration key setup-server.sh records, and the pattern its value must match.
declare -A HOST_CONFIG_PATTERN=(
  [USERNAME]='^[a-z_][a-z0-9_-]*$'
  [EXTRA_UFW_PORTS]='^[A-Za-z0-9/: ]*$'
  [HOST_ROLE]='^(prod|dev)$'
  [SWAP_SIZE_GB]='^(auto|[0-9]+)$'
  [SYSTEM_LOCALE]='^[A-Za-z0-9_.@-]+$'
  [EXTRA_LOCALES]='^[A-Za-z0-9_.@ -]*$'
  [PASSWORDLESS_SUDO]='^(true|false)$'
  [INSTALL_DOCKER]='^(true|false)$'
)
# read_host_config <file> — give each value <file> records to its variable unless the environment set it.
# Parsed, never sourced: every line is KEY=<printf %q value> with a known KEY and a value its pattern takes.
read_host_config() {
  local file="$1" line key value
  local -a order=()
  local -A found=()
  HOST_CONFIG_USED="" HOST_CONFIG_ERROR=""
  [[ -e "$file" ]] || return 0
  if [[ ! -r "$file" ]]; then HOST_CONFIG_ERROR="cannot read $file"; return 1; fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    key="" value=""
    if [[ "$line" =~ ^([A-Z_]+)=(.*)$ ]]; then key="${BASH_REMATCH[1]}" value="${BASH_REMATCH[2]}"; fi
    if [[ "$value" == "''" ]]; then value=""; else value="${value//\\ / }"; fi
    if [[ -z "$key" || ! -v "HOST_CONFIG_PATTERN[$key]" || "$(printf '%s=%q' "$key" "$value")" != "$line" \
          || ! "$value" =~ ${HOST_CONFIG_PATTERN[$key]} ]]; then
      HOST_CONFIG_ERROR="$file: $(printf '%q' "$line") is not a recorded Configuration value; fix that line"
      return 1
    fi
    [[ -v "found[$key]" ]] || order+=("$key")
    found[$key]="$value"
  done <"$file"
  for key in "${order[@]}"; do
    # EXTRA_UFW_PORTS alone counts a set empty value as set, as its ${VAR-default} does.
    [[ -n "${!key-}" || ( "$key" == EXTRA_UFW_PORTS && -v EXTRA_UFW_PORTS ) ]] && continue
    printf -v "$key" '%s' "${found[$key]}"
    HOST_CONFIG_USED+="${HOST_CONFIG_USED:+ }$key=$(printf '%q' "${found[$key]}")"
  done
}
HOST_CONFIG_FILE="${HOST_CONFIG_FILE:-/etc/handbook-host.env}"  # where a run records the keys above; a fixture dry run points it elsewhere
read_host_config "$HOST_CONFIG_FILE"

# ── Configuration ────────────────────────────────────────────────────────────
# A value the environment leaves unset comes from the recorded configuration, then from the default here.
USERNAME="${USERNAME:-nico}"
EXTRA_UFW_PORTS="${EXTRA_UFW_PORTS-80/tcp 443/tcp}"  # space-separated; empty expects only SSH
SWAP_SIZE_GB="${SWAP_SIZE_GB:-auto}"                # "0" expects no swap
SYSTEM_LOCALE="${SYSTEM_LOCALE:-en_US.UTF-8}"       # the system's LANG
EXTRA_LOCALES="${EXTRA_LOCALES:-en_GB.UTF-8}"       # space-separated; each expected generated
HOST_ROLE="${HOST_ROLE:-prod}"                      # "prod" or "dev"; expected in /etc/handbook-role
INSTALL_DOCKER="${INSTALL_DOCKER:-true}"           # "false" expects no running Docker
# ─────────────────────────────────────────────────────────────────────────────

usage() {
  printf 'usage: [HOST_ROLE=prod|dev] bash %s; the header lists every Configuration value\n' "$0" >&2
}

case "$HOST_ROLE" in
  prod|dev) ;;
  *) printf 'ERROR: HOST_ROLE is %s, not prod or dev\n' "${HOST_ROLE:-empty}" >&2; usage; exit 2 ;;
esac

fails=0

section() { printf '\n== %s\n' "$1"; }

# verdict <ok|FAIL|note> <check> <expected and read>
verdict() {
  [[ "$1" == FAIL ]] && fails=$((fails + 1))
  printf '%-4s  %s: %s\n' "$1" "$2" "$3"
}

raw() { sed 's/^/        /'; }

is_root() { [[ $EUID -eq 0 ]]; }

# needs_root <check> — true as root, else prints the skip note.
needs_root() {
  is_root && return 0
  verdict note "$1" "needs root"
  return 1
}

# apt_value <key> — the last value apt-config holds for <key>, unquoted.
apt_value() {
  apt-config dump 2>/dev/null \
    | awk -v k="$1" '$1 == k { v = $2 } END { gsub(/[";]/, "", v); print v }'
}

# elide_keys prints authorized_keys lines without comments and with every key blob elided.
elide_keys() {
  grep -Ev '^[[:space:]]*(#|$)' "$1" \
    | sed -E 's/(^|[[:space:]])((ssh|ecdsa|sk)-[^[:space:]]+)[[:space:]]+[A-Za-z0-9+\/=]{40,}/\1<\2 key>/' \
    | sed -E 's/[A-Za-z0-9+\/]{60,}={0,2}/<blob>/g'
}

section "host"
echo "$(hostname) $(date -u +%FT%TZ) $(awk -F= '$1 == "PRETTY_NAME" { gsub(/"/, "", $2); print $2 }' /etc/os-release)"
is_root && echo "running as root" || echo "running as $(id -un), not root: root-only checks print notes"
if [[ -n "$HOST_CONFIG_ERROR" ]]; then
  verdict FAIL "recorded configuration" "$HOST_CONFIG_ERROR"
elif [[ ! -e "$HOST_CONFIG_FILE" ]]; then
  verdict FAIL "recorded configuration" "expected $HOST_CONFIG_FILE, read no file: rerun setup-server.sh to record it"
else
  verdict ok "recorded configuration" "expected $HOST_CONFIG_FILE, read it; used ${HOST_CONFIG_USED:-no value, the environment set each}"
fi
echo "expected: USERNAME=$USERNAME EXTRA_UFW_PORTS='$EXTRA_UFW_PORTS' SWAP_SIZE_GB=$SWAP_SIZE_GB SYSTEM_LOCALE=$SYSTEM_LOCALE EXTRA_LOCALES='$EXTRA_LOCALES' HOST_ROLE=$HOST_ROLE INSTALL_DOCKER=$INSTALL_DOCKER"

section "sshd effective config"
if needs_root "sshd -T"; then
  if sshd_out="$(sshd -T 2>&1)"; then
    for pair in passwordauthentication:no kbdinteractiveauthentication:no permitrootlogin:no pubkeyauthentication:yes; do
      key="${pair%%:*}" want="${pair#*:}"
      got="$(awk -v k="$key" '$1 == k { print $2 }' <<<"$sshd_out")"
      [[ "$got" == "$want" ]] && v=ok || v=FAIL
      verdict "$v" "sshd $key" "expected $want, read ${got:-unset}"
    done
  else
    verdict FAIL "sshd -T" "expected the effective config, read: $(head -1 <<<"$sshd_out")"
  fi
fi

section "root account"
if needs_root "root password"; then
  status="$(passwd -S root 2>/dev/null | awk '{ print $2 }')"
  case "$status" in
    L)  verdict ok "root password" "expected L (locked), read L" ;;
    NP) verdict FAIL "root password" "expected L (locked), read NP: an empty password lets any local session su to root; run passwd -l root" ;;
    *)  verdict FAIL "root password" "expected L (locked), read ${status:-nothing}: setup-server.sh locks it; run passwd -l root" ;;
  esac
fi

section "login users"
if id "$USERNAME" >/dev/null 2>&1; then
  groups=" $(id -nG "$USERNAME" | xargs) "
  missing=""
  want_groups="sudo"
  [[ "$INSTALL_DOCKER" == true ]] && want_groups+=" docker"
  for g in $want_groups; do [[ "$groups" == *" $g "* ]] || missing+=" $g"; done
  if [[ -z "$missing" ]]; then
    verdict ok "user $USERNAME" "expected to exist in groups $want_groups, read${groups% }"
  else
    verdict FAIL "user $USERNAME" "expected groups $want_groups, missing$missing"
  fi
else
  verdict FAIL "user $USERNAME" "expected to exist, read no such user"
fi
if needs_root "sudo for $USERNAME"; then
  if grep -qs 'NOPASSWD' "/etc/sudoers.d/$USERNAME"; then
    verdict note "sudo for $USERNAME" "passwordless (PASSWORDLESS_SUDO=true in setup-server.sh)"
  elif [[ "$(passwd -S "$USERNAME" 2>/dev/null | awk '{ print $2 }')" == P ]]; then
    verdict ok "sudo for $USERNAME" "expected password-prompted, read a password set"
  else
    verdict FAIL "sudo for $USERNAME" "expected a password or NOPASSWD, read neither: sudo cannot be used"
  fi
fi
verdict note "login users" "every account whose shell can log in; judge each"
getent passwd | awk -F: '$7 !~ /(nologin|false|sync)$/ { print $1, $3, $7 }' | raw

section "authorized keys"
user_keys="/home/$USERNAME/.ssh/authorized_keys"
if needs_root "authorized keys"; then
  count="$(ssh-keygen -lf "$user_keys" 2>/dev/null | wc -l)"
  if (( count > 0 )); then
    verdict ok "keys of $USERNAME" "expected at least one key, read $count"
  else
    verdict FAIL "keys of $USERNAME" "expected at least one key in $user_keys, read none"
  fi
  modes="$(stat -c '%a %U' "/home/$USERNAME/.ssh" "$user_keys" 2>/dev/null | paste -sd ' ')"
  if [[ "$modes" == "700 $USERNAME 600 $USERNAME" ]]; then
    verdict ok "key file modes" "expected 700 and 600 owned by $USERNAME, read $modes"
  else
    verdict FAIL "key file modes" "expected 700 and 600 owned by $USERNAME, read ${modes:-nothing}"
  fi
  verdict note "authorized keys" "fingerprints, then each line with its key blob elided; judge each"
  for file in /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys; do
    [[ -f "$file" ]] || continue
    {
      echo "-- $file"
      ssh-keygen -lf "$file" 2>&1
      elide_keys "$file"
    } | raw
  done
fi

section "firewall (ufw)"
if needs_root "ufw"; then
  ufw_out="$(ufw status verbose 2>&1)"
  enabled="$(systemctl is-enabled ufw 2>/dev/null)"
  if grep -q '^Status: active' <<<"$ufw_out" && [[ "$enabled" == enabled ]]; then
    verdict ok "ufw" "expected active and enabled, read active and $enabled"
  else
    verdict FAIL "ufw" "expected active and enabled, read $(grep '^Status:' <<<"$ufw_out" | head -1) and ${enabled:-unknown}"
  fi
  if grep -q 'Default: deny (incoming)' <<<"$ufw_out"; then
    verdict ok "ufw default" "expected deny (incoming), read deny (incoming)"
  else
    verdict FAIL "ufw default" "expected deny (incoming), read $(grep '^Default:' <<<"$ufw_out")"
  fi
  rules="$(awk 'seen && NF { i = ($2 == "(v6)") ? 3 : 2; print $1, $i, $(i + 1) } /^--/ { seen = 1 }' <<<"$ufw_out" | sort -u)"
  expected="22/tcp LIMIT IN"
  for port in $EXTRA_UFW_PORTS; do expected+=$'\n'"$port ALLOW IN"; done
  missing="$(comm -13 <(printf '%s\n' "$rules") <(sort -u <<<"$expected") | paste -sd ',')"
  extra="$(comm -23 <(printf '%s\n' "$rules") <(sort -u <<<"$expected") | paste -sd ',')"
  if [[ -z "$missing" && -z "$extra" ]]; then
    verdict ok "ufw rules" "expected $(paste -sd ',' <<<"$expected"), read the same"
  else
    verdict FAIL "ufw rules" "missing: ${missing:-none}; not in EXTRA_UFW_PORTS: ${extra:-none}; remove one with sudo ufw delete allow <port>"
    printf '%s\n' "$rules" | raw
  fi
fi

section "listening TCP sockets"
# Docker-published ports bypass UFW, so EXTRA_UFW_PORTS, not the ufw rules, says what may listen publicly.
allowed=" 22 "
for port in $EXTRA_UFW_PORTS; do
  [[ "$port" == */udp || "$allowed" == *" ${port%%/*} "* ]] || allowed+="${port%%/*} "
done
ss_flags=(-Htln)
is_root && ss_flags+=(-p)
public="$(ss "${ss_flags[@]}" | awk '{
  addr = $4; port = addr; sub(/.*:/, "", port); sub(/:[^:]*$/, "", addr)
  gsub(/[][]/, "", addr); sub(/%.*/, "", addr)
  if (addr ~ /^127\./ || addr == "::1" || addr ~ /^::ffff:127\./) next
  print port, $4 ($6 == "" ? "" : " " $6)
}')"
bad="$(awk -v ok="$allowed" 'index(ok, " " $1 " ") == 0 { print $1 }' <<<"$public" | sort -un | paste -sd ' ')"
read_ports="$(awk '{ print $1 }' <<<"$public" | sort -un | paste -sd ' ')"
if [[ -z "$bad" ]]; then
  verdict ok "public ports" "expected only${allowed% }, read ${read_ports:-none}"
else
  verdict FAIL "public ports" "expected only${allowed% }, read $read_ports; bind $bad to loopback or close it"
fi
[[ -n "$public" ]] && cut -d' ' -f2- <<<"$public" | raw

section "fail2ban"
state="$(systemctl is-active fail2ban 2>/dev/null)"
[[ "$state" == active ]] && v=ok || v=FAIL
verdict "$v" "fail2ban" "expected active, read ${state:-unknown}"
if needs_root "fail2ban sshd jail"; then
  match="$(fail2ban-client get sshd journalmatch 2>&1 | grep -v '^Current match filter:' | paste -sd ' ')"
  missing=""
  for token in _SYSTEMD_UNIT=ssh.service _COMM=sshd _COMM=sshd-session; do
    [[ " $match " == *" $token "* ]] || missing+=" $token"
  done
  if [[ -z "$missing" ]]; then
    verdict ok "sshd journalmatch" "expected ssh.service, sshd and sshd-session, read $match"
  else
    verdict FAIL "sshd journalmatch" "missing$missing, read ${match:-nothing}"
  fi
  limits="$(fail2ban-client get sshd maxretry 2>/dev/null) $(fail2ban-client get sshd bantime 2>/dev/null)"
  [[ "$limits" == "5 3600" ]] && v=ok || v=FAIL
  verdict "$v" "sshd maxretry bantime" "expected 5 3600, read $limits"
fi

section "docker"
if [[ "$INSTALL_DOCKER" != true ]]; then
  # Docker-published ports bypass ufw, so a daemon nobody asked for is a FAIL, not a note.
  state="$(systemctl is-active docker 2>/dev/null)"
  if ! command -v docker >/dev/null; then
    verdict ok "docker" "expected absent (INSTALL_DOCKER=false), read no docker binary"
  elif [[ "$state" == active ]]; then
    verdict FAIL "docker" "expected absent or inactive (INSTALL_DOCKER=false), read active; stop it with sudo systemctl disable --now docker.socket docker containerd"
  else
    verdict ok "docker" "expected absent or inactive (INSTALL_DOCKER=false), read installed and ${state:-unknown}"
  fi
elif ! command -v docker >/dev/null; then
  verdict FAIL "docker" "expected installed, read no docker binary"
else
  state="$(systemctl is-active docker 2>/dev/null)"
  [[ "$state" == active ]] && v=ok || v=FAIL
  verdict "$v" "docker" "expected active, read ${state:-unknown}"
  conf=/etc/docker/daemon.json
  if [[ ! -f "$conf" ]]; then
    verdict FAIL "docker log rotation" "expected $conf with json-file 10m x 3, read no file: container logs grow unbounded"
  elif ! command -v jq >/dev/null; then
    verdict note "docker log rotation" "jq missing, cannot parse $conf"
  else
    rot="$(jq -r '[."log-driver" // "unset", ."log-opts"."max-size" // "unset", ."log-opts"."max-file" // "unset"] | join(" ")' "$conf" 2>&1)"
    case "$rot" in
      "json-file 10m 3") verdict ok "docker log rotation" "expected json-file 10m 3, read $rot" ;;
      journald*)         verdict note "docker log rotation" "expected json-file 10m 3, read journald: journald's retention bounds container logs" ;;
      *)                 verdict FAIL "docker log rotation" "expected json-file 10m 3, read $rot"; raw <"$conf" ;;
    esac
    if ! ip -4 route get 1.1.1.1 >/dev/null 2>&1; then
      v6="$(jq -r '[.ipv6, ."fixed-cidr-v6" != null, ."default-network-opts".bridge."com.docker.network.enable_ipv4"] | map(tostring) | join(" ")' "$conf" 2>&1)"
      [[ "$v6" == "true true false" ]] && v=ok || v=FAIL
      verdict "$v" "docker IPv6-only networking" "no IPv4 route; expected ipv6, fixed-cidr-v6 and IPv4 off as true true false, read $v6"
    fi
    if running="$(docker info --format '{{.LoggingDriver}}' 2>/dev/null)"; then
      want="$(jq -r '."log-driver" // "json-file"' "$conf")"
      [[ "$running" == "$want" ]] && v=ok || v=FAIL
      verdict "$v" "docker running log driver" "expected $want as configured, read $running"
    else
      needs_root "docker running log driver" && verdict FAIL "docker running log driver" "docker info failed"
    fi
  fi
fi

section "unattended upgrades"
pkg="$(dpkg-query -W -f='${Status}' unattended-upgrades 2>/dev/null)"
[[ "$pkg" == "install ok installed" ]] && v=ok || v=FAIL
verdict "$v" "unattended-upgrades package" "expected installed, read ${pkg:-not installed}"
periodic="$(apt_value APT::Periodic::Update-Package-Lists) $(apt_value APT::Periodic::Unattended-Upgrade)"
[[ "$periodic" == "1 1" ]] && v=ok || v=FAIL
verdict "$v" "APT::Periodic" "expected Update-Package-Lists and Unattended-Upgrade 1 1, read $periodic"
reboot="$(apt_value Unattended-Upgrade::Automatic-Reboot)"
if [[ -z "$reboot" || "$reboot" == false ]]; then
  verdict ok "Automatic-Reboot" "expected unset or false (reboots stay manual), read ${reboot:-unset}"
else
  verdict FAIL "Automatic-Reboot" "expected unset or false (reboots stay manual), read $reboot"
fi
origins="$(apt-config dump 2>/dev/null | grep -E '^Unattended-Upgrade::(Origins-Pattern|Allowed-Origins):: ')"
if grep -qi security <<<"$origins"; then
  verdict ok "upgrade origins" "expected a security origin, read one"
else
  verdict FAIL "upgrade origins" "expected a security origin, read none"
  [[ -n "$origins" ]] && raw <<<"$origins"
fi
timers="$(systemctl is-active apt-daily.timer apt-daily-upgrade.timer 2>/dev/null | paste -sd ' ')"
[[ "$timers" == "active active" ]] && v=ok || v=FAIL
verdict "$v" "apt-daily timers" "expected apt-daily and apt-daily-upgrade active active, read $timers"
if command -v needrestart >/dev/null || [[ -x /usr/sbin/needrestart ]]; then
  verdict note "needrestart" "installed"
else
  verdict note "needrestart" "not installed; setup-server.sh does not install it"
fi

section "memory"
swaps="$(awk 'NR > 1 { printf "%s %d MB\n", $1, $3 / 1024 }' /proc/swaps)"
if [[ "$SWAP_SIZE_GB" == 0 ]]; then
  if [[ -z "$swaps" ]]; then verdict ok "swap" "expected none (SWAP_SIZE_GB=0), read none"
  else verdict note "swap" "expected none (SWAP_SIZE_GB=0), read $(paste -sd ',' <<<"$swaps")"; fi
elif [[ -z "$swaps" ]]; then
  verdict FAIL "swap" "expected one swap row, read none: the OOM killer is the only reclaim path"
else
  verdict ok "swap" "expected one swap row, read $(paste -sd ',' <<<"$swaps")"
fi
if grep -q '^/swapfile ' /proc/swaps; then
  grep -qs '^/swapfile ' /etc/fstab && v=ok || v=FAIL
  verdict "$v" "swap in fstab" "expected /swapfile in /etc/fstab, $([[ $v == ok ]] && echo found || echo 'read none: swap is gone after a reboot')"
fi
if [[ "$(findmnt -no FSTYPE /tmp 2>/dev/null)" == tmpfs ]]; then
  verdict note "/tmp" "tmpfs: everything written there is RAM; for build or agent workloads mask tmp.mount"
fi

section "locales"
lang="$(awk -F= '$1 == "LANG" { gsub(/"/, "", $2); print $2 }' /etc/default/locale 2>/dev/null)"
[[ "$lang" == "$SYSTEM_LOCALE" ]] && v=ok || v=FAIL
verdict "$v" "system LANG" "expected $SYSTEM_LOCALE in /etc/default/locale, read ${lang:-none}"
generated="$(locale -a 2>/dev/null)"
for loc in $SYSTEM_LOCALE $EXTRA_LOCALES; do
  grep -qxF "${loc%%.*}.utf8" <<<"$generated" && v=ok || v=FAIL
  verdict "$v" "locale $loc" "expected generated, $([[ $v == ok ]] && echo found || echo 'read none: perl tools warn when a client forwards it')"
done

section "health ping"
[[ -x /usr/local/bin/report-health ]] && v=ok || v=FAIL
verdict "$v" "report-health script" "expected /usr/local/bin/report-health executable, $([[ $v == ok ]] && echo found || echo 'read none')"
cron_line="0 6 * * * root /usr/local/bin/report-health"
grep -qsxF "$cron_line" /etc/cron.d/report-health && v=ok || v=FAIL
verdict "$v" "report-health cron" "expected '$cron_line' in /etc/cron.d/report-health, $([[ $v == ok ]] && echo found || echo 'read none')"
state="$(systemctl is-active cron 2>/dev/null)"
[[ "$state" == active ]] && v=ok || v=FAIL
verdict "$v" "cron" "expected active, read ${state:-unknown}"
defaults=/etc/default/report-health
if [[ ! -f "$defaults" ]]; then
  verdict note "health ping URL" "no $defaults: the daily check runs, nothing pings"
else
  mode="$(stat -c '%a %U' "$defaults")"
  if [[ "$mode" != "600 root" ]]; then
    verdict FAIL "health ping URL" "expected $defaults 600 root (the URL is a secret), read $mode"
  elif needs_root "health ping URL"; then
    if grep -q '^HEALTH_PING_URL="[^"]' "$defaults"; then
      verdict ok "health ping URL" "expected set in a 600 root file, read set (value not printed)"
    else
      verdict note "health ping URL" "$defaults holds no HEALTH_PING_URL: nothing pings"
    fi
  fi
fi

section "lingering"
[[ -f "/var/lib/systemd/linger/$USERNAME" ]] && v=ok || v=FAIL
verdict "$v" "linger for $USERNAME" "expected Linger=yes, read $([[ $v == ok ]] && echo yes || echo no)"

section "role"
role_file=/etc/handbook-role
if [[ ! -f "$role_file" ]]; then
  verdict FAIL "host role" "expected $HOST_ROLE in $role_file, read no file: rerun setup-server.sh with HOST_ROLE=$HOST_ROLE"
else
  role="$(tr -d '[:space:]' <"$role_file")"
  [[ "$role" == "$HOST_ROLE" ]] && v=ok || v=FAIL
  verdict "$v" "host role" "expected $HOST_ROLE in $role_file, read ${role:-nothing}"
fi

section "dev residue"
# residue <check> <present?> <reading>: a prod host FAILs on it, a dev host notes it.
residue() {
  if [[ "$2" == no ]]; then
    verdict ok "$1" "expected absent, read absent"
  elif [[ "$HOST_ROLE" == prod ]]; then
    verdict FAIL "$1" "expected absent on a prod host, read $3"
  else
    verdict note "$1" "present on a dev host: $3"
  fi
}
# present <path> — yes or no, for residue.
present() { [[ -e "$1" ]] && echo yes || echo no; }
gcc_pkg="$(dpkg-query -W -f='${db:Status-Status}' gcc 2>/dev/null)"
[[ "$gcc_pkg" == installed ]] && v=yes || v=no
residue "gcc" "$v" "the gcc package installed"
for path in /usr/local/go /usr/local/bin/node; do
  residue "$path" "$(present "$path")" "$path"
done
home="$(getent passwd "$USERNAME" | cut -d: -f6)"
if [[ -z "$home" ]]; then
  verdict FAIL "home of $USERNAME" "expected a passwd entry, read none"
elif ! is_root && [[ "$(id -un)" != "$USERNAME" ]]; then
  verdict note "home of $USERNAME" "needs root or $USERNAME: the home is closed to other users and its secrets are 0600"
else
  for rel in .config/gh/hosts.yml .claude/.credentials.json .local/bin/nvim .local/lib/node_modules; do
    residue "$rel" "$(present "$home/$rel")" "$home/$rel"
  done
  # Deploy keys (<project>-deploy) are not id_*, so they stay allowed.
  keys="$(find "$home/.ssh/" -maxdepth 1 -name 'id_*' ! -name '*.pub' 2>/dev/null | sort | paste -sd ' ')"
  [[ -n "$keys" ]] && v=yes || v=no
  residue ".ssh/id_* private keys" "$v" "$keys"
fi

section "summary"
if (( fails > 0 )); then
  echo "$fails FAIL"
  exit 1
fi
echo "no FAIL"
