# Plan: Prompt-audit fixes

> Source PRD: n/a

## Goal

The seven findings of the 2026-12-11 prompt audit are closed. Each instruction file states one rule per point, and each stated fact matches the code.

## Architectural decisions

The owner ruled on the four forks on 2026-12-11. Each ruling's record is the edited line itself.

- **Foreign push.** A repository of an organisation the owner belongs to counts as the owner's. The outbound exemption covers every repository the owner can push to.
- **Sentence cap.** Files keep the enforced caps. Chat loses "one claim each".
- **Overwrite gate.** The word "overwrite" leaves the irreversible-work list. The git guard and the deny rules hold force-push and `reset --hard`.
- **Audit sentence.** AGENTS.md drops "against both files".
- `check-docs.sh`, its caps and its fixture test stay untouched.
- `~/.claude/rules/machine.md` is machine-local and outside git. Its edit lands in no commit.

## Inventory

- `claude/global.md` — § Repo conventions, § Communication, § Working rules, § Models and subagents — three rulings land here; `~/.claude/CLAUDE.md` links to it.
- `AGENTS.md` — last bullet — the audit sentence.
- `plugin/skills/plan/SKILL.md` — § What implement-plan relies on — the `check-plan.sh` claim.
- `plugin/scripts/check-plan.sh` — the awk program — what the claim must match.
- `plugin/skills/architecture/SKILL.md` — the lens list — three generic lenses.
- `scripts/check-repo.sh` — `check_prose()`, `check_skills()` — the gate for every edit.

## Open questions / Risks

- `claude/` and `plugin/` are live: a broken edit breaks every session on this machine. `make check` runs before the commit.
- A running session keeps the skill text it loaded at start. The new text applies from the next session.

## Phase 1: The global file states the three rulings

**Depends on**: none

**Files**: `claude/global.md`, `claude/settings.json`

### What to build

Four sentences change in the global file; nothing else in it moves. One clause changes in the settings file.

- § Repo conventions, the commit bullet: its last sentence splits in two, because the prose check does not split at semicolons. It becomes "In my repositories, and those of an organisation I belong to, that includes `main`. Elsewhere land work as the repository's history and instructions show."
- § Working rules, the outbound bullet: its last sentence becomes "Commits, pushes and PR work in any repository I can push to, and peer messages, are exempt."
- § Communication, the lead paragraph: "Short sentences, one claim each, and short paragraphs; files keep sentences ≤ 20 words" becomes "Plain sentences and short paragraphs. Files keep sentences ≤ 20 words". The rest of that sentence stays.
- § Models and subagents, the irreversible-work bullet: the list becomes "(spend, publish, production migration)".
- `claude/settings.json`, the `autoMode.environment` text: "In Nico's own repositories (github.com/nicograef)" becomes "In Nico's repositories (github.com/nicograef and the GYVA-AI organisation)". The owner ruled this on 2026-12-11.

### Acceptance criteria

- [ ] `grep -c 'organisation I belong to' claude/global.md` prints 1 and `grep -c 'any repository I can push to' claude/global.md` prints 1.
- [ ] `grep -c 'one claim each' claude/global.md` prints 0 and `grep -c '≤ 20 words and paragraphs ≤ 3 lines' claude/global.md` prints 1.
- [ ] `grep -c 'overwrite' claude/global.md` prints 0.
- [ ] `grep -c 'github.com/nicograef and the GYVA-AI organisation' claude/settings.json` prints 1.
- [ ] `git diff -U0 -- claude/global.md | grep -c '^-[^-]'` prints 4.
- [ ] `make check-repo` exits 0.

## Phase 2: Two skills state only what holds

**Depends on**: none

**Files**: `plugin/skills/plan/SKILL.md`, `plugin/skills/architecture/SKILL.md`

### What to build

- `plan/SKILL.md`, first bullet of § What implement-plan relies on: "`check-plan.sh` holds them" becomes "`check-plan.sh` holds the first three and the `### Acceptance criteria` heading".
- `architecture/SKILL.md`: the lens lines "Clean Code", "Readability and Understandability" and "SOLID Principles" go. Every other lens stays, in order.
- `architecture/SKILL.md`, the line above the lenses: "on code architecture considering clean code, modularity, readability" becomes "on code architecture through these lenses".

### Acceptance criteria

- [ ] `grep -c 'holds the first three and the' plugin/skills/plan/SKILL.md` prints 1.
- [ ] `grep -cE '^  - (Clean Code|Readability and Understandability|SOLID Principles)$' plugin/skills/architecture/SKILL.md` prints 0.
- [ ] `grep -c 'considering clean code' plugin/skills/architecture/SKILL.md` prints 0 and `git diff -U0 -- plugin/skills/architecture/SKILL.md | grep -c '^-[^-]'` prints 4.
- [ ] `make check-repo` exits 0.

## Phase 3: The audit sentence and the machine placeholder

**Depends on**: none

**Files**: `AGENTS.md`, `~/.claude/rules/machine.md`

### What to build

- `AGENTS.md`, last bullet: "Verify each finding against both files; the default fix is a deletion." becomes "Verify each finding; the default fix is a deletion."
- `~/.claude/rules/machine.md`, § User: the sentence "Team and project details: not yet provided." goes. The rest of its bullet stays. No commit carries this edit.

### Acceptance criteria

- [ ] `grep -c 'against both files' AGENTS.md` prints 0.
- [ ] `grep -c 'not yet provided' ~/.claude/rules/machine.md` prints 0.
- [ ] `make check` exits 0 on the tree holding all three phases.
