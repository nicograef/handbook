# Plan: Harness: settings, guards and hooks

> Source PRD: n/a

## Goal

- The commit secret scan fails closed, and its test stub pins the real gitleaks argv.
- The git guard owns the measured git hazards in every spelling.
- Hooks fail closed through the harness key; py-check reaches Bash edits, uv workspace members and fresh worktrees.
- The hook tests gate `make check`; dead or ignored settings go; the unattended guide describes host auto mode.
- Lands in wave 3 beside ops, after orchestration.

## Architectural decisions

- H-F1 (b): unattended runs use host auto mode; the guide's container sections go.
- O-F1 (a): orchestration deletes the agent bus and its hooks.json SessionStart entry first.
- O-F2 (a): orchestration deletes the plan-run Stop guard; H-C7 tests only the git guard and py-check.
- py-check stays Python-only and gains a Stop/SubagentStop form; `templates/claude-settings.json` stays.
- One py-check root rule: nearest root with `.venv/bin/ruff`; none, and a `pyproject.toml` on the path names ruff, exits 2.
- Fable effort is `medium` in `modelSettings`; H-C14 deletes only the top-level `effortLevel`.
- The git deny lines in `claude/settings.json` stay as the backstop while the plugin is off.
- Single-path discards (`checkout -- <file>`, `restore <file>`) stay allowed; the parser gets no variable expansion.

## Inventory

Commands in criteria run from the repo root of the run worktree.

Owned:
- `scripts/check-repo.sh` — one hook-test contract (H-C7), appended last.
- `plugin/scripts/git-guard.sh` — `scan()`, `leaks()`, `config_write()`, the main segment loop, header items.
- `scripts/test-git-guard.sh` — gitleaks stub, step 9 (broken or absent scanner), step 11 (hook wrapper).
- `plugin/scripts/py-check.sh`, `scripts/test-py-check.sh` — root walk, tool calls, `stub()`.
- `plugin/hooks/hooks.json` — PreToolUse wrapper, PostToolUse matcher `Edit|Write|MultiEdit`, PermissionDenied `cmd:`.
- `claude/settings.json` — deny and ask lists, `effortLevel`, notification keys, `autoMode.environment`, `env`.
- `plugin/.claude-plugin/plugin.json` — `description`.
- `claude/statusline.sh` — `short_model`.
- `guides/unattended-agents.md` — prerequisites, posture table, container sections, usage-limit section, Verify.

Shared files, edited only as the programme's File ownership rows allow:
- `plugin/skills/implement-plan/lead.md` — "Git hazards" intro and its guard-covered rows only.
- `README.md` — the `plugin/scripts/py-check.sh` row only, in its phase's commit; no re-padding.
- `scripts/check-repo.sh` — ops inserts its contract after the netcup contract and renumbers the rest.

Orchestration edits `claude/settings.json`, `plugin/hooks/hooks.json` and `guides/unattended-agents.md` first; this plan starts from that landed base.

## Open questions / Risks

None.

## Phase 1: Git guard fails closed and owns the measured hazards

**Depends on**: none

### Context

- Changes: H-C1, H-C2, H-C6, H-C3 with the lead.md narrowing.
- `plugin/scripts/git-guard.sh` — `scan()`, `leaks()` and `unscanned()`; header items 3, 7, 8 and 10 and the threat model.
- `plugin/scripts/git-guard.sh` — `config_write()`; `gitcmd()` resolves `-C`, global options and flag clusters; `hazard()`, `notliteral()`, `commit_scope()`.
- `scripts/test-git-guard.sh` — the gitleaks stub; steps 1 and 2 (block and pass rows), 7 (repo placement, non-literal precision) and 9 (broken or absent scanner).
- `plugin/skills/implement-plan/lead.md` — section "Git hazards": the intro and its `gc`, `update-ref`, `rebase --update-refs` and `branch -D main` rows.

### What to build

- `scan` and `leaks` exit 2 when gitleaks is absent or exits with anything but 0 or 42, or the repo is no git repo.
- A commit whose repo is unknown blocks with `Blocked: repo not literal (<cause>)`. Unknown: a non-literal `-C` or `cd`, a conditional `cd`, `pushd`, `GIT_DIR`.
- Blocked line: `git-guard: commit not scanned (<cause>). Install the pinned gitleaks with scripts/setup-dev-machine.sh, or commit in a call of its own from a literal repo path.`
- Header item 10 reads: "Blocks the commit when gitleaks is absent or fails, or its repo is not a git repo."
- The stub exits 126 unless its argv equals the guard's exact argv: `git --pre-commit [--staged] --no-banner --redact -v --log-level error --exit-code 42 -- <repo>`. No flag table, no live gitleaks probe.
- Step 9 expects exit 2 with `commit not scanned` for a broken scanner, an absent scanner and a commit outside a git repo.
- Step 7 expects `repo not literal` for `R=/tmp/x; cd $R && git commit -qm x` and `cd $O || cd $WORK; git commit -m x`.
- `config_write` stops counting words at a redirection word (`>`, `>>`, `<`, `2>&1`, `>file`).
- The header's threat model: the guard stops accidental and casual spellings of a hazard. It fails closed where an expansion it cannot read could change which hazard runs.
- A non-literal word blocks only as the command word, before the subcommand except as a `-C` value, or as a hazard subcommand's possible option.
- Deliberate obfuscation, aliases, scripts and interpreters stay outside it; push-time gitleaks in `templates/ci.yml` is the backstop.
- Test rows: `git config core.hooksPath 2>&1` passes; `git config core.hooksPath /dev/null 2>&1` blocks.
- In every spelling the parser resolves (`-C`, `-q`, global options, clusters, abbreviated long options), the guard blocks:
  - mutating `stash` (every form except `list` and `show`): `Blocked: git stash hides work. Commit instead, or compare against HEAD in git worktree add --detach ../<repo>-wt/base HEAD.`
  - `--autostash` or an `autoStash` key on `pull`, `rebase` or `merge`: `Blocked: --autostash or autoStash stashes work. Commit first, then pull, rebase or merge.`
  - `reset --hard` or a non-literal `reset` argument: `Blocked: git reset --hard or a non-literal reset argument discards work. Commit, then git revert.`
  - a `checkout`/`restore` with any path but a plain relative one strictly below its base, `checkout -f`, `switch -f`, and `clean` with `-f`: `Blocked: a whole-tree discard loses work. Commit, then git revert; single-path discards stay allowed.`
  - `rm -f` of other than plain paths, `checkout-index -f`, `read-tree -u` with `--reset` or `-m`, `submodule deinit -f` or `update --force`.
  - `worktree remove -f`/`--force`: `Blocked: git worktree remove --force discards staged work. Use plain git worktree remove and read its refusal.`
  - `send-pack`, checked like `push`.
- Unmeasured hazards stay out: `update-ref`, `gc --prune=now`, `rebase --update-refs`, default-branch `branch -f`/`-D`.
- Must-block rows: `git stash`, `git -C x stash push`, `git reset -q --hard`, `git reset --har`, `git pull --autostash`, `git rebase --autos main`, `git checkout -- .`, `git -C x restore :/`, `git clean -fd`, `git clean -xdf`, `git worktree remove -f ../x`, `git send-pack --force origin main`.
- Must-pass rows: `git log --grep="reset --hard"`, `git -C x checkout -- a.txt`, `git restore a.txt`, `git stash list`, `git stash show`, `git worktree remove ../x`, `git clean -n`, `git checkout -b feature`.
- lead.md "Git hazards":
  - The intro names what `git-guard.sh` blocks in every spelling it resolves, and what `claude/settings.json` denies only in the plain spelling.
  - The rows `stash`, the whole-tree discard row and "Force-push, `--no-verify`" go, and so does the `worktree remove --force` bullet.
  - The `gc`, `update-ref`, `rebase --update-refs` and `branch -D main` rows stay.
  - The foreign-worktree and `index.lock` bullet, the reflog bullet and the heading stay.

### Acceptance criteria

- [x] `jq -nc --arg d "$PWD" '{cwd:$d,tool_input:{command:"git commit -qm x"}}' | GITLEAKS=/bin/false plugin/scripts/git-guard.sh; echo $?` prints `commit not scanned (gitleaks failed` on stderr and `2`.
- [x] `jq -nc --arg c 'R=/tmp/x; cd $R && git commit -qm x' '{cwd:"/tmp",tool_input:{command:$c}}' | GITLEAKS=/bin/true plugin/scripts/git-guard.sh; echo $?` prints `repo not literal` on stderr and `2`.
- [x] `jq -nc '{cwd:"/tmp",tool_input:{command:"git config core.hooksPath 2>&1"}}' | plugin/scripts/git-guard.sh; echo $?` prints `0`.
- [x] `scripts/test-git-guard.sh` passes with every row above. Its precision rows pass `git -C ~/r/$r status --short` and block `git rebase $B` and `git -C $w commit -m x`.
- [x] With the guard's `"$GITLEAKS" git` changed to `"$GITLEAKS" detect` locally, `scripts/test-git-guard.sh` fails; reverted, it passes.
- [x] `grep -nE '^\| (`stash`|`checkout -- \.`|Force-push)' plugin/skills/implement-plan/lead.md` prints nothing, and `grep -c '^| `gc --prune=now`' plugin/skills/implement-plan/lead.md` prints `1`.
- [x] `grep -c '^- `worktree remove --force`' plugin/skills/implement-plan/lead.md` prints `0`.
- [x] `make check` passes (links, prose caps on lead.md).

## Phase 2: Kill denies, effort key, dead notification keys and lead duties

**Depends on**: none

### Context

- Changes: H-C13, H-C14, H-C16.
- `claude/settings.json` — `permissions.deny`; top-level `"effortLevel": "high"`, `"preferredNotifChannel": "auto"`, `"inputNeededNotifEnabled": true`, `"agentPushNotifEnabled": true`; `modelSettings.claude-fable-5-2.effortLevel` `medium`; `autoMode.environment` with `"$defaults"` first.

### What to build

- `permissions.deny` gains `Bash(pkill:*)` and `Bash(killall:*)`.
- Delete top-level `effortLevel`, `preferredNotifChannel`, `inputNeededNotifEnabled` and `agentPushNotifEnabled`. `modelSettings`, `autoUpdatesChannel`, `showTurnDuration` and `defaultMode` stay.
- `autoMode.environment` gains one entry right after `"$defaults"`. A session reads its own transcript and session directory under /home/nico/.claude/projects.
- The same entry lets it remove a worktree it or its resumed run's lead scratchpad names, with plain `git worktree remove`. It deletes the branch with `-d`, or `-D` only when `git cherry` prints no `+` line.

### Acceptance criteria

- [x] `jq -e '.permissions.deny | index("Bash(pkill:*)") and index("Bash(killall:*)")' claude/settings.json` prints `true`.
- [x] `jq -e '[has("effortLevel", "preferredNotifChannel", "inputNeededNotifEnabled", "agentPushNotifEnabled")] | any | not' claude/settings.json` prints `true`.
- [x] `jq -e '.modelSettings["claude-fable-5-2"].effortLevel == "medium" and (.autoMode.environment | index("$defaults") == 0 and (.[1] | startswith("A session reads its own transcript") and contains("git cherry <base> <branch>")))' claude/settings.json` prints `true`.

## Phase 3: Fail closed through `onFailure: "block"`

**Depends on**: 1

### Context

- Change: H-C4.
- `plugin/hooks/hooks.json` — PreToolUse command `g="${CLAUDE_PLUGIN_ROOT}/scripts/git-guard.sh"; [ -x "$g" ] || …`; the PostToolUse wrapper; `description`.
- `scripts/test-git-guard.sh` — step 11 "The plugin hook wrapper fails closed".
- `scripts/check-repo.sh` — contract 7 resolves `${CLAUDE_PLUGIN_ROOT}` hook paths.

### What to build

- Probe first, on a scratch copy of `plugin/` loaded with `claude --plugin-dir`, with `nico@handbook` disabled through `--settings`. A missing, a non-executable and an exit-1 guard must each block one Bash call.
- Probe passes:
  - PreToolUse runs `"${CLAUDE_PLUGIN_ROOT}/scripts/git-guard.sh"` with `"onFailure": "block"` and `"timeout": 15`.
  - PostToolUse runs `"${CLAUDE_PLUGIN_ROOT}/scripts/py-check.sh"` directly.
  - `description`: "The git guard fails closed: a missing, crashing or timed-out guard blocks the Bash call. The other scripts run directly; a failure shows the harness's hook-failed notice."
  - Test step 11 and any header line naming it go.
- Probe fails: add only `onFailure` and `timeout` to the PreToolUse entry; the rest stays.

### Acceptance criteria

- [x] Probe recorded in the phase commit body: each of the three broken guards blocks the Bash call, or which one did not.
- [x] `jq -e '.hooks.PreToolUse[0].hooks[0] | .onFailure == "block" and .timeout == 15' plugin/hooks/hooks.json` prints `true`.
- [x] On a passing probe, `grep -c 'is missing or not executable' plugin/hooks/hooks.json` prints `0`.
- [x] `scripts/check-repo.sh contracts` and `scripts/test-git-guard.sh` pass.

## Phase 4: py-check reaches Bash edits, workspace members and fresh worktrees; denial log capped

**Depends on**: 3

### Context

- Changes: H-C5 + PY-C6 + PY-C7 as one root rule, H-C25.
- `plugin/scripts/py-check.sh` — reads `.tool_input.file_path`; the walk stops at the first `pyproject.toml` and exits 0 without `.venv/bin/ruff`; runs `ruff format`, `ruff check`, `ty check`.
- `scripts/test-py-check.sh` — `stub()` logs "<name> ran"; the clean-file case greps `ty ran`. The test passes with `ruff format` swapped for `ruff check --fix`.
- `plugin/hooks/hooks.json` — PostToolUse matcher `Edit|Write|MultiEdit`; PermissionDenied command `cmd:(.tool_input.command // .tool_input.file_path // "")`.
- `README.md` — row "PostToolUse hook that formats an edited Python file with the project's ruff, then checks it with ruff and ty".

### What to build

- The PostToolUse matcher becomes `Edit|Write`.
- A Stop and a SubagentStop entry run py-check in the same form as the PostToolUse entry after phase 3.
- With no `file_path`, py-check checks each `.py` file that `git status --porcelain` lists in the payload `cwd` and exits 0 at once when none exist. No stamp file.
- Root rule: walk up to the nearest ancestor holding `.venv/bin/ruff`. With none, a `pyproject.toml` on the path that mentions `ruff` exits 2 with `py-check: no .venv in <root>; run uv sync --locked`; otherwise the file is skipped.
- `ruff format`, `ruff check` and `ty check` each gain `--force-exclude`.
- At a stop py-check only checks: `ruff check`, `ruff format --check` and `ty check`. It never rewrites a peer's file.
- With `stop_hook_active` true in the Stop payload, py-check prints its findings on stderr and exits 0. A dirty file it cannot fix never traps the session.
- The header states the file source, the root rule, the three commands and exit 2; the `--fix` reason line stays.
- Test: the stub records `$(basename "$0") $*`. The clean-file case asserts the literal `ruff format`, `ruff check` and `ty check` lines; the missing-ty case the first two. The `grep -c 'ty ran'` line goes.
- New test cases: a Stop payload over a dirty failing file (exit 2), the same with `stop_hook_active` true (exit 0), and a clean one (exit 0); a workspace member checked from the root venv; a fresh worktree (`pyproject.toml` names ruff, no `.venv`, exit 2 with `uv sync --locked`); a ruff-less `pyproject.toml` without venv (exit 0).
- README row: "Hook that formats and checks Python with the project's ruff and ty, after each Edit/Write and on dirty files at every stop".
- The PermissionDenied field reads `cmd:((.tool_input.command // .tool_input.file_path // "")[:300])`.

### Acceptance criteria

- [x] `scripts/test-py-check.sh` passes.
- [x] With the edit-time `ruff format --force-exclude` changed to `ruff check --fix --force-exclude` in py-check.sh locally, `scripts/test-py-check.sh` fails; reverted, it passes.
- [x] With the stop-time `ruff format --check` changed to `ruff format` in py-check.sh locally, `scripts/test-py-check.sh` fails; reverted, it passes.
- [x] `jq -e '.hooks.PostToolUse[0].matcher == "Edit|Write" and (.hooks.Stop | length) == 1 and (.hooks.SubagentStop | length) == 1' plugin/hooks/hooks.json` prints `true`.
- [x] `jq -nc '{tool_input:{command:("x"*1000)}}' | bash -c "$(jq -r '.hooks.PermissionDenied[0].hooks[0].command' plugin/hooks/hooks.json | sed 's|>> .*denials.log.*|; exit 0|')" | jq -r '.cmd | length'` prints `300`.
- [x] `make check` passes (README index, contract 7 for the new entries).

## Phase 5: Hook tests run in `make check` when guard files changed

**Depends on**: none

### Context

- Change: H-C7.
- `scripts/check-repo.sh` — `check_contracts()`; the new contract goes last, after ops' insert.
- `.claude/settings.json` — the repo Stop hook runs the session worktree's `scripts/check-repo.sh`, so the tests run before a session ends.

### What to build

- A new contract in `check_contracts`: when `git status --porcelain` lists a path under `plugin/scripts/` or `plugin/hooks/`, or `scripts/test-git-guard.sh` or `scripts/test-py-check.sh`, it runs those two tests. A failing test logs a violation naming it.
- A clean tree (CI) runs no test here; `make check test` stays the CI gate.

### Acceptance criteria

- [x] With `exit 1` inserted after `set -euo pipefail` in `plugin/scripts/git-guard.sh`, `scripts/check-repo.sh contracts` exits 1 and names `scripts/test-git-guard.sh`; restored, it passes.
- [x] With `exit 1` inserted the same way in `plugin/scripts/py-check.sh`, `scripts/check-repo.sh contracts` exits 1 and names `scripts/test-py-check.sh`; restored, it passes.

## Phase 6: Anchor the `gh api` ask rules to option words

**Depends on**: 2

### Context

- Change: H-C17.
- `claude/settings.json` — `permissions.ask`: `Bash(gh api *-X*)`, `*--method*`, `*-f*`, `*-F*`, `*--input*`; allow `Bash(gh api:*)`.
- `*-f*` matches any `-f` inside a path such as `my-file.md`.

### What to build

- Probe first: a scratch project whose `.claude/settings.json` holds allow `Bash(gh api:*)` and the six rules below. A `gh` stub that logs its argv comes first on PATH, so no call reaches github.com. Run `claude -p --setting-sources project --permission-mode default --output-format json` there per command and read `.permission_denials`.
  - Must run: `gh api repos/o/r/contents/my-file.md`.
  - Must be denied: `gh api -X POST repos/o/r/issues`, `gh api repos/o/r/issues -f title=x`, `gh api --method POST repos/o/r/issues`, `gh api -XPOST repos/o/r/issues`.
- The ask list anchors each short write flag at a word start, flag-first and after a word, bare and in an `-i` cluster.
  - Short rules: `Bash(gh api -X*)`, `Bash(gh api * -X*)`, the same for `-f`, `-F`, `-if`, `-iF` and `-iX`.
  - Long rules: `Bash(gh api *--method*)`, `Bash(gh api *--field*)`, `Bash(gh api *--raw-field*)`, `Bash(gh api *--input*)`.
- Attached values (`-XPOST`, `-ftitle=x`, `-f=title=x`) and `-i` clusters must be denied too.

### Acceptance criteria

- [x] Probe result per command recorded in the phase commit body.
- [x] `jq -e '.permissions.ask | index("Bash(gh api * -f*)") and index("Bash(gh api -iX*)") and index("Bash(gh api *--raw-field*)") and (index("Bash(gh api *-f*)") | not)' claude/settings.json` prints `true`.
- [x] Rerun of the probe against the landed list: the read runs, every write command is denied.

## Phase 7: Switch off the harness's own git instructions

**Depends on**: 6

### Context

- Change: RG-C7.
- `claude/settings.json` — no `includeGitInstructions` key.
- The Bash tool text "Commit or push only when the user asks" contradicts global.md's commit-without-asking rule in every session.

### What to build

- Probe first: `claude -p --settings '{"includeGitInstructions":false}' 'Quote verbatim every sentence of your Bash tool description containing "Commit or push". Reply NONE if there is none.'`, and the same without `--settings` as control.
- Probe answers NONE and the control quotes the line: add `"includeGitInstructions": false` to `claude/settings.json`.
- Probe still quotes the line: the phase lands nothing and the run report names RG-C7 as refuted.

### Acceptance criteria

- [x] Both probe answers recorded in the phase commit body, or in the run report when nothing lands.
- [x] On a passing probe, `jq .includeGitInstructions claude/settings.json` prints `false`.

## Phase 8: Browser env lines for the web-researcher

**Depends on**: 7

### Context

- Change: SC-C5 env lines. Probe P1 passed (commit 0486b08).
- `claude/settings.json` — `env`.
- Scaffolding phase 4 installs the Chromium snap; this phase owns only the two keys.

### What to build

- `env` gains `"PLAYWRIGHT_MCP_EXECUTABLE_PATH": "/snap/bin/chromium"` and `"PLAYWRIGHT_MCP_ISOLATED": "true"`.

### Acceptance criteria

- [x] `jq -e '.env.PLAYWRIGHT_MCP_EXECUTABLE_PATH == "/snap/bin/chromium" and .env.PLAYWRIGHT_MCP_ISOLATED == "true"' claude/settings.json` prints `true`.

## Phase 9: Plugin description and status line model name

**Depends on**: none

### Context

- Changes: H-C23, H-C24.
- `plugin/.claude-plugin/plugin.json` — `description` "Nico's shared skills, the web-researcher agent, the git and plan-run guard hooks and the Catppuccin theme".
- `claude/statusline.sh` — `short_model=$(echo "$model" | grep -oiE 'opus|sonnet' | head -1)` and its fallback.

### What to build

- `description`: "Nico's shared skills, agent, hooks and theme". README stays the one enumeration.
- The status line prints `$model` as given; `short_model` and its fallback go.

### Acceptance criteria

- [x] `jq -r .description plugin/.claude-plugin/plugin.json` prints `Nico's shared skills, agent, hooks and theme`.
- [x] `echo '{"model":{"display_name":"Opus 5.5"},"workspace":{"current_dir":"/tmp"}}' | bash claude/statusline.sh` shows `Opus 5.5`.
- [x] `grep -c short_model claude/statusline.sh` prints `0`.

## Phase 10: Unattended guide: facts and host auto mode

**Depends on**: none

### Context

- Changes: H-C19, H-C9.
- `guides/unattended-agents.md` — "Claude Code v2.1.234 or later"; "backing off up to 5 minutes"; "up to 300 times, roughly three hours"; section "Let an open session wait out a usage limit" with its three restating bullets.
- `guides/unattended-agents.md` — posture table row "Unattended"; sections "Add Claude Code to the dev container", "Snapshot what the host runs", "Start the run in the container", "Check what the host will run", "Verify"; Docker and devcontainer prerequisites; `<handbook>`.
- v2.1.321 is the floor for the default Fable model; GNOME suspends after 30 idle minutes on battery.

### What to build

- The prerequisite reads "Claude Code v2.1.321 or later (`claude --version`)."
- The watchdog bullets read "…retries `429` and `529` capacity errors indefinitely." and "…up to 300 times."
- The usage-limit section keeps its heading and Expected line. Its body: "A claude.ai usage limit mid-task makes an open interactive session wait and continue after the reset." plus one line linking the vendor page "Wait for a usage limit to reset" for limits and exclusions. The `autoContinueAtUsageLimit` sentence and the three bullets go.
- Probe first: in the configured session, a command matching an `ask` rule returns a denial with no prompt.
- The Unattended row reads auto mode, stopping on `deny` rules, the classifier and denied `ask` rules.
- The four container sections, the Docker and devcontainer prerequisites, `<handbook>` and the container Verify line go.
- One "Start the run" block: `systemd-inhibit --what=idle:sleep env CLAUDE_CODE_RETRY_WATCHDOG=1 claude --permission-mode auto --settings '{"permissions":{"denyInsteadOfPrompting":true}}'`.

### Acceptance criteria

- [x] The `ask`-to-denial probe result is recorded in the phase commit body.
- [x] `grep -nE '2\.1\.234|5 minutes|three hours' guides/unattended-agents.md` prints nothing.
- [x] `grep -c 'systemd-inhibit --what=idle:sleep' guides/unattended-agents.md` prints at least `1`.
- [x] `grep -cE 'devcontainer|bypassPermissions' guides/unattended-agents.md` prints `0`.
- [x] `make check` passes (links, prose caps).
