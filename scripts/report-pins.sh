#!/usr/bin/env bash
# report-pins.sh – compare every version the handbook pins with its latest release
#
# Usage:
#   scripts/report-pins.sh      # or `make pins`; needs gh, curl, jq and network
#
# What it does:
#   1. Reads each pin of PINS from its file, and every SHA-pinned action from the workflows and templates
#   2. Asks the pin's source for the latest release and compares it at the pin's own precision: 19 matches 19.2
#   3. Resolves each action's version comment and flags a SHA that is not that tag's commit
#   4. Prints one line per pin; exits 1 when one is behind, ahead or wrong, 2 when a pin or its source is unreadable
#
# It changes nothing. A bump edits every occurrence: `git grep` the old version, checksums included.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# shellcheck disable=SC2016 # the backticks are Markdown in the guide's table
# name | file | extended regex whose group is the version | source | source argument
PINS=(
  'golangci-lint|templates/setup-dev-tools.sh|^GOLANGCI_LINT_VERSION="(.*)"$|github|golangci/golangci-lint'
  'gitleaks|scripts/setup-dev-machine.sh|^GITLEAKS_VERSION=(.*)$|github|gitleaks/gitleaks'
  'golang-migrate|templates/Dockerfile.migrate|^FROM migrate/migrate:(.*)$|github|golang-migrate/migrate'
  'actionlint|templates/Makefile|^ACTIONLINT_IMAGE := rhysd/actionlint:([0-9.]+)@.*$|github|rhysd/actionlint'
  'zizmor|templates/ci.yml|^ +version: ([0-9.]+)$|github|zizmorcore/zizmor'
  'caddy|templates/Dockerfile.edge|^FROM caddy:([0-9.]+)-alpine$|github|caddyserver/caddy'
  'alpine|templates/Dockerfile.go|^FROM alpine:(.*)$|eol|alpine-linux'
  'postgres|templates/docker-compose.prod.yml|^ +image: postgres:([0-9]+)$|eol|postgresql'
  'go|guides/new-project.md|^\| `<project-go-version>` .*\| `([0-9.]+)` \|$|eol|go'
  'python|guides/new-project.md|^\| `<project-python-version>` .*\| `([0-9.]+)` \|$|eol|python'
  'node LTS|guides/new-project.md|^\| `<node-major>` .*\| `([0-9]+)` \|$|eol-lts|nodejs'
  'devcontainer ubuntu|templates/devcontainer.json|^.*/devcontainers/base:ubuntu([0-9.]+)".*$|eol-lts|ubuntu'
  'devcontainer go|templates/devcontainer.json|^.*/features/go:([0-9]+)".*$|feature|go'
  'devcontainer node|templates/devcontainer.json|^.*/features/node:([0-9]+)".*$|feature|node'
  'devcontainer docker|templates/devcontainer.json|^.*/features/docker-in-docker:([0-9]+)".*$|feature|docker-in-docker'
  'typescript|reference/stack-conventions.md|^pnpm add -D typescript@~([0-9.]+) .*$|npm|typescript'
  'uv (Dependabot)|guides/new-project.md|^\| `<uv-version>` .*\| `([0-9.]+)` \|$|dependabot-uv|'
)

fetch() { curl -fsSL --compressed --max-time 20 --retry 2 "$1"; }

# latest <source> <argument> — the newest release's version, without a leading v
latest() {
  case "$1" in
    github) gh api "repos/$2/releases/latest" --jq .tag_name ;;
    eol) fetch "https://endoflife.date/api/v1/products/$2" | jq -er '.result.releases[0].latest.name' ;;
    eol-lts) fetch "https://endoflife.date/api/v1/products/$2" | jq -er 'first(.result.releases[] | select(.isLts)).latest.name' ;;
    npm) fetch "https://registry.npmjs.org/$2/latest" | jq -er .version ;;
    feature) fetch "https://raw.githubusercontent.com/devcontainers/features/main/src/$2/devcontainer-feature.json" | jq -er .version ;;
    dependabot-uv) fetch "https://raw.githubusercontent.com/dependabot/dependabot-core/main/uv/helpers/requirements.txt" | sed -nE 's/^uv==([0-9.]+).*/\1/p' ;;
  esac | sed 's/^v//'
}

line() { printf '%-9s %-32s %-10s %-10s %s\n' "$@"; }

# compare <name> <pinned> <file> <source> <argument> — one report line; the first word is the verdict
compare() {
  local pinned="${2#v}" newest short dots
  newest="$(latest "$4" "$5" 2>/dev/null)" || newest=""
  if [[ -z "$newest" ]]; then line UNREAD "$1" "$2" - "$3"; return; fi
  dots="${pinned//[^.]/}"
  short="$(cut -d. -f"1-$((${#dots} + 1))" <<<"$newest")"
  if [[ "$short" == "$pinned" ]]; then line ok "$1" "$2" "$newest" "$3"
  elif printf '%s\n' "$pinned" "$short" | sort -V -C; then line BEHIND "$1" "$2" "$newest" "$3"
  else line AHEAD "$1" "$2" "$newest" "$3"; fi
}

# check_action <owner/repo> <sha> <tag> <file>
check_action() {
  local commit
  commit="$(gh api "repos/$1/commits/$3" --jq .sha 2>/dev/null)" || commit=""
  if [[ -z "$commit" ]]; then line UNREAD "$1" "$3" - "$4"
  elif [[ "$commit" != "$2" ]]; then line WRONG-SHA "$1" "$3" "${commit:0:9}" "$4"
  else compare "$1" "$3" "$4" github "$1"; fi
}

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

n=100
for row in "${PINS[@]}"; do
  # The regex may hold an escaped bar, so the fields are cut from both ends.
  name="${row%%|*}" rest="${row#*|}"
  file="${rest%%|*}" rest="${rest#*|}"
  argument="${rest##*|}" rest="${rest%|*}"
  source="${rest##*|}" regex="${rest%|*}"
  pinned="$(sed -nE "s#$regex#\\1#p" "$file" | head -n 1)"
  n=$((n + 1))
  if [[ -z "$pinned" ]]; then line UNREAD "$name" - - "$file" > "$OUT/$n"
  else compare "$name" "$pinned" "$file" "$source" "$argument" > "$OUT/$n" & fi
done

while read -r action sha tag file; do
  n=$((n + 1))
  check_action "$action" "$sha" "$tag" "$file" > "$OUT/$n" &
done < <(grep -oE 'uses: [^ ]+@[0-9a-f]{40} # v[0-9.]+' .github/workflows/*.yml templates/*.yml \
  | sed -E 's#^([^:]+):uses: ([^@]+)@([0-9a-f]+) \# (.+)$#\2 \3 \4 \1#' | sort -u -k1,3)
wait

line STATUS PIN PINNED LATEST FILE
cat "$OUT"/*
if grep -q '^UNREAD' "$OUT"/*; then printf 'some pins could not be compared\n' >&2; exit 2; fi
if grep -qhv '^ok' "$OUT"/*; then exit 1; fi
printf 'all pins current\n'
