# Print edition

Open this file when the book is rendered for paper, the default. It replaces `audio.md`.

## Rules

- The budget is `pages` in `meta.yml`, 60 by default: A4 portrait, body text 10 pt. A writer's size target is its pages times 3500 characters.
- The page is black on white: borders, never a filled ground. Headings share one dark colour, warnings a second. No meaning rests on colour alone.
- A table, a code block or a box stands where it carries more than a sentence would. A table rates groups; rows per single item stay in the repo.
- No list of code references closes a section. A name the reader needs stands in its sentence.
- A figure is the exception. It stands only where a sentence, a list or a table cannot show the thing. In doubt it goes.
- The first choice for a figure is an ASCII block, fenced as `ascii`. It is at most 78 characters wide and 14 lines high.
  A lead-in sentence says what it shows. A photo, a scan or a drawing stands only where its shape is the content.
- A drawn figure is an upright SVG as wide as the text, 160 mm, in thin lines without fills. No frame surrounds it.
  Draw it in a viewBox 605 units wide, so 12 units of text print as 9 pt, its smallest size. A landscape drawing scaled down is a defect.
- A figure stands alone in its paragraph as `![caption](NN-name.svg)`; the alt text prints as the caption under it.
  The caption says what to see. Its place words (oben, links, darunter) match what the figure draws.
- `PLAN.md` fixes one figure language for the book. Every input-step-output flow takes the same shapes and direction.
  Labels follow one rule.
- A formula is TeX math between dollar signs, `$\lVert x \rVert_2$`; it prints as typeset math.
- A page breaks after the title page and the contents and nowhere else by rule. A chapter runs on below the previous one.
  The book has no empty page.
- Render with `${CLAUDE_SKILL_DIR}/md-to-pdf.sh <dir> <dir>/book.pdf`; it runs `check-prose.sh` first and fails on any finding. Gitignore `book.pdf`.
- File mode renders one Markdown file: its `#` heading is the title page, its `##` headings the chapters.
  It skips `check-prose.sh` and `meta.yml`. `PAGES=` sets the budget, `CSS_EXTRA=` a stylesheet, `FILTER=` a Lua filter.
- The layout is dense and justified: one column, 10 pt on 1.35 leading, narrow top and bottom margins, tight spacing.
  Body text hyphenates by the book's `lang`. Headings, captions, table cells, code, title page and contents stay ragged.
- A `CSS_EXTRA` sheet overrides the layout on `:root`. `--book-align: start` sets ragged right, `--book-hyphens: manual` stops hyphenation.
  `--book-chapter-break: page` opens each chapter on a new page. `--book-columns: 2` sets two columns; headings, figures, tables, code and boxes span both.
- A warning names a page that ends over a third empty because what opens the next page did not fit.
  Shorten that figure or block, or move the text after it ahead of it, until the warning goes.
- Judge the print from the PDF, never from the browser's layout. Look at an image of every page (`pdftoppm -r 80 -png`).
  Reader agents take about 20 pages each; a sample misses defects. A second agent confirms each finding on the page before the fix.
  Look for cut edges, stranded headings, tiny text, a word broken inside and a missing glyph.
  A code block split after two lines is a defect too.

## Devices

- `> [!NOTE]` is a side note; an analogy opens on `_Ein Bild:_`.
- `> [!IMPORTANT]` is the one thing to keep from a section.
- `> [!WARNING]` is a common misreading or a defect of the system.
- A dropped technique opens on `_Probiert und verworfen:_`: what it is, what was measured against what, what runs instead.
- A chapter closes on `## Kurz gesagt`, three to five lines, then `## Quiz`, three to five questions.
- The last chapter is the appendix. It holds a glossary of every `terms.yml` term with its chapter. It also holds a table of the techniques and the answers to every quiz.

## Writing for paper

The reader reads alone with a pen, can turn back, and has no screen beside the book.

- Prose is German. Technical terms, identifiers and product names stay English, unchanged; the reader searches for them later.
- A term is explained once, in its `terms.yml` chapter. On first use in a later chapter, recall it in one German clause or point to its chapter.
- Established loanwords (Server, Code, Commit) need no gloss. Spell out acronyms on first use.
- The narrator is a colleague who knows the system and holds opinions. They call an odd design odd, weigh alternatives and admit what nobody knows. Address the reader as du.
- Open each chapter on what the reader already knows, then raise its question. One concept per section.
- Carry one concrete case through the book and show its real records; an invented example says that it is one.
- Say what you mean: a literal statement beats a metaphor, a reason beats an evaluative adjective.
- One thought per sentence, the actor named. Verbs beat noun chains.
- A formula gets one worked toy example with small numbers.
