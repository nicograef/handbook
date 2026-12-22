---
name: plan
description: Writes a phased implementation plan (docs/plans/plan-<slug>.md) from a task or PRD, or a PRD (docs/prds/prd-<name>.md) from a problem description. Use to plan a feature, break down a PRD, write a PRD, or when the user mentions tracer bullets.
argument-hint: "[prd] <task, PRD path, or problem description>"
---

# Plan

Arguments: `$ARGUMENTS`. The output is a file, never code. `/nico:plan <task or PRD path>` writes `docs/plans/plan-<slug>.md`; `/nico:plan prd <problem>` writes `docs/prds/prd-<name>.md`.

## What implement-plan relies on

- The plan keeps the [skeleton](#plan-skeleton). implement-plan parses `## Phase`, `**Depends on**`, `**Files**` and `- [ ]` lines; `check-plan.sh` holds the first three and the `### Acceptance criteria` heading.
- Every path a phase touches goes in its `**Files**` line. The concurrency test compares those lines pairwise.
- Phases meant to run in parallel touch disjoint files. Choke files stay in one phase; implement-plan's [concurrency test](../implement-plan/SKILL.md#concurrency-test) lists them.
- A refactor that fans across the tree runs expand, migrate, contract. Expand adds the new form beside the old.
  Migrate phases are batched per package, parallel on disjoint files. Contract removes the old form and depends on every migrate phase.
- Each criterion is verified by one targeted command. An existing gate, test or command output comes first.
- A criterion or `**Depends on**` line names the code, data or check the work needs, or the owner's go on irreversible work. It names no person, date or release the work can proceed without.
- Reference code as `path — symbol()`, not line numbers; lines drift while phases land.

## Plan mode

1. Read the input in full: the PRD, or the task and the code it touches.
2. Ask only what code, PRD and conventions leave open, in at most three rounds. Zero questions is normal.
3. Fix the durable decisions in the header: routes, schema, models, auth, third-party boundaries.
4. Slice into tracer-bullet phases, each a thin path through every layer and demoable alone. Pick the granularity yourself.
5. Run [check-plan.sh](../../scripts/check-plan.sh) on the plan. Self-review: fix placeholders such as TBD or "similar to phase N". Flag names used in one phase only. Propose KISS and YAGNI cuts.
6. Spawn one fresh-context plan critic on the file, one agent and no workflow. Brief it as a builder who cannot ask the author. It ranks only the gaps where a wrong guess changes the build. Apply its findings and your cuts; route only forks with no clear winner through the decide skill.

## PRD mode

1. Split a request bundling independently shippable features into separate PRDs.
2. Check the user's assertions against the code, then clarify in at most three rounds.
3. Weigh two or three approaches by effort, risk and reversibility. Record the pick and why.
4. Write the sections of the [PRD skeleton](#prd-skeleton) in one pass.
5. New domain terms go into the repo's glossary, else `docs/UBIQUITOUS_LANGUAGE.md`: term, one-sentence definition, aliases to avoid.
6. Self-review and critic as in plan mode.

## Plan skeleton

```markdown
# Plan: <Title>

> Source PRD: <path, or "n/a">

## Goal
## Architectural decisions
## Inventory                 (`path — symbol()` — why relevant)
## Open questions / Risks

## Phase 1: <Title>

**Depends on**: <phase numbers, or "none">

**Files**: <every path the phase touches, or "none">

### What to build            (end-to-end behaviour of the slice)
### Acceptance criteria
- [ ] …
```

## PRD skeleton

```markdown
# PRD: <Feature>

## Problem Statement         (prose, user's perspective)
## Solution                  (prose, user's perspective)
## User Stories              (As an <actor>, I want <feature>, so that <benefit>)
## Implementation Decisions  (modules, interfaces, schema, contracts; no paths or code)
## Testing Decisions         (external behaviour only; prior art in the repo; "none, covered by X" is a valid answer)
## Out of Scope
## Further Notes
```
