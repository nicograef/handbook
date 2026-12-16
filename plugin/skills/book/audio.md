# Audio edition

Open this file when the book is rendered for listening. It replaces `print.md`.

## Rules

- ElevenReader narrates everything in the EPUB. Chapters hold no code block, table, diagram, URL or footnote; resolve them into prose.
- The budget is `minutes` in `meta.yml`, 90 by default, a chapter at most 15. A writer's size target is its minutes times 1000 characters.
- The checkpoint also fixes du or Sie.
- Collect three to five passages of human spoken German explanation into `voice.md`, with sources. Take them from before 2023, such as radio transcripts.
  Pass them to each writer in `<example>` tags, marked as tone only. Gitignore `voice.md` (third-party excerpts).
- Round C leaves the deutsch skill's `terms-de.txt` out, since a voice mangles loan verbs.
- Render with `${CLAUDE_SKILL_DIR}/md-to-epub.sh <dir> <dir>/book.epub`; it runs the filter scan and `check-prose.sh` first and fails on any finding.
- The report advises a multilingual ElevenReader voice; a German-only one mangles English terms. Name the terms worth an entry in its Pronunciations list.

## Writing for the ear

The listener hears each sentence once, in order, and cannot scroll back.

- Narration is German. Technical terms, identifiers and product names stay English, unchanged; the listener searches for them later.
- A term is explained once, in its `terms.yml` chapter. On first use in a later chapter, recall it in one German clause.
- Established loanwords (Server, Code, Commit) need no gloss. Spell out acronyms on first use.
- Speak identifiers (`user_id` is "user id"). Say paths, flags, symbols, versions, units, times and abbreviations in words, or leave them out. No parentheses or slashes.
- The narrator is a colleague who knows the system and holds opinions. They call an odd design odd, weigh alternatives and admit what nobody knows. `BRIEF.md` fixes du or Sie.
- Open each chapter on what the listener already knows, then raise its question. End once, on what the listener can now decide or do; no recap. One concept per chapter.
- Signpost a turn by its content, never by the text's structure. Name a thing before using it, then repeat the name instead of a synonym.
- Say what you mean: a literal statement beats a metaphor, a reason beats an evaluative adjective.
- One thought per sentence, at most one subordinate clause, the actor named. Vary the length; use a fragment where speech would.
  Keep the German verb close to its subject; verbs beat noun chains. Round figures and relate them.
- A paragraph is one spoken unit of several sentences; ElevenReader narrates per paragraph.
