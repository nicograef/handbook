# Plan: Lean sessions and faster gates

> Source PRD: n/a

## Goal

Sessions start smaller, subagents run only where they pay, and the repo gate takes seconds. No check or assertion is lost.

Baseline, measured 2026-12-22 on the laptop (8 cores):

| Item | Now | Target |
| --- | --- | --- |
| Stop hook, every turn in this repo | 7.1 s | gone |
| `make check-setup` | about 125 s | 45 s or less |
| `make check-tests` | about 35 s | 20 s or less |
| `make check` after an edit to `claude/global.md` | runs `check-setup` | runs `check-repo` only |

## Architectural decisions

- The repo gate is `make check` before landing and CI on every push. No hook runs `check-repo.sh`.
- The plugin's own Stop hook, `py-check.sh`, stays: it costs 24 ms.
- `availableModels` gains `haiku`, so agents that ask for Haiku get it and no fallback happens.
- `CLAUDE_CODE_SUBAGENT_MODEL` stays `opus`. It is the default for every agent without a model, not only the fallback; `sonnet` there would silently downgrade real work.
- A gate runs as a plain background command. Its exit code is the verdict. A `haiku` agent at low effort only condenses long output.
- Connectors are off through `env.ENABLE_CLAUDEAI_MCP_SERVERS` = `"false"` in user settings. `disableClaudeAiConnectors` is not used: no session could turn it back on.
- The `claude-connect` shell function starts one session with connectors, by passing the variable as `"true"` in `--settings`. `claude mcp list` confirmed both states on build 2.1.355.
- Hidden skills use `skillOverrides` with `user-invocable-only`, so typing `/name` still works.
- The banned-habits list in `claude/global.md` stays as it is.

## Inventory

- `.claude/settings.json` — holds only the Stop hook; the file goes
- `scripts/check-repo.sh — HOOK_FILES`, `actionlint_skip()`, the `.claude` index-exemption reason — name the hook or its file
- `Makefile — TESTS`, `check`, `check-all`, `check-repo` — run order and help text
- `scripts/areas — setup`, `none` — `claude/*` selects the slow test
- `scripts/check-repo.sh — check_contracts()` — contract 3 already runs `install-dotfiles.sh --check`, which fails on a missing link origin
- `scripts/test-setup-dev-machine.sh — fresh_machine()`, `run()`, `check_run()` — one chain of cases on shared state
- `scripts/lib/test-harness.sh — harness_exit()` — one `FIX` directory and one verdict per process
- `claude/settings.json — availableModels`, `env` — model and connector switches
- `dotfiles/.bash_aliases — claude()` — already passes `--settings`
- `plugin/agents/web-researcher.md` — needs no project instructions
- `claude/global.md — Working rules`, `Models and subagents`
- `plugin/skills/implement-plan/lead.md — Dispatch and review`
- `plugin/skills/architecture/SKILL.md`
- `~/.claude/rules/machine.md`, `~/.claude/machine-reference.md` — machine-local, outside git

## Open questions / Risks

- `claude/` and `plugin/` are live. Without the hook, a broken edit there shows at `make check-repo`, not at the end of the turn. `AGENTS.md` therefore asks for that command after such an edit.
- Claude no longer loads `dataviz` by itself before drawing a chart.
- `omitClaudeMd` may leave unscoped files in `~/.claude/rules` loaded; the docs do not say. The change is still a gain.
- The settings change reaches staging with its next handbook pull.

## Phase 1: The gate runs once, in parallel, only where needed

**Depends on**: none

**Files**: .claude/settings.json, AGENTS.md, Makefile, README.md, scripts/check-repo.sh, scripts/areas

### What to build

- Delete `.claude/settings.json`. Drop it from `HOOK_FILES`. Reword the comments and help text that name the Stop hook in `check-repo.sh`, `Makefile` and `AGENTS.md`.
- `AGENTS.md` says: run `make check-repo` after editing `claude/` or `plugin/`.
- `AGENTS.md` and `README.md` say that `make check-all` runs every test but `test-dockerfiles` and `test-md-to-pdf`.
- `Makefile` sets `MAKEFLAGS += -j$(shell nproc) --output-sync=target`. `check-all` and the CI job inherit it.
- `scripts/areas` moves `claude/*` from `setup` to `none`.

### Acceptance criteria

- [x] `grep -rniE "stop hook" AGENTS.md README.md Makefile scripts .claude` prints nothing, and `.claude/settings.json` is gone
- [x] `make check-repo` exits 0
- [x] `time make check-tests` takes 20 s or less and prints "all checks passed" 9 times
- [x] In a scratch clone with only `claude/global.md` changed, `AREAS_FILE=scripts/areas templates/changed-areas.sh` prints nothing
- [x] In a scratch clone with `claude/statusline.sh` deleted, `scripts/check-repo.sh contracts` exits 1
- [x] `grep -nE "check-all.*test-md-to-pdf" AGENTS.md README.md` prints a line from each file

## Phase 2: The setup test runs its cases in parallel groups

**Depends on**: none

**Files**: scripts/test-setup-dev-machine.sh

### What to build

Without an argument the script starts one background process per group, each with its own `FIX`, prints each group's output whole, and fails if any group fails. With a group name it runs that group alone.

| Group | Cases | Starts from |
| --- | --- | --- |
| `ubuntu` | 1 to 4b, with the Ptyxis, broken-probe and disabled-plugin cases | fresh Ubuntu |
| `github` | 5 to 5e | fixed Ubuntu |
| `gitleaks` | 5f, 5g, 5h | fixed Ubuntu |
| `scopes` | 5k, 5l, 5i, 5j | fixed Ubuntu |
| `role` | 6, 6a, 7 | fixed Ubuntu |
| `debian` | 8, 9, 10 | fresh Debian |
| `nodesource` | 11, 12 | fresh Debian |

- "Fixed Ubuntu" is a function: `fresh_machine ubuntu`, then the `run` line of case 3 with its stdin, `'Fixture User\nfixture@example.com\n\n' --yes`. It fails the group when that run exits non-zero.
- Case 1 needs `SETUP_ALLOW_NONROOT` and `SETUP_ASSUME_TTY` unset, so the `ubuntu` group exports both after case 1. Every other group exports both at its start.
- The closing check on `claude-stdin` runs in every group that called `claude`.
- Case bodies move unchanged.

### Acceptance criteria

- [x] `make check-setup` exits 0 in 45 s or less
- [x] The sorted unique `▸` lines equal those of the script at the base commit, compared with `diff`
- [x] With one expected string broken in a scratch copy, the script exits non-zero and names that case
- [x] `scripts/check-repo.sh lint` exits 0

## Phase 3: Smaller session start

**Depends on**: none

**Files**: claude/settings.json, dotfiles/.bash_aliases, plugin/agents/web-researcher.md

### What to build

- `claude/settings.json`: `availableModels` is `["opus", "sonnet", "haiku"]`, and `env` sets `ENABLE_CLAUDEAI_MCP_SERVERS` to `"false"`.
- `claude/settings.json`: `skillOverrides` sets `user-invocable-only` for `dataviz`, `claude-in-chrome`, `claude-approvals`, `eval-builder`, `keybindings-help`, `fewer-permission-prompts`, `schedule` and `plugin-authoring`.
- `dotfiles/.bash_aliases`: `claude-connect` runs `command claude` with one `--settings` JSON that holds `ultracode` and the variable as `"true"`. The Gmail deny rules stay and still apply.
- `plugin/agents/web-researcher.md`: frontmatter gains `omitClaudeMd: true`.

### Acceptance criteria

`~/.claude/settings.json` and `~/.bash_aliases` link into the main checkout, so before landing each command names the worktree's files.

- [x] `claude --settings "$PWD/claude/settings.json" mcp list` names no `claude.ai` server and still lists `notion`
- [x] `bash -ic '. dotfiles/.bash_aliases; ENABLE_CLAUDEAI_MCP_SERVERS=false claude-connect mcp list'` lists the `claude.ai` servers
- [x] The skill listing in the transcript of a fresh `claude --settings "$PWD/claude/settings.json" -p "say ok"` run names none of the eight skills and still names `code-review` and `nico:plan`
- [x] `claude --settings "$PWD/claude/settings.json" --model haiku -p "say ok" --output-format json` lists only a `claude-haiku` model under `modelUsage`
- [x] `grep -n "^omitClaudeMd: true$" plugin/agents/web-researcher.md` prints one line
- [x] `make check-repo` exits 0

## Phase 4: Subagents only where they pay

**Depends on**: none

**Files**: claude/global.md, plugin/skills/implement-plan/lead.md, plugin/skills/architecture/SKILL.md

### What to build

- `claude/global.md`, Working rules: "Before implementing, ask how it ships fast and lean" becomes "Take the leanest approach that fully solves the task". The sentence on batching checks stays.
- `claude/global.md`, Models and subagents: a gate runs as a background command and its exit code decides. `haiku` at `low` effort condenses long gate output, nothing else. The `low` list gains that job.
- `lead.md`: "Gate agents run at low effort" becomes the same gate rule, as a link to the global one. Diagnosing a failure stays with the lead or an `opus` agent.
- `lead.md`: read-only fan-out is for large, independent pieces; a handful of reads stays with the lead. This replaces the "Read-only fan-out is welcome" bullet. The line above it, on scouts at the runtime's cap, stays: it bounds how many run, not when.
- `architecture/SKILL.md`: "Use workflows." becomes "Use workflows when the target splits into several independent areas; review a single area directly." The stage bullets apply to the workflow case.

### Acceptance criteria

- [x] `grep -n "haiku" claude/global.md` shows the gate rule, and `grep -n "Gate agents run at low effort" -r plugin` prints nothing
- [x] `grep -rnE "Read-only fan-out is welcome|ask how it ships fast and lean" claude plugin` prints nothing
- [x] `grep -n "large, independent" plugin/skills/implement-plan/lead.md` and `grep -n "leanest approach" claude/global.md` each print one line
- [x] `grep -n "Use workflows when the target splits" plugin/skills/architecture/SKILL.md` prints one line
- [x] `make check-repo` exits 0

## Phase 5: machine.md holds only what changes behaviour

**Depends on**: none

**Files**: none

### What to build

Both files live in `~/.claude`, outside git, so the lead edits them and no commit carries them. Copy both to a new `mktemp -d` directory first and name it in the report.

- Stay in `~/.claude/rules/machine.md`:
  - identity and emails, the handbook path, distro, locale and firewall lines
  - sudo and docker access, no backups, expendable local state, `repo-status`
  - the script that owns the toolchain, absent tools
  - SSH key passphrase and the unlock after a reboot
  - live handbook links and the `gh` account
- Move to `~/.claude/machine-reference.md`, unless already there: installed tools, snaps, language servers, npm and uv detail, dotfile symlinks, git-ignore and signing file paths, the `gyva-werkzeugkasten` note.
- The pointer in `machine.md` names what the reference holds. No fact is dropped.

### Acceptance criteria

- [x] `wc -c ~/.claude/rules/machine.md` is 3000 or less
- [x] Every backticked token of the two copies occurs in one of the two new files, checked with a `grep -oE` loop that prints nothing
