# shellcheck shell=bash disable=SC2034 # the sourcing script reads HOST_CONFIG_* and the defaults
# host-config.sh – the recorded host Configuration that setup-server.sh writes and host-audit.sh reads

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

# host_config_defaults gives each shared Configuration key its default unless the record or the environment set it.
host_config_defaults() {
  USERNAME="${USERNAME:-nico}"
  EXTRA_UFW_PORTS="${EXTRA_UFW_PORTS-80/tcp 443/tcp}"   # space-separated; empty opens only SSH
  SWAP_SIZE_GB="${SWAP_SIZE_GB:-auto}"                 # swapfile size in GB; "auto" = RAM capped at 8; "0" skips swap
  SYSTEM_LOCALE="${SYSTEM_LOCALE:-en_US.UTF-8}"        # the system's LANG, for cron, services and sessions that send none
  EXTRA_LOCALES="${EXTRA_LOCALES:-en_GB.UTF-8}"        # space-separated; the other LANG/LC_* your SSH client sends
  HOST_ROLE="${HOST_ROLE:-prod}"                       # "prod" or "dev"; only a dev server takes setup-dev-machine.sh
  INSTALL_DOCKER="${INSTALL_DOCKER:-true}"             # "false" skips Docker on a host that runs no containers
}
