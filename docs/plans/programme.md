# Programme: handbook evaluation

Seven plans in `docs/plans/` run as one programme. The lead is one session; it follows `plugin/skills/implement-plan/programme.md` and `lead.md`.
The sibling-repository plans are local files under `docs/plans/repos/` and run as wave 6; their status table is the local `docs/plans/repos/programme.md`.

## Waves and lanes

| Wave | Lanes, in parallel | Starts when |
| --- | --- | --- |
| 0 | lead only: browser probe P1; scaffolding 7 (Debian 13 snap probe); owner reads | the owner says start |
| 1 | `rules` (phases 1-6); rules 7 by the lead after the lane lands | wave 0 probes and owner reads are recorded |
| 2 | `orchestration` (1-8), `skills` (1-6) | rules has landed |
| 3 | `harness` (1-10), `ops` (1-13) | orchestration has landed |
| 4 | `code-gates` (1-12), `scaffolding-a` (scaffolding 1-6) | harness and ops have landed |
| 5 | `scaffolding-b` (scaffolding 8-15) | code-gates and scaffolding-a have landed; the lead's memory step is done |
| 6 | one lane per sibling repository, each in its own repository | wave 5 has landed |

- Each lane is one `opus` writer in `../handbook-wt/w<wave>/<lane>` on branch `lane/<lane>`, phases in plan order. A criterion naming `plan/<slug>` means the lane's branch.
- The writer cap is 4; wave 6 runs in groups of 4.
- A probe that fails voids its phase as the plan says: P1 failure deletes scaffolding 4 and harness 8, and skills 3 drops the browser tools.
- P1 (`PLAYWRIGHT_MCP_EXECUTABLE_PATH=/snap/bin/chromium`, one `browser_navigate`) is recorded on `main` before wave 1 in a commit whose body line is exactly `Probe P1: success` or `Probe P1: fail`. `success` reads as pass for harness 8 and scaffolding 4.
- Scaffolding 7 runs before scaffolding 3: phase 3 leaves the `SNAPS` list unchanged, so the probe reads the same entries. The same host serves the ops 6 read.
- Owner reads are collected in wave 0: ops 6 `stat -c %W /run/reboot-required` on the Debian 13 host, ops 13 `sshd -T` on the live host, the scaffolding 5 token-scope probe. The lead pastes ops 6 and 13 output into their Context in a plan-change commit before wave 3; the scaffolding-a brief carries the scaffolding 5 output.
- Before dispatching the rules lane, the lead runs the rules 4 Stop-hook probe and the rules 6 subagent-model probe, each in a fresh session. The rules brief carries both result lines.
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

rules; orchestration, skills; harness, ops; scaffolding-a, code-gates; scaffolding-b; sibling repositories.
Within a wave the smaller diff lands first unless the table above names the first lane.
Wave 6 briefs pass each plan by absolute path, since a lane worktree does not contain it.

## Stores, migrations, spend

- No database, port or migration sequence. The gate is `make check test`, run under one host-wide `flock /tmp/handbook-gate.lock`.
- No paid provider call. Wave 0 changes one remote host: snapd and one classic snap on the owner-named Debian 13 host.
- Outside the repo, done by the lead:
  - after wave 1 lands: rules 7 in full;
  - after wave 2 lands: remove the `~/.claude/check-agents.sh` and `~/.claude/agent-bus.sh` links and both names from the `machine.md` Claude Code state line (orchestration 1);
  - after wave 4 lands, before wave 5: delete the `minimal-artifacts-no-rule-ledgers` and `agent-fanout-preference` memory entries with their index lines.

## Status

| Phase | Wave | Lane | Status | Note |
| --- | --- | --- | --- | --- |
| rules 1 | 1 | rules | waiting |  |
| rules 2 | 1 | rules | waiting |  |
| rules 3 | 1 | rules | waiting |  |
| rules 4 | 1 | rules | waiting | fresh-session probe by the lead |
| rules 5 | 1 | rules | waiting |  |
| rules 6 | 1 | rules | waiting | fresh-session probe by the lead |
| rules 7 | 1 | lead | waiting | outside the repo, after the rules lane lands |
| orchestration 1 | 2 | orchestration | waiting |  |
| orchestration 2 | 2 | orchestration | waiting |  |
| orchestration 3 | 2 | orchestration | waiting |  |
| orchestration 4 | 2 | orchestration | waiting |  |
| orchestration 5 | 2 | orchestration | waiting |  |
| orchestration 6 | 2 | orchestration | waiting |  |
| orchestration 7 | 2 | orchestration | waiting |  |
| orchestration 8 | 2 | orchestration | waiting |  |
| skills 1 | 2 | skills | waiting |  |
| skills 2 | 2 | skills | waiting |  |
| skills 3 | 2 | skills | waiting |  |
| skills 4 | 2 | skills | waiting |  |
| skills 5 | 2 | skills | waiting |  |
| skills 6 | 2 | skills | waiting |  |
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
| code-gates 1 | 4 | code-gates | waiting |  |
| code-gates 2 | 4 | code-gates | waiting |  |
| code-gates 3 | 4 | code-gates | waiting |  |
| code-gates 4 | 4 | code-gates | waiting |  |
| code-gates 5 | 4 | code-gates | waiting |  |
| code-gates 6 | 4 | code-gates | waiting |  |
| code-gates 7 | 4 | code-gates | waiting |  |
| code-gates 8 | 4 | code-gates | waiting |  |
| code-gates 9 | 4 | code-gates | waiting |  |
| code-gates 10 | 4 | code-gates | waiting |  |
| code-gates 11 | 4 | code-gates | waiting |  |
| code-gates 12 | 4 | code-gates | waiting | lead resumes the lane 24 h after phase 1's `uv lock` |
| scaffolding 1 | 4 | scaffolding-a | waiting |  |
| scaffolding 2 | 4 | scaffolding-a | waiting |  |
| scaffolding 3 | 4 | scaffolding-a | waiting |  |
| scaffolding 4 | 4 | scaffolding-a | waiting | needs probe P1 success |
| scaffolding 5 | 4 | scaffolding-a | waiting |  |
| scaffolding 6 | 4 | scaffolding-a | waiting |  |
| scaffolding 7 | 0 | lead | waiting | SC-F3 probe on the owner-named Debian 13 host; runs before 3 |
| scaffolding 8 | 5 | scaffolding-b | waiting |  |
| scaffolding 9 | 5 | scaffolding-b | waiting |  |
| scaffolding 10 | 5 | scaffolding-b | waiting |  |
| scaffolding 11 | 5 | scaffolding-b | waiting |  |
| scaffolding 12 | 5 | scaffolding-b | waiting |  |
| scaffolding 13 | 5 | scaffolding-b | waiting |  |
| scaffolding 14 | 5 | scaffolding-b | waiting |  |
| scaffolding 15 | 5 | scaffolding-b | waiting |  |
