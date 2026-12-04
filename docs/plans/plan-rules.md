# Plan: Rules and repo self-checks

> Source PRD: n/a

## Goal

- The repo self-checks see what a session writes, and their parsers fail when they read nothing.
- Always-loaded rules (`claude/global.md`, `AGENTS.md`, `.claude/rules/*`) drop lines a check, hook or setting holds, and competing rules are resolved at the source.
- Subagents default to `opus` mechanically; the prose and history scans become one shared, tested script.
- Landing order: Order step 1, alone. It waits for no plan; orchestration, harness, skills, ops, code-gates and scaffolding wait for it.

## Architectural decisions

- S-C4 wins: the debug skill goes, and its repro-first rule lands on the global Debugging bullet.
- A decision's home reads "a line in the project's instruction file", not `AGENTS.md`.
- The global EditorConfig bullet stays.
- The global commit bullet merges G-C4, RG-C12 and CP-C3 into one text; the autoMode "Additional context" sentence matches it.
- The branch bullet reads "A finished branch lands"; "gate" keeps its check-command meaning; the turn bullet says "passed the ask test".
- O-C10 narrows the global lead pointer instead of deleting it.
- G-C1 text plus H-C15's two env variables are one change; RG-C8's "never inherits" clause is absorbed. The probe checks both variables.
- The AGENTS.md gate line drops the caps sentence; the prose stage prints the caps.
- The AGENTS.md plan-file rule is deleted, not repointed.
- The AGENTS.md `## Layout` heading and "One document kind per folder." go; the `claude/` and `plugin/` bullets become one "live" gotcha; the install-dotfiles bullet stays.
- S-C11, S-C12, S-C30, RG-C14 and RG-C8 all apply to `.claude/rules/skills.md` on disjoint clauses.
- One header text in `.claude/rules/scripts.md` merges G-C28 and RG-C19.
- G-C11 absorbs RG-C32 and removes the model and language lines from machine.md.

## Inventory

- `scripts/lib/test-harness.sh` — `finish()`, EXIT trap: the verdict moves into the trap (G-C26).
- `scripts/test-*.sh` (9 files), `scripts/lib/skill-hooks.sh` — headers and the `finish` call; shared files, this plan edits only those (Shared files row).
- `scripts/check-repo.sh` — `TRACKED_LIST`, `tracked()`, `tracked_md()`, `prose_md()`, `check_lint()`, `check_readme()`, `check_skills()`, `check_contracts()`, `prose_scan()`, `check_prose()`, `check_history()`, `HISTORY_RE`, `PROSE_MAX_WORDS`: choke file of Phases 2-4.
- `Makefile` — `STAGES` regex (G-C35).
- `.github/workflows/check.yml` — the SHA-pin comment line and the `make check test` step.
- `plugin/scripts/check-docs.sh`, `scripts/test-check-docs.sh` — new (RG-C4).
- `README.md` — "Handbook upkeep" table: the `scripts/check-repo.sh` row and the rows of the two new files. Rule-only ownership: edit rows of files this plan adds or makes false.
- `.claude/settings.json` — the Stop hook command (G-C13).
- `.claude/rules/{guides,scripts,skills}.md` — rule files (Phases 1 and 6).
- `claude/global.md` — every global change of every area except the peer-sessions bullet ("Other sessions may share the repo.").
- `claude/settings.json` — `env`, `autoMode.environment` "Additional context" entry.
- `plugin/skills/debug/` — deleted with the Debugging bullet (S-C4).
- `AGENTS.md`, `CLAUDE.md` (`@AGENTS.md`, unchanged).
- `~/.claude/rules/machine.md`, `~/.claude/projects/-home-nico-r-handbook/memory/` — outside the repo, no history.

## Open questions / Risks

- G-F1 (owner fork): the global sentence "Slice work with disjoint files into parallel lanes." Delete or condition?
  - (a) Delete (O-C3). No standing delegate line, as vendor advice for Fable says; lanes start only from implement-plan or an explicit ask.
  - (b) Replace that sentence with "Parallel lanes pay only for independent work on disjoint files; one dependent chain stays in one agent." The test for when lanes pay stays always loaded.
  - Recommendation: (b). Waits: Phase 11.
- RG-F1 (owner fork): do the prose caps and history check gate every scaffolded project's docs?
  - (a) The template `check` target calls the shared script (code-gates' half); measured 0 % over-cap; teammates without the clone skip it.
  - (b) Handbook only; projects stay at 5-30 % over cap.
  - Recommendation: (a). Phase 3 builds the same path-agnostic script under both options; the fork gates only code-gates' template and guide lines.
- Prose-cap adaptations: G-C16's sentence counts 22 words and G-C17's gotcha 23 under `prose_scan()`. Each is split at its clause boundary, wording kept; both texts are below.
- G-C3 interaction: a new unindexed file fails the README forward check; its new row fails "indexes an untracked file" until `git add`. Staging clears both.
- RG-C19: `scripts/test-dockerfiles.sh` loses its header usage lines; its env defaults (`PREFIX`, `NODE_MAJOR`, ...) at the top carry them.
- G-C1 and G-C13 probes need a fresh session; a run that cannot start one stops at that criterion for the owner.
- Order step 3a, not this plan: the lead deletes the `minimal-artifacts-no-rule-ledgers` and `agent-fanout-preference` memory entries after steps 1-3 land. After orchestration lands, the machine.md line "`agent-bus.sh`, `check-agents.sh` and `~/.agents/skills` are symlinks into `~/r/handbook`." drops `check-agents.sh` always and `agent-bus.sh` under O-F1 (a). Criterion: `grep -c check-agents ~/.claude/rules/machine.md` prints 0, and under O-F1 (a) `grep -c agent-bus ~/.claude/rules/machine.md` prints 0.

## Phase 1: Fixture-test verdict in the EXIT trap, short test headers

**Depends on**: none

### Context

- Ids: G-C26, RG-C19 (test and lib headers, scripts.md header sentence).
- `scripts/lib/test-harness.sh` — `finish()`, `trap ... EXIT`.
- `scripts/test-{agent-bus,check-prose,dockerfiles,git-guard,plan-run-guard,py-check,report-health,report-repo-status,setup-dev-machine}.sh` — header and final `finish` line.
- `scripts/lib/skill-hooks.sh` — header.
- `.claude/rules/scripts.md` — the header code block under `## Scripts`.
- Shared files: edit only the trap, the `finish` calls and the headers. Lands before every other plan.

### What to build

- The EXIT trap saves `$?`, runs `cleanup`, removes `$FIX`, then prints the verdict:
  - a non-zero test exit code: print `<name>: FAILED`, exit with that code;
  - `FAILED` set: print `<name>: FAILED`, exit 1;
  - else print `<name>: all checks passed`.
- `finish()`, its nine calls and the harness usage lines that name it go.
- Every `scripts/test-*.sh` and `scripts/lib/*.sh` header shrinks to the shebang or `# shellcheck shell=bash` plus the one-line `# <name>.sh – <description>`. `Usage:`, `What it does:` and trailing note paragraphs go; body comments stay.
- scripts.md gains a bullet after the header code block: "A script an operator runs lists its steps under `What it does`; a test or lib keeps the one-line description. The header is the one exception to the global comment rule."

### Acceptance criteria

- [ ] `d=$(mktemp -d) && printf '#!/usr/bin/env bash\nset -euo pipefail\n. %s/scripts/lib/test-harness.sh\nfail probe\n' "$PWD" > "$d/t.sh" && bash "$d/t.sh"; echo $?` prints `1` last.
- [ ] `grep -rn '^finish$\|finish()' scripts/` prints nothing.
- [ ] `grep -lE '^# +(Usage|What it does):' scripts/test-*.sh scripts/lib/*.sh` prints nothing.
- [ ] `grep -c 'one exception to the global comment rule' .claude/rules/scripts.md` prints 1.
- [ ] `make check test` exits 0.

## Phase 2: Self-check stages cover untracked files and fail on empty input

**Depends on**: none

### Context

- Ids: G-C3, G-C32, G-C35 (Makefile half only), G-C27, S-C10, G-C34.
- `scripts/check-repo.sh` — `TRACKED_LIST`, `tracked()`, `tracked_md()`, `prose_md()`, `check_lint()`, `check_readme()` forward loop, `check_skills()`, `check_contracts()` and its `## contracts:` line.
- `Makefile` — `STAGES`.
- `.github/workflows/check.yml` — the comment line "Every `uses:` is pinned to a full commit SHA, as in templates/ci.yml."

### What to build

- G-C3: `TRACKED` and `TRACKED_LIST` stay `git ls-files -z`; `check_readme()`'s untracked-link test and contract 1 keep using them. A second list from `git ls-files -z --cached --others --exclude-standard`, minus paths missing on disk, feeds the content stages: `tracked_md()` and `prose_md()` (so links, language, history, prose), `check_lint()` and the README forward loop. The untracked list skips `docs/`, as `INDEX_EXCLUDE` does; a work file is checked once it is tracked.
- G-C32: the help line reads `## contracts: verify the cross-file contracts numbered in check_contracts`.
- G-C35: `STAGES` matches `check_\([a-z0-9_]*\)() {`.
- G-C27: `check_skills()` fails when `description:` is `>` or `|`, or continues on an indented line.
- S-C10: `check_skills()` fails when a SKILL.md frontmatter `name` differs from its directory name.
- The `## skills:` line reads `## skills: verify every skill but audiobook stays model-invocable, its name equals its directory, and its description is one line within the cap`.
- G-C34: a new contract, appended last, requires `@` plus 40 hex characters on every YAML `uses:` key (`^\s*(-\s+)?uses:`, comments skipped) in `.github/**` and `templates/*.yml`. The message: `<file>:<line>: uses: not pinned to a 40-hex commit SHA`. No cross-file equality rule. Delete the check.yml SHA-pin comment line.

### Acceptance criteria

- [ ] `d=$(mktemp -d) && git clone -q "$PWD" "$d" && git diff HEAD | git -C "$d" apply --allow-empty && printf 'Word %.0s' $(seq 21) > "$d/guides/scratch.md" && echo . >> "$d/guides/scratch.md" && "$d/scripts/check-repo.sh" prose; echo $?` prints `1` last.
- [ ] `d=$(mktemp -d) && git clone -q "$PWD" "$d" && git diff HEAD | git -C "$d" apply --allow-empty && mkdir -p "$d/docs/plans" && printf 'Gr\303\274\303\237e\n' > "$d/docs/plans/x.md" && "$d/scripts/check-repo.sh" language; echo $?` prints `0` last.
- [ ] `make help | grep '^contracts:'` prints `contracts: verify the cross-file contracts numbered in check_contracts`.
- [ ] `grep -cF '[a-z0-9_]*' Makefile` prints 1.
- [ ] `d=$(mktemp -d) && git clone -q "$PWD" "$d" && git diff HEAD | git -C "$d" apply --allow-empty && sed -i 's/^description: .*/description: >\n  folded text/' "$d/plugin/skills/prog/SKILL.md" && "$d/scripts/check-repo.sh" skills; echo $?` prints `1` last.
- [ ] `d=$(mktemp -d) && git clone -q "$PWD" "$d" && git diff HEAD | git -C "$d" apply --allow-empty && git -C "$d" mv plugin/skills/prog plugin/skills/prog2 && "$d/scripts/check-repo.sh" skills 2>&1 | grep -c prog2` prints at least 1.
- [ ] `d=$(mktemp -d) && git clone -q "$PWD" "$d" && git diff HEAD | git -C "$d" apply --allow-empty && sed -i 's|actions/checkout@[0-9a-f]*|actions/checkout@v4|' "$d/.github/workflows/check.yml" && "$d/scripts/check-repo.sh" contracts 2>&1 | grep -c 'not pinned to a 40-hex commit SHA'` prints 1.
- [ ] `make check` exits 0.

## Phase 3: One shared, tested prose and history script

**Depends on**: 1, 2

### Context

- Id: RG-C4 (script half; the template and guide half belongs to code-gates under RG-F1 a).
- `scripts/check-repo.sh` — `prose_scan()`, `PROSE_MAX_WORDS`, `PROSE_MAX_PARA_LINES`, `HISTORY_RE`, `strip_code()`, `check_prose()`, `check_history()`, `HISTORY_ALLOW`, the comment "Prose caps enforced by check_prose; stated in AGENTS.md and claude/global.md."
- New `plugin/scripts/check-docs.sh`, new `scripts/test-check-docs.sh`, two `README.md` rows in their tables.

### What to build

- `plugin/scripts/check-docs.sh <path>...` holds the prose scan, the caps and the history-word regex. It prints one `file:line: <violation>; <fix>` line per hit and exits 1 on any hit.
  - Fixes: "split the sentence", "split the paragraph", "state the current state".
  - It assumes no handbook root and reads only the paths given, so another repo can call it (RG-F1 a).
- The caps move with their comment, rewritten to "Prose caps; stated in AGENTS.md and claude/global.md."
- `check_prose()` and `check_history()` keep their stages and `##` lines and call the script on `prose_md()`. `check_history()` drops hits matching `HISTORY_ALLOW`, which stays in check-repo.sh.
- `scripts/test-check-docs.sh` sources the harness and carries Phase 1's one-line header. Cases: 21-word sentence flagged, 20-word sentence clean, 4-line paragraph flagged, fenced code and inline code ignored, "previously" flagged, "is used to" clean.
- README rows: `plugin/scripts/check-docs.sh` "Prose caps and history-word scan for Markdown paths; `check-repo.sh` calls it" and `scripts/test-check-docs.sh` "Fixture test for `check-docs.sh`".

### Acceptance criteria

- [ ] `scripts/test-check-docs.sh` exits 0 and prints `test-check-docs: all checks passed`.
- [ ] `grep -c 'prose_scan()' scripts/check-repo.sh` prints 0 and `grep -c 'check-docs.sh' scripts/check-repo.sh` prints at least 1.
- [ ] `grep -rn 'enforced by check_prose' scripts plugin/scripts` prints nothing.
- [ ] `s="$PWD/plugin/scripts/check-docs.sh" && d=$(mktemp -d) && printf 'Word %.0s' $(seq 21) > "$d/a.md" && echo . >> "$d/a.md" && (cd "$d" && "$s" a.md); echo $?` prints a `a.md:1:` line and `1`.
- [ ] `make check test` exits 0.

## Phase 4: AGENTS.md names the gate as CI runs it

**Depends on**: 2, 3

### Context

- Ids: G-C2, RG-C14 (the AGENTS.md README-index and gate bullets, the caps comment), G-C33.
- `AGENTS.md` — the bullet "`README.md` indexes every guide, ..." and the bullet "`make check` runs every repo self-check, ...".
- The caps comment "Prose caps; stated in AGENTS.md and claude/global.md." (in `plugin/scripts/check-docs.sh` after Phase 3).
- `README.md` — row `scripts/check-repo.sh` "Repo self-check; `make check`".
- `.github/workflows/check.yml` — `run: make check test`.

### What to build

- The AGENTS.md gate bullet becomes: "The gate is `make check test`, as CI runs it; `make help` lists stages and single tests."
- The AGENTS.md README-index bullet goes (G-C3 makes `check_readme()` see new files).
- The caps comment names `claude/global.md` only.
- README row reads "Repo self-check; `make check`; `make test` runs the fixture tests".
- check.yml runs `make -k check test`.

### Acceptance criteria

- [ ] `grep -n 'make check test' AGENTS.md && grep -n 'make -k check test' .github/workflows/check.yml` print one line each.
- [ ] `grep -c 'indexes every guide\|prose caps' AGENTS.md` prints 0.
- [ ] `grep -rn 'stated in AGENTS.md' scripts plugin/scripts` prints nothing.
- [ ] `grep -c 'make test. runs the fixture tests' README.md` prints 1.
- [ ] `make check` exits 0.

## Phase 5: Stop hook checks the session's own worktree

**Depends on**: none

### Context

- Id: G-C13.
- `.claude/settings.json` — `hooks.Stop[0].hooks[0].command`: `[ "$(jq -r '.stop_hook_active // false')" = true ] && exit 0; "$CLAUDE_PROJECT_DIR"/scripts/check-repo.sh || exit 2`.

### What to build

- Probe first. Start a session in the main checkout, move it into a `../handbook-wt/<branch>` worktree, write a 21-word sentence into a guide there, and stop.
  - The stop is not blocked: the hook checks the main checkout; build the change below.
  - The stop is blocked: the hook already follows the worktree; G-C13 drops, and the hook-command criterion is ticked "n/a: probe".
  - The phase's first commit body carries the line `Stop-hook probe: blocked` or `Stop-hook probe: not blocked`.
- The hook reads its payload once, keeps the `stop_hook_active` guard and resolves `git -C <payload cwd> rev-parse --show-toplevel`. It runs that tree's `scripts/check-repo.sh` when it exists, else `$CLAUDE_PROJECT_DIR`'s; a failure exits 2.

### Acceptance criteria

- [ ] `git log -n 20 --format=%B | grep -cE '^Stop-hook probe: (blocked|not blocked)$'` prints 1.
- [ ] `jq -r '.hooks.Stop[0].hooks[0].command' .claude/settings.json | grep -c 'rev-parse --show-toplevel'` prints 1.
- [ ] `w=$(mktemp -d)/wt && git worktree add -q --detach "$w" && printf 'Word %.0s' $(seq 21) > "$w/guides/scratch.md" && echo . >> "$w/guides/scratch.md" && git -C "$w" add guides/scratch.md && jq -n --arg c "$w" '{cwd:$c}' | CLAUDE_PROJECT_DIR="$PWD" bash -c "$(jq -r '.hooks.Stop[0].hooks[0].command' .claude/settings.json)" >/dev/null 2>&1; echo $?; git worktree remove --force "$w"` prints `2`.
- [ ] `make check` exits 0.

## Phase 6: Rule files match the scripts and drop check-held clauses

**Depends on**: 1, 2

### Context

- Ids: G-C28 + RG-C19 (scripts.md header text), G-C30, G-C31, RG-C21, S-C11, S-C12, S-C30 (= RG-C14 skills.md "State intent" bullet), RG-C14 (last sentence of the skills.md frontmatter bullet), RG-C8 (skills.md clause).
- `.claude/rules/scripts.md`, `.claude/rules/guides.md`, `.claude/rules/skills.md`.

### What to build

- All three files: delete the `description:` frontmatter line; `paths` stays.
- scripts.md:
  - `paths` gains `"install.sh"` and `"claude/*.sh"`.
  - The intro "Header, then `set -euo pipefail`:" becomes "Executable scripts start with the header, then `set -euo pipefail`:"; the code block stays.
  - Beside Phase 1's header bullet, new bullets: "A script that must survive a failing command says why in a comment." / "Sourced files under `scripts/lib/` carry the header only." / "After editing a Dockerfile, Caddyfile or dockerignore template, run `make test-dockerfiles`."
  - The templates bullet "Sensible defaults over empty values; comments explain why, not what." becomes "Sensible defaults over empty values."; the section-marker sentence "A template split into sections marks each with `# ── Section ──`." goes too; the line reads only "Sensible defaults over empty values."
- guides.md: "One task per runbook, 50 to 150 lines." becomes "One task per runbook."
- skills.md:
  - The bullet starting "Frontmatter: `name` matches the directory" becomes: "Frontmatter: `description` is third person: what first, then when, with the trigger words. It loads in every session, so ≤ 250 characters. Optional: `argument-hint`, `allowed-tools` and `hooks`."
  - The bullet starting "Keep skills high-level and short" becomes: "Keep skills high-level and short. Name goal, steps and lenses; agents choose their own methods. A skill edit changes only what was asked and keeps the owner's wording."
  - The bullet "State intent, hazards and local conventions." goes.

### Acceptance criteria

- [ ] `grep -c '^description' .claude/rules/*.md` prints `:0` for each file.
- [ ] `grep -n '"claude/\*.sh"\|"install.sh"' .claude/rules/scripts.md` prints two lines.
- [ ] `grep -c 'survive a failing command\|make test-dockerfiles' .claude/rules/scripts.md` prints 2, and `grep -c 'comments explain why' .claude/rules/scripts.md` prints 0.
- [ ] `grep -c 'Section ──' .claude/rules/scripts.md` prints 0.
- [ ] `grep -c '150' .claude/rules/guides.md` prints 0.
- [ ] `grep -n 'is the model\|State intent\|matches the directory\|model-invocable' .claude/rules/skills.md` prints nothing, and `grep -c "third person: what first\|keeps the owner's wording" .claude/rules/skills.md` prints 2.
- [ ] `make check` exits 0.

## Phase 7: Subagents default to opus

**Depends on**: none

### Context

- Ids: G-C1 + H-C15 + RG-C8 clause, O-C10, O-C1, G-C25.
- `claude/global.md` — "Models and subagents" (heading stays; `lead.md` and `programme.md` link its anchor): the bullets starting "Subagents:", "A session with background agents", "Irreversible work" and "External facts".
- `claude/settings.json` — `env`. Shared file: only the two new keys. Lands before orchestration and harness.

### What to build

- Probe first. Add `env.CLAUDE_CODE_SUBAGENT_MODEL` and `env.CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL`, both `"opus"` (value form per the model-config docs; never `CLAUDE_CODE_SUBAGENT_MODEL_FORCE`). In a fresh session run one unpinned Agent spawn and one unpinned Workflow agent; read the model from each transcript.
  - Both run on opus: write the "Subagents" text below.
  - Workflow agents ignore both: append "Set `model` on every spawn, workflow agents included." to that text.
  - The Agent spawn ignores its variable too: drop both env keys and append the same sentence.
  - The phase's first commit body carries the line `Subagent probe: Agent <model>, Workflow <model>`.
- The "Subagents:" bullet becomes: "Subagents run on `opus`; `sonnet` takes mechanical, fully specified work (search, rename, format, doc sweep, checking a named finding). `fable` runs only where I or the plan names it."
- The bullet "A session with background agents, a workflow or lanes is a lead ..." becomes (O-C10): "A session running writer lanes, or a workflow that outlasts one turn, reads `lead.md` of `nico:implement-plan`."
- New bullet after it (O-C1): "A fan-out above 4 agents pilots one unit first and passes the workflow a token budget from that pilot."
- The "Irreversible work" bullet drops "; a separate `sonnet` agent checks a named finding" and keeps "A reviewer never re-checks a finding it was given."
- The "External facts" bullet becomes (G-C25): "Multi-source research on companies, tools or markets goes through the `nico:web-researcher` agent."

### Acceptance criteria

- [ ] `git log -n 20 --format=%B | grep -cE '^Subagent probe: Agent [a-z0-9-]+, Workflow [a-z0-9-]+$'` prints 1.
- [ ] `jq -e '.env.CLAUDE_CODE_SUBAGENT_MODEL=="opus" and .env.CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL=="opus"' claude/settings.json` prints `true` (or, on the third outcome, both keys are absent).
- [ ] `grep -c 'runs only where I or the plan names it\|outlasts one turn\|pilots one unit\|Multi-source research' claude/global.md` prints 4.
- [ ] `grep -c 'separate .sonnet. agent\|is a lead' claude/global.md` prints 0.
- [ ] `make check` exits 0.

## Phase 8: Global rules agree with the harness, the gate and real use

**Depends on**: 7

### Context

- Ids: G-C23, the commit-bullet merge (G-C4 + RG-C12 + CP-C3 global half), RG-C6, G-C5, G-C8, G-C12, G-C16, G-C22, G-C10, G-C19, G-C20, RG-C2, RG-C1, RG-C22, S-C4, H-C12.
- `claude/global.md` — every bullet quoted below. The peer-sessions bullet ("Other sessions may share the repo.") and the lanes sentence (Phase 11) stay untouched.
- `claude/settings.json` — `autoMode.environment` entry starting "Additional context:". Shared file: only that sentence; lands before harness.
- `plugin/skills/debug/` — deleted.

### What to build

One commit per change; every text passes `make prose`.

- Intro paragraph: "a project's `AGENTS.md` may name" becomes "a project's instruction file may name".
- The "Current state only." bullet ends "no dated entries outside `CHANGELOG.md`." (" and ADRs" goes).
- New bullet after the "Current state only." bullet: "Where an instruction file and the code disagree on a convention, follow the code. Fix the file in its own commit."
- "Makefiles are the dev interface: `make up`, `make check`, `make help`." becomes "Makefiles are the dev interface; `make help` lists the targets."
- "Commit every completed task without asking, `main` included. Push feature branches and `main`." becomes: "Commit every completed task without asking. The session that owns a branch pushes it once the touched modules' gate is green. In my own repositories that includes `main`; elsewhere land work as the repository's history and instructions show."
- Same commit, the autoMode entry's last sentence becomes: "A session commits without asking; the session that owns a branch pushes it once the touched modules' gate is green. In Nico's own repositories (github.com/nicograef) that includes main; elsewhere work lands as the repository's history and instructions show. A session never force-pushes."
- The "No AI attribution" bullet goes; the settings `attribution` block holds it.
- "Paragraphs ≤ 3 lines, at most one per section." becomes "Paragraphs ≤ 3 lines."
- "Label fact, inference and guess." becomes "Label fact, inference and guess, and say where you looked."
- The bullet "Bluntness beats politeness." goes.
- The "A finished task reports" bullet becomes: "A finished task reports in ≤ 3 lines, what I must do first; detail goes into the commit message. No pasted tool output, no number that changes no decision."
- In the "Decide before you ask." bullet, "take it and record the decision." becomes "take it. Its record is the check that enforces it, else a line in the project's instruction file."
- The "End a turn on the thing done" bullet becomes: "End a turn on the thing done, not on what comes next. Only a forced stop, a question that passed the ask test or running background work ends a turn mid-task. Name what runs and when it finishes. I will not notice a session that waits for me."
- The "Debugging:" bullet becomes: "Debugging: build a command that shows the symptom and goes red, name the root cause, then fix it there. Change one thing at a time; after two failed fixes, question the design." Same commit: `git rm -r plugin/skills/debug/`.
- The "A finished branch:" bullet becomes: "A finished branch lands; delete a branch only after merge or discard."
- The "No autonomous outbound actions" bullet becomes: "No autonomous outbound actions: no emails, posts or external submissions. A draft is a plain-text file outside the repo, handed over with its copy command. Commits, pushes, PR work in my repositories and peer messages are exempt."
- New Working rules bullet after the "Scratch fixtures" bullet: "`.env` is unreadable by rule; read variable names and non-secret defaults from `.env.example`."
- The two "Never write" bullets become one: "Skip wiring, re-export, constructor, setter, field-mapping and per-handler mock-error tests, and tests of framework behaviour, type-proven shape or one-off scripts." The "Delete duplicates" bullet stays.
- In the "Irreversible work" bullet, "the project's `AGENTS.md` approves it" becomes "the project's instruction file approves it".

### Acceptance criteria

- [ ] `grep -c 'and ADRs\|make up\|Bluntness\|AI attribution\|one per section\|offer merge\|record the decision\|Waiting on your own\|drafts stay drafts\|^- Never write' claude/global.md` prints 0.
- [ ] `grep -c "follow the code\|owns a branch\|where you looked\|what I must do first\|enforces it, else a line\|passed the ask test\|A finished branch lands\|copy command\|goes red\|.env.example\|Skip wiring\|instruction file approves" claude/global.md` prints 12.
- [ ] `jq -r '.autoMode.environment[] | select(startswith("Additional context"))' claude/settings.json | grep -c 'owns a branch'` prints 1.
- [ ] `test ! -e plugin/skills/debug && ! grep -rn 'nico:debug\|skills/debug' --exclude-dir=.git --exclude-dir=docs .` exits 0.
- [ ] `make check` exits 0.

## Phase 9: AGENTS.md holds only repo-specific rules

**Depends on**: 4

### Context

- Ids: G-C17 + RG-C14 layout, G-C18, G-C24, RG-C17, RG-C8 (permissions line), RG-C9.
- `AGENTS.md` — the bullets quoted below and the `## Layout` section.

### What to build

- Delete the bullet "Verify against the source before asserting anything about code, structure or behaviour."
- The bullet starting "English only." becomes: "English only. The Markdown exceptions are `LANG_ALLOW` in `scripts/check-repo.sh`."
- Delete the plan-file bullet starting "A multi-file change starts with `docs/plans/plan-<slug>.md`".
- Delete "One document kind per folder." and the `## Layout` heading. The `claude/` and `plugin/` bullets become one: "`claude/` and `plugin/` are live: `~/.claude` links into them and the plugin loads from this checkout. A broken edit breaks every session on this machine. `.claude/` holds the repo rules and Stop hook." The install-dotfiles bullet joins the main list.
- New bullet: "The broad `Bash(<cmd>:*)` allows in `claude/settings.json` stay; a bypass is fixed in the git guard or a deny rule."
- New bullet: "A change to `claude/`, `plugin/` or `.claude/rules/` ends with me running `/doctor prompt-audit`. Verify each finding against both files; the default fix is a deletion."

### Acceptance criteria

- [ ] `grep -c 'Verify against the source\|init.lua\|docs/plans\|## Layout\|One document kind' AGENTS.md` prints 0.
- [ ] `grep -c 'are live\|Bash(<cmd>:\*)\|prompt-audit' AGENTS.md` prints 3.
- [ ] `make check` exits 0.

## Phase 10: Machine rules and memory hold no duplicated rule

**Depends on**: 6, 7, 9

### Context

- Ids: G-C11 (absorbs RG-C32), RG-C8 (memory moves).
- `~/.claude/rules/machine.md` — User block, Toolchain state versions, the "Global model is" line.
- `~/.claude/projects/-home-nico-r-handbook/memory/` — `skill-style-high-level.md`, `broad-agent-permissions.md`, `MEMORY.md` index.

### What to build

- machine.md:
  - hand-kept tool version numbers go; `setup-dev-machine.sh --check` is named once as their source;
  - the "Global model is" line goes;
  - in the User block, the name, the GitHub handle and the line "Chat and files in English; the OS language is English with UK formats." go; both email addresses stay;
  - laptop specifics stay.
- Memory: after the skills.md clause (Phase 6) and the AGENTS.md permissions line (Phase 9) are verified on disk, delete both entry files and their `MEMORY.md` lines.

### Acceptance criteria

- [ ] `wc -w < ~/.claude/rules/machine.md` prints less than 947, and `grep -c 'Chat and files\|Global model is' ~/.claude/rules/machine.md` prints 0.
- [ ] `grep -c 'setup-dev-machine.sh --check' ~/.claude/rules/machine.md` prints at least 1.
- [ ] `grep -c "keeps the owner's wording" .claude/rules/skills.md && grep -c 'Bash(<cmd>:\*)' AGENTS.md` print 1 each, then `ls ~/.claude/projects/-home-nico-r-handbook/memory/ | grep -c 'skill-style-high-level\|broad-agent-permissions'` prints 0.
- [ ] `grep -c 'skill-style-high-level\|broad-agent-permissions' ~/.claude/projects/-home-nico-r-handbook/memory/MEMORY.md` prints 0.

## Phase 11: Lanes sentence per owner fork G-F1

**Depends on**: 8

### Context

- Id: G-F1 (O-C3 delete, or G's condition sentence). The phase starts only once the owner has answered G-F1.
- `claude/global.md` — the "Before implementing, ask how it ships fast and lean." bullet, sentence "Slice work with disjoint files into parallel lanes."

### What to build

- Under (a), delete that sentence.
- Under (b), replace it with "Parallel lanes pay only for independent work on disjoint files; one dependent chain stays in one agent."

### Acceptance criteria

- [ ] `grep -c 'Slice work with disjoint files' claude/global.md` prints 0.
- [ ] `make check` exits 0.
