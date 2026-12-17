---
name: book
description: Researches, structures, writes and reviews an explanatory book about a codebase or topic, then renders a print PDF, or with "audio" an ElevenReader EPUB. One checkpoint, then it runs to completion. Use to understand a system by reading.
argument-hint: "[audio] <subject or project area> [→ output dir, default book/]"
disable-model-invocation: true
---

# Book

Subject: **$ARGUMENTS**. All files live in the output dir, default `book/`.

The edition is print unless the arguments open on `audio`. Read [print.md](print.md) or [audio.md](audio.md) before the checkpoint: it holds the edition's writing rules, budget and render step.

## Hard rules

- The book is the gap: what the docs assume but never explain. Rewrite from the concept; never restate a doc or tour the repo.
- The book stands alone, offline. Every term and technique is explained where it first stands; the reader needs no repo, link or search.
- Length is a budget, `pages` or `minutes` in `meta.yml`. Over budget, cut content; the budget stays. A review round that grows the book is a defect.
- Every theory claim traces to `sources.md` with URL and date; nothing from memory.
  A provider's product is read from its own docs, the project's past from `git log`. A search of the tree misses what was deleted.
- A technique carries the name a reader finds when looking it up. Where the system runs a variant, the name says so.
- A number stands with its arm, base, metric and set, read at its source. A provider's claim is told as the provider's claim.
- The checkpoint is the only interaction. Afterwards decide, record it under "Assumptions" in `PLAN.md`, and keep going.
- `slop-de.txt` never enters a writer brief: naming a phrase primes the model to write it. Reviewers work from the hits.
- Gitignore the rendered book; the chapter Markdown is the source. Upload nothing.

## Steps

1. Scope from the argument and the repo. A whole-repo subject narrows to the subsystem carrying the most concepts. Stop when `pandoc` is missing.
2. Inventory the code and docs on the subject. Name the gaps: missing theory, silent decisions, open questions.
   List what the system tried and dropped. Search the history for removed code and for reads that decided against a technique.
3. Checkpoint before research, the first expensive step. Propose defaults for scope (in and out), guiding questions, prior knowledge and the budget. The questions fit that budget.
   A bare "ja" starts the run. Write the answers to `BRIEF.md`. Chapters, order, depth and terms are derived, never asked.
4. Research each open question through the `nico:web-researcher` agent. Theory reaches back only as far as a chapter's question needs.
5. Write `PLAN.md`: chapters in concept-dependency order, never repo layout, each with its question, prerequisites, share of the budget and surprise.
   The surprise is what the reader would not guess. A chapter without one merges into another or goes.
   Rank concepts by what the guiding questions need; what misses the budget goes under "Out of scope" in `PLAN.md`.
   Every guiding question is covered within the budget; one that does not fit goes there too and into the report.
   Write `terms.yml` (`term: NN-slug.md`, the chapter that explains it) and `meta.yml` (`title`, `creator`, `lang`, and `pages` or `minutes`).
6. Write the chapters as `NN-slug.md` with one H1 each. Anchor every concept in a named file or decision, carried through one concrete case.
   Describe the system as its main branch has it. A dropped technique is told where it would stand, with what was measured against what.
   Brief each writer in German prose, not bullets, with the reason. Pass it `BRIEF.md`, its `PLAN.md` line and its `sources.md` entries.
   Add the edition's writing rules, the terms explained so far and the previous chapter's last paragraph.
   Then run `${CLAUDE_SKILL_DIR}/check-prose.sh <dir>`. Over budget, drop the lowest-ranked concepts to "Out of scope" before round A.
7. Review in three rounds, one dimension each. An edit outside its dimension is a defect.
   - A, correctness, per chapter: check against the code and `sources.md`. An unsourced claim gets a source or goes.
     A checker other than the writer reads every number, name and comparison at its source.
   - B, structure and terms, once over the book: fix every `${CLAUDE_SKILL_DIR}/check-terms.sh <dir>` hit by moving the explanation or the chapter.
     A moved chapter is renumbered in terms.yml and PLAN.md too; then re-run. Commit the chapters.
   - C, cut and language, per chapter, from the hits of `${CLAUDE_SKILL_DIR}/check-prose.sh <dir>` and of the `deutsch` skill's `check-deutsch.sh <dir>`.
     The reviewer returns spans, each with a deletion or a plainer phrase.
     Every hit goes, and the chapter loses at least a tenth: redundancy, filler, recaps. Recall clauses and named actors stay; no claim, term or order changes.
     Re-check its changed claims against `sources.md`; revert breaks to the B wording.
8. Render as the edition's file says. A finding or warning is a chapter bug: fix the chapter, re-render.
9. Fresh reader, once: agents without the repo read the rendered text and list every term they meet unexplained.
   A checker confirms each at the chapter. A confirmed term gets a half-sentence or a true pointer to a later chapter. Render again.
10. Print only: review the pages of this final render as `print.md` says. Re-render after the fixes and review the pages they moved.
11. Report the assumptions, every unverified claim and every drift from `BRIEF.md` with its reason. Give the size after writing and after each round.
