#!/usr/bin/env bash
# git-guard.sh – PreToolUse Bash hook that blocks git calls which force, skip hooks or discard work.
#
# Usage:
#   plugin/scripts/git-guard.sh < payload.json   # exit 2 blocks with a reason on stderr
#
# What it does:
#   1. Drops heredoc bodies and comments, folds each quoted string into one word, and splits the
#      command into segments. The strings of sh -c and eval, and $(...) bodies, become segments too.
#   2. Blocks force pushes, skipped hooks and discarded uncommitted work, by the rules at the end.
#   3. Blocks a commit in a repo whose pre-commit hook runs no gitleaks, and names the install
#      command. Where a variable hides the repo, the commit passes with a note to the session.
#
# It catches ordinary spellings. Aliases, scripts, backticks, heredocs fed to a shell and a git word built
# from an expansion pass unseen.

set -euo pipefail

TEMPLATE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/git-template"

payload="$(cat)"
[[ "$payload" == *git* ]] || exit 0

block() { printf 'Blocked: %s\n' "$1" >&2; exit 2; }

# Prints the payload cwd, then one command segment per line. \u0001 stands for a quoted blank.
read -r -d '' SEGMENTS <<'JQ' || true
def mask:
  gsub("(?<sh>\\b(?:(?:ba|da|z)?sh\\s+(?:-\\w+\\s+)*?-\\w*c|eval)\\s+)(?:'(?<a>[^']*)'|\"(?<b>(?:\\\\.|[^\"\\\\])*)\")"
      + "|\\\\(?<e>.)|'(?<s>[^']*)'|\"(?<d>(?:\\\\.|[^\"\\\\])*)\"|(?<![^\\s;])#[^\\n]*";
    if .sh then "\n" + (.a // .b | mask) + "\n"
    else (.e // .s // .d // "") | gsub("\\s"; "\u0001") | gsub("[;&|()<>`]"; "_") end);
def fold_subst: gsub("\\$\\([^()]*\\)|`[^`]*`"; "$_") as $t | if $t == . then . else $t | fold_subst end;
(.cwd // ""),
(.tool_input.command // ""
 | gsub("\\\\\\n"; " ")
 | gsub("<<-?[ \\t]*[\"'\\\\]?(?<w>\\w+)[\"']?(?<rest>[^\\n]*)\\n(?:[^\\n]*\\n)*?[ \\t]*\\k<w>(?=[\\s)]|$)"; .rest)
 | ., (scan("\\$\\(([^()]+)\\)")[0])
 | mask | fold_subst
 | gsub("[0-9]*[<>]+&?[ \\t]*[^\\s;&|()]*"; " ")
 | gsub("[;&|()]"; "\n"))
JQ
segments="$(jq -r "$SEGMENTS" <<<"$payload")" || block 'git-guard cannot read the call; it needs jq and a JSON payload.'
mapfile -t lines <<<"$segments"

resolve() { # resolve <base> <path>
  local p="${2//$'\x01'/ }"
  case "$p" in
    /* | *\$*) printf '%s' "$p" ;;
    \~*) printf '%s' "$HOME${p#\~}" ;;
    *) printf '%s/%s' "$1" "$p" ;;
  esac
}

check_hook() { # check_hook <repo dir>
  local hook
  if [[ "$1" == *\$* ]] || ! hook="$(git -C "$1" rev-parse --path-format=absolute --git-path hooks/pre-commit 2>/dev/null)"; then
    jq -nc '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext:
      "git-guard could not tell which repo this call commits in. Check that its pre-commit hook runs gitleaks."}}'
  elif [[ ! -x "$hook" ]] || ! grep -q gitleaks "$hook"; then
    [[ ! -e "$hook" ]] || block "$hook runs no gitleaks, so no secret scan covers this commit. Add the call from $TEMPLATE/hooks/pre-commit to it."
    block "no secret scan: this repo has no pre-commit hook. Install it with: git -C '$1' init --template='$TEMPLATE'"
  fi
}

# Words that may stand before git in a command.
before='^(-.*|[0-9.]+[smh]?|[A-Za-z_][A-Za-z0-9_]*=.*|\{|!|if|then|elif|else|while|until|do|time|timeout|nice|nohup|env|command|exec|sudo|xargs)$'
force='^(-[A-Za-z]*f[A-Za-z]*|--force)$'
whole_tree='^((\.\.?/)*(\.\.?)?|:.*|\*+)$'

dir="${lines[0]:-$PWD}"
for line in "${lines[@]:1}"; do
  read -ra w <<<"$line"
  i=0
  while [[ "${w[i]:-}" =~ $before ]]; do i=$((i + 1)); done
  if [[ "${w[i]:-}" == cd ]]; then dir="$(resolve "$dir" "${w[i + 1]:-~}")"; continue; fi
  [[ "${w[i]:-}" =~ (^|/)git$ ]] || continue

  repo="$dir"
  for ((i++; i < ${#w[@]}; i++)); do
    case "${w[i]}" in
      -C) i=$((i + 1)); repo="$(resolve "$repo" "${w[i]:-.}")" ;;
      -c | --git-dir | --work-tree | --namespace) i=$((i + 1)) ;;
      -*) ;;
      *) break ;;
    esac
  done
  sub="${w[i]:-}"
  before_sub="${w[*]:0:i}"
  [[ "${before_sub,,}" != *core.hookspath* ]] || block 'a core.hooksPath override skips the hooks.'

  # args holds the words after the subcommand, without the values of message and file options.
  args=()
  for ((i++; i < ${#w[@]}; i++)); do
    args+=("${w[i]}")
    if [[ "$sub" =~ ^(commit|merge)$ && "${w[i]}" =~ ^(-[A-Za-z]*[mFCct]|--(message|file|author|date|trailer|fixup|squash))$ ]]; then i=$((i + 1)); fi
  done
  has() { local a; for a in "${args[@]}"; do [[ ! "$a" =~ $1 ]] || return 0; done; return 1; }

  case "$sub" in
    push | commit | merge | am | rebase | cherry-pick | revert | pull)
      ! has '^--no-verify$' || block "git $sub --no-verify skips the hooks." ;;&
    push)
      ! has '^(-[A-Za-z]*f[A-Za-z]*|--force.*|--mirror|\+.+)$' || block 'a force push rewrites the remote. Push a new commit or a new branch.' ;;
    commit)
      ! has '^-[aeipqsvz]*n' || block 'git commit -n skips the hooks.'
      check_hook "$repo" ;;
    config)
      if [[ " ${args[*],,} " =~ \ core\.hookspath\ +[^\ ] || " ${args[*],,} " =~ unset.*\ core\.hookspath\  ]] && ! has '^(--get.*|get)$'; then
        block 'a core.hooksPath change skips the hooks.'
      fi ;;
    reset)
      ! has '^--(hard|merge)$' || block 'git reset --hard discards uncommitted work. Commit, then git revert.' ;;
    checkout | switch | restore)
      ! has "$force|^--discard-changes$" || block "a forced git $sub discards uncommitted work. Commit first."
      if [[ "$sub" != switch ]] && has "$whole_tree" &&
        { [[ "$sub" == checkout ]] || ! has '^(--staged|-S)$' || has '^(--worktree|-[A-Z]*W[A-Z]*)$'; }; then
        block "git $sub of a whole tree discards uncommitted work. Name single files."
      fi ;;
    clean)
      ! has "$force" || block 'git clean -f deletes untracked files. Remove them by name.' ;;
    stash)
      [[ "${args[0]:-}" =~ ^(list|show|create)$ ]] || block 'git stash hides work. Commit instead, or compare in a detached worktree.' ;;
    worktree)
      [[ "${args[0]:-}" != remove ]] || ! has "$force" ||
        block 'git worktree remove --force discards uncommitted work. Run it plain and read its refusal.' ;;
  esac
done
