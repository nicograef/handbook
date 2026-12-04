# Programme: handbook evaluation

The handbook plans in `docs/plans/` run as one programme. The lead is one session; it follows `plugin/skills/implement-plan/programme.md` and `lead.md`.
The sibling-repository plans are local files under `docs/plans/repos/` and run as wave 6; their status table is the local `docs/plans/repos/programme.md`.

## Waves and lanes

| Wave | Lanes, in parallel | Starts when |
| --- | --- | --- |
| 2 | `orchestration` (1-9), `skills` (1-6) | running |
| 3 | `harness` (1-10), `ops` (1-13) | harness: orchestration has landed; ops: running |
| 4 | `code-gates` (1-12), `scaffolding-a` (scaffolding 1-7) | running |
| 5 | `scaffolding-b` (scaffolding 8-15) | code-gates and scaffolding-a have landed; the lead's memory step is done |
| 4b | `ci-scope` (ci-scope 1-2) | running beside wave 3; repository CI phases wait for ci-scope 1 |
| 6 | one lane per sibling repository, in its own repository | a repository phase starts once every handbook phase it names has landed |

- Each lane is one `opus` writer in `../handbook-wt/w<wave>/<lane>` on branch `lane/<lane>`, phases in plan order. A criterion naming `plan/<slug>` means the lane's branch.
- Owner ruling 2026-12-04: run everything that can run in parallel. Ops, code-gates and scaffolding-a start from the current base; only harness waits, since it rewrites orchestration's settings and hooks files. The later lane rebases, and the lead resolves rebase conflicts, re-gates and has the lane's reviewer read the resolution.
- Probe P1 passed (commit 0486b08 body `Probe P1: success`): harness 8 and scaffolding 4 run.
- A lane never writes repository settings; the lead runs such a command after the lane lands.
- After wave 2 lands, the lead re-reads the implement-plan `SKILL.md`, `lead.md` and `programme.md` from `main` and follows that version: no bus, radar, claim or `check-agents.sh`, the upkeep jobs it names, landing as it says. A `plan-run-guard.sh` error at a stop is the stale session hook.
- Code-gates returns after phase 11 and keeps its phase 1 scaffold under the lane's wave directory. The lead resumes it for phase 12 once 24 h have passed since phase 1's `uv lock`; wave 5 does not wait for phase 12.

## File ownership

A file two lanes of one wave touch belongs to the lane that lands first; the other rebases.

| File | Wave | Lands first | Other lane edits |
| --- | --- | --- | --- |
| `README.md` | 2, 3, 4 | orchestration, harness, scaffolding-a | only rows of files it adds, deletes or makes false; no re-padding |
| `scripts/check-repo.sh` | 3 | harness | ops inserts its new contract (ops 12) directly after the netcup apostrophe contract and renumbers those after it; harness appends its hook-test contract last. Only ops edits the `local` lines at the top of `check_contracts`; each lane declares new variables inside its own contract block |
| `claude/settings.json` | 2 | orchestration | harness (wave 3) starts from the landed base |
| `plugin/skills/implement-plan/lead.md` | 2, 3 | orchestration | harness edits only "Git hazards" |
| `plugin/agents/web-researcher.md` | 2 | skills | none |
| `guides/new-project.md` | 3, 4 | ops, then code-gates | scaffolding-b owns the rest in wave 5 |
| `templates/Makefile`, `templates/ci.yml`, `reference/stack-conventions.md` | 4 | code-gates | scaffolding-a does not touch them |
| `scripts/install-dotfiles.sh` | 2 | orchestration (link lines) | scaffolding-a owns it in wave 4 |

## Landing order

orchestration, skills; then each of code-gates, scaffolding-a, harness and ops as its review clears, code-gates first because the sibling repositories wait on its templates; scaffolding-b. The later lane rebases. Sibling repositories land in their own repositories as each lane finishes.
Within a wave the smaller diff lands first unless the table above names the first lane.
Wave 6 briefs pass each plan by absolute path, since a lane worktree does not contain it.

## Stores, migrations, spend

- No database, port or migration sequence. The gate is `make check test`, run in each worktree without a lock; only `make test-dockerfiles` takes `flock -o /tmp/handbook-gate.lock`.
- One worktree and one writer per lane; no sub-writers, scratch clones or extra worktrees.
- Per criterion a lane runs the one targeted check the plan names. A lane runs the full `make check test` only after a critical change: `scripts/**`, `plugin/scripts/**`, `plugin/hooks/**`, `Makefile`, `.github/**`, `claude/settings.json`, `.claude/settings.json`. Any other change runs `make check`.
- For landing, the lead pushes the rebased lane branch: the CI run on that push is the landing gate, and `main` fast-forwards to the commit CI passed.
- No paid provider call.
- Outside the repo, done by the lead:
  - after wave 2 lands: remove the `~/.claude/check-agents.sh` and `~/.claude/agent-bus.sh` links and both names from the `machine.md` Claude Code state line (orchestration 1);
  - after wave 4 lands, before wave 5: delete the `minimal-artifacts-no-rule-ledgers` and `agent-fanout-preference` memory entries with their index lines.

## Status

| Phase | Wave | Lane | Status | Note |
| --- | --- | --- | --- | --- |
| orchestration 1 | 2 | orchestration | landed |  |
| orchestration 2 | 2 | orchestration | landed |  |
| orchestration 3 | 2 | orchestration | landed |  |
| orchestration 4 | 2 | orchestration | landed |  |
| orchestration 5 | 2 | orchestration | landed |  |
| orchestration 6 | 2 | orchestration | landed |  |
| orchestration 7 | 2 | orchestration | landed |  |
| orchestration 8 | 2 | orchestration | landed |  |
| orchestration 9 | 2 | orchestration | landed |  |
| skills 1 | 2 | skills | landed |  |
| skills 2 | 2 | skills | landed |  |
| skills 3 | 2 | skills | landed |  |
| skills 4 | 2 | skills | landed |  |
| skills 5 | 2 | skills | landed |  |
| skills 6 | 2 | skills | landed |  |
| harness 1 | 3 | harness | waiting |  |
| harness 2 | 3 | harness | waiting |  |
| harness 3 | 3 | harness | waiting |  |
| harness 4 | 3 | harness | waiting |  |
| harness 5 | 3 | harness | waiting |  |
| harness 6 | 3 | harness | waiting |  |
| harness 7 | 3 | harness | waiting |  |
| harness 8 | 3 | harness | waiting |  |
| harness 9 | 3 | harness | waiting |  |
| harness 10 | 3 | harness | waiting |  |
| ops 1 | 3 | ops | waiting |  |
| ops 2 | 3 | ops | waiting |  |
| ops 3 | 3 | ops | waiting |  |
| ops 4 | 3 | ops | waiting |  |
| ops 5 | 3 | ops | waiting |  |
| ops 6 | 3 | ops | waiting |  |
| ops 7 | 3 | ops | waiting |  |
| ops 8 | 3 | ops | waiting |  |
| ops 9 | 3 | ops | waiting |  |
| ops 10 | 3 | ops | waiting |  |
| ops 11 | 3 | ops | waiting |  |
| ops 12 | 3 | ops | waiting |  |
| ops 13 | 3 | ops | waiting |  |
| code-gates 1 | 4 | code-gates | landed |  |
| code-gates 2 | 4 | code-gates | landed |  |
| code-gates 3 | 4 | code-gates | landed |  |
| code-gates 4 | 4 | code-gates | landed |  |
| code-gates 5 | 4 | code-gates | landed |  |
| code-gates 6 | 4 | code-gates | landed |  |
| code-gates 7 | 4 | code-gates | landed |  |
| code-gates 8 | 4 | code-gates | landed |  |
| code-gates 9 | 4 | code-gates | landed |  |
| code-gates 10 | 4 | code-gates | landed |  |
| code-gates 11 | 4 | code-gates | landed |  |
| code-gates 12 | 4 | code-gates | waiting | lead resumes the lane 24 h after phase 1's `uv lock` |
| scaffolding 1 | 4 | scaffolding-a | landed |  |
| scaffolding 2 | 4 | scaffolding-a | landed |  |
| scaffolding 3 | 4 | scaffolding-a | landed |  |
| scaffolding 4 | 4 | scaffolding-a | landed | laptop snaps row ok after the pending chromium refresh |
| scaffolding 5 | 4 | scaffolding-a | landed |  |
| scaffolding 6 | 4 | scaffolding-a | landed |  |
| scaffolding 7 | 4 | scaffolding-a | landed |  |
| scaffolding 8 | 5 | scaffolding-b | waiting |  |
| scaffolding 9 | 5 | scaffolding-b | waiting |  |
| scaffolding 10 | 5 | scaffolding-b | waiting |  |
| scaffolding 11 | 5 | scaffolding-b | waiting |  |
| scaffolding 12 | 5 | scaffolding-b | waiting |  |
| scaffolding 13 | 5 | scaffolding-b | waiting |  |
| scaffolding 14 | 5 | scaffolding-b | waiting |  |
| scaffolding 15 | 5 | scaffolding-b | waiting |  |
| ci-scope 1 | 4b | ci-scope | waiting |  |
| ci-scope 2 | 4b | ci-scope | waiting |  |
