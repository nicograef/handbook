#!/usr/bin/env bash
# py-check.sh – Edit/Write and Stop hook that formats Python files and checks them with the project's own ruff and ty.
#
# Usage:
#   plugin/scripts/py-check.sh < payload.json   # a PostToolUse, Stop or SubagentStop hook; exit 2 feeds the findings back on stderr
#
# What it does:
#   1. Takes .tool_input.file_path from the payload. Without one it takes each .py file that
#      git status --porcelain lists in the payload cwd, and exits 0 at once when there is none.
#   2. Walks up from each file to the nearest ancestor holding .venv/bin/ruff, the root. Without one, a
#      pyproject.toml on the path that names ruff fails with "run uv sync --locked"; else the file is skipped.
#   3. From each root runs ruff format, then ruff check and, if .venv/bin/ty exists, ty check, all with --force-exclude.
#      At a stop it only checks: ruff check, ruff format --check and ty, so it never rewrites a peer's file.
#      No ruff check --fix: F401 would delete an import one edit adds and the next edit uses.
#   4. On any failure prints the findings to stderr and exits 2. With stop_hook_active set it
#      exits 0 after printing them, so a file it cannot fix never traps the session.

set -euo pipefail

payload="$(cat)"
file="$(jq -r '.tool_input.file_path // ""' <<< "$payload")"
cwd="$(jq -r '.cwd // ""' <<< "$payload")"
again="$(jq -r '.stop_hook_active // false' <<< "$payload")"

files=()
if [[ -n "$file" ]]; then
  [[ "$file" == *.py && -f "$file" ]] && files=("$(realpath "$file")")
else
  top="$(git -C "${cwd:-$PWD}" rev-parse --show-toplevel 2>/dev/null)" || exit 0
  # -z prints a rename as "R  new" followed by the old path as its own entry.
  skip=false
  while IFS= read -r -d '' entry; do
    if $skip; then skip=false; continue; fi
    [[ "${entry:0:2}" == *[RC]* ]] && skip=true
    path="$top/${entry:3}"
    if [[ "$path" == *.py && -f "$path" ]]; then files+=("$path"); fi
  done < <(git -C "$top" status --porcelain -z --untracked-files=all)
fi
((${#files[@]})) || exit 0

out=""
status=0
declare -A by_root=()
for f in "${files[@]}"; do
  dir="$(dirname "$f")" root="" named=""
  while :; do
    [[ -x "$dir/.venv/bin/ruff" ]] && { root="$dir"; break; }
    [[ -z "$named" && -f "$dir/pyproject.toml" ]] && grep -q ruff "$dir/pyproject.toml" && named="$dir"
    [[ "$dir" == / ]] && break
    dir="$(dirname "$dir")"
  done
  if [[ -n "$root" ]]; then
    by_root["$root"]+="$f"$'\n'
  elif [[ -n "$named" ]]; then
    out+="py-check: no .venv in $named; run uv sync --locked"$'\n'
    status=1
  fi
done

run() { # run <cmd...>: append the output of a failing command to out
  local o
  if ! o="$("$@" 2>&1)"; then
    out+="py-check: the project's gate fails in $PWD"$'\n'"\$ $*"$'\n'"$o"$'\n'
    status=1
  fi
}

for root in "${!by_root[@]}"; do
  mapfile -t group <<< "${by_root[$root]%$'\n'}"
  cd "$root"
  if [[ -n "$file" ]]; then
    run .venv/bin/ruff format --force-exclude --quiet "${group[@]}"
    run .venv/bin/ruff check --force-exclude --quiet "${group[@]}"
  else
    run .venv/bin/ruff check --force-exclude --quiet "${group[@]}"
    run .venv/bin/ruff format --check --force-exclude --quiet "${group[@]}"
  fi
  if [[ -x .venv/bin/ty ]]; then run .venv/bin/ty check --force-exclude "${group[@]}"; fi
done

[[ "$status" -eq 0 ]] && exit 0
printf '%s' "$out" >&2
[[ "$again" == true ]] && exit 0
exit 2
