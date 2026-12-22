#!/usr/bin/env bash
# setup-dev-machine.sh – check an Ubuntu or Debian dev machine against the handbook, then fix what differs
#
# Usage (from a handbook clone):
#   sudo scripts/setup-dev-machine.sh          # check, then ask before each fix
#   sudo scripts/setup-dev-machine.sh --yes    # check, then fix all; human steps still prompt
#   scripts/setup-dev-machine.sh --check       # report only, no root; exit 1 if anything differs
#
# What it does:
#   1. Reads the distro from /etc/os-release and refuses any but Ubuntu and Debian
#   2. Refuses a production server in every mode: /etc/handbook-role says prod, or setup-server.sh's
#      sshd drop-in marks a server without that file. A laptop has neither; a dev server's file says dev.
#   3. Prints one line per item: ok, MISSING, OUTDATED or WRONG, with the reason
#   4. Walks the items that differ in the order of ITEMS and fixes each after a [Y/n/q] prompt
#   5. Runs apt, snap, usermod and the gitleaks install as root; everything in $HOME runs as the user who ran sudo
#   6. Updates only the tools listed here; unattended-upgrades handles the rest of the system
#
# Node, Go and Neovim: snaps on Ubuntu and Debian; Debian gets snapd from apt first.
# An apt nodejs, NodeSource's included, is removed after its own prompt, once the node snap is in place.
# A tarball install of Node, Go or Neovim is flagged with its removal command; the script removes none.
# gitleaks on both distros: templates/ci.yml's pinned release in /usr/local/bin; an apt gitleaks goes once it is in place.
# A host without a display server skips the Nerd Font, xclip, the book tools and Chromium; the client's terminal renders the font.
# Docker packages are installed, never upgraded: that restarts dockerd. A piped --yes skips the human steps.
# A probe that fails stops the run with an ERROR line naming it; --check exits 1 when an item differs.
#
# Human steps: git identity, SSH key passphrase, gh login, the GitHub key title.
set -Eeuo pipefail

usage() {
  printf 'usage: %s [--check | --yes]\n' "$0" >&2
}

MODE=ask
case "$#:${1:-}" in
  0:) ;;
  1:--check) MODE=check ;;
  1:--yes) MODE=yes ;;
  *) usage; exit 2 ;;
esac

log() { printf '\033[1;34m▸ %s\033[0m\n' "$1"; }
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }

# on_err <line> — a failing command outside a condition ends the run; this names it. Subshells stay quiet.
on_err() {
  local rc=$?
  if [[ "$BASHPID" == "$$" ]]; then printf 'ERROR: %s failed (exit %s, line %s)\n' "$BASH_COMMAND" "$rc" "$1" >&2; fi
}
trap 'on_err "$LINENO"' ERR

# ── Configuration ────────────────────────────────────────────────────────────
NODE_CHANNEL="${NODE_CHANNEL:-26/stable}"           # Node's snap channel
TARGET_USER="${TARGET_USER:-${SUDO_USER:-$(id -un)}}"
TARGET_HOME="${TARGET_HOME:-$(getent passwd "$TARGET_USER" | cut -d: -f6)}"
# A new terminal's order: .bash_aliases puts ~/go/bin and ~/.local/bin before Ubuntu's PATH.
USER_PATH="${USER_PATH:-$TARGET_HOME/go/bin:$TARGET_HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:/snap/bin}"
ETC_DIR="${ETC_DIR:-/etc}"                          # the fixture test points this at a temp dir
USR_LOCAL="${USR_LOCAL:-/usr/local}"                # where a tarball Node or Go may be left over
GITLEAKS_BIN="${GITLEAKS_BIN:-/usr/local/bin/gitleaks}"
SETUP_ALLOW_NONROOT="${SETUP_ALLOW_NONROOT:-false}" # the fixture test only: skip the root guard
SETUP_ASSUME_TTY="${SETUP_ASSUME_TTY:-false}"       # the fixture test only: answer the human steps from a pipe
# ─────────────────────────────────────────────────────────────────────────────

DISTRO="$(sed -n 's/^ID="\{0,1\}\([a-z]*\).*/\1/p' "$ETC_DIR/os-release" 2>/dev/null || true)"
case "$DISTRO" in
  ubuntu|debian) ;;
  *) die "this script supports Ubuntu and Debian; $ETC_DIR/os-release names '${DISTRO:-nothing}'" ;;
esac

# setup-server.sh writes both files; a dev or agent server declares itself with its HOST_ROLE=dev rerun.
ROLE_FILE="$ETC_DIR/handbook-role"
SERVER_MARKER="$ETC_DIR/ssh/sshd_config.d/00-hardening.conf"
DEV_RERUN="on a dev server, rerun setup-server.sh with HOST_ROLE=dev"
if [[ -f "$ROLE_FILE" ]]; then
  ROLE="$(tr -d '[:space:]' < "$ROLE_FILE")"
  case "$ROLE" in
    dev) ;;
    prod) die "$ROLE_FILE says prod: a production server gets no dev toolchain; $DEV_RERUN" ;;
    *) printf 'ERROR: %s says %s, not prod or dev\n' "$ROLE_FILE" "${ROLE:-nothing}" >&2; usage; exit 2 ;;
  esac
elif [[ -f "$SERVER_MARKER" ]]; then
  die "$SERVER_MARKER marks a server, but $ROLE_FILE is missing; $DEV_RERUN"
fi

HANDBOOK_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HANDBOOK_SSH_URL="git@github.com:nicograef/handbook.git"
ARCH="$(dpkg --print-architecture)"

# xclip, the book skill's pandoc and poppler-utils, and the docker packages join once dpkg can be asked about the display server and the Docker in use.
APT_PACKAGES=(git jq curl gcc make shellcheck tmux bat eza fzf fd-find ripgrep git-delta lazygit pipx zip xz-utils)
DOCKER_PACKAGES=()
# templates/ci.yml pins the same release; check-repo's contracts stage compares the version and x64 digest.
GITLEAKS_VERSION=8.30.1
GITLEAKS_SHA256_X64=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
GITLEAKS_SHA256_ARM64=e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080
SNAPS=("node $NODE_CHANNEL" "go latest/stable" "nvim latest/stable")
NPM_TOOLS=(pnpm)
NPM_SERVERS=(typescript bash-language-server yaml-language-server vscode-langservers-extracted prettier tree-sitter-cli)
UV_TOOLS=(ruff ty)
GO_TOOLS=(golang.org/x/tools/gopls) # go install builds each into go_bin_dir
declare -A GO_TOOL_LATEST=()
NPM_ALLOW_SCRIPTS="pnpm,tree-sitter-cli" # their install scripts put the native binary in place

# Apply order: each item may rely on the ones above it.
# The snaps land first, so the apt Node goes only once the node snap replaces it.
ITEMS=(
  "apt|apt packages"
  "ghrepo|gh apt repo"
  "gitleaks|gitleaks"
  "aptgitleaks|no apt gitleaks"
  "snaps|snaps"
  "tarballs|no tarball installs"
  "aptnode|no apt nodejs"
  "aptnvim|no apt neovim"
  "docker|docker group"
  "gitid|git identity"
  "sshkey|SSH key"
  "ghauth|gh login"
  "uv|uv"
  "npm|npm tools"
  "uvtools|uv tools"
  "gotools|Go tools"
  "marksman|marksman"
  "claude|Claude Code"
  "dotfiles|dotfiles and config"
  "sshconfig|SSH config"
  "ghkeys|GitHub keys"
  "remote|handbook remote"
  "font|Nerd Font"
  "nvim|Neovim plugins"
)

KEY="$TARGET_HOME/.ssh/id_ed25519"
KEYRING="$ETC_DIR/apt/keyrings/githubcli-archive-keyring.gpg"
GH_LIST="$ETC_DIR/apt/sources.list.d/github-cli.list"
GH_LIST_LINE="deb [arch=$ARCH signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main"
GH_UU="$ETC_DIR/apt/apt.conf.d/52unattended-upgrades-gh"
GH_UU_LINE='Unattended-Upgrade::Origins-Pattern { "origin=gh,codename=stable"; };'
# Listing both key types needs read:, adding them write:; a write: or admin: scope covers read:.
GH_READ_SCOPES="read:public_key,read:ssh_signing_key"
GH_WRITE_SCOPES="write:public_key,write:ssh_signing_key"
# What NodeSource's setup script writes; its keyring sits outside /etc.
NODESOURCE_FILES=("$ETC_DIR/apt/sources.list.d/nodesource.sources" "$ETC_DIR/apt/sources.list.d/nodesource.list"
  "$ETC_DIR/apt/keyrings/nodesource.gpg" "${ETC_DIR%/etc}/usr/share/keyrings/nodesource.gpg"
  "$ETC_DIR/apt/preferences.d/nodejs" "$ETC_DIR/apt/preferences.d/nsolid"
  "$ETC_DIR/apt/apt.conf.d/52unattended-upgrades-nodesource")
if [[ "$ARCH" == amd64 ]]; then NVIM_ARCH=x86_64; else NVIM_ARCH="$ARCH"; fi
NVIM_DIR="$TARGET_HOME/.local/nvim-linux-$NVIM_ARCH" # the Neovim release tarball's directory
UV_BIN="$TARGET_HOME/.local/bin/uv"
NVIM_DATA="$TARGET_HOME/.local/share/nvim/site"
NVIM_LOCK="$HANDBOOK_DIR/dotfiles/nvim/nvim-pack-lock.json"
MARKSMAN_BIN="$TARGET_HOME/.local/bin/marksman"
MARKSMAN_API="https://api.github.com/repos/artempyanykh/marksman/releases/latest"
FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/NerdFontsSymbolsOnly.tar.xz"
mapfile -t PARSERS < "$HANDBOOK_DIR/dotfiles/nvim/parsers.txt"

# as_user <cmd...> — run in the user's home with a clean environment; the session bus keeps gh's keyring.
as_user() {
  local run="/run/user/$TARGET_UID"
  local -a envs=(HOME="$TARGET_HOME" USER="$TARGET_USER" LOGNAME="$TARGET_USER" PATH="$USER_PATH"
    TERM="${TERM:-dumb}" LANG=C.UTF-8 LC_ALL=C.UTF-8)
  if [[ -d "$run" ]]; then
    envs+=(XDG_RUNTIME_DIR="$run" DBUS_SESSION_BUS_ADDRESS="unix:path=$run/bus")
  fi
  if [[ -n "${DISPLAY:-}" ]]; then envs+=(DISPLAY="$DISPLAY"); fi
  if [[ "$(id -u)" == "$TARGET_UID" ]]; then
    env -i -C "$TARGET_HOME" "${envs[@]}" "$@"
  else
    sudo -u "$TARGET_USER" env -i -C "$TARGET_HOME" "${envs[@]}" "$@"
  fi
}

# shellcheck disable=SC2016 # $1 expands in the inner shell
user_has() { as_user sh -c 'command -v "$1"' _ "$1" >/dev/null 2>&1; }
gh_logged_in() { as_user gh auth status --active -h github.com >/dev/null 2>&1; }
installed() { [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == "install ok installed" ]]; }
in_list() { [[ " $2 " == *" $1 "* ]]; }

# read_caches — upgradable apt packages and refreshable snaps. The fix loop clears CACHES_READ after each
# fix, so the next check that needs them reads them anew.
CACHES_READ=false
read_caches() {
  if [[ "$CACHES_READ" == true ]]; then return 0; fi
  CACHES_READ=true
  APT_UPGRADABLE="$(LC_ALL=C apt list --upgradable 2>/dev/null | sed -n 's|/.*||p' | tr '\n' ' ')"
  SNAP_REFRESHABLE=""
  if installed snapd; then
    SNAP_REFRESHABLE="$(LC_ALL=C snap refresh --list 2>/dev/null | awk 'NR > 1 {print $1}' | tr '\n' ' ')"
  fi
}

# read_releases — the newest uv and Go tools, read once per run; unreachable leaves them empty and unflagged.
read_releases() {
  local tool
  UV_LATEST="$(curl -fsS --compressed --max-time 10 https://pypi.org/pypi/uv/json 2>/dev/null \
    | jq -r '.info.version // empty' 2>/dev/null || true)"
  for tool in "${GO_TOOLS[@]}"; do
    GO_TOOL_LATEST[$tool]="$(curl -fsS --max-time 10 "https://proxy.golang.org/$tool/@latest" 2>/dev/null \
      | jq -r '.Version // empty' 2>/dev/null || true)"
  done
}

# flag <status> <detail> — the first non-ok status sticks; details accumulate.
flag() {
  if [[ "$STATUS" == ok ]]; then STATUS="$1"; fi
  note "$2"
}
note() { DETAIL+="${DETAIL:+; }$1"; }

# ask <prompt> — print the reply; fail at the end of input, so no answer is ever made up.
ask() {
  local reply
  read -r -p "$1 " reply || return 1
  printf '%s' "$reply"
}

# The human steps need someone at a terminal; a piped --yes skips them.
interactive() { [[ -t 0 || "$SETUP_ASSUME_TTY" == true ]]; }

# ── Items: check_<id> sets STATUS and DETAIL, fix_<id> brings the item to target ─

check_apt() {
  local p missing=() old=()
  read_caches
  for p in "${APT_PACKAGES[@]}"; do
    if ! installed "$p"; then missing+=("$p"); elif in_list "$p" "$APT_UPGRADABLE"; then old+=("$p"); fi
  done
  for p in "${DOCKER_PACKAGES[@]}"; do
    if ! installed "$p"; then missing+=("$p"); fi
  done
  if ((${#missing[@]})); then flag MISSING "${missing[*]}"; fi
  if ((${#old[@]})); then flag OUTDATED "${old[*]}"; fi
  if [[ "$DESKTOP" != true ]]; then note "xclip, pandoc and poppler-utils not needed: no display server"; fi
}
# install also upgrades an installed package to its candidate. Docker is only installed: an upgrade
# restarts dockerd, which stops every container, so it waits for the maintenance window's full-upgrade.
fix_apt() {
  apt-get install -y "${APT_PACKAGES[@]}"
  apt-get install -y --no-upgrade "${DOCKER_PACKAGES[@]}"
}

check_ghrepo() {
  read_caches
  if [[ ! -s "$KEYRING" ]]; then flag MISSING "keyring"; fi
  if [[ "$(cat "$GH_LIST" 2>/dev/null)" != "$GH_LIST_LINE" ]]; then flag WRONG "$GH_LIST"; fi
  if [[ "$(cat "$GH_UU" 2>/dev/null)" != "$GH_UU_LINE" ]]; then flag WRONG "$GH_UU"; fi
  if ! installed gh; then flag MISSING gh; elif in_list gh "$APT_UPGRADABLE"; then flag OUTDATED gh; fi
}
fix_ghrepo() {
  install -d -m 755 "$(dirname "$KEYRING")" "$(dirname "$GH_LIST")" "$(dirname "$GH_UU")"
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o "$KEYRING"
  chmod go+r "$KEYRING"
  printf '%s\n' "$GH_LIST_LINE" > "$GH_LIST"
  printf '%s\n' "$GH_UU_LINE" > "$GH_UU"
  apt-get update -qq
  apt-get install -y gh
}

check_snaps() {
  local entry name channel tracking
  if ! installed snapd; then flag MISSING "snapd"; return; fi
  read_caches
  for entry in "${SNAPS[@]}"; do
    name="${entry% *}" channel="${entry#* }"
    tracking="$(LC_ALL=C snap list "$name" 2>/dev/null | awk 'NR == 2 {print $4}' || true)"
    if [[ -z "$tracking" ]]; then
      flag MISSING "$name"
    elif [[ "$tracking" != "$channel" ]]; then
      flag WRONG "$name tracks $tracking, not $channel"
    elif in_list "$name" "$SNAP_REFRESHABLE"; then
      flag OUTDATED "$name"
    fi
  done
}
# A fresh snapd seeds itself first; a snap install before that fails with "context canceled".
fix_snaps() {
  local entry name channel
  if ! installed snapd; then apt-get install -y snapd; fi
  snap wait system seed.loaded
  # Ubuntu ships its snaps' bases; Debian's fresh snapd needs core first.
  if [[ "$DISTRO" == debian ]] && ! snap list core >/dev/null 2>&1; then snap install core; fi
  for entry in "${SNAPS[@]}"; do
    name="${entry% *}" channel="${entry#* }"
    if snap list "$name" >/dev/null 2>&1; then
      snap refresh "$name" --channel="$channel"
    else
      # chromium is strictly confined; the toolchain snaps need classic confinement.
      if [[ "$name" == chromium ]]; then snap install "$name" --channel="$channel"
      else snap install "$name" --classic --channel="$channel"; fi
    fi
  done
}

# Debian trixie's apt gitleaks, 8.16.0, lacks the `gitleaks git` command the pre-commit hook in plugin/git-template runs.
check_gitleaks() {
  local current
  if [[ ! -x "$GITLEAKS_BIN" ]]; then flag MISSING "$GITLEAKS_BIN"; return; fi
  current="$(as_user "$GITLEAKS_BIN" version 2>/dev/null || true)"
  if [[ "$current" != "$GITLEAKS_VERSION" ]]; then flag OUTDATED "gitleaks ${current:-unknown} → $GITLEAKS_VERSION"; fi
}
fix_gitleaks() {
  local asset sha file
  case "$ARCH" in
    amd64) asset=linux_x64 sha="$GITLEAKS_SHA256_X64" ;;
    arm64) asset=linux_arm64 sha="$GITLEAKS_SHA256_ARM64" ;;
    *) die "gitleaks publishes no release binary for architecture $ARCH" ;;
  esac
  file="gitleaks_${GITLEAKS_VERSION}_$asset.tar.gz"
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  curl -fsSL "https://github.com/gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION/$file" -o "$TMP_DIR/$file"
  sha256sum --quiet -c <<<"$sha  $TMP_DIR/$file"
  tar -xzf "$TMP_DIR/$file" -C "$TMP_DIR" --no-same-owner gitleaks
  install -D -m 755 "$TMP_DIR/gitleaks" "$GITLEAKS_BIN"
}

check_aptgitleaks() { if installed gitleaks; then flag WRONG "apt gitleaks; the release gitleaks replaces it once installed"; fi; }
fix_aptgitleaks() {
  run_check gitleaks
  if [[ "$STATUS" != ok ]]; then printf 'The release gitleaks is not in place (%s); the apt gitleaks stays.\n' "$DETAIL"; return 1; fi
  apt-get remove -y gitleaks
}

# node_removals — every package apt-get would remove along with nodejs, nodejs included.
node_removals() { LC_ALL=C apt-get -s remove nodejs 2>/dev/null | awk '$1 == "Remv" {print $2}' | tr '\n' ' ' || true; }
check_aptnode() {
  local f found=() removals
  if installed nodejs; then
    removals="$(node_removals)"
    found+=("apt nodejs $(dpkg-query -W -f='${Version}' nodejs 2>/dev/null || true) (removes: ${removals% })")
  fi
  for f in "${NODESOURCE_FILES[@]}"; do
    if [[ -e "$f" ]]; then found+=("${f%/*}"); found[-1]="${found[-1]##*/}/${f##*/}"; fi
  done
  if ((${#found[@]})); then flag WRONG "${found[*]}; the node snap replaces them once installed"; fi
}
fix_aptnode() {
  local p extra=()
  if ! snap list node >/dev/null 2>&1; then printf 'The node snap is not in place; the apt Node stays.\n'; return 1; fi
  if installed nodejs; then
    for p in $(node_removals); do
      case "$p" in nodejs|npm|libnode*) ;; *) extra+=("$p") ;; esac
    done
    if ((${#extra[@]})); then printf 'Removing nodejs would also remove %s; remove them yourself first.\n' "${extra[*]}"; return 1; fi
  fi
  rm -f "${NODESOURCE_FILES[@]}"
  if installed nodejs; then apt-get remove -y nodejs; fi
  apt-get update -qq
}

# tarball_removals — one removal command per tarball install of Node, Go or Neovim left on the host.
tarball_removals() {
  local u="$USR_LOCAL"
  if [[ -e "$u/go" ]]; then printf 'sudo rm -rf %s\n' "$u/go"; fi
  if [[ -e "$u/bin/node" ]]; then
    printf 'sudo rm -rf %s\n' "$u/bin/node $u/bin/npm $u/bin/npx $u/bin/corepack $u/include/node $u/lib/node_modules/npm \
$u/lib/node_modules/corepack $u/share/doc/node $u/share/man/man1/node.1 $u/lib/node-tarball.files"
  fi
  if [[ -e "$NVIM_DIR" ]]; then
    if [[ "$(readlink "$TARGET_HOME/.local/bin/nvim" || true)" == "$NVIM_DIR"/* ]]; then printf 'rm -rf %s\n' "$NVIM_DIR $TARGET_HOME/.local/bin/nvim"
    else printf 'rm -rf %s\n' "$NVIM_DIR"; fi
  fi
}
check_tarballs() {
  local cmd
  while IFS= read -r cmd; do flag WRONG "remove with: $cmd"; done < <(tarball_removals)
}
fix_tarballs() {
  printf 'The script removes no tarball install; run:\n'
  tarball_removals
  return 1
}

# The nvim snap is the Neovim; Debian stable's and Ubuntu LTS's neovim lag the release vim.pack needs.
check_aptnvim() { if installed neovim; then flag WRONG "apt neovim duplicates the nvim snap"; fi; }
fix_aptnvim() { apt-get remove -y neovim; }

check_docker() {
  if ! in_list docker "$(id -nG "$TARGET_USER")"; then flag MISSING "$TARGET_USER not in docker"; fi
}
fix_docker() { usermod -aG docker "$TARGET_USER"; }

check_gitid() {
  if [[ -z "$(as_user git config --global user.name || true)" ]]; then flag MISSING user.name; fi
  if [[ -z "$(as_user git config --global user.email || true)" ]]; then flag MISSING user.email; fi
}
fix_gitid() {
  local name="" email=""
  interactive || { printf 'The git identity needs a terminal to ask for it.\n'; return 1; }
  name="$(ask 'git user.name:')" || true
  email="$(ask 'git user.email:')" || true
  [[ -n "$name" && -n "$email" ]] || { printf 'Both values are required.\n'; return 1; }
  as_user git config --global user.name "$name"
  as_user git config --global user.email "$email"
}

check_sshkey() { if [[ ! -f "$KEY.pub" ]]; then flag MISSING "$KEY.pub"; fi; }
fix_sshkey() {
  interactive || { printf 'The SSH key needs a terminal for its passphrase.\n'; return 1; }
  as_user mkdir -p -m 700 "$TARGET_HOME/.ssh"
  as_user ssh-keygen -t ed25519 -C "$(as_user git config --global user.email)" -f "$KEY"
}

check_ghauth() {
  if ! user_has gh; then flag MISSING "gh not installed"; return; fi
  if ! gh_logged_in; then flag MISSING "not logged in"; fi
}
# The GitHub keys item lists the keys with the read scopes this login asks for.
fix_ghauth() {
  interactive || { printf 'The gh login needs a terminal for the browser approval.\n'; return 1; }
  as_user gh auth login -h github.com -p ssh --skip-ssh-key -s "$GH_READ_SCOPES"
}

# The dev machine runs pipx's uv at PyPI's latest; a project's required-version is only a floor.
pipx_has_uv() { user_has pipx && in_list uv "$(as_user pipx list --short 2>/dev/null | awk '{print $1}' | tr '\n' ' ' || true)"; }
check_uv() {
  local current other
  if ! pipx_has_uv; then
    other="$(as_user sh -c 'command -v uv' 2>/dev/null || true)"
    if [[ "$other" == "$UV_BIN" ]]; then flag MISSING "uv from pipx; replaces the non-pipx $UV_BIN"
    elif [[ -n "$other" ]]; then flag MISSING "uv from pipx; it shadows $other in your shells"
    else flag MISSING "uv from pipx"; fi
    return
  fi
  current="$(as_user "$UV_BIN" --version | awk '{print $2}')"
  if [[ -n "$UV_LATEST" && "$current" != "$UV_LATEST" ]]; then flag OUTDATED "uv $current → $UV_LATEST"; fi
}
# .bash_aliases puts ~/.local/bin on PATH for new terminals; --force replaces a uv the standalone installer left there.
fix_uv() { if pipx_has_uv; then as_user pipx upgrade uv; else as_user pipx install --force uv; fi; }

check_npm() {
  local p have old prefix
  if ! user_has npm; then flag MISSING "npm; install node first"; return; fi
  prefix="$(as_user npm config get prefix)"
  if [[ "$prefix" != "$TARGET_HOME/.local" ]]; then flag WRONG "npm prefix is $prefix"; fi
  if [[ "$(as_user npm config get allow-scripts)" != "$NPM_ALLOW_SCRIPTS" ]]; then flag WRONG "allow-scripts"; fi
  have="$(as_user npm ls -g --depth=0 --json 2>/dev/null | jq -r '.dependencies // {} | keys[]' | tr '\n' ' ' || true)"
  old="$(as_user npm outdated -g --json 2>/dev/null | jq -r 'keys[]' | tr '\n' ' ' || true)"
  NPM_FIX=()
  for p in "${NPM_TOOLS[@]}" "${NPM_SERVERS[@]}"; do
    if ! in_list "$p" "$have"; then flag MISSING "$p"; NPM_FIX+=("$p@latest");
    elif in_list "$p" "$old"; then flag OUTDATED "$p"; NPM_FIX+=("$p@latest"); fi
  done
}
fix_npm() {
  as_user npm config set prefix "$TARGET_HOME/.local"
  as_user npm config set allow-scripts="$NPM_ALLOW_SCRIPTS" --location=user
  if ((${#NPM_FIX[@]})); then as_user npm install -g "${NPM_FIX[@]}"; fi
}

# uv_tools [--outdated] — the user's uv tools, space-separated.
uv_tools() { as_user uv tool list "$@" 2>/dev/null | awk '!/^-/ {print $1}' | tr '\n' ' '; }
check_uvtools() {
  local t have old
  if ! user_has uv; then flag MISSING "uv"; return; fi
  have="$(uv_tools)"
  old="$(uv_tools --outdated)"
  for t in "${UV_TOOLS[@]}"; do
    if ! in_list "$t" "$have"; then flag MISSING "$t"; elif in_list "$t" "$old"; then flag OUTDATED "$t"; fi
  done
}
fix_uvtools() {
  local t have
  have="$(uv_tools)"
  for t in "${UV_TOOLS[@]}"; do
    if in_list "$t" "$have"; then as_user uv tool upgrade "$t"; else as_user uv tool install "$t"; fi
  done
}

# go_bin_dir — where go install puts binaries: GOBIN, else the first GOPATH entry's bin.
go_bin_dir() {
  local dir
  dir="$(as_user go env GOBIN 2>/dev/null || true)"
  if [[ -z "$dir" ]]; then dir="$(as_user go env GOPATH 2>/dev/null || true)" dir="${dir%%:*}/bin"; fi
  printf '%s' "$dir"
}
# go_tool_version <tool> — the module version of the installed binary, empty when it is absent.
go_tool_version() { as_user go version -m "$(go_bin_dir)/${1##*/}" 2>/dev/null | awk '$1 == "mod" {print $3}' || true; }
check_gotools() {
  local t current latest
  if ! user_has go; then flag MISSING "go; install it first"; return; fi
  for t in "${GO_TOOLS[@]}"; do
    current="$(go_tool_version "$t")"
    latest="${GO_TOOL_LATEST[$t]:-}"
    if [[ -z "$current" ]]; then flag MISSING "${t##*/}"
    elif [[ -n "$latest" && "$current" != "$latest" ]]; then flag OUTDATED "${t##*/} $current → $latest"; fi
  done
}
fix_gotools() {
  local t
  for t in "${GO_TOOLS[@]}"; do as_user go install "$t@latest"; done
}

# The native install updates itself, so only presence is checked.
check_claude() { if ! user_has claude; then flag MISSING claude; fi; }
fix_claude() { as_user bash -c 'curl -fsSL https://claude.ai/install.sh | bash'; }

# install.sh's own probe: one "<status> <item>" line per item it would change, ok lines carrying a note.
check_dotfiles() {
  local out status item rc=0
  out="$(as_user "$HANDBOOK_DIR/scripts/install-dotfiles.sh" --status)" || rc=$?
  if ((rc > 1)); then die "install-dotfiles.sh --status failed (exit $rc)"; fi
  while read -r status item; do
    if [[ -z "$status" ]]; then continue; fi
    if [[ "$status" == ok ]]; then note "$item"; else flag "$status" "$item"; fi
  done <<<"$out"
}
fix_dotfiles() { as_user "$HANDBOOK_DIR/install.sh"; }

check_sshconfig() { if [[ ! -f "$TARGET_HOME/.ssh/config" ]]; then flag MISSING "$TARGET_HOME/.ssh/config"; fi; }
fix_sshconfig() {
  as_user mkdir -p -m 700 "$TARGET_HOME/.ssh"
  as_user cp --update=none "$HANDBOOK_DIR/templates/ssh_config" "$TARGET_HOME/.ssh/config"
  as_user chmod 600 "$TARGET_HOME/.ssh/config"
}

# missing_scopes — the read scopes the active gh login lacks, space-separated; without them the key list fails.
# The text status lists every account's scopes, so only the active account's JSON entry counts.
active_scopes() {
  local scopes
  scopes="$(as_user gh auth status --active -h github.com --json hosts \
    --jq '.hosts["github.com"][]? | select(.active) | .scopes // ""' 2>/dev/null || true)"
  printf '%s' "${scopes//,/ }"
}
missing_scopes() {
  local scopes scope out=""
  scopes="$(active_scopes)"
  for scope in ${GH_READ_SCOPES//,/ }; do
    if ! in_list "$scope" "$scopes" && ! in_list "write:${scope#read:}" "$scopes" \
      && ! in_list "admin:${scope#read:}" "$scopes"; then out+="$scope "; fi
  done
  printf '%s' "$out"
}
# write_scopes — the key write scopes the active gh login holds, space-separated.
write_scopes() {
  local scopes scope out=""
  scopes="$(active_scopes)"
  for scope in ${GH_WRITE_SCOPES//,/ }; do
    if in_list "$scope" "$scopes"; then out+="$scope "; fi
  done
  printf '%s' "$out"
}
# missing_key_types — the types of the local key that GitHub lacks, space-separated. Fails with gh's first
# error when either type's list cannot be read: gh then prints a warning and may still exit 0 with the other.
missing_key_types() {
  local key list err type out=""
  key="$(cut -d' ' -f2 "$KEY.pub")"
  err="$(mktemp)"
  if ! list="$(as_user gh ssh-key list 2>"$err")" || [[ -s "$err" ]]; then
    sed -n '1{s/^warning: *//;p}' "$err"
    rm -f "$err"
    return 1
  fi
  rm -f "$err"
  for type in authentication signing; do
    if ! awk -v k="$key" -v t="$type" 'index($0, k) && $NF == t {found = 1} END {exit !found}' <<<"$list"; then
      out+="$type "
    fi
  done
  printf '%s' "$out"
}
check_ghkeys() {
  local missing held
  if [[ ! -f "$KEY.pub" ]]; then flag MISSING "no SSH key"; return; fi
  if ! user_has gh || ! gh_logged_in; then flag MISSING "gh not logged in"; return; fi
  held="$(write_scopes)" held="${held% }"
  if [[ -n "$held" ]]; then
    flag WRONG "gh login keeps $held; drop it with: gh auth refresh -h github.com --remove-scopes ${held// /,}"
  fi
  missing="$(missing_scopes)"
  if [[ -n "$missing" ]]; then flag WRONG "gh login lacks ${missing% }, so the keys cannot be listed"; return; fi
  if ! missing="$(missing_key_types)"; then flag WRONG "cannot list the GitHub keys: ${missing:-gh failed}"; return; fi
  if [[ -n "$missing" ]]; then flag MISSING "${missing% } key"; fi
}
fix_ghkeys() {
  local type types title="" held scope added=""
  interactive || { printf 'The GitHub keys need a terminal for the key title and the browser approval.\n'; return 1; }
  if [[ -n "$(missing_scopes)" ]]; then as_user gh auth refresh -h github.com -s "$GH_READ_SCOPES"; fi
  if ! types="$(missing_key_types)"; then printf 'Cannot list the GitHub keys: %s\n' "${types:-gh failed}"; return 1; fi
  if [[ -z "$types" ]]; then printf 'GitHub already has both keys.\n'; return 0; fi
  title="$(ask "Key title on GitHub [$(hostname)]:")" || true
  title="${title:-$(hostname)}"
  # The write scopes this run adds live only for the upload, failed or not; a held one stays.
  held="$(write_scopes)"
  for scope in ${GH_WRITE_SCOPES//,/ }; do
    if ! in_list "$scope" "$held"; then added+="${added:+,}$scope"; fi
  done
  if [[ -n "$added" ]]; then
    as_user gh auth refresh -h github.com -s "$added"
    # shellcheck disable=SC2064 # added expands now: the function's locals are gone when the trap fires
    trap "as_user gh auth refresh -h github.com --remove-scopes $added" EXIT
  fi
  for type in $types; do
    as_user gh ssh-key add "$KEY.pub" --type "$type" --title "$title"
  done
}

check_remote() {
  local url
  url="$(as_user git -C "$HANDBOOK_DIR" remote get-url origin 2>/dev/null || true)"
  if [[ "$url" != "$HANDBOOK_SSH_URL" ]]; then flag WRONG "origin is ${url:-unset}"; fi
}
fix_remote() { as_user git -C "$HANDBOOK_DIR" remote set-url origin "$HANDBOOK_SSH_URL"; }

# The font renders in the terminal of the machine the screen belongs to, never on a headless host.
check_font() {
  if [[ "$DESKTOP" != true ]]; then note "not needed: no display server"; return; fi
  if [[ "$(as_user fc-list : family 2>/dev/null || true)" != *[Nn]erd* ]]; then flag MISSING "no Nerd Font"; fi
}
fix_font() {
  as_user mkdir -p "$TARGET_HOME/.local/share/fonts/nerd"
  # shellcheck disable=SC2016 # $1 and $2 expand in the inner shell
  as_user bash -c 'curl -fsSL "$1" | tar -C "$2" -xJf -' _ "$FONT_URL" "$TARGET_HOME/.local/share/fonts/nerd"
  as_user fc-cache -f
}

# The release binary, not the snap: the snap cannot read ~/.config/marksman. A release is not re-fetched once installed.
check_marksman() { if [[ ! -x "$MARKSMAN_BIN" ]]; then flag MISSING "$MARKSMAN_BIN"; fi; }
# The digest GitHub publishes for the asset verifies it.
fix_marksman() {
  local file="marksman-linux-x64" json sha
  [[ "$ARCH" == amd64 ]] || file="marksman-linux-$ARCH"
  json="$(curl -fsS --compressed --max-time 10 "$MARKSMAN_API" 2>/dev/null || true)"
  sha="$(jq -r --arg n "$file" '.assets[] | select(.name == $n) | .digest | ltrimstr("sha256:")' <<<"$json" 2>/dev/null || true)"
  [[ -n "$sha" ]] || { printf 'The GitHub releases API did not answer.\n'; return 1; }
  TMP_DIR="$(as_user mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  as_user curl -fsSL "https://github.com/artempyanykh/marksman/releases/latest/download/$file" -o "$TMP_DIR/$file"
  sha256sum --quiet -c <<<"$sha  $TMP_DIR/$file"
  as_user mkdir -p "$(dirname "$MARKSMAN_BIN")"
  as_user cp "$TMP_DIR/$file" "$MARKSMAN_BIN"
  as_user chmod 755 "$MARKSMAN_BIN"
}

check_nvim() {
  local name rev actual dir locked missing=() stray=()
  if ! user_has nvim; then flag MISSING "nvim not installed"; return; fi
  while read -r name rev; do
    actual="$(as_user git -C "$NVIM_DATA/pack/core/opt/$name" rev-parse HEAD 2>/dev/null || true)"
    if [[ -z "$actual" ]]; then flag MISSING "$name"; elif [[ "$actual" != "$rev" ]]; then flag WRONG "$name off the lockfile"; fi
  done < <(jq -r '.plugins | to_entries[] | "\(.key) \(.value.rev)"' "$NVIM_LOCK")
  # A plugin init.lua dropped stays on disk, and nvim's next start writes it back into the lockfile.
  locked="$(jq -r '.plugins | keys[]' "$NVIM_LOCK" | tr '\n' ' ')"
  for dir in "$NVIM_DATA"/pack/core/opt/*/; do
    if [[ -d "$dir" ]] && ! in_list "$(basename "$dir")" "$locked"; then stray+=("$(basename "$dir")"); fi
  done
  if ((${#stray[@]})); then flag WRONG "not in the lockfile: ${stray[*]}"; fi
  for name in "${PARSERS[@]}"; do
    if [[ ! -f "$NVIM_DATA/parser/$name.so" ]]; then missing+=("$name"); fi
  done
  if ((${#missing[@]})); then flag MISSING "parsers: ${missing[*]}"; fi
}
fix_nvim() {
  local langs stray
  langs="$(printf "'%s'," "${PARSERS[@]}")"
  # init.lua's vim.pack.add marks its plugins active; the rest go before the update.
  stray='local s = vim.iter(vim.pack.get(nil, { info = false })):filter(function(p) return not p.active end)'
  stray+=':map(function(p) return p.spec.name end):totable(); if #s > 0 then vim.pack.del(s) end'
  as_user nvim --headless "+lua $stray" "+lua vim.pack.update(nil, { target = 'lockfile', force = true })" \
    "+lua require('nvim-treesitter').install({ ${langs%,} }):wait(600000)" +qa
}

# ── Main ─────────────────────────────────────────────────────────────────────

run_check() {
  STATUS=ok DETAIL=""
  "check_$1"
}

print_row() { printf '%-9s %-20s %s\n' "$STATUS" "$1" "$DETAIL"; }

[[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || die "no home directory for user '$TARGET_USER'"
command -v jq >/dev/null 2>&1 || die "jq not found; install it first (apt install git jq)"
TARGET_UID="$(id -u "$TARGET_USER")"
# A host that runs Docker's own packages, as setup-server.sh installs them, keeps them: the distro's would replace them.
if installed docker-ce; then
  DOCKER_PACKAGES=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
elif [[ "$DISTRO" == ubuntu ]]; then
  DOCKER_PACKAGES=(docker.io docker-compose-v2 docker-buildx)
else
  DOCKER_PACKAGES=(docker.io docker-compose docker-buildx)
fi
# A desktop has a display server; a headless host (a VPS, even one booting graphical.target) has neither package.
DESKTOP=false
# Chromium serves the web-researcher's browser tools.
if installed xwayland || installed xserver-xorg-core; then DESKTOP=true APT_PACKAGES+=(xclip pandoc poppler-utils) SNAPS+=("chromium latest/stable"); fi
if [[ "$MODE" != check && "$SETUP_ALLOW_NONROOT" != true ]]; then
  [[ "$EUID" -eq 0 ]] || die "run with sudo, or pass --check to report only"
  [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]] || die "run with sudo from your own account, not as root"
fi

if [[ "$MODE" != check ]]; then
  log "Refreshing apt indexes"
  apt-get update -qq
fi
read_caches
read_releases

log "Checking $TARGET_USER's machine against $HANDBOOK_DIR"
bad=0
for entry in "${ITEMS[@]}"; do
  run_check "${entry%%|*}"
  print_row "${entry#*|}"
  if [[ "$STATUS" != ok ]]; then bad=$((bad + 1)); fi
done

if [[ "$MODE" == check || "$bad" -eq 0 ]]; then
  if [[ "$bad" -eq 0 ]]; then log "Everything matches the handbook"; fi
  exit $((bad > 0))
fi

RELOGIN=false
left=()
for entry in "${ITEMS[@]}"; do
  id="${entry%%|*}" label="${entry#*|}"
  run_check "$id"
  if [[ "$STATUS" == ok ]]; then continue; fi
  reply=y
  # Removing an apt neovim or nodejs asks, --yes included; an apt gitleaks goes unasked once the release gitleaks runs.
  if [[ "$MODE" == ask || "$id" == aptnvim || "$id" == aptnode ]]; then
    reply="$(ask "Fix $label ($DETAIL)? [Y/n/q]")" || reply=n
  fi
  case "${reply:-y}" in
    q|Q) left+=("$label"); break ;;
    n|N) left+=("$label"); continue ;;
  esac
  log "Fixing $label"
  # A subshell outside any condition keeps errexit on inside the fix; its failure is reported below.
  trap - ERR
  set +e
  (set -e; "fix_$id")
  rc=$?
  set -e
  trap 'on_err "$LINENO"' ERR
  if [[ "$rc" -ne 0 ]]; then printf 'Fix for %s failed (exit %s).\n' "$label" "$rc" >&2; fi
  CACHES_READ=false
  run_check "$id"
  print_row "$label"
  # A running session keeps its groups, and a running terminal its font list.
  if [[ "$STATUS" != ok ]]; then left+=("$label"); elif [[ "$id" == docker || "$id" == font ]]; then RELOGIN=true; fi
done

if [[ "$RELOGIN" == true ]]; then log "Log out and back in: the session then has the docker group and the terminal finds the new font"; fi
if ((${#left[@]})); then
  log "Still differs: $(IFS=,; printf '%s' "${left[*]}")"
  exit 1
fi
log "Done – open a new terminal for the new PATH"
