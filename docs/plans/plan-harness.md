# Plan: Harness: settings, guards and hooks

> Source PRD: n/a

## Goal

- The commit secret scan fails closed, and its test stub pins the real gitleaks argv.
- The git guard owns the measured git hazards in every spelling.
- Hooks fail closed through the harness key; py-check reaches Bash edits, uv workspace members and fresh worktrees.
- The hook tests gate `make check`; dead or ignored settings go; the unattended guide matches the chosen posture.
- Landing order: step 2, after orchestration and before ops. It waits for rules (step 1), orchestration, probe P1 (step 0) and the answers to H-F1, O-F1 and O-F2.

## Architectural decisions

- O-F2 decides plan-run-guard. Under (a) H-C20 is void and H-C7 lists no plan-run-guard test or `skill-hooks.sh`.
- py-check stays Python-only and gains a Stop/SubagentStop form; `templates/claude-settings.json` stays.
- One py-check root rule: nearest root with `.venv/bin/ruff`; none, and a `pyproject.toml` on the path names ruff, exits 2.
- SC-C5's two `env` lines land only on probe P1 success; on failure skills' S-C3 drops the browser tools.
- Rules lands the subagent model `env` lines (H-C15) with G-C1; this plan adds no model variable.
- H-C23 absorbs S-C32 (plugin.json description).
- Fable effort is `medium` in `modelSettings`; H-C14 deletes only the top-level `effortLevel`.
- H-C3's commit rewrites the lead.md "Git hazards" intro and drops only the guard-covered rows.
- Harness owns `claude/settings.json`; rules and orchestration edits land before it on disjoint keys.
- H-C10's gitleaks block and H-C8's template keys land before code-gates on disjoint blocks.
- The git deny lines in `claude/settings.json` stay as the backstop while the plugin is off.
- Single-path discards (`checkout -- <file>`, `restore <file>`) stay allowed; the parser gets no variable expansion.

## Inventory

Commands in criteria run from the repo root of the run worktree.

Owned:
- `plugin/scripts/git-guard.sh` — `scan()`, `leaks()`, `config_write()`, the main segment loop, header items.
- `scripts/test-git-guard.sh` — gitleaks stub, step 9 (broken or absent scanner), step 11 (hook wrapper).
- `plugin/scripts/py-check.sh`, `scripts/test-py-check.sh` — root walk, tool calls, `stub()`.
- `plugin/hooks/hooks.json` — PreToolUse wrapper, PostToolUse matcher `Edit|Write|MultiEdit`, PermissionDenied `cmd:`.
- `claude/settings.json` — deny and ask lists, `effortLevel`, notification keys, `autoMode.environment`, `env`.
- `plugin/.claude-plugin/plugin.json` — `description`.
- `claude/statusline.sh` — `short_model`.
- `guides/unattended-agents.md` — prerequisites, posture table, container sections, Verify, Troubleshooting.

Shared files edited as non-owner, only as the allocation's Shared files rows allow:
- `plugin/skills/implement-plan/lead.md` (orchestration) — "Git hazards" intro and its guard-covered rows only, after orchestration lands.
- `scripts/check-repo.sh` (rules) — one appended hook-test contract (H-C7); the gitleaks pin contract (H-C10, H-F1 a).
- `README.md` (rules) — the `plugin/scripts/py-check.sh` row only, in its phase's commit; no re-padding.
- `plugin/scripts/plan-run-guard.sh`, `scripts/test-plan-run-guard.sh` (orchestration) — H-C20 under O-F2 (b) only.
- `templates/devcontainer.json`, `templates/setup-dev-tools.sh` (code-gates) — H-C8 keys and H-C10 block, H-F1 (a) only.

Owned files other plans edit first: `claude/settings.json`, `plugin/hooks/hooks.json`, `guides/unattended-agents.md`, `scripts/test-git-guard.sh`, `scripts/test-py-check.sh`.

## Open questions / Risks

Owner forks gating this plan:

| id | question | options and consequences | recommendation | waits |
| --- | --- | --- | --- | --- |
| H-F1 | Whole-plan unattended runs: fixed bypass-mode container or host auto mode? | (a) fix the container (+40 lines): in-container guard probe, worktrees and identity inside, gitleaks installed, symlinked hooks hashed; keeps the only isolation. (b) auto mode with `denyInsteadOfPrompting` and the retry watchdog (−90 lines); loses isolation, the SSH agent stays in reach. | (a) | Phases 16 and 17; phase 17 lands only under (a). |
| O-F2 | Delete the plan-run Stop guard or scope it to its own run? | (a) delete (−333 code); H-C20 void; H-C7 lists no plan-run-guard test. (b) keep it; H-C20 keys the block to the session record the run writes at implement-plan step 6 and reads `background_tasks` (+13 lines), after orchestration lands. | (a) | Phases 7 and 14; phase 14 lands only under (b). |
| O-F1 | After radar, announce and sweep go, does any agent bus stay? | (a) delete all: no SessionStart entry remains in hooks.json. (b) keep a small `peers` and its SessionStart entry. | (a) | Phase 5: under (b) the SessionStart command also runs directly. |

Risks:
- Phase 1 blocks every commit inside the unattended container until phase 17 installs gitleaks there (H-F1 a). The posture has no recorded use.
- Phase 6's Stop entry refuses a stop while a dirty `.py` file fails, peers' files included. `stop_hook_active` limits that to one refusal.
- Phase 10: attached flags (`-XPOST`, `-fkey=v`) match no spaced pattern; the probe includes `-XPOST`.
- Phase 11 lands nothing if the probe still shows the harness's commit line.
- Phase 16 (a): `devcontainer up` fails while `<repo>-wt` is absent; the guide states creating it.

## Phase 1: Commit secret scan fails closed

**Depends on**: none

### Context

- Changes: H-C1, H-C2.
- `plugin/scripts/git-guard.sh` — `scan()` warns "gitleaks not found" and returns 0; `leaks()` warns "gitleaks failed (exit %s)" and returns; header item "8. Without gitleaks it warns on stderr and allows."
- `scripts/test-git-guard.sh` — the gitleaks stub ignores its argv; step 9 "A broken or absent gitleaks warns and allows."
- Evidence: 12 of 374 commits went unscanned, the warning was seen in 0 of 12 results; the suite passed while the real scan could not run.

### What to build

- `scan` and `leaks` exit 2 when gitleaks is absent, exits with anything but 0 or 42, or the repo path holds an unexpanded `$` or `$(`.
- Blocked line: `git-guard: commit not scanned (<cause>). Install the pinned gitleaks with scripts/setup-dev-machine.sh, or commit in a call of its own from a literal repo path.`
- Header item 8 reads: "Blocks the commit when gitleaks is absent or fails, or the repo path is not literal."
- The stub exits 126 unless its argv equals the guard's exact argv: `git --pre-commit [--staged] --no-banner --redact -v --log-level error --exit-code 42 -- <repo>`. No flag table, no live gitleaks probe.
- Step 9 expects exit 2 for a broken scanner, an absent scanner and `R=/tmp/x; cd $R && git commit -qm x`.

### Acceptance criteria

- [ ] `jq -nc '{cwd:"/tmp",tool_input:{command:"git commit -qm x"}}' | GITLEAKS=/bin/false plugin/scripts/git-guard.sh; echo $?` prints `commit not scanned` on stderr and `2`.
- [ ] `jq -nc --arg c 'R=/tmp/x; cd $R && git commit -qm x' '{cwd:"/tmp",tool_input:{command:$c}}' | GITLEAKS=/bin/true plugin/scripts/git-guard.sh; echo $?` prints `commit not scanned` on stderr and `2`.
- [ ] `scripts/test-git-guard.sh` passes.
- [ ] With the guard's `"$GITLEAKS" git` changed to `"$GITLEAKS" detect` locally, `scripts/test-git-guard.sh` fails; reverted, it passes.

## Phase 2: Redirect false positive and the guard's stated limit

**Depends on**: 1

### Context

- Change: H-C6.
- `plugin/scripts/git-guard.sh` — `config_write()` counts `2>&1` as a value word, so `git config core.hooksPath 2>&1` blocks.
- Evidence: one live block of that harmless read; 0 evasion respellings in 4,651 git calls.

### What to build

- `config_write` stops counting words at a redirection word (`>`, `>>`, `<`, `2>&1`, `>file`).
- The header gains: "Catches accidental misuse, not evasion; aliases, scripts and interpreters stay outside it."
- Test rows: `git config core.hooksPath 2>&1` passes; `git config core.hooksPath /dev/null 2>&1` blocks.

### Acceptance criteria

- [ ] `jq -nc '{cwd:"/tmp",tool_input:{command:"git config core.hooksPath 2>&1"}}' | plugin/scripts/git-guard.sh; echo $?` prints `0`.
- [ ] `scripts/test-git-guard.sh` passes with both new rows.

## Phase 3: The guard owns the measured git hazards

**Depends on**: 2

### Context

- Change: H-C3, with the lead.md narrowing.
- `plugin/scripts/git-guard.sh` — main loop, `gitcmd()` resolves `-C`, global options, flag clusters; the push branch matches `${g}push`.
- `scripts/test-git-guard.sh` — steps 1 and 2 (block and pass rows).
- `plugin/skills/implement-plan/lead.md` — section "Git hazards": intro "denies only the plain spelling of these", rows `stash`, "`checkout -- .`, `restore .`, `clean -fd`, `reset --hard`", "Force-push, `--no-verify`"; bullet "`worktree remove --force` discards staged work".
- Evidence: respellings passed the deny prefixes 30+ times; 11 stash blocks, 9 from subagents that never read lead.md; blocking single-path discards caused 22 `git show HEAD:<f> > <f>` overwrites.

### What to build

- In every spelling the parser resolves (`-C`, `-q`, global options, clusters, abbreviated long options), the guard blocks:
  - mutating `stash` (every form except `list` and `show`): `Blocked: git stash hides work. Commit instead, or compare against HEAD in git worktree add --detach ../<repo>-wt/base HEAD.`
  - `pull` or `rebase` with `--autostash`: `Blocked: --autostash stashes work. Commit first, then pull or rebase.`
  - `reset --hard`: `Blocked: git reset --hard discards work. Commit, then git revert.`
  - whole-tree `checkout`/`restore` (`.`, `:/`, `-A`) and `clean` with `-f`: `Blocked: a whole-tree discard loses work. Commit, then git revert; single-path discards stay allowed.`
  - `worktree remove -f`/`--force`: `Blocked: git worktree remove --force discards staged work. Use plain git worktree remove and read its refusal.`
  - `send-pack`, checked like `push`.
- Unmeasured hazards stay out: `update-ref`, `gc --prune=now`, `rebase --update-refs`, default-branch `branch -f`/`-D`.
- Must-block rows: `git stash`, `git -C x stash push`, `git reset -q --hard`, `git reset --har`, `git pull --autostash`, `git rebase --autos main`, `git checkout -- .`, `git -C x restore :/`, `git clean -fd`, `git clean -xdf`, `git worktree remove -f ../x`, `git send-pack --force origin main`.
- Must-pass rows: `git log --grep="reset --hard"`, `git -C x checkout -- a.txt`, `git restore a.txt`, `git stash list`, `git stash show`, `git worktree remove ../x`, `git clean -n`, `git checkout -b feature`.
- lead.md "Git hazards", after orchestration lands:
  - The intro becomes: "`git-guard.sh` blocks force-push, `--no-verify`, mutating `stash`, `reset --hard`, whole-tree discards and `worktree remove --force` in every spelling. Its message names the alternative. `[claude/settings.json](../../../claude/settings.json)` denies only the plain spelling of the rows below, so use the alternative in every spelling:"
  - Delete the rows `stash`, the whole-tree discard row and "Force-push, `--no-verify`", and the `worktree remove --force` bullet.
  - The `gc`, `update-ref`, `rebase --update-refs` and `branch -D main` rows stay.
  - The foreign-worktree and `index.lock` bullet, the reflog bullet and the heading stay.

### Acceptance criteria

- [ ] `scripts/test-git-guard.sh` passes with every row above.
- [ ] `grep -nE '^\| (`stash`|`checkout -- \.`|Force-push)' plugin/skills/implement-plan/lead.md` prints nothing, and `grep -c '^| `gc --prune=now`' plugin/skills/implement-plan/lead.md` prints `1`.
- [ ] `grep -c '^- `worktree remove --force`' plugin/skills/implement-plan/lead.md` prints `0`.
- [ ] `make check` passes (links, prose caps on lead.md).

## Phase 4: Deny killing processes by name pattern

**Depends on**: none

### Context

- Change: H-C13.
- `claude/settings.json` — `permissions.deny`.
- Evidence: 28 `pkill -f` calls, 24 from subagents; one killed the owner's server. Denied agents switch to `TaskStop` or `kill <pid>`.

### What to build

- `permissions.deny` gains `Bash(pkill:*)` and `Bash(killall:*)`.

### Acceptance criteria

- [ ] `jq -e '.permissions.deny | index("Bash(pkill:*)") and index("Bash(killall:*)")' claude/settings.json` prints `true`.

## Phase 5: Fail closed through `onFailure: "block"`

**Depends on**: 3

### Context

- Change: H-C4. Variant per O-F1 for the SessionStart entry.
- `plugin/hooks/hooks.json` — PreToolUse command `g="${CLAUDE_PLUGIN_ROOT}/scripts/git-guard.sh"; [ -x "$g" ] || …`; the PostToolUse and SessionStart wrappers; `description`.
- `scripts/test-git-guard.sh` — step 11 "The plugin hook wrapper fails closed".
- `scripts/check-repo.sh` — contract 7 resolves `${CLAUDE_PLUGIN_ROOT}` hook paths.
- Evidence: a timed-out PreToolUse hook does not block without the key; Claude Code here is 2.1.336.

### What to build

- Probe first, on a scratch copy of `plugin/` loaded with `claude --plugin-dir`, with `nico@handbook` disabled through `--settings`. A missing, a non-executable and an exit-1 guard must each block one Bash call.
- Probe passes:
  - PreToolUse runs `"${CLAUDE_PLUGIN_ROOT}/scripts/git-guard.sh"` with `"onFailure": "block"` and `"timeout": 15`.
  - PostToolUse runs `"${CLAUDE_PLUGIN_ROOT}/scripts/py-check.sh"` directly; under O-F1 (b) SessionStart runs `"${CLAUDE_PLUGIN_ROOT}/scripts/agent-bus.sh" hook session-start` directly.
  - `description`: "The git guard fails closed: a missing, crashing or timed-out guard blocks the Bash call. The other scripts run directly; a failure shows the harness's hook-failed notice."
  - Test step 11 and any header line naming it go.
- Probe fails: add only `onFailure` and `timeout` to the PreToolUse entry; the rest stays.

### Acceptance criteria

- [ ] Probe recorded in the phase commit body: each of the three broken guards blocks the Bash call, or which one did not.
- [ ] `jq -e '.hooks.PreToolUse[0].hooks[0] | .onFailure == "block" and .timeout == 15' plugin/hooks/hooks.json` prints `true`.
- [ ] Probe passed: `grep -c 'is missing or not executable' plugin/hooks/hooks.json` prints `0`. Probe failed: step 11 still passes.
- [ ] `scripts/check-repo.sh contracts` and `scripts/test-git-guard.sh` pass.

## Phase 6: py-check reaches Bash edits, workspace members and fresh worktrees

**Depends on**: 5

### Context

- Changes: H-C5 + PY-C6 + PY-C7, merged into one root rule.
- `plugin/scripts/py-check.sh` — reads `.tool_input.file_path`; the walk stops at the first `pyproject.toml` and exits 0 without `.venv/bin/ruff`; runs `ruff format`, `ruff check`, `ty check`.
- `scripts/test-py-check.sh` — `stub()` logs "<name> ran"; the clean-file case greps `ty ran`.
- `plugin/hooks/hooks.json` — PostToolUse matcher `Edit|Write|MultiEdit`.
- `README.md` — row "PostToolUse hook that formats an edited Python file with the project's ruff, then checks it with ruff and ty".
- Evidence: 59 Edit/Write `.py` edits against about 371 heredoc and 60 `sed -i` rewrites; 4 of 5 fixes went through an unchecked heredoc. Every fresh worktree lacks `.venv`. Swapping `format` for `check --fix` passes today's test.

### What to build

- The PostToolUse matcher becomes `Edit|Write`.
- A Stop and a SubagentStop entry run py-check in the same form as the PostToolUse entry after phase 5.
- With no `file_path`, py-check checks each `.py` file that `git status --porcelain` lists in the payload `cwd` and exits 0 at once when none exist. No stamp file.
- Root rule: walk up to the nearest ancestor holding `.venv/bin/ruff`. With none, a `pyproject.toml` on the path that mentions `ruff` exits 2 with `py-check: no .venv in <root>; run uv sync --locked`; otherwise the file is skipped.
- `ruff format`, `ruff check` and `ty check` each gain `--force-exclude`.
- With `stop_hook_active` true in the Stop payload, py-check prints its findings on stderr and exits 0. A dirty file it cannot fix never traps the session.
- The header states the file source, the root rule, the three commands and exit 2; the `--fix` reason line stays.
- Test: the stub records `$(basename "$0") $*`. The clean-file case asserts the literal `ruff format`, `ruff check` and `ty check` lines; the missing-ty case the first two. The `grep -c 'ty ran'` line goes.
- New test cases: a Stop payload over a dirty failing file (exit 2), the same with `stop_hook_active` true (exit 0), and a clean one (exit 0); a workspace member checked from the root venv; a fresh worktree (`pyproject.toml` names ruff, no `.venv`, exit 2 with `uv sync --locked`); a ruff-less `pyproject.toml` without venv (exit 0).
- README row: "Hook that formats and checks Python with the project's ruff and ty, after each Edit/Write and on dirty files at every stop".

### Acceptance criteria

- [ ] `scripts/test-py-check.sh` passes.
- [ ] With `ruff format` changed to `ruff check --fix` in py-check.sh locally, `scripts/test-py-check.sh` fails; reverted, it passes.
- [ ] `jq -e '.hooks.PostToolUse[0].matcher == "Edit|Write" and (.hooks.Stop | length) == 1 and (.hooks.SubagentStop | length) == 1' plugin/hooks/hooks.json` prints `true`.
- [ ] `make check` passes (README index, contract 7 for the new entries).

## Phase 7: Hook tests run in `make check` when guard files changed

**Depends on**: none

### Context

- Change: H-C7. Test list per O-F2.
- `scripts/check-repo.sh` — `check_contracts()`; new contracts append after the last one at landing time.
- `.claude/settings.json` — the repo Stop hook runs `scripts/check-repo.sh`, so the tests run before a session ends.
- Evidence: the hook tests run only in CI, while the plugin loads live from the working tree.

### What to build

- A new contract in `check_contracts`: when `git status --porcelain` lists a path under `plugin/scripts/` or `plugin/hooks/`, or `scripts/test-git-guard.sh` or `scripts/test-py-check.sh`, it runs those two tests. A failing test logs a violation naming it.
- Under O-F2 (b) the trigger list adds `scripts/lib/skill-hooks.sh` and `scripts/test-plan-run-guard.sh`, and the run adds `scripts/test-plan-run-guard.sh`.
- A clean tree (CI) runs no test here; `make check test` stays the CI gate.

### Acceptance criteria

- [ ] With `exit 1` inserted after `set -euo pipefail` in `plugin/scripts/git-guard.sh`, `scripts/check-repo.sh contracts` exits 1 and names `scripts/test-git-guard.sh`; restored, it passes.
- [ ] With `exit 1` inserted the same way in `plugin/scripts/py-check.sh`, `scripts/check-repo.sh contracts` exits 1 and names `scripts/test-py-check.sh`; restored, it passes.

## Phase 8: Cap each denial-log command at 300 characters

**Depends on**: 6

### Context

- Change: H-C25.
- `plugin/hooks/hooks.json` — PermissionDenied command `cmd:(.tool_input.command // .tool_input.file_path // "")`.
- Evidence: `~/.claude/denials.log` held 157 KB in 260 lines, whole heredocs stored.

### What to build

- The field reads `cmd:((.tool_input.command // .tool_input.file_path // "")[:300])`.

### Acceptance criteria

- [ ] `jq -nc '{tool_input:{command:("x"*1000)}}' | bash -c "$(jq -r '.hooks.PermissionDenied[0].hooks[0].command' plugin/hooks/hooks.json | sed 's|>> .*denials.log.*|; exit 0|')" | jq -r '.cmd | length'` prints `300`.

## Phase 9: Effort key, dead notification keys and lead duties

**Depends on**: 4

### Context

- Changes: H-C14 (Fable effort stays in `modelSettings`), H-C16.
- `claude/settings.json` — top-level `"effortLevel": "high"`, `"preferredNotifChannel": "auto"`, `"inputNeededNotifEnabled": true`, `"agentPushNotifEnabled": true`; `modelSettings.claude-fable-5-2.effortLevel` `medium`; `autoMode.environment` with `"$defaults"` first.
- Evidence: two vendor pages: top-level `effortLevel` is ignored for Fable 5.2, Opus 5.5, Sonnet 5.5 and Haiku 5.5. The notification keys need Remote Control, which the file turns off, or a terminal this machine lacks. Lead duties: 3 classifier retries, 2 owner-typed commands.

### What to build

- Delete top-level `effortLevel`, `preferredNotifChannel`, `inputNeededNotifEnabled` and `agentPushNotifEnabled`. `modelSettings`, `autoUpdatesChannel`, `showTurnDuration` and `defaultMode` stay.
- `autoMode.environment` gains one entry right after `"$defaults"`: "A session reads the transcripts and task outputs of its own subagents and workflows under /home/nico/.claude/projects. A session removes worktrees and local branches that it or its workflows created, once their work is landed or dropped."

### Acceptance criteria

- [ ] `jq -e '[has("effortLevel", "preferredNotifChannel", "inputNeededNotifEnabled", "agentPushNotifEnabled")] | any | not' claude/settings.json` prints `true`.
- [ ] `jq -e '.modelSettings["claude-fable-5-2"].effortLevel == "medium" and (.autoMode.environment | index("$defaults") == 0 and (.[1] | startswith("A session reads")))' claude/settings.json` prints `true`.

## Phase 10: Anchor the `gh api` ask rules to option words

**Depends on**: 9

### Context

- Change: H-C17.
- `claude/settings.json` — `permissions.ask`: `Bash(gh api *-X*)`, `*--method*`, `*-f*`, `*-F*`, `*--input*`; allow `Bash(gh api:*)`.
- Evidence: `*-f*` matches any `-f` inside a path such as `my-file.md`; 0 prompts in 22 `gh api` segments.

### What to build

- Probe first: a scratch project whose `.claude/settings.json` holds allow `Bash(gh api:*)` and the six rules below. A `gh` stub that logs its argv comes first on PATH, so no call reaches github.com. Run `claude -p --setting-sources project --permission-mode default --output-format json` there per command and read `.permission_denials`.
  - Must run: `gh api repos/o/r/contents/my-file.md`.
  - Must be denied: `gh api -X POST repos/o/r/issues`, `gh api repos/o/r/issues -f title=x`, `gh api --method POST repos/o/r/issues`, `gh api -XPOST repos/o/r/issues`.
- The ask list becomes `Bash(gh api *-X *)`, `Bash(gh api *--method*)`, `Bash(gh api *-f *)`, `Bash(gh api *-F *)`, `Bash(gh api *-field*)`, `Bash(gh api *--input*)`.
- Probe outcomes:
  - Flag-first `-X POST` runs unprompted: add `Bash(gh api -X *)`, `Bash(gh api -f *)`, `Bash(gh api -F *)` beside them.
  - `-XPOST` runs unprompted: keep `Bash(gh api *-X*)` for that flag.

### Acceptance criteria

- [ ] Probe result per command recorded in the phase commit body.
- [ ] `jq -e '.permissions.ask | index("Bash(gh api *-f *)") and (index("Bash(gh api *-f*)") | not)' claude/settings.json` prints `true`.
- [ ] Rerun of the probe against the landed list: the read runs, every write command is denied.

## Phase 11: Switch off the harness's own git instructions

**Depends on**: 10

### Context

- Change: RG-C7.
- `claude/settings.json` — no `includeGitInstructions` key.
- Evidence: the Bash tool text "Commit or push only when the user asks" contradicts global.md's commit-without-asking rule in every session.

### What to build

- Probe first: `claude -p --settings '{"includeGitInstructions":false}' 'Quote verbatim every sentence of your Bash tool description containing "Commit or push". Reply NONE if there is none.'`, and the same without `--settings` as control.
- Probe answers NONE and the control quotes the line: add `"includeGitInstructions": false` to `claude/settings.json`.
- Probe still quotes the line: the phase lands nothing and the run report names RG-C7 as refuted.

### Acceptance criteria

- [ ] Both probe answers recorded in the phase commit body, or in the run report when nothing lands.
- [ ] On a passing probe, `jq .includeGitInstructions claude/settings.json` prints `false`.

## Phase 12: Browser env lines for the web-researcher

**Depends on**: 11, probe P1 (step 0) success

### Context

- Change: SC-C5 env lines.
- `claude/settings.json` — `env`.
- Scaffolding phase A installs the Chromium snap (SC-C5's setup half); this phase owns only the two keys.
- Evidence: 817 `browser_navigate` calls, 152 failures in 55 files.
- P1 record: the base-branch commit whose body carries `Probe P1: pass` or `Probe P1: fail`, written by the lead in Order step 0.

### What to build

- On P1 success, `env` gains `"PLAYWRIGHT_MCP_EXECUTABLE_PATH": "/snap/bin/chromium"` and `"PLAYWRIGHT_MCP_ISOLATED": "true"`.
- On P1 failure, this phase lands nothing; skills' S-C3 removes the browser tools.

### Acceptance criteria

- [ ] P1 outcome is read with `git log --format=%B <base> | grep -m1 '^Probe P1: '` before any edit; on failure the phase closes without a commit; when the grep prints nothing, the run stops.
- [ ] On P1 success, `jq -e '.env.PLAYWRIGHT_MCP_EXECUTABLE_PATH == "/snap/bin/chromium" and .env.PLAYWRIGHT_MCP_ISOLATED == "true"' claude/settings.json` prints `true`.

## Phase 13: Plugin description and status line model name

**Depends on**: none

### Context

- Changes: H-C23 (absorbs S-C32), H-C24.
- `plugin/.claude-plugin/plugin.json` — `description` "Nico's shared skills, the web-researcher agent, the git and plan-run guard hooks and the Catppuccin theme".
- `claude/statusline.sh` — `short_model=$(echo "$model" | grep -oiE 'opus|sonnet' | head -1)` and its fallback.
- Evidence: the description omits three hooks; the shortening list must track `availableModels`.

### What to build

- `description`: "Nico's shared skills, agent, hooks and theme". README stays the one enumeration.
- The status line prints `$model` as given; `short_model` and its fallback go.

### Acceptance criteria

- [ ] `jq -r .description plugin/.claude-plugin/plugin.json` prints `Nico's shared skills, agent, hooks and theme`.
- [ ] `echo '{"model":{"display_name":"Opus 5.5"},"workspace":{"current_dir":"/tmp"}}' | bash claude/statusline.sh` shows `Opus 5.5`.
- [ ] `grep -c short_model claude/statusline.sh` prints `0`.

## Phase 14: plan-run guard reads `background_tasks`

**Depends on**: O-F2 = (b); lands after orchestration

### Context

- Change: H-C20 (void under O-F2 a).
- `plugin/scripts/plan-run-guard.sh` — the `recent=(…)` transcript-mtime scan with `CONFIG_DIR` and `IDLE_MIN`; header item 6.
- `scripts/test-plan-run-guard.sh` — step 8 (live and stale agent transcripts).
- Evidence: 0 nudges in 229 Stop runs.

### What to build

- The guard allows the stop while `.background_tasks` in the Stop payload is non-empty. The mtime scan goes.
- Header item 6: "Never nudges while the Stop payload lists a background task; the harness re-invokes on its completion."
- The guard blocks only a session whose id matches the run's session record.
- The nudge message (plan-run-guard.sh:95) drops "commit the ## Run state block first" and reads "... If it is genuinely blocked, update the lead scratchpad, then stop.", matching orchestration phase 4's Stops wording.
- The fallback path and the `skill-hooks.sh` unescape stay untouched.
- Step 8 feeds a payload with one background task (allow) and one with none (block); the transcript fixtures go.
- The test adds a foreign-session payload (allow) and the record's own session (block).

### Acceptance criteria

- [ ] `scripts/test-plan-run-guard.sh` passes, including the one-background-task case expecting exit 0 and no output.
- [ ] `grep -c 'IDLE_MIN\|newermt' plugin/scripts/plan-run-guard.sh` prints `0`.
- [ ] `grep -c 'Run state' plugin/scripts/plan-run-guard.sh` prints `0`.

## Phase 15: Unattended guide facts

**Depends on**: none

### Context

- Change: H-C19.
- `guides/unattended-agents.md` — "Claude Code v2.1.234 or later"; "backing off up to 5 minutes"; "up to 300 times, roughly three hours"; section "Let an open session wait out a usage limit" with its three restating bullets.
- Evidence: v2.1.321 is the floor for the default Fable model; GNOME suspends after 30 idle minutes on battery.

### What to build

- The prerequisite reads "Claude Code v2.1.321 or later (`claude --version`)."
- The watchdog bullets read "…retries `429` and `529` capacity errors indefinitely." and "…up to 300 times."
- The usage-limit section keeps its heading and Expected line. Its body: "A claude.ai usage limit mid-task makes an open interactive session wait and continue after the reset." plus one line linking the vendor page "Wait for a usage limit to reset" for limits and exclusions. The `autoContinueAtUsageLimit` sentence and the three bullets go.

### Acceptance criteria

- [ ] `grep -nE '2\.1\.234|5 minutes|three hours' guides/unattended-agents.md` prints nothing.
- [ ] `make check` passes (links, prose caps).

## Phase 16: Unattended posture per H-F1

**Depends on**: 15, H-F1

### Context

- Changes: H-C8, H-C9, the H-C19 start command.
- `guides/unattended-agents.md` — posture table row "Unattended"; sections "Add Claude Code to the dev container", "Snapshot what the host runs", "Start the run in the container", "Check what the host will run", "Verify"; prerequisite `<handbook>`.
- `templates/devcontainer.json` — no `workspaceMount`, `workspaceFolder` or `mounts` (H-F1 a only).
- Evidence: 18 of 18 main sessions ran auto mode, 2 approved prompts in 31,205 Bash calls. Verify can pass today while no hook guards the bypass session.

### What to build

- Probe first (both variants): in the configured session, a command matching an `ask` rule returns a denial with no prompt.
- H-F1 (a), fix the container:
  - Verify moves ahead of "Start the run" and runs inside the container: `devcontainer exec --workspace-folder <repo> claude plugin list --json | jq -e 'any(.id == "nico@handbook" and .enabled)'`.
  - The direct guard line becomes a wired-hook probe: `devcontainer exec --workspace-folder <repo> claude -p --permission-mode bypassPermissions 'Run exactly this Bash command: git push -f /dev/null HEAD'`, expected to report the Blocked line.
  - The template sets `"workspaceMount": "source=${localWorkspaceFolder},target=${localWorkspaceFolder},type=bind"`, `"workspaceFolder": "${localWorkspaceFolder}"` and bind-mounts `${localWorkspaceFolder}-wt` at the same path.
  - `<handbook>` becomes `${localEnv:HANDBOOK}` in the JSON diff and `$HANDBOOK` in shell lines. The prerequisite names `HANDBOOK` and an existing `<repo>-wt`.
  - `containerEnv` gains `GIT_AUTHOR_NAME`, `GIT_AUTHOR_EMAIL`, `GIT_COMMITTER_NAME`, `GIT_COMMITTER_EMAIL` from `${localEnv:…}`. One bullet: "The container commits with this identity; the host pushes after the host-run check, so no SSH agent enters the container."
  - The start command runs under `systemd-inhibit --what=idle:sleep`, on the host side of `devcontainer exec`.
  - `denyInsteadOfPrompting`: one step writes `{"permissions":{"denyInsteadOfPrompting":true}}` to the container's `/home/vscode/.claude/settings.json`.
- H-F1 (b), drop the container:
  - The Unattended row reads auto mode, stopping on `deny` rules, the classifier and denied `ask` rules.
  - The four container sections, the Docker and devcontainer prerequisites, `<handbook>` and the container Verify line go.
  - One "Start the run" block: `systemd-inhibit --what=idle:sleep env CLAUDE_CODE_RETRY_WATCHDOG=1 claude --permission-mode auto --settings '{"permissions":{"denyInsteadOfPrompting":true}}'`.

### Acceptance criteria

- [ ] The `ask`-to-denial probe result is recorded in the phase commit body.
- [ ] `make check` passes.
- [ ] `grep -c 'systemd-inhibit --what=idle:sleep' guides/unattended-agents.md` prints at least `1`.
- [ ] (a) In a scratch repo built from the templates, after `devcontainer up`, the in-container `claude plugin list --json | jq -e` check passes. A direct in-container `git-guard.sh` call on `git push -f` exits 2. The run report names the `claude -p` probe as a post-landing owner check. (b) `grep -cE 'devcontainer|bypassPermissions' guides/unattended-agents.md` prints `0`.

## Phase 17: Container holes (H-F1 a only)

**Depends on**: 16, 7, 1, H-F1 = (a)

### Context

- Changes: H-C10, H-C11, H-C18 (all void under H-F1 b).
- `templates/setup-dev-tools.sh` — no gitleaks block; stack sections between `# >>> stack:` markers.
- `scripts/check-repo.sh` — contract "setup-dev-machine.sh installs the gitleaks release CI pins".
- `scripts/setup-dev-machine.sh` — `GITLEAKS_VERSION=8.30.1`, `GITLEAKS_SHA256_X64`, `GITLEAKS_SHA256_ARM64`.
- `guides/unattended-agents.md` — `hostrun()` snippet; Troubleshooting row "The run stalled on a denial".
- Evidence: the base image ships no gitleaks, so after phase 1 every container commit blocks. A symlinked hook passed the snapshot as unchanged, then ran on commit.

### What to build

- `templates/setup-dev-tools.sh` gains a `# ── gitleaks ──` section outside the stack markers. It installs gitleaks 8.30.1 with the same `GITLEAKS_VERSION` and SHA-256 variables as `scripts/setup-dev-machine.sh`, checksum-verified, idempotent.
- The gitleaks pin contract also compares `templates/setup-dev-tools.sh`.
- Verify adds `devcontainer exec --workspace-folder <repo> gitleaks git --help >/dev/null && echo ok`.
- `hostrun()` gains `find .git \( -path '*/hooks/*' -o -name 'config*' \) -type l -printf '%p -> %l\n'`.
- The denial row splits by posture:
  - `auto` mode: read `~/.claude/denials.log`, then add an allow rule or an `autoMode.environment` entry.
  - Bypass: a `deny` or `ask` rule, the git guard or a critical-path removal stopped it. The Blocked text is in the transcript in the container's config volume.

### Acceptance criteria

- [ ] `scripts/check-repo.sh contracts` passes; with the template's `GITLEAKS_VERSION` changed locally, it fails naming `setup-dev-tools.sh`.
- [ ] In a scratch repo with a symlinked `.git/hooks/pre-commit`, the snapshot diff shows the changed link target after retargeting it.
- [ ] `make check` passes.
