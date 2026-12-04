# Plan: Review, cleanup, distill and audiobook skills

> Source PRD: n/a

## Goal

- One skill owns whole-repo review: architecture triggers on it, cleanup stays diff- and path-scoped.
- Architecture carries no thresholds; numbers live in the project's gates and the handbook templates.
- web-researcher lists only tools that work here, gains `Edit`, and scopes its two-source rule.
- distill protects every harness-loaded instruction file, drops its unused modes and its model words.
- The audiobook gates fail on every finding: strict-only render, inline code, `C++`, budget overruns, wrapped tells.
- Landing: step 2, after rules and after probe P1 (step 0); parallel with orchestration, harness and ops, in any order.

## Architectural decisions

- X1: architecture gets CP-C7's number-free threshold text. Caps move into templates and `test_structure.py` with code-gates (step 3).
- X54: CP-C7 rewrites the whole threshold block, so PY-C4's line edit and RG-C28's link are absorbed.
- X9: probe P1 decides S-C3.
- X31: rules lands the subagent model default first, so distill drops its `opus` words (RG-C16).
- Tests extend `scripts/test-check-prose.sh`; md-to-epub.sh needs pandoc, so its criteria are scratch runs, not a new test.

## Inventory

- `plugin/skills/architecture/SKILL.md` — description, "Enable ultracode", threshold block, reviewer line. Phase 1.
- `plugin/skills/cleanup/SKILL.md` — description, `argument-hint`, Arguments line, build line, `ux` line. Phase 2.
- `plugin/agents/web-researcher.md` — `tools:` line, two-source sentence. Phase 3.
- `plugin/skills/distill/SKILL.md` — hint, protected-files rule, steps 2, 5, 7, 8, Verify intro and step 2. Phase 4.
- `plugin/skills/audiobook/md-to-epub.sh` — `--strict`/`STRICT`, default output, meta.yml fallback. Phase 5.
- `plugin/skills/audiobook/SKILL.md` — Hard rules filter line, steps 1, 7 and 8. Phases 5, 6, 8.
- `plugin/skills/audiobook/strip-visuals.lua` — `Code()`, its section comment, the "Optional: keep tables" comment. Phases 6, 8.
- `plugin/skills/audiobook/check-prose.sh` — `TOLERANCE`, the per-line `grep -inoP` scan. Phase 7.
- `plugin/skills/audiobook/check-terms.sh` — `\b` boundary, `warn()`/`WARNINGS`, header. Phase 7.
- `plugin/skills/audiobook/slop-de.txt` — header line, tts section. Phase 7.
- `scripts/test-check-prose.sh` — fixture test, extended in phase 7, after rules' G-C26 (EXIT-trap verdict) and RG-C19 (header shrinks).
- `README.md` — row for `scripts/test-check-prose.sh` only (phase 7); rules owns the file.
- `claude/settings.json` allows `md-to-epub.sh:*` and `check-terms.sh:*`; both rules stay valid, no edit.

## Open questions / Risks

- Owner forks: none gate this plan.
- Probe P1 (allocation step 0) gates phase 3's tool list. `PLAYWRIGHT_MCP_EXECUTABLE_PATH=/snap/bin/chromium`, one `browser_navigate`.
  - Success: the nine browser tools stay; SC-C5's snap and env lines land in scaffolding and harness.
  - Failure: S-C3 drops the nine tools.
- CP-C10's given sentence has 21 words and fails `make check` prose caps (checked with `prose_scan`). Phase 1 splits it at the semicolon.
- S-C5's given sentence has 22 words and fails the same cap. Phase 4 splits it into two sentences, same content.
- RG-C23's sentence stays after S-C13 removes `plan-only`. The skill then writes no plan itself; a repo rule may still create one.

## Phase 1: Architecture owns whole-repo review, number-free

**Depends on**: none

### Context

- Ids: S-C9, S-C1, S-C7, CP-C7 skill half (absorbs RG-C28 and PY-C4's skill line), CP-C10.
- `plugin/skills/architecture/SKILL.md` — frontmatter `description`, "Enable ultracode and use workflows.", lines from "Thresholds come from the project's own gates" to "Reviewers report each violation as a finding.", "Run as many Opus reviewers on as many areas…".
- Cross-plan dependency: code-gates (step 3) creates the template caps. At step 2 the templates hold gate configs but few caps, so the CP-C7 text names no caps.

### What to build

- S-C9: append ` Triggers: multi-expert review, whole-repo review.` to `description`.
- S-C7: "Enable ultracode and use workflows." becomes "Use workflows."
- CP-C7: replace the four-line threshold block (ruff names, `__init__` rule, ≤ 15 / ≤ 50 / 600, ≥ 3 characters) with:
  ```
  - Thresholds come from the project's own gates: its linter config and its structure tests.
    A project without them gets each missing gate as a finding, with the handbook template as its start.
    Reviewers report each violation as a finding.
  ```
- CP-C10: after the decision-test bullets, add one bullet at the same level as "Reviewers apply these decision tests:": "A finding cites a failed decision test, a gate threshold or a written project rule. The simpler design wins a conflict." Lens wording stays.
- S-C1: "Run as many Opus reviewers on as many areas of the codebase you think is suitable." becomes "Run one Opus reviewer per area; each writes its findings to a file before it returns."
- The "Keep the workflows lean and efficient." block stays.

### Acceptance criteria

- [ ] `grep -c 'Triggers: multi-expert review, whole-repo review.' plugin/skills/architecture/SKILL.md` prints 1.
- [ ] `grep -rn ultracode plugin/` prints nothing.
- [ ] `grep -n '≥ 3 characters\|600\|≤ 15\|max-complexity' plugin/skills/architecture/SKILL.md` prints nothing.
- [ ] `grep -c 'with the handbook template as its start' plugin/skills/architecture/SKILL.md` prints 1.
- [ ] `grep -c 'The simpler design wins a conflict.' plugin/skills/architecture/SKILL.md` prints 1.
- [ ] `grep -c 'one Opus reviewer per area' plugin/skills/architecture/SKILL.md` prints 1.
- [ ] `make check test` exits 0 (`check_skills` description cap, prose caps).

## Phase 2: Cleanup stays scoped and ends on the gate

**Depends on**: 1

### Context

- Ids: S-C2, S-C17, CP-C15.
- `plugin/skills/cleanup/SKILL.md` — `description`, `argument-hint`, "Arguments:" line, "Run the build and the tests after applying.", the `ux` line.
- S-C2's pointer relies on phase 1's architecture trigger.

### What to build

- S-C17: delete the line starting "`ux` reviews the UI on a 375×667 viewport"; `description` drops ", ux review".
- S-C2 + S-C17: `argument-hint` becomes `"[paths | staged | last-commit]"`.
- S-C2: the Arguments line becomes "Arguments: `$ARGUMENTS`: named paths, staged changes or the last commit; a whole repo is `/nico:architecture`. Without arguments: staged, else unstaged, else the last commit."
- CP-C15: "Run the build and the tests after applying." becomes "Run the project's gate for the touched modules after applying."

### Acceptance criteria

- [ ] `grep -n 'repo' plugin/skills/cleanup/SKILL.md` prints only the Arguments line with `/nico:architecture`.
- [ ] `grep -n 'ux' plugin/skills/cleanup/SKILL.md` prints nothing.
- [ ] `grep -c "Run the project's gate for the touched modules after applying." plugin/skills/cleanup/SKILL.md` prints 1.
- [ ] `make check test` exits 0.

## Phase 3: web-researcher tools and source rule

**Depends on**: none

### Context

- Ids: S-C15, S-C3 (only on P1 failure), S-C8.
- Gated by probe P1 (allocation step 0), not by an owner fork.
- Precondition: read the P1 result with `git log --format=%B <base> | grep -m1 '^Probe P1: '`. Stop when it is absent.
- `plugin/agents/web-researcher.md` — `tools:` line; "Confirm anything consequential (a stack, a headcount, a contact) in two independent sources."

### What to build

- S-C15: `Edit` joins the tools, right after `Write`.
- S-C3, P1 failure: the line becomes `tools: WebSearch, WebFetch, Read, Write, Edit`.
- P1 success: the nine browser tools stay after `Edit`.
- S-C8: the two-source sentence becomes "Confirm anything consequential about a company, person or market (a stack, a headcount, a contact) in two independent sources. For tool behaviour, the versioned official docs or source suffice."

### Acceptance criteria

- [ ] `grep -c '^tools: WebSearch, WebFetch, Read, Write, Edit' plugin/agents/web-researcher.md` prints 1.
- [ ] `grep -c 'mcp__plugin_playwright' plugin/agents/web-researcher.md` prints 0 after P1 failure, 1 after P1 success.
- [ ] `grep -c 'the versioned official docs or source suffice' plugin/agents/web-researcher.md` prints 1.
- [ ] `make check test` exits 0.

## Phase 4: distill protects instruction files and drops unused modes

**Depends on**: none

### Context

- Ids: S-C5, S-C13, RG-C16 distill half, RG-C23 distill half.
- `plugin/skills/distill/SKILL.md` — `argument-hint`; "Agent instruction surfaces (…) restate the obvious by design."; step 2 "read-only `opus` reviewers"; step 5 `plan-only`; step 7 "Commit `docs: distill <scope>`…"; step 8; Verify intro; Verify step 2 "settle each on `opus`".

### What to build

- S-C5: the "Agent instruction surfaces" bullet becomes "Files the harness loads as instructions restate the obvious by design. They are `CLAUDE.md` and its imports, `AGENTS.md`, rules, skills with their reference files and agent definitions. Cut from them only what is false or duplicated."
- S-C13:
  - `argument-hint` becomes `"[verify] [path ...] [since <ref>]"`.
  - Delete step 5 (`plan-only`); renumber the Distill steps.
  - Verify intro: "`since <ref>` narrows it; `report-only` edits and commits nothing." becomes "`since <ref>` narrows it."
  - The "Name `/nico:distill verify`…" step appends "Asked for both in one prompt, run verify in a fresh-context subagent and commit it separately."
  - Verify step 1 stays.
- RG-C16: "read-only `opus` reviewers" becomes "read-only reviewers"; "settle each on `opus`" becomes "settle each".
- RG-C23: the "Commit `docs: distill <scope>`" step appends "The commit removes the distill plan, if one exists."

### Acceptance criteria

- [ ] `grep -n 'plan-only\|report-only' plugin/skills/distill/SKILL.md` prints nothing.
- [ ] `grep -c 'opus\|sonnet' plugin/skills/distill/SKILL.md` prints 0.
- [ ] `grep -c 'Files the harness loads as instructions restate the obvious by design.' plugin/skills/distill/SKILL.md` prints 1.
- [ ] `grep -c 'run verify in a fresh-context subagent and commit it separately' plugin/skills/distill/SKILL.md` prints 1.
- [ ] `grep -c 'The commit removes the distill plan, if one exists.' plugin/skills/distill/SKILL.md` prints 1.
- [ ] `make check test` exits 0.

## Phase 5: md-to-epub.sh is strict-only and needs meta.yml

**Depends on**: none

### Context

- Ids: S-C21, S-C23.
- `plugin/skills/audiobook/md-to-epub.sh` — header, `STRICT`, the `--strict` parse, `OUT_FILE` default, both warn-and-continue branches, the meta.yml comment and else branch.
- `plugin/skills/audiobook/SKILL.md` — step 8 "Render with `${CLAUDE_SKILL_DIR}/md-to-epub.sh --strict …`".
- Comments: "The fix belongs in the chapter; the filter strips them anyway." (step 1); "Step 1 already reported the findings; quiet the filter's repeat of them." (render).

### What to build

- S-C21:
  - Delete `--strict`, `STRICT`, both warn-and-continue branches and the `book.epub` default.
  - Usage is `md-to-epub.sh <chapter-dir> <output.epub>`; a missing argument dies with that usage.
  - Always run the filter scan and `check-prose.sh` and report both. Exit 1 before rendering if either found anything.
  - `check-prose.sh` exit above 1 still dies as "could not run".
  - Header: drop the `STRICT=1` example and the `--strict` paragraph; "What it does" lists scan, prose check, fail on any finding, render.
  - Step-1 comment's second sentence becomes "Any finding stops the run before rendering."
  - Delete the render comment and `STRIP_VISUALS_QUIET=1`: render runs only at zero findings, and links report nothing.
- S-C23: pre-flight `[[ -f "$SRC_DIR/meta.yml" ]] || die "no $SRC_DIR/meta.yml"`. Always pass `--metadata-file`. Delete the 4-line UNTITLED comment and the else branch.
- SKILL.md step 8 becomes "Render with `${CLAUDE_SKILL_DIR}/md-to-epub.sh <dir> <dir>/book.epub`; it runs the filter scan and `check-prose.sh` first and fails on any finding. A finding is a chapter bug: fix the chapter, re-render."

### Acceptance criteria

- [ ] `grep -n 'STRICT\|--strict\|UNTITLED' plugin/skills/audiobook/md-to-epub.sh plugin/skills/audiobook/SKILL.md` prints nothing.
- [ ] Scratch dir with `meta.yml` and one chapter holding a table and "Zusammenfassend": `md-to-epub.sh <dir> <dir>/book.epub` exits 1, prints "table dropped" and a `closer` hit, and writes no EPUB.
- [ ] The same dir without `meta.yml` exits 1 with "no <dir>/meta.yml".
- [ ] A clean scratch chapter within budget renders `<dir>/book.epub` and exits 0.
- [ ] `make check test` exits 0.

## Phase 6: Inline code is a finding

**Depends on**: 5

### Context

- Id: S-C20.
- `plugin/skills/audiobook/strip-visuals.lua` — `Code()` and the "Code" section comment ("Inline code is spoken, so separators become spaces…").
- `plugin/skills/audiobook/SKILL.md` — Hard rule "The Lua filter only deletes what slipped through; it does not translate."

### What to build

- `Code()` calls `report("inline code dropped - say it in words")` and returns `{}`, like `CodeBlock()`. The `gsub` lines go.
- The section comment becomes "Code blocks and inline code are dropped whole; the prose says them in words."
- Delete the SKILL.md Hard rule "The Lua filter only deletes…". "Speak identifiers" and the English-terms line stay.
- md-to-epub.sh header step 1 already counts every stripped element but a link URL as a finding; it stays.

### Acceptance criteria

- [ ] A scratch chapter containing `` `src/main.py` `` makes `md-to-epub.sh <dir> <dir>/book.epub` exit 1 with "inline code".
- [ ] `grep -n 'gsub' plugin/skills/audiobook/strip-visuals.lua` prints nothing.
- [ ] `grep -n 'only deletes what slipped through' plugin/skills/audiobook/SKILL.md` prints nothing.
- [ ] `make check test` exits 0.

## Phase 7: Budget, term and pattern gates match the rules

**Depends on**: none

### Context

- Ids: S-C22, S-C19, S-C25, S-C26.
- `plugin/skills/audiobook/check-prose.sh` — `TOLERANCE="${TOLERANCE:-10}"`; the pattern loop's `grep -inoP` per line.
- `plugin/skills/audiobook/check-terms.sh` — `grep -qiP -- "\b\Q${term}\E\b"`, `warn()`, `WARNINGS`, the "never used in any chapter" branch, header lines "Matching is whole-word…", summary lines.
- `plugin/skills/audiobook/slop-de.txt` — header "matched case-insensitively per line of Markdown"; tts section.
- `scripts/test-check-prose.sh` — `book`, `expect`; extended in place. README row for it.
- Lands after rules' G-C26 and RG-C19 edits to the test file.

### What to build

- S-C22: `TOLERANCE="${TOLERANCE:-0}"`; the env override stays; header line on TOLERANCE stays accurate.
- S-C19 in check-terms.sh:
  - Boundary becomes `(?<!\w)\Q${term}\E(?!\w)`.
  - A never-matched term fails with "$term: never used in any chapter" and exits 1; `warn()` and `WARNINGS` go.
  - Matching stays exact-form. Success line: "$CHECKED term(s) checked, no exact term form used before it is explained".
  - Header: matching is exact-form, case-insensitive, bounded by non-word characters; add "Fails when a term appears in no chapter."
  - No `terms.yml` line parser: a quoted or commented key never matches, so it fails already.
- S-C25: add `tts	[^\W_]_[^\W_]` to the tts section. No file-extension pattern.
- S-C26: join each paragraph into one line before matching (a `perl -00` pass). Report the physical line where the match starts. Keep case-insensitive PCRE matching, UTF-8 umlauts and the invalid-pattern exit 2. Header says "per paragraph of Markdown".
- Test, extended in place: `expect` takes the script path as its second argument; existing calls pass `check-prose.sh`.
- A `terms <dir> <line>...` helper writes `terms.yml` into a `book` dir, one `term: chapter-file.md` per line. Cases:
  - `clean terms` → exit 0, "no exact term form used before it is explained".
  - `C++ used before its chapter` → exit 1, "used in 01-test.md but explained in 02-test.md".
  - `.NET used before its chapter` → exit 1, "used in 01-test.md but explained in 02-test.md".
  - `unused term` (a `terms.yml` entry in no chapter) → exit 1, "never used in any chapter".
  - `misordered term` → exit 1, "used in 01-test.md but explained in 02-test.md".
  - `wrapped frame` (hard-wrapped "nicht nur …" / "sondern auch") → exit 1, "frame".
- Test description line names `check-prose.sh` and `check-terms.sh`. README row text becomes "Fixture test for the audiobook skill's `check-prose.sh` and `check-terms.sh`".

### Acceptance criteria

- [ ] `grep -c 'TOLERANCE="${TOLERANCE:-0}"' plugin/skills/audiobook/check-prose.sh` prints 1.
- [ ] `grep -n 'warn\|WARNINGS' plugin/skills/audiobook/check-terms.sh` prints nothing.
- [ ] `bash scripts/test-check-prose.sh` passes and prints the six new case names; `01-test.md:2: tts: 200 ms` still holds.
- [ ] A scratch chapter with bare `user_id` makes `check-prose.sh <dir>` exit 1 with a `tts` hit.
- [ ] `grep -c 'check-prose.sh. and .check-terms.sh' README.md` prints 1.
- [ ] `make check test` exits 0.

## Phase 8: Audiobook steps commit round B and stop early without pandoc

**Depends on**: 6

### Context

- Ids: S-C27, S-C24, S-C29.
- `plugin/skills/audiobook/SKILL.md` — step 1, step 7 round B ("B, structure and terms, once over the book…").
- `plugin/skills/audiobook/strip-visuals.lua` — "-- Optional: keep tables in the EPUB anyway…" and the line after it.

### What to build

- S-C27: round B appends "A moved chapter is renumbered in terms.yml and PLAN.md too; then re-run. Commit the chapters." One commit, not one per round. Round C's "revert breaks to the B wording" stays; it now diffs against that commit.
- S-C24: step 1 appends "Stop when `pandoc` is missing." No version: `PANDOC_MIN` in md-to-epub.sh stays the only version gate.
- S-C29: delete the two "Optional: keep tables" comment lines and the blank line after them.

### Acceptance criteria

- [ ] `grep -c 'A moved chapter is renumbered in terms.yml and PLAN.md too; then re-run. Commit the chapters.' plugin/skills/audiobook/SKILL.md` prints 1.
- [ ] ``grep -c 'Stop when `pandoc` is missing.' plugin/skills/audiobook/SKILL.md`` prints 1.
- [ ] `grep -n 'Optional' plugin/skills/audiobook/strip-visuals.lua` prints nothing.
- [ ] `make check test` exits 0.
