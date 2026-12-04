# Plan: Orchestration skills and the agent bus

> Source PRD: n/a

## Goal

- Retire the blind orchestration tools: `check-agents.sh`, the bus's radar, announce and sweep, and (fork) the plan-run Stop guard.
- Rewrite lead upkeep, failures, resume record, landing and peer rules to observed practice; resolve competing skill rules at their source.
- Landing order: step 2, first of the four step-2 lanes. It waits for the rules plan (step 1) and the answers to O-F1 and O-F2. Harness and ops land after it.

## Architectural decisions

- X3: O-F2 decides the guard. Under (a), harness H-C20 is void and O-C6 also deletes `scripts/lib/skill-hooks.sh` with its check-repo consumers.
- X6: `claude/global.md` line 39 changes in the O-C2 commit: O-C14 text under O-F1 (a), deleted under (b).
- X50: harness H-C3 edits lead.md "Git hazards" after this plan. It deletes the guard-covered rows and the `worktree remove --force` bullet. The prefix-only rows (`gc --prune=now`, `update-ref`, `rebase --update-refs`, `branch -D main`), the "Never clear another session's worktree" bullet, the reflog bullet and the `#git-hazards` heading stay.

## Inventory

Owned:
- `plugin/skills/implement-plan/SKILL.md`, `lead.md`, `programme.md` — run protocol, lead protocol, programme.
- `plugin/skills/plan/SKILL.md`, `plugin/skills/prog/SKILL.md`, `plugin/skills/decide/SKILL.md`, `plugin/skills/parallel-sessions/SKILL.md`.
- `plugin/scripts/agent-bus.sh`, `plugin/scripts/check-agents.sh`, `plugin/scripts/plan-run-guard.sh`.
- `scripts/test-agent-bus.sh`, `scripts/test-plan-run-guard.sh`, `scripts/lib/skill-hooks.sh`.
- `claude/global.md` line "Other sessions may share the repo." only.

Shared files edited as non-owner, only as the allocation's Shared files rows allow:
- `claude/settings.json` (harness) — delete only allow rules `Bash(~/.claude/agent-bus.sh:*)` and `Bash(~/.claude/check-agents.sh:*)`.
- `plugin/hooks/hooks.json` (harness) — delete the SessionStart entry (O-F1 a) and the deleted hooks' clauses in `description`.
- `guides/unattended-agents.md` (harness) — the two mount lines and the "four file mounts" count.
- `scripts/install-dotfiles.sh` (scaffolding) — the `agent-bus.sh` and `check-agents.sh` LINKS entries.
- `scripts/check-repo.sh` (rules) — the `skill-hooks.sh` source line and contract 7's SKILL.md part (O-F2 a).
- `.claude/rules/scripts.md` (rules) — the `agent-bus.sh` file-name example (O-F1 a).
- `README.md` (rules) — only the rows of deleted files.

Lands from other plans in owned files:
- `scripts/test-agent-bus.sh`, `scripts/test-plan-run-guard.sh`, `scripts/lib/skill-hooks.sh` — headers and trap land from rules (G-C26, RG-C19) before this plan.
- `plugin/skills/implement-plan/lead.md` "Git hazards" — lands from harness (H-C3) after this plan.
- `plugin/scripts/plan-run-guard.sh`, `scripts/test-plan-run-guard.sh` — land from harness (H-C20, H-C7) after this plan, under O-F2 (b) only.

## Open questions / Risks

Owner forks gating this plan:

| id | question | options and consequences | recommendation | waits |
| --- | --- | --- | --- | --- |
| O-F1 | After radar, announce and sweep go, does any agent bus stay? | (a) delete all (−530 code): script, test, SessionStart hook, allow rule, link, mount; peers via `ListAgents`, which lists every local session; no automatic notice. (b) keep a 40-line repo-filtered `peers` plus the SessionStart notice (−330); one script, test, hook and allow rule stay. | (a): the notice reached 7 sessions, led to 1 skill load, and missed the one damage incident. | Phase 2; phase 3's hooks.json `description` carries its wording. |
| O-F2 | Delete the plan-run Stop guard or scope it to its own run? | (a) delete (−333 code, −10 prose); global.md's turn rule carries the duty; harness H-C20 void. (b) keep it; harness H-C20 keys it to a session record (+13 lines) after this plan. | (a): 0 blocks in 229 runs; its one harmful block hit a peer's branch. | Phase 3; phase 4 carries its gotcha variant. |

G-F1 does not gate this plan: phase 5's fan-out bullet lands under either option. Rules deletes the agent-fanout-preference memory entry only afterwards.

Risks and corrections:
- Criteria are repo-relative and run from the run or lane worktree; the main checkout stays stale until landing.
- The merged O-C9 sentence has 25 words across a semicolon; the prose cap counts it as one sentence. Phase 4 splits it into two.
- O-C21's sentence has 22 words across a semicolon. Phase 7 splits it at the semicolon.
- O-C13's area Verify (`grep -rn 'claim' plugin/skills`) also matches prog's "claims, not evidence". Phase 5 greps the two edited files only.
- The allocation places RG-C8's fan-out sentence in a "workflow-limit section"; lead.md has none. Phase 5 puts it under "Dispatch and review" beside the writer cap.
- O-C18 keeps "once its report is committed" while step 6 makes a lane report a final message. The wave report is the committed artefact; an implementer must not read it as the lane report.
- Under O-F2 (b), `plan-run-guard.sh` still tells a session to commit "## Run state", which phase 4 deletes. Harness H-C20 must reword that message.
- `~/.claude/rules/machine.md` (rules-owned, outside the repo) names the `agent-bus.sh` and `check-agents.sh` links. Rules has already landed, so phases 1 and 2 drop the names as a post-landing lead step. These edits have no history.

## Phase 1: Delete check-agents.sh

**Depends on**: none

### Context

- Change: O-C7.
- `plugin/scripts/check-agents.sh` — reads task transcripts; cannot read workflow runs.
- `claude/settings.json` — allow rule "Bash(~/.claude/check-agents.sh:*)".
- `scripts/install-dotfiles.sh` — LINKS entry "plugin/scripts/check-agents.sh .claude/check-agents.sh".
- `guides/unattended-agents.md` — mount line naming `check-agents.sh`; sentence "The four file mounts are the `.claude` rows".
- `README.md` — row `plugin/scripts/check-agents.sh`.
- `plugin/skills/implement-plan/lead.md` — Upkeep check-in line naming `~/.claude/check-agents.sh`.

### What to build

- Delete `plugin/scripts/check-agents.sh`.
- Delete the allow rule, the LINKS entry, the README row and the mount line. Keep valid JSON in the guide's snippet: the last remaining mount line has no trailing comma.
- Guide count sentence: "The three file mounts" (O-F1 b keeps it three; phase 2 under (a) makes it two).
- lead.md check-in line: drop the sentence "read agents' last tool calls with `~/.claude/check-agents.sh <tasks-dir> <id>=<label> ...`." and the word "Also". Phase 4 rewrites the line fully.
- Outside the repo, after landing: the lead runs `rm ~/.claude/check-agents.sh` and deletes `check-agents.sh` from the machine.md Claude Code state line.

### Acceptance criteria

- [ ] `git grep -n check-agents -- ':!docs/plans'` prints nothing.
- [ ] `grep -n 'three file mounts' guides/unattended-agents.md` prints one line.
- [ ] After landing, `grep -c 'check-agents.sh' ~/.claude/rules/machine.md` prints 0.
- [ ] `make check test` exits 0.

## Phase 2: Cut the agent bus

**Depends on**: 1; owner fork O-F1

### Context

- Changes: O-C2 per O-F1; global.md line 39 (O-C14 with G-C21 and RG-C14's line-39 part, X6); the `.claude/rules/scripts.md` example.
- `plugin/scripts/agent-bus.sh` — `peers`, `announce`, `radar`, `sweep`, `hook session-start`.
- `scripts/test-agent-bus.sh` — its fixture test.
- `plugin/hooks/hooks.json` — `SessionStart` entry and the `description` clause "SessionStart, ".
- `claude/settings.json` — allow rule "Bash(~/.claude/agent-bus.sh:*)".
- `scripts/install-dotfiles.sh` — LINKS entry "plugin/scripts/agent-bus.sh .claude/agent-bus.sh".
- `guides/unattended-agents.md` — mount line naming `agent-bus.sh`; the file-mount count.
- `README.md` — rows `plugin/scripts/agent-bus.sh` and `scripts/test-agent-bus.sh`.
- `.claude/rules/scripts.md` — "noun for a tool or hook (`agent-bus.sh`)".
- `claude/global.md` — "Other sessions may share the repo. `~/.claude/agent-bus.sh peers` lists them; with a peer present, follow the parallel-sessions skill."
- `plugin/skills/parallel-sessions/SKILL.md` — description, `allowed-tools`, goal line, steps 1-4, hard rules "must be in `permissions.allow`" and "A claim is not a lock.", the `sweep` line.
- `plugin/skills/prog/SKILL.md` — `allowed-tools`, the peers line, step "Sweep stale worktree entries".
- `plugin/skills/implement-plan/lead.md` — check-in "`agent-bus.sh peers`"; Landing step 1 radar sentence.
- `plugin/skills/implement-plan/programme.md` — gotcha "Lane agents are off the bus.", step 8 "Announce the lanes on the bus with paths and ports.", the `common.md` bullet listing "bus".

### What to build

Both options:
- parallel-sessions goal line: "Goal: concurrent sessions in one repo land without clobbering each other." (a) adds "Messages go through SendMessage, addressed by the ListAgents name." (b) keeps "Messages go through SendMessage; the `NAME` column of `agent-bus.sh peers` is the address."
- parallel-sessions: delete steps 2-4, hard rule "`~/.claude/agent-bus.sh` must be in `permissions.allow`, or coordination stalls silently.", hard rule "A claim is not a lock. Radar cannot see uncommitted work; only announced paths cover it.", and the line "`agent-bus.sh sweep` drops rows of crashed sessions." Renumber steps.
- parallel-sessions step "Message the peer as soon as you learn what changes its next action, never through the user." gains "That includes a shared port, container or fixture."
- parallel-sessions description: "Coordinates concurrent Claude Code sessions in one repo: finds peers, messages them with SendMessage. Use when another session shares the repo, and before a rebase, fold or landing."
- prog step 6: "Sweep stale worktree entries, dead remote-tracking refs and this session's finished jobs."
- lead.md Landing step 1: delete the radar sentence and the word "also".
- programme.md: delete "Lane agents are off the bus." (keep the migration-number sentence) and step 8's first sentence; drop "bus" from the `common.md` ban list. Renumber nothing else.
- The landing dry run is lead.md Landing's existing `git merge-tree` step; no new text.

(a) delete:
- Delete `plugin/scripts/agent-bus.sh`, `scripts/test-agent-bus.sh`, the hooks.json `SessionStart` entry, the allow rule, the LINKS entry, the mount line and both README rows.
- hooks.json `description` drops "SessionStart, " and reads "the Python check and …" grammatically.
- Guide count: "The two file mounts".
- `.claude/rules/scripts.md` example: `git-guard.sh` replaces `agent-bus.sh`.
- parallel-sessions step 1: "`ListAgents`. Alone, work normally." `allowed-tools` drops `Bash(~/.claude/agent-bus.sh *)`.
- prog: `allowed-tools` drops `Bash(~/.claude/agent-bus.sh *)`; peers line ends "`ListAgents` lists peers."
- lead.md check-in drops "`agent-bus.sh peers`, ".
- global.md line 39: "Other sessions may share the repo. `ListAgents` lists them; with a peer present, stage paths by name and follow the parallel-sessions skill."
- Outside the repo, after landing: the lead runs `rm ~/.claude/agent-bus.sh` and deletes `agent-bus.sh` from the machine.md Claude Code state line. Under (b) the name stays.

(b) keep a remnant:
- `agent-bus.sh` shrinks to about 40 lines: repo-filtered `peers` from `claude agents --json`, and `hook session-start`, whose notice names peers and the parallel-sessions skill only.
- `scripts/test-agent-bus.sh` keeps cases for those two commands only.
- Hook, allow rule, link, mount, README rows and the scripts.md example stay.
- global.md line 39 is deleted; the hook and the parallel-sessions stage-by-name rule carry pointer and rule.

### Acceptance criteria

- [ ] `git grep -nE 'radar|announce|agent-bus.sh sweep' -- plugin claude` prints nothing.
- [ ] (a) `git grep -n agent-bus -- ':!docs/plans'` prints nothing, and `jq -e '.hooks.SessionStart == null' plugin/hooks/hooks.json` prints `true`. (b) `wc -l < plugin/scripts/agent-bus.sh` prints at most 50.
- [ ] (a) `grep -n 'stage paths by name' claude/global.md` prints one line. (b) `grep -c agent-bus claude/global.md` prints 0.
- [ ] (a) After landing, `grep -c 'agent-bus.sh' ~/.claude/rules/machine.md` prints 0.
- [ ] `make check test` exits 0.

## Phase 3: Delete the plan-run Stop guard

**Depends on**: 2; owner fork O-F2 (a). Under (b) this phase is skipped and harness H-C20 lands after this plan.

### Context

- Change: O-C6 per O-F2 (X3).
- `plugin/scripts/plan-run-guard.sh`, `scripts/test-plan-run-guard.sh` — the guard and its test.
- `scripts/lib/skill-hooks.sh` — `skill_hook_commands()`; sourced by `check-repo.sh` and the guard test only.
- `scripts/check-repo.sh` — lines "# shellcheck source=scripts/lib/skill-hooks.sh" and ". scripts/lib/skill-hooks.sh"; `check_contracts()` `mapfile … tracked 'plugin/skills/*/SKILL.md'` into `files`; `script_candidates()` `.md` branch; comments "plugin skills add their frontmatter hooks" and "A SKILL.md contributes its frontmatter hook commands."
- `plugin/skills/implement-plan/SKILL.md` — frontmatter `hooks:` block; gotcha "Invoking this skill arms a session-long Stop hook."
- `plugin/skills/implement-plan/programme.md` — gotchas "The Stop hook reads the `## Status` table" and "A Status cell of `waiting` or `running` blocks a stop".
- `plugin/skills/plan/SKILL.md` — "; the `plan-run-guard.sh` Stop hook parses the `- [ ]` lines".
- `plugin/hooks/hooks.json` — `description` clause "and the implement-plan skill's Stop hook" and "since exit 2 on Stop would trap the session".
- `README.md` — rows `plugin/scripts/plan-run-guard.sh`, `scripts/test-plan-run-guard.sh`, `scripts/lib/skill-hooks.sh`.

### What to build

- Delete the guard, its test, `scripts/lib/skill-hooks.sh` and the three README rows.
- implement-plan: delete the `hooks:` frontmatter block and the Stop-hook gotcha.
- programme.md: delete both Stop-hook gotchas.
- plan/SKILL.md first bullet ends "implement-plan parses `## Phase`, `**Depends on**` and `- [ ]` lines."
- hooks.json `description`: "Fail closed: a missing or failing git guard blocks the Bash call (exit 2). The Python check warns instead (exit 1) when its script is missing." (After phase 2 (b), keep "SessionStart and" before "the Python check" and plural "warn … their script".)
- check-repo.sh: drop the source lines; contract 7 loops over `HOOK_FILES` only; `script_candidates()` reads JSON only; both comments drop their SKILL.md clause.
- Turn-ending duty stays with global.md "End a turn on the thing done".

### Acceptance criteria

- [ ] `git grep -nE 'plan-run-guard|skill-hooks|skill_hook' -- ':!docs/plans'` prints nothing.
- [ ] Contract 7 still bites: `d=$(mktemp -d)`, then `git clone -b plan/orchestration "$(git rev-parse --show-toplevel)" "$d"`. Point one `$d` hooks.json command at `${CLAUDE_PLUGIN_ROOT}/scripts/nope.sh`; `make -C "$d" check` fails naming `nope.sh`.
- [ ] `make check test` exits 0.

## Phase 4: Lead upkeep, failures, resume record and prototype tier

**Depends on**: 3 (2 under O-F2 b)

### Context

- Changes: O-C4 (absorbs RG-C26), O-C5, O-C8, O-C9 (absorbs RG-C5).
- `plugin/skills/implement-plan/lead.md` — Upkeep bullets, Failures bullets, Dispatch and review tier line "Set a tier per phase before dispatch.", Landing cleanup step.
- `plugin/skills/implement-plan/programme.md` — step 7 "Arm the [lead jobs]".
- `plugin/skills/implement-plan/SKILL.md` — step 11 "Delete `## Run state` in its own commit", Resume "Read the plan, `## Run state` included", Stops "Forced: commit `## Run state`", section `## Run state`; under O-F2 (b) also the Stop-hook gotcha.

### What to build

lead.md Upkeep, in order:
- "Before the first dispatch of a run with a writer agent, arm one fixed-interval scheduled job. A self-paced loop is not restored on resume."
- "Check-in, every 30 minutes: read workflow runs, ListAgents, detached units and the base log. Act only on what changes an agent's next step; otherwise print nothing."
- Delete the "Recovery, hourly off the full hour" bullet.
- "The job prompt names the scratchpad and the status file by path, so a fire needs no context."
- "A job fires only while the session is idle and cannot answer a permission prompt."
- "The scratchpad `../<repo>-wt/lead-<slug>.md` holds what git does not: agent ids, job id, workflow `scriptPath` and `runId`, verify command, failure strings, open owner items. Its first line is the resume action; it is current before each wave, and the last landing deletes it."
- Keep "At each check-in, hold every scratchpad row against its source".

lead.md Failures:
- Usage-limit bullet: "Session or weekly usage limit: it stops the lead too and spans all models. At the reset, `TaskStop` what must not rerun and resume the rest with `resumeFromRunId`."
- Delete the "Throttling" and "Server error" bullets. Model-specific and API-error bullets stay.

lead.md Dispatch and review tier line appends: "Prototype or local-tool work skips review agents, security review and the upkeep job. A look at the running result and any fast gate replace them."

lead.md Landing cleanup step appends: "The last landing deletes the job."

programme.md: step 7 "Arm the `[lead job](lead.md#upkeep)`." Phase 6 rewrites step 13.

implement-plan/SKILL.md:
- Step 11: "Land as `[lead.md](lead.md#landing)` says. `git rm` the plan only when every criterion is ticked."
- Resume: "Read the plan inside the run worktree, and the lead scratchpad. Without that worktree, the `plan/*` branches are the durable record."
- Stops: "Forced: update the scratchpad, report, hand back."
- Delete section `## Run state`.
- O-F2 (b) only: the Stop-hook gotcha drops "Commit `## Run state` before a genuine stop."

### Acceptance criteria

- [ ] `grep -nE 'free -m|Recovery, hourly|agent-bus|Throttling|Server error|two fixed' plugin/skills/implement-plan/lead.md` prints nothing.
- [ ] `git grep -n 'Run state' -- plugin/skills` prints nothing.
- [ ] `grep -n 'lead-<slug>.md' plugin/skills/implement-plan/lead.md` and `grep -n 'Prototype or local-tool' plugin/skills/implement-plan/lead.md` each print one line.
- [ ] `grep -n 'lead job' plugin/skills/implement-plan/programme.md` prints step 7.
- [ ] `make check test` exits 0.

## Phase 5: Landing and peer rules as practised

**Depends on**: 4

### Context

- Changes: O-C13, O-C26 (absorbs RG-C31), O-C27, RG-C27, RG-C25, O-C15, O-C16, O-C17 lead.md half (its prog half lands in phase 9), RG-C8 fan-out half.
- `plugin/skills/implement-plan/lead.md` — writer-cap line "Cap writers at 4"; Landing intro "One protocol for a run branch and a lane alike."; Landing steps 1, 5, 6, 7.
- `plugin/skills/parallel-sessions/SKILL.md` — hard rules "Act only on your own branch.", "A foreign `index.lock` or worktree is a [hazard]", "a file a peer has claimed"; steps "Message the peer", "Collision:", "Before landing, send `claim`".

### What to build

lead.md:
- Writer cap: "In a plan run, cap writers at 4, each with its own checkout, install and fold. Read-only scouts and reviewers run at the runtime's cap."
- New bullet after the writer-cap line: "Wide fan-out is welcome: split independent work across several workflows instead of queueing it in one."
- Landing intro: "One protocol for a run branch and a programme lane alike."
- Delete Landing step 1 (its claim and rebase sentences); renumber.
- Landing merge step: "Push `<branch>:<base>` from the branch's worktree, then SendMessage `landed` to each live peer. The main checkout follows with `pull --ff-only` when no peer shares it."
- Failure step: "A rejected push means the base moved: re-pin, rebase, re-gate, retry once, then stop."
- Cleanup step: "Remove the worktree with plain `worktree remove`. Delete the branch with `-d`. If it refuses and `git cherry <base> <branch>` prints no `+` line, note the sha and use `-D`." Keep the refused-cleanup sentence and phase 4's job sentence.

parallel-sessions:
- After the goal line: "A peer on another host appears in ListAgents only while Remote Control is connected there. A container session cannot reach a host session; the pushed commit carries the handoff."
- Delete hard rule "A foreign `index.lock` or worktree is a [hazard]…".
- "Act only on your own branch. Ask before touching a peer's branch or worktree."
- "Send a conflict in a file a peer owns to that peer; do not resolve it."
- Message step: drop `claim` from the kinds; append "`landed` names the sha and every changed signature, schema or contract."
- Collision step: "Collision: if both must write one file, one session owns it for the whole run."
- Delete the "Before landing, send `claim` on the base branch." step; renumber.

### Acceptance criteria

- [ ] `grep -n 'claim' plugin/skills/parallel-sessions/SKILL.md plugin/skills/implement-plan/lead.md` prints nothing.
- [ ] `git grep -nE 'tie-break|later branch rebases|merge --ff-only. into the base|refused fast-forward' -- plugin/skills` prints nothing.
- [ ] `grep -nE 'permissions.allow|report and stop|base branch' plugin/skills/parallel-sessions/SKILL.md` prints nothing.
- [ ] `grep -n 'Remote Control' plugin/skills/parallel-sessions/SKILL.md`, `grep -n 'In a plan run' plugin/skills/implement-plan/lead.md` and `grep -n 'git cherry' plugin/skills/implement-plan/lead.md` and `grep -n 'several workflows' plugin/skills/implement-plan/lead.md` each print one line.
- [ ] `make check test` exits 0.

## Phase 6: Programme lane return and retirement

**Depends on**: 4

### Context

- Changes: O-C12, O-C18 (absorbs RG-C23 programme half).
- `plugin/skills/implement-plan/programme.md` — gotcha "A lane agent stops where its plan's phases end"; step 6 "Lane logs and reports live there too."; step 13; `common.md` bullet ending "The group is the unit."

### What to build

- Gotcha: "A lane agent returns at 30 minutes or where its phases end, with what verifies committed. Resume it by SendMessage."
- `common.md` bullet: delete "The group is the unit."
- Step 6 ends "Lane logs live there; a lane's report is its final message."
- Step 13: "After each wave, remove every lane's worktree, branch and store, then run `prog compact`. Remove the wave directory once its report is committed. After the last wave, delete the job; the landing commit `git rm`s `docs/plans/programme.md`."

### Acceptance criteria

- [ ] `grep -n 'group is the unit' plugin/skills/implement-plan/programme.md` prints nothing.
- [ ] `grep -n 'git rm' plugin/skills/implement-plan/programme.md` prints step 13.
- [ ] `make check` exits 0.

## Phase 7: implement-plan and plan rules that compete or misfire

**Depends on**: 5

### Context

- Changes: O-C20, O-C21, O-C22, O-C23, O-C24 with RG-C29, O-C28, RG-C3, O-C11 with RG-C16 plan half.
- `plugin/skills/implement-plan/SKILL.md` — gotchas "The log outranks the checkbox." and "Pin the base once"; step 6 "Create `../<repo>-wt/plan/<slug>`"; step 11; concurrency bullets "Neither writes a choke file" and "Their branches merge cleanly"; Stops "Any merge or rebase conflict".
- `plugin/skills/implement-plan/lead.md` — Landing step "Pin the base, dry-run with `git merge-tree`".
- `plugin/skills/plan/SKILL.md` — bullets "Phases meant to run in parallel", "Each criterion is verified", "The full gate runs once per phase."; plan-mode step 6.

### What to build

implement-plan/SKILL.md:
- Gotcha: "The log outranks the checkbox. A tick without a trailer commit is re-verified, then kept or unticked. A trailer commit without a tick is re-verified, then ticked."
- Gotcha: "Pin the base as a sha at run start; re-pin only where `[lead.md](lead.md#landing)` says."
- Step 6 first sentence: "Create `../<repo>-wt/plan/<slug>` on branch `plan/<slug>` from the pinned base, with the repo's worktree target where it has one."
- Step 11 inserts after the landing sentence: "A header decision no landed check holds moves to a line in the project's instruction file first."
- Concurrency: delete the `git merge-tree --write-tree` bullet. Choke bullet: "Neither writes a choke file: the plan, a README or other index, the glossary, decision lists, lockfiles, manifests, migration sequences."
- Stops conflict bullet: "A code conflict: abort in the owning worktree and report paths and classes. A plan or docs conflict: take the base side, reapply your own lines, re-verify. A declared `.gitattributes` merge driver also resolves automatically."

lead.md Landing pin step: "Pin the base, dry-run with `git merge-tree --write-tree`, and rebase the branch onto the pin. It signals a conflict by exit 1, not by its output."

plan/SKILL.md:
- Parallel bullet second sentence: "Choke files stay in one phase; implement-plan's `[concurrency test](../implement-plan/SKILL.md#concurrency-test)` lists them."
- Criterion bullet: "Each criterion is verified by one targeted command. An existing gate, test or command output comes first." Delete "The full gate runs once per phase."
- Plan-mode step 6 first sentence: "Spawn one fresh-context plan critic on the file, one agent and no workflow."

### Acceptance criteria

- [ ] `grep -c merge-tree plugin/skills/implement-plan/SKILL.md` prints 0.
- [ ] `grep -nE 'Pin the base once|is the only automatic resolution' plugin/skills/implement-plan/SKILL.md` prints nothing.
- [ ] `grep -nE "kept or unticked|plan or docs conflict|repo's worktree target|header decision" plugin/skills/implement-plan/SKILL.md` prints four lines.
- [ ] `grep -nE 'full gate runs once|once per phase|opus' plugin/skills/plan/SKILL.md` prints nothing, and `grep -n 'no workflow' plugin/skills/plan/SKILL.md` prints one line.
- [ ] `grep -n 'decision lists' plugin/skills/implement-plan/SKILL.md`, `grep -n 'concurrency-test' plugin/skills/plan/SKILL.md` and `grep -n 'exit 1' plugin/skills/implement-plan/lead.md` each print one line.
- [ ] `make check` exits 0.

## Phase 8: decide greps the decision home first

**Depends on**: none

### Context

- Changes: O-C19 with RG-C1 decide half. The global decision rule lands from rules (RG-C1 global half) before this plan.
- `plugin/skills/decide/SKILL.md` — step 6 "Record every decision where the work is tracked: plan file, task, or memory across sessions."

### What to build

- Step 6: "Record each decision as the `[global decision rule](../../../claude/global.md#working-rules)` says. Grep that home first: a covered decision adds nothing; a contradicted one is rewritten in place. Continue the work."

### Acceptance criteria

- [ ] `grep -n 'rewritten in place' plugin/skills/decide/SKILL.md` prints one line, and `grep -c 'plan file, task, or memory' plugin/skills/decide/SKILL.md` prints 0.
- [ ] `make check` exits 0.

## Phase 9: prog trims and rule retirement

**Depends on**: 5

### Context

- Changes: O-C25, RG-C30, RG-C15, RG-C16 prog half, RG-C8 prog clause with RG-C10 and O-C17's prog half (one step-5 edit).
- `plugin/skills/prog/SKILL.md` — scope line "one `opus` subagent per project"; steps "Check all shells and workflows." and "Critically verify the progress and state"; step 4 "plan, programme and PRD files"; step 5 "Prune by content, not age"; report step "Report corrections, item status with evidence".

### What to build

- Scope line: "one subagent per project with a repo".
- Steps 2 and 3 become one: "Critically verify all shells, monitors, agents and workflows. Is any idle, stuck, outdated or slowing the session, and ready to be removed?" Renumber.
- Step 4 list: "scratchpad, memory and `MEMORY.md`, plan and PRD files, the lead scratchpad."
- Step 5: second sentence ends "…and clean worktrees, with the same `git cherry` check as lead.md's landing." Append "A memory entry that states a rule moves to its rule file first. A rule line goes when a check holds it."
- Report step: "Report the verdict and what the user must do, blocked commands included; the state files hold the rest."
- Decide order, the close sweep and the `TaskStop` enumeration stay.

### Acceptance criteria

- [ ] `grep -cE 'release cut|programme|opus|sonnet' plugin/skills/prog/SKILL.md` prints 0.
- [ ] `grep -oE 'git cherry|states a rule|a check holds it|state files hold the rest' plugin/skills/prog/SKILL.md | sort -u | wc -l` prints 4.
- [ ] `make check` exits 0.
