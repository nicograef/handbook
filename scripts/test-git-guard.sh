#!/usr/bin/env bash
# test-git-guard.sh – fixture test for plugin/scripts/git-guard.sh.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

GUARD="$REPO_ROOT/plugin/scripts/git-guard.sh"

WORK="$FIX/work"
mkdir -p "$WORK/sub" "$FIX/other" "$FIX/my repo" "$FIX/bin" "$FIX/nonrepo"
git -C "$FIX/other" init -q
git -C "$FIX/my repo" init -q
# A repo with a staged, then edited file, an untracked file and an ignored one.
git -C "$WORK" init -q
printf 'ignored.txt\n' > "$WORK/.gitignore"
echo one > "$WORK/tracked.txt"
git -C "$WORK" add .gitignore tracked.txt
echo two >> "$WORK/tracked.txt"
touch "$WORK/untracked.txt" "$WORK/ignored.txt"
CALLS="$FIX/calls"
LEAK="$FIX/leak"
BROKEN="$FIX/broken"

# The stub exits 126 unless it gets the guard's exact gitleaks argv, so a changed call fails the test.
cat > "$FIX/bin/gitleaks" <<EOF
#!/usr/bin/env bash
args="\$*" a=("\$@")
[[ "\${a[2]:-}" == --staged ]] && a=("\${a[@]:0:2}" "\${a[@]:3}")
want="git --pre-commit --no-banner --redact -v --log-level error --exit-code 42 --"
if [[ \${#a[@]} -ne 11 || "\${a[*]:0:10}" != "\$want" ]]; then
  echo "stub: unexpected argv: \$args" >&2
  exit 126
fi
echo "\$args" >> "$CALLS"
[[ -e "$BROKEN" ]] && { echo "FTL stub failure" >&2; exit 1; }
[[ -e "$LEAK" ]] || exit 0
echo "Finding:     aws_access_key_id = REDACTED"
echo "File:        creds.txt"
exit 42
EOF
chmod +x "$FIX/bin/gitleaks"
export PATH="$FIX/bin:$PATH"

ERR="$FIX/stderr"
SCAN="--no-banner --redact -v --log-level error --exit-code 42 -- $WORK"
run() { # run <command> [cwd]; sets rc
  : > "$CALLS"
  rc=0
  jq -n --arg c "$1" --arg d "${2:-$WORK}" '{tool_input: {command: $c}, cwd: $d}' |
    bash "$GUARD" 2> "$ERR" || rc=$?
}

expect() { # expect <rc> <label> <command> [cwd]
  run "$3" "${4:-}"
  if [[ "$rc" -eq "$1" ]]; then log "$2 -> exit $1"; else fail "$2: expected exit $1, got $rc: $3"; fi
}

# 1. Pushes and commits the guard blocks, however they are wrapped.
expect 2 "bash -c wrapper" "bash -c 'git push --force'"
expect 2 "sh -c double-quoted wrapper" 'sh -c "git push -f"'
expect 2 "nested wrappers" "bash -c \"sh -c 'git push --force'\""
expect 2 "eval with bare words" 'eval git push -f'
expect 2 "eval with a quoted argument" "eval 'git push -f'"
expect 2 "git behind a path" '/usr/bin/git push -f'
expect 2 "git behind env" 'env FOO=1 git push --force-with-lease'
expect 2 "git behind command" 'command git push -f'
expect 2 "+refspec behind -C" 'git -C x push +main'
expect 2 "push --mirror" 'git push --mirror origin'
expect 2 "push --no-verify" 'git push --no-verify'
expect 2 "push in a later segment" 'make check && git push -f origin main'
expect 2 "commit -n" 'git commit -n -m x'
expect 2 "commit --no-verify" 'git commit --no-verify -m x'
for sub in 'merge x' 'am x.patch' 'rebase main' 'cherry-pick abc123' 'rebase --continue'; do
  expect 2 "${sub%% *} --no-verify" "git $sub --no-verify"
done
expect 2 "commit -an cluster" 'git commit -an -m x'
expect 2 "bash -c --" "bash -c -- 'git push -f'"
expect 2 "shell option with an argument" "bash -o pipefail -c 'git push -f'"
expect 2 "ANSI-C quoted wrapper" "bash -c \$'git push -f'"
expect 2 "quoted git word" '"git" push -f'
expect 2 "backslashed git word" '\git push -f'
expect 2 "quoted -f flag" 'git push "-f"'
expect 2 "line continuation" $'git push \\\n  -f'
expect 2 "commit with core.hooksPath" 'git -c core.hooksPath=/dev/null commit -m x'
expect 2 "push with core.hooksPath" 'git -c core.hookspath= push'
expect 2 "\$(...) inside double quotes" "echo \"\$(git push -f)\""
expect 2 "backticks inside double quotes" "echo \"\`git push --force\`\""
expect 2 "heredoc read by bash" $'bash <<\'EOF\'\ngit push -f\nEOF'
expect 2 "heredoc read by sudo sh" $'sudo sh <<\'EOF\'\ngit push -f\nEOF'
expect 2 "top-level cat heredoc piped to sh" $'cat <<\'EOF\' | sh\ngit push -f\nEOF'
expect 2 "\$(...) in an unquoted python heredoc" $'python3 - <<EOF\nx = "$(git push -f)"\nEOF'
expect 2 "cat heredoc piped to a shell" $'echo "$(cat <<\'EOF\' | bash\ngit push -f\nEOF\n)"'
expect 2 "command after an empty cat heredoc" $'echo "$(cat <<\'EOF\'\nEOF\ngit push -f\nEOF\n)"'
expect 2 "heredoc text in plain double quotes" $'echo "cat <<\'EOF\'\n$(git push -f)\nEOF"'
expect 2 "nested quotes in \$(...)" $'echo "$(echo "a"; git push -f)"'
expect 2 "nested quotes in a commit message \$(...)" $'git commit -m "$(printf "%s" x && git push --force)"'
expect 2 "nested quotes in backticks" $'echo "`echo "a"; git push -f`"'
expect 2 "\$(...) in an unquoted cat heredoc" $'git commit -m "$(cat <<EOF\nrun $(git push -f)\nEOF\n)"'
expect 2 "empty quotes inside the git word" "gi''t push -f"
expect 2 "backslash inside the git word" 'g\it push -f'
expect 2 "double quotes inside the git word" 'g"i"t push -f'
expect 2 "quoted end of the git word" 'gi"t" commit -n -m x'
expect 2 "line continuation inside the git word" $'g\\\nit push -f'
expect 2 "ANSI-C quoted git word" "\$'git' push -f"
expect 2 "ANSI-C hex escape in the git word" "\$'\\x67it' push -f"
expect 2 "ANSI-C octal escapes in the git word" "\$'\\147\\151\\164' push -f"
expect 2 "locale-quoted git word" '$"git" push -f'
expect 2 "--git-dir before push" 'git --git-dir .git push -f'
expect 2 "--work-tree before push" 'git --work-tree . push --force'
expect 2 "--namespace before push" 'git --namespace foo push --force'
expect 2 "--attr-source before push" 'git --attr-source HEAD push -f'
expect 2 "--git-dir before commit -n" 'git --git-dir .git commit -n -m x'
expect 2 "--config-env core.hooksPath" 'HP=/dev/null git --config-env core.hooksPath=HP commit -m x'
expect 2 "abbreviated --no-verify on commit" 'git commit --no-veri -m x'
expect 2 "longer abbreviated --no-verify on commit" 'git commit --no-verif -m x'
expect 2 "abbreviated --no-verify on push" 'git push --no-veri origin main'
expect 2 "abbreviated --mirror" 'git push --mirro origin'
expect 2 "shortest --mirror prefix" 'git push --m origin'
expect 2 "core.hooksPath in GIT_CONFIG_PARAMETERS" "GIT_CONFIG_PARAMETERS=\"'core.hooksPath=/dev/null'\" git commit -m x"
expect 2 "exported GIT_CONFIG_PARAMETERS" "export GIT_CONFIG_PARAMETERS=\"'core.hooksPath=/dev/null'\"; git commit -m x"
expect 2 "+refspec in GIT_CONFIG_VALUE_n" \
  'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.push GIT_CONFIG_VALUE_0=+HEAD:main git push origin'
expect 2 "+refspec through -c" 'git -c remote.origin.push=+HEAD:refs/heads/main push origin'
expect 2 "mirror through -c" 'git -c remote.origin.mirror=true push origin'
expect 2 "alias through -c" 'git -c alias.p="push --force" p origin main'
expect 2 "alias through --config-env" 'P="push -f" git --config-env=alias.p=P p origin main'
expect 2 "alias in GIT_CONFIG_KEY_n" 'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=alias.p GIT_CONFIG_VALUE_0="push -f" git p'
expect 2 "alias in GIT_CONFIG_PARAMETERS" "GIT_CONFIG_PARAMETERS=\"'core.x=1' 'alias.p=push -f'\" git p"
expect 2 "mirror in GIT_CONFIG_KEY_n" 'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.mirror GIT_CONFIG_VALUE_0=true git push origin'
expect 2 "git config writes core.hooksPath" 'git config core.hooksPath /dev/null && git commit -m x'
expect 2 "git config set core.hooksPath" 'git config set core.hooksPath /dev/null'
expect 2 "git config writes an alias" 'git config alias.pf "push -f"; git pf origin main'
expect 2 "git config writes a push refspec" 'git -C x config --add remote.origin.push +HEAD:main'
expect 2 "git config writes core.hooksPath, then redirects" 'git config core.hooksPath /dev/null 2>&1'
expect 2 "stash" 'git stash'
expect 2 "stash push behind -C" 'git -C x stash push'
expect 2 "reset --hard after -q" 'git reset -q --hard'
expect 2 "abbreviated --hard" 'git reset --har'
expect 2 "reset --merge" 'git reset --merge HEAD'
expect 2 "forced delete of main behind -C" 'git -C x branch -D main'
expect 2 "branch --delete --force main" 'git branch --delete --force main'
expect 2 "update-ref behind -C" 'git -C x update-ref -d refs/heads/x'
expect 2 "pull --autostash" 'git pull --autostash'
expect 2 "rebase.autoStash through -c" 'git -c rebase.autoStash=true rebase main'
expect 2 "merge.autoStash through GIT_CONFIG_*" \
  'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=merge.autoStash GIT_CONFIG_VALUE_0=true git merge x'
expect 2 "git config writes rebase.autoStash" 'git config rebase.autoStash true'
expect 2 "git config --unset core.hooksPath" 'git config --unset core.hooksPath'
expect 2 "git config --global --unset-all core.hooksPath" 'git config --global --unset-all core.hooksPath'
expect 2 "git config unset core.hooksPath" 'git config unset core.hooksPath'
expect 2 "git config --remove-section core" 'git config --remove-section core'
expect 2 "git config --edit" 'git config --edit'
expect 2 "git config --global writes merge.autoStash" 'git config --global merge.autoStash true'
expect 2 "merge --autostash" 'git merge --autostash x'
expect 2 "abbreviated --autostash on rebase" 'git rebase --autos main'
expect 2 "checkout -- ." 'git checkout -- .'
expect 2 "restore :/ behind -C" 'git -C x restore :/'
expect 2 "clean -fd" 'git clean -fd'
expect 2 "clean -xdf" 'git clean -xdf'
expect 2 "worktree remove -f" 'git worktree remove -f ../x'
expect 2 "send-pack --force" 'git send-pack --force origin main'
expect 2 "checkout -f" 'git checkout -f'
expect 2 "checkout -- ./" 'git checkout -- ./'
expect 2 "checkout -- quoted *" "git checkout -- '*'"
expect 2 "switch -f" 'git switch -f main'
expect 2 "switch --discard-changes" 'git switch --discard-changes main'
expect 2 "restore --staged --worktree ." 'git restore --staged --worktree .'
expect 2 "checkout -- .. from a subdir" 'git checkout -- ..' "$WORK/sub"
expect 2 "checkout -- ./." 'git checkout -- ./.' "$WORK/sub"
expect 2 "checkout of the absolute repo root" "git checkout -- $WORK" "$WORK/sub"
expect 2 "checkout -- :(top)" "git checkout -- ':(top)'" "$WORK/sub"
expect 2 "checkout -- :!x" "git checkout -- ':!x'" "$WORK/sub"
expect 2 "checkout -- **" "git checkout -- '**'" "$WORK/sub"
expect 2 "restore a/.." 'git restore a/..'
expect 2 "abbreviated --pathspec-from-file" 'git checkout --pathspec-from=list.txt'
expect 2 "abbreviated --pathspec-from-file on restore" 'git restore --pathspec-f=list.txt'
expect 2 "quoted brace expansion text as a path" 'git checkout -- "x{a,b}"'
expect 2 "the repo root reached from -C /" "git -C / checkout -- ${WORK#/}"
# shellcheck disable=SC2016 # the guard sees the unexpanded $f
for cmd in 'git rm -f $f' 'git rm -rf .' 'git rm -f -- :/' 'git checkout-index -f -a' \
  'git checkout-index --force a.txt' 'git read-tree -u --reset HEAD' 'git read-tree -mu HEAD' 'git read-tree -u -m HEAD' \
  'git submodule deinit -f x' 'git submodule deinit --force --all' 'git submodule update --force' 'git submodule update -f'; do
  expect 2 "forced discard: $cmd" "$cmd"
done
expect 0 "reset --mixed" 'git reset --mixed HEAD'
expect 0 "forced delete of a lane branch" 'git branch -D lane/x'
expect 0 "plain delete of main" 'git branch -d main'
expect 0 "plain rm" 'git rm a.txt'
expect 0 "forced rm of plain paths" 'git rm -rf src'
expect 0 "forced rm in a literal cd chain" "cd $WORK && git rm -qf docs/plans/plan-x.md && grep -rn x . | head"
expect 0 "read-tree without -u" 'git read-tree --reset HEAD'
expect 0 "plain submodule update" 'git submodule update --init --recursive'
expect 2 "clean with clean.requireForce off" 'git -c clean.requireForce=false clean -d'
expect 2 "clean under GIT_CONFIG_*" \
  'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=clean.requireForce GIT_CONFIG_VALUE_0=false git clean -d'
expect 2 "git config writes clean.requireForce" 'git config clean.requireForce false'

# 2. Calls the guard lets through.
expect 0 "quoted -f in a commit message" 'git commit -m "drop the -f flag"'
expect 0 "plain push" 'git push origin main'
expect 0 "git push -f only inside echo" 'echo "git push -f"'
expect 0 "commit --amend --no-edit" 'git commit --amend --no-edit'
expect 0 "core.hooksPath in a commit message" 'git commit -m "set core.hooksPath"'
expect 0 "single-quoted \$(...) in a commit message" "git commit -m 'x \$(git push -f)'"
expect 0 "python heredoc that names a force push" $'python3 - <<\'EOF\'\nprint("bash -c \'git push --force\'")\nEOF'
expect 0 "cat heredoc written to a file" $'cat > notes.md <<\'EOF\'\ngit push -f\nEOF'
expect 0 "quoted cat heredoc as a commit message" $'git commit -m "$(cat <<\'EOF\'\nblock git push -f\nEOF\n)"'
expect 0 "quotes and backticks in a quoted cat heredoc" \
  $'git commit -m "$(cat <<\'EOF\'\ndon\'t "x" `git push -f`\nEOF\n)"'
expect 0 "unquoted cat heredoc as a commit message" $'git commit -m "$(cat <<EOF\nnever run git push -f\nEOF\n)"'
expect 0 "push --no-verbose" 'git push --no-verbose origin main'
expect 0 "push refspec override without +" 'git -c remote.origin.push=HEAD:main push origin'
expect 0 "alias.<x>= in a commit message" 'git commit -m "alias.co=checkout is handy"'
expect 0 "core.hooksPath= in a commit message" 'git commit -m "core.hooksPath=/dev/null skips hooks"'
expect 0 "remote mirror key in a push option" 'git push -o "remote.origin.mirror=true" origin main'
expect 0 "git config reads core.hooksPath" 'git config core.hooksPath'
expect 0 "git config reads core.hooksPath with a redirection" 'git config core.hooksPath 2>&1'
expect 0 "git config reads core.hooksPath into a file" 'git config core.hooksPath >out'
expect 0 "git config --get core.hooksPath" 'git config --get core.hooksPath'
expect 0 "git config --unset of another key" 'git config --unset user.name'
expect 0 "git config reads an alias" 'git config --get alias.pf'
expect 0 "git config writes another key" 'git config user.name x'
expect 0 "reset --hard inside a quoted grep" 'git log --grep="reset --hard"'
expect 0 "single-path checkout behind -C" 'git -C x checkout -- a.txt'
expect 0 "single-path restore" 'git restore a.txt'
expect 0 "stash list" 'git stash list'
expect 0 "stash show" 'git stash show'
expect 0 "plain worktree remove" 'git worktree remove ../x'
expect 0 "clean -n" 'git clean -n'
expect 0 "checkout -b" 'git checkout -b feature'
expect 0 "restore --staged ." 'git restore --staged .'
expect 0 "checkout of a branch" 'git checkout main'
expect 0 "checkout of a nested path from a ref" 'git checkout HEAD~1 -- src/a.txt'
expect 0 "restore --source of one path" 'git restore --source HEAD a.txt'
expect 0 "plain switch" 'git switch main'

# 3. A command without git never reaches jq or gitleaks.
expect 0 "no git" 'ls -la'
if [[ -s "$CALLS" ]]; then fail "no git: gitleaks ran"; else log "no git -> no scan"; fi

# 4. A commit scans the staged diff of the payload cwd.
expect 0 "clean staged commit" 'git commit -m x'
if [[ "$(cat "$CALLS")" == "git --pre-commit --staged $SCAN" && "$(wc -l < "$CALLS")" -eq 1 ]]; then
  log "staged commit -> one staged scan of the cwd"
else
  fail "staged commit: unexpected scans: $(cat "$CALLS")"
fi

# A redirection or a pipe after the commit is no path.
for cmd in 'git commit -m x 2>&1' 'git commit -m x >log' 'git commit -m x > log' 'git commit -m x | tail -3'; do
  run "$cmd"
  if [[ "$(cat "$CALLS")" == "git --pre-commit --staged $SCAN" ]]; then
    log "$cmd -> one staged scan"
  else
    fail "$cmd: unexpected scans: $(cat "$CALLS")"
  fi
done

# 5. -a, --all and paths add the tracked working-tree changes.
for cmd in 'git commit -am x' 'git commit --all -m x' 'git commit -m "a b" tracked.txt'; do
  run "$cmd"
  if [[ "$(sed -n 2p "$CALLS")" == "git --pre-commit $SCAN" && "$(wc -l < "$CALLS")" -eq 2 ]]; then
    log "$cmd -> staged and working-tree scans"
  else
    fail "$cmd: unexpected scans: $(cat "$CALLS")"
  fi
done

# 6. A git add in the same call has not run at hook time, so the commit after it blocks unscanned.
for cmd in 'git add untracked.txt && git commit -m x' 'git add -A; git commit -m x' 'git stage a.txt && git commit -m x' \
  'echo t > n.txt && git add n.txt && git commit -m x' 'git add a.txt && git rebase --continue' \
  'bash -c "git add -A; git commit -m x"'; do
  expect 2 "add and commit in one call: $cmd" "$cmd"
  if grep -q 'Stage in one call' "$ERR"; then log "$cmd -> says to split"; else fail "$cmd: no split hint: $(cat "$ERR")"; fi
done
expect 0 "git add alone" 'git add -A && git status --short'
expect 0 "commit, then git add" 'git commit -m x && git add untracked.txt'

# 7. The scan follows -C and cd to the repo the commit runs in, quoted or not.
run 'git -C sub commit -m x'
if grep -q -- "-- $WORK\$" "$CALLS"; then log "-C sub -> scans the repo root"; else fail "-C: $(cat "$CALLS")"; fi
run 'git commit -m x' "$WORK/sub"
if grep -q -- "-- $WORK\$" "$CALLS"; then log "cwd sub -> scans the repo root"; else fail "cwd sub: $(cat "$CALLS")"; fi
run "cd $FIX/other && git commit -m x"
if grep -q -- "-- $FIX/other\$" "$CALLS"; then log "cd dir -> scans dir"; else fail "cd: $(cat "$CALLS")"; fi
run "git -C \"$FIX/my repo\" commit -m x" /
if grep -q -- "-- $FIX/my repo\$" "$CALLS"; then log "quoted -C -> scans it"; else fail "quoted -C: $(cat "$CALLS")"; fi
run "cd '$FIX/my repo' && git commit -m x" /
if grep -q -- "-- $FIX/my repo\$" "$CALLS"; then log "quoted cd -> scans it"; else fail "quoted cd: $(cat "$CALLS")"; fi

# 7b. Every other shape of a commit-creating call blocks: its repo is not literal.
notlit() { # notlit <command> [cwd]
  run "$1" "${2:-}"
  if [[ "$rc" -eq 2 ]] && grep -qE 'repo not literal|non-literal command' "$ERR"; then
    log "$1 -> repo not literal"
  else
    fail "$1: expected exit 2 with 'repo not literal', got $rc: $(cat "$ERR")"
  fi
}
O="$FIX/other"
for cmd in "git --git-dir $O/.git commit -m x" "git --work-tree $O commit -m x" \
  "pushd $O && git commit -m x" "pushd $O; popd; git commit -m x" \
  "cd $O 2>/dev/null && git commit -m x" "pushd $O >/dev/null && git commit -m x" "cd $O; cd $WORK; cd -; git commit -m x" \
  "export GIT_DIR=$O/.git; git commit -m x" "GIT_DIR=$O/.git GIT_WORK_TREE=$O git commit -m x" \
  "{ cd $O; }; git commit -m x" "if cd $O; then git commit -m x; fi" "while cd $O; do git commit -m x; break; done" \
  "for d in 1; do cd $O; done; git commit -m x" "f() { cd $O; }; f; git commit -m x" "! cd $O; git commit -m x" \
  "command cd $O; git commit -m x" "builtin cd $O; git commit -m x" "time cd $O; git commit -m x" \
  "env -C $O git commit -m x" "cd $O | cat; git commit -m x" "GIT_DIR=$O/.git git -C $WORK commit -m x" \
  "git -C \$(echo $O) commit -m x"; do
  notlit "$cmd"
done
# The message names the subcommand that hit the block.
# shellcheck disable=SC2016 # the guard sees the unexpanded $L
run 'git -C $L rebase --continue'
if [[ "$rc" -eq 2 ]] && grep -qF 'Blocked: git rebase, repo not literal' "$ERR" && grep -qF 'git -C <path> rebase, or cd <path> && git rebase.' "$ERR"; then
  log "rebase under a variable -C -> names rebase"
else
  fail "rebase under a variable -C: expected exit 2 naming rebase, got $rc: $(cat "$ERR")"
fi
# A cd that may not run leaves the repo unknown.
notlit "[ -d $O ] && cd $O; git commit -m x"
notlit "cd $O || cd $WORK; git commit -m x"
notlit $'if [ -d '"$O"$' ]; then\n  cd '"$O"$'\nelse\n  cd '"$WORK"$'\nfi\ngit commit -m x'
notlit $'f() {\n  cd '"$O"$'\n}\ngit commit -m x'
notlit $'case x in\n  x) cd '"$O"$' ;;\nesac\ngit commit -m x'
expect 2 "-C below a cd into a missing dir" "cd $O && git -C sub commit -m x"
# A literal cd sequence, subshells, substitutions and child shells scan the repo the commit runs in.
scans() { # scans <command> <repo>...: the scans cover exactly these repos
  local want got
  run "$1"
  want="$(printf '%s\n' "${@:2}" | sort -u)"
  got="$(sed 's/.* -- //' "$CALLS" | sort -u)"
  if [[ "$rc" -eq 0 && "$got" == "$want" ]]; then log "$1 -> scans ${*:2}"; else fail "$1: rc $rc, scans: $got"; fi
}
scans "(cd $O && git commit -m x)" "$O"
scans "(cd $O && ls) && git commit -m x" "$WORK"
scans "x=\$(cd $O && pwd); git commit -m x" "$WORK"
scans "x=\`cd $O\`; git commit -m x" "$WORK"
scans "echo \"\$(cd $O)\"; git commit -m x" "$WORK"
scans 'bash -c "git commit -m \"a -n b\""' "$WORK"
scans "bash -c 'cd $O'; git commit -m x" "$WORK"
scans "bash <<< \"cd $O && git commit -m x\"" "$O"
scans "cd $O && git rebase --continue; cd $WORK; git merge --continue" "$O" "$WORK"
scans "set -e; cd $O && git commit -qm x && git merge --ff-only lane/x" "$O"
scans "cd $O; git commit -qm x" "$O"
scans "cd $O && git commit -qm x" "$O"
scans "make check && cd $O && git commit -qm x" "$O"
expect 0 "a pipeline inside a literal cd chain, then pull --ff-only" \
  "cd $O && git fetch -q origin && git merge-base --is-ancestor origin/main HEAD && git push -q origin HEAD:main 2>&1 | tail -2 && git push -q origin --delete lane/x && cd $WORK && git status --short | head -3 && git pull -q --ff-only && git log --oneline -1"
scans 'git commit -qm x && cd sub' "$WORK"
# shellcheck disable=SC2016 # the guard sees the unexpanded $f
scans 'for f in a b; do echo $f; done; git commit -qm x' "$WORK"
scans 'bash -n x.sh && git commit -qm x' "$WORK"
expect 0 "merge --ff-only inside if" 'if git merge --ff-only lane/x; then echo ok; fi'
# shellcheck disable=SC2016 # the guard sees the unexpanded $R
notlit 'R=/tmp/x; cd $R && git commit -qm x'
HOME="$WORK" notlit "cd \`echo $O\` && git commit -m x"
# A call that names git fails closed on a structure the guard cannot read.
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in 'git${IFS}commit -m x' 'g=git; $g commit -m x' '$(echo git) commit -m x' '`echo git` commit -m x' \
  'gi? commit -m x' 'gi[t] commit -m x' '{git,} commit -m x' '{g,}it commit -m x' 'git ${c} -m x' 'git {commit,} -m x' 'git $c -m x' \
  "trap 'cd /x' DEBUG; git commit -m x" 'printf -v c commit; git "$c" -m x' 'declare -n r=GIT_DIR; r=x; git commit -m x' \
  'export $v; git commit -m x' 'git push origin $b'; do
  notlit "$cmd"
done
# A wrapper before git hides the commit or discard from the guard.
for cmd in 'timeout 60 git commit -m x' 'nice -n 5 git commit -m x' 'stdbuf -oL git commit -m x' 'sudo git commit -m x' \
  'doas git commit -m x' 'nohup git commit -m x' 'flock /tmp/l git commit -m x' 'chronic git commit -m x' \
  'find . -name a.txt -exec git commit -m x \;' 'timeout 5 git reset HEAD~1'; do
  notlit "$cmd"
done
expect 2 "find -exec checkout" 'find . -name a.txt -exec git checkout -- {} \;'
expect 2 "find -execdir restore" 'find . -execdir git restore {} +'
# A commit nested in rebase --exec or submodule foreach runs unscanned.
for cmd in "git rebase -x 'git commit --amend -m x' main" 'git rebase --exec "git commit -am y" HEAD~2' \
  "git rebase --exe='git merge --continue' main" "git submodule foreach 'git commit -am x'" \
  "git submodule foreach --recursive 'make && git commit -m x'"; do
  notlit "$cmd"
done
expect 0 "rebase --exec of a test command" "git rebase -x 'make test' main"
# Every hazard inside rebase --exec or submodule foreach blocks, not only a commit.
for cmd in 'git submodule foreach git reset --hard' 'git submodule foreach --recursive git clean -ffdx' \
  "git submodule foreach 'git checkout -- .'" "git submodule foreach 'git stash'" "git submodule foreach 'git push -f'" \
  "git rebase -x 'git reset --hard' main" "git rebase --exec 'git push -f' main"; do
  expect 2 "nested hazard: $cmd" "$cmd"
done
expect 0 "submodule foreach of a read-only command" "git submodule foreach 'git status --short'"
expect 0 "timeout around a read-only git call" 'timeout 60 git log -1'
# Precision: a non-literal passes where it cannot change which hazard runs.
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in 'for r in a b; do git -C ~/r/$r status --short; done' 'git merge --ff-only lane/$r' \
  'git worktree add ../x-wt/$B -b $B' 'id=$(gh run list --commit $(git rev-parse HEAD) -q .x)' \
  "printf '%s\n' x; git status" 'read -r x < f; git log -1' 'type git; git status' 'command -v git && git status' \
  'git stash create' 'git log --oneline -$n' 'git diff $(git merge-base HEAD main)..HEAD' \
  'git push origin HEAD:refs/heads/$b' 'export LANG=C; git log -1' 'for w in a b; do git -C $w status --short; done'; do
  expect 0 "precision: $cmd" "$cmd"
done
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in 'git rebase $B' 'git checkout -- "$f"' 'git -c $k=v status' \
  'git reset -$m' 'export PATH=/tmp/x:$PATH; git status' 'unset GIT_DIR; git status'; do
  notlit "$cmd"
done
# shellcheck disable=SC2016 # the guard sees the unexpanded words
expect 2 "commit under a non-literal -C" 'git -C $w commit -m x'
# shellcheck disable=SC2016 # the guard sees the unexpanded words
expect 2 "checkout under a non-literal -C" 'git -C "$d" checkout -- a.txt'
# An unquoted substitution stays one word: the flags after it stay in the git call, and a
# backtick is checked like $(...).
# shellcheck disable=SC2016 # the guard sees the unexpanded words
for cmd in 'git push origin HEAD:refs/heads/$(git branch --show-current) --force' \
  'git push origin HEAD:refs/heads/`git branch --show-current` --force' 'git commit -m wip-$(date +%s) --no-verify' \
  'git commit -m wip-`date +%s` --no-verify' 'git reset `git merge-base HEAD main` --hard' \
  'git checkout `git rev-parse HEAD` --force' 'git rebase origin/$(git branch --show-current) --autostash' \
  'git merge origin/$(git branch --show-current) --no-verify' 'git restore `git diff --name-only`' \
  'git commit -m fix `git diff --name-only`' 'git clean `echo -fdx`'; do
  expect 2 "substitution word: $cmd" "$cmd"
done
expect 0 "GIT_EDITOR prefix on rebase --continue" 'GIT_EDITOR=true git rebase --continue'
expect 0 "commit -F file" 'git commit -F msg.txt'
expect 0 "make check, then commit" 'make check && git commit -m x'
# shellcheck disable=SC2016 # the guard sees the unexpanded $HOME
expect 0 "a variable outside git" 'echo "$HOME"; git status'
expect 0 "a redirected subshell" '(git status) 2>&1 | tail -3'
expect 0 "a sourced file before a read-only git call" 'source env.sh && git status'
notlit 'source env.sh && git commit -m x'
expect 0 "a glob outside git" 'ls *.md'

# A GIT_DIR= text outside an assignment or export is no trigger.
expect 0 "GIT_DIR= in an echo" 'echo "GIT_DIR=x"; git commit -m x'

# 7c. Every command that commits staged content is scanned, not only commit.
touch "$LEAK"
for cmd in 'git rebase --continue' 'git cherry-pick --continue' 'git merge --continue' 'git revert --continue' \
  'git am --continue' 'git am --resolved' 'git am -r' 'git commit-tree HEAD^{tree} -m x'; do
  expect 2 "$cmd with a staged secret" "$cmd"
done
# git refuses to start one of these over a staged change, so the staged diff says nothing about it.
for cmd in 'git merge feature' 'git merge --abort' 'git pull' 'git cherry-pick abc123' 'git rebase main'; do
  expect 0 "$cmd -> no scan" "$cmd"
done
rm "$LEAK"

# 8. A finding blocks, and stderr carries the gitleaks summary.
touch "$LEAK"
expect 2 "gitleaks finding" 'git commit -m "add creds"'
if grep -q 'creds.txt' "$ERR"; then log "finding -> summary on stderr"; else fail "finding: no summary: $(cat "$ERR")"; fi
rm "$LEAK"

# 9. A broken or absent gitleaks blocks the commit.
unscanned() { # unscanned <label>
  if [[ "$rc" -eq 2 ]] && grep -q 'commit not scanned' "$ERR"; then
    log "$1 -> block"
  else
    fail "$1: expected exit 2 with 'commit not scanned', got $rc: $(cat "$ERR")"
  fi
}
touch "$BROKEN"
run 'git commit -m x'
unscanned "gitleaks failure"
rm "$BROKEN"
rc=0
jq -n '{tool_input: {command: "git commit -m x"}, cwd: "/tmp"}' |
  GITLEAKS=gitleaks-absent bash "$GUARD" 2> "$ERR" || rc=$?
unscanned "gitleaks absent"
run "cd $FIX/nonrepo && git commit -m x"
unscanned "commit outside a git repo"

# 10. A payload that is not JSON is checked as the command itself.
rc=0
printf 'git push -f' | bash "$GUARD" 2> /dev/null || rc=$?
if [[ "$rc" -eq 2 ]]; then log "raw payload -> block"; else fail "raw payload: expected exit 2, got $rc"; fi

# 11. The guard fails closed when jq is missing or fails on the payload.
mkdir -p "$FIX/nojq" "$FIX/badjq"
for tool in cat rm; do ln -s "$(command -v "$tool")" "$FIX/nojq/$tool"; done
printf '#!/usr/bin/env bash\nexit 5\n' > "$FIX/badjq/jq"
chmod +x "$FIX/badjq/jq"
BASH_BIN="$(command -v bash)"
PUSH="$(jq -n '{tool_input: {command: "git push -f"}, cwd: "/tmp"}')"
nojq() { # nojq <expected stderr> <label> <PATH>
  rc=0
  printf '%s' "$PUSH" | PATH="$3" "$BASH_BIN" "$GUARD" 2> "$ERR" || rc=$?
  if [[ "$rc" -eq 2 ]] && grep -q "$1" "$ERR"; then
    log "$2 -> exit 2"
  else
    fail "$2: expected exit 2 with '$1', got $rc: $(cat "$ERR")"
  fi
}
nojq 'jq not found' "jq missing" "$FIX/nojq"
nojq 'jq failed' "jq fails" "$FIX/badjq:$PATH"
