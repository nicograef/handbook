#!/usr/bin/env bash
# report-repo-status.sh – list git repos holding work that exists nowhere else
#
# Usage:
#   repo-status [root]          # installed by install-dotfiles.sh; root defaults to ~/r
#
# What it does:
#   1. Finds every repo up to three levels below the root, plus each repo's linked worktrees
#   2. Reports uncommitted changes per worktree, and per repo stashes, missing remotes and commits
#      no remote-tracking ref contains, from any branch or worktree HEAD
#   3. Reports a repo git cannot read, and exits 1 when the root is not a directory
#   4. Reports each top-level directory that is neither a repo nor a `*-wt` lane directory
#   5. Lists leftovers: fully ticked docs/plans/plan-*.md files and `<repo>-wt` dirs without a worktree
#      that hold more than lead scratchpads (`lead-*.md`)
#   6. Prints template drift for a repo whose .handbook-rev names a handbook commit; this keeps the clean message
#
# Git remotes are the only durable copy on a machine without backup; anything listed is lost with the disk.
set -euo pipefail
export LC_ALL=C

ROOT="${1:-${REPO_ROOT:-$HOME/r}}"
if [[ ! -d "$ROOT" ]]; then
  printf 'repo-status: %s is not a directory\n' "$ROOT" >&2
  exit 1
fi
# git prints worktree paths resolved, so the root must be too for names to come out relative.
ROOT="$(cd "$ROOT" && pwd -P)"
HANDBOOK="${HANDBOOK:-$(dirname "$(dirname "$(readlink -f "$0")")")}"
dirty=0
leftovers=()

# report prints one line for a path with issues: report <path> [issue...]
report() {
  local path="$1"
  shift
  [[ $# -gt 0 ]] || return 0
  dirty=1
  local joined
  printf -v joined '%s, ' "$@"
  printf '\033[1;33m%s\033[0m: %s\n' "${path#"$ROOT"/}" "${joined%, }"
}

while IFS= read -r gitdir; do
  repo="$(dirname "$gitdir")"
  issues=()

  if ! status="$(git -C "$repo" status --porcelain)"; then
    issues+=("git status failed")
  elif [[ -n "$status" ]]; then
    issues+=("uncommitted changes")
  fi

  worktrees="$(git -C "$repo" worktree list --porcelain)" || issues+=("git worktree list failed")
  # Branches and worktree HEADs hold local work; tags and notes may come from the remote, which
  # --remotes cannot subtract. An unborn HEAD prints as all zeros.
  mapfile -t heads < <(sed -n '/^HEAD 0*$/d; s/^HEAD //p' <<<"$worktrees")

  if ! remotes="$(git -C "$repo" remote)"; then
    issues+=("git remote failed")
  elif [[ -z "$remotes" ]]; then
    issues+=("no remote")
  elif ! unpushed="$(git -C "$repo" rev-list --count --branches ${heads[@]+"${heads[@]}"} --not --remotes)"; then
    issues+=("git rev-list failed")
  elif [[ "$unpushed" -gt 0 ]]; then
    issues+=("$unpushed unpushed commit(s)")
  fi

  # refs/stash is shared, so every worktree lists the same stashes.
  if ! stashes="$(git -C "$repo" stash list)"; then
    issues+=("git stash failed")
  elif [[ -n "$stashes" ]]; then
    issues+=("stashed work")
  fi

  report "$repo" ${issues[@]+"${issues[@]}"}

  for plan in "$repo"/docs/plans/plan-*.md; do
    [[ -f "$plan" ]] || continue
    grep -qF -- '- [ ]' "$plan" || leftovers+=("$plan")
  done

  if [[ -f "$repo/.handbook-rev" ]]; then
    rev="$(<"$repo/.handbook-rev")"
    if behind="$(git -C "$HANDBOOK" rev-list --count "$rev..HEAD" -- templates/ 2>/dev/null)"; then
      [[ "$behind" -eq 0 ]] || printf '%s: templates: %s commits behind\n' "${repo#"$ROOT"/}" "$behind"
    else
      printf '%s: templates: rev %s not found in %s\n' "${repo#"$ROOT"/}" "$rev" "$HANDBOOK"
    fi
  fi

  # Entries after the first are linked worktrees; a missing directory holds nothing to lose.
  while IFS= read -r wt; do
    [[ -d "$wt" ]] || continue
    if ! status="$(git -C "$wt" status --porcelain)"; then
      report "$wt" "git status failed"
    elif [[ -n "$status" ]]; then
      report "$wt" "uncommitted changes"
    fi
  done < <(sed -n 's/^worktree //p' <<<"$worktrees" | tail -n +2)
done < <(find "$ROOT" -maxdepth 4 -type d -name .git -prune 2>/dev/null)

for dir in "$ROOT"/*/; do
  dir="${dir%/}"
  [[ -d "$dir" && ! -e "$dir/.git" ]] || continue
  if [[ "$dir" != *-wt ]]; then
    report "$dir" "not a repository"
    continue
  fi
  # A lane dir holds worktrees of the repo beside it, at any depth below it.
  held=0
  while IFS= read -r wt; do
    if [[ "$wt" == "$dir"/* ]]; then held=1; fi
  done < <(git -C "${dir%-wt}" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')
  [[ $held -eq 0 ]] || continue
  # A dir of only lead-*.md files holds the lead's scratchpads, which lead.md puts there.
  if [[ -n "$(find "$dir" -mindepth 1 -maxdepth 1 -print -quit)" &&
    -z "$(find "$dir" -mindepth 1 -maxdepth 1 ! \( -type f -name 'lead-*.md' \) -print -quit)" ]]; then
    continue
  fi
  leftovers+=("$dir")
done

if [[ ${#leftovers[@]} -gt 0 ]]; then
  printf 'Leftovers:\n'
  for left in "${leftovers[@]}"; do
    if [[ "$left" == *.md ]]; then
      report "$left" "fully ticked plan"
    else
      report "$left" "no linked worktree"
    fi
  done
fi

if [[ $dirty -eq 0 ]]; then
  printf '\033[1;32mAll repos under %s are pushed and clean.\033[0m\n' "$ROOT"
fi
