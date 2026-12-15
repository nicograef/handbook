---
name: deutsch
description: Writes or copyedits German technical prose so it reads native, not translated: native drafting, loan-word list, calque lint, separate edit pass, fact guard. Use for German docs, books, pages or a text that sounds like translated English.
argument-hint: "<file or directory of German Markdown, or a writing task>"
---

# Deutsch

Target: **$ARGUMENTS**. LLM German carries English sentence shapes, in translations and in text written directly in German.
Telling a writer to "write naturally" does not fix it. A separate edit pass with concrete hits does.

## Hard rules

- Never translate sentence by sentence. Where an English text is the source, extract its facts into a list and write from the list.
- The edit is its own pass, framed as polishing German. It never runs inside the writing prompt and never as "translate better".
- An edit changes wording only. Facts, numbers, conditions, actors, identifiers and code stay; a fact guard checks it.
- `calques-de.txt` never enters a writer brief: naming a phrase primes the model to write it. Editors work from the hits.
- Identifiers, glossary terms and product names stay English, unchanged, with one spelling and one gender through the text.

## The voice

The text sounds like a German senior engineer explaining a system to a colleague, in writing.

- English tech verbs and nouns are welcome, inflected the German way: `${CLAUDE_SKILL_DIR}/terms-de.txt` lists them. A project adds its own terms beside its text.
- Everyday words stay German. Loan words season tech actions and tech nouns, nothing else.
- Verbs beat noun chains. The actor is named and the verb stands close to it. One thought per sentence.
- Particles belong: the small words German speech uses to connect and weigh. English-shaped German lacks them.
- A project's instruction file fixes du or Sie, and any rule this skill leaves open.

## Steps

1. Read the project's instruction file for its language rules, its glossary and its term list. Collect the facts the text must hold.
2. Voice: collect three to five passages of human German in the target register into `voice.md`, with sources, dated before 2023.
   Ask the user for texts they like first. Gitignore `voice.md`: it holds third-party excerpts.
3. Write, where the text does not exist yet. Brief each writer in German prose with the facts and the terms file. Add the `voice.md` passages in `<example>` tags, marked as tone only.
4. Lint: run `${CLAUDE_SKILL_DIR}/check-deutsch.sh <files>`. `PATTERNS` takes the skill's list and the project's own, space-separated.
5. Edit, one fresh agent per text and in parallel across texts. Brief it in German: polish this German text until a native engineer would have written it.
   Hand it the lint's hits for its file, the terms file and the `voice.md` passages. It reads every sentence, not only the hits, and returns its recurring replacements as "old -> new".
6. Fact guard, a second fresh agent per text: compare the edit with the text before it. Restore any changed meaning in the new voice.
   It also pulls back loan words that overshoot into everyday language.
7. Run the lint again until it is clean, then the project's own checks.
8. Learn: a replacement two editors returned becomes a line in the project's pattern file. One that holds for any German text goes into `calques-de.txt`.
9. Report what changed in kind and the open wording choices, such as a loan noun's gender. Name every sentence whose meaning stayed unclear.

## Evidence

- A polish pass cut translationese in GPT-4 translations from 43 % to 25 %. Naturalness instructions in the writing prompt did not (Li et al., ACL 2025, arXiv 2503.04369).
- Rewrites came closer to native German when the prompt named concrete deviations (Kunilovskaya et al., EAMT 2024).
- A classifier labels 38 to 60 % of German an LLM wrote directly as translated (Valentini et al., arXiv 2608.17399).
- Loan verbs conjugate weak, as in "debuggen, sie debuggt" (Microsoft German Localization Style Guide § 5.4).
