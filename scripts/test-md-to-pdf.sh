#!/usr/bin/env bash
# test-md-to-pdf.sh – fixture test for the book skill's md-to-pdf.sh and toc-pages.py; needs pandoc, Chromium and poppler-utils

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

SKILL="$REPO_ROOT/plugin/skills/book"

# A snap-confined Chromium reads no /tmp, so the book stands in a non-hidden directory of $HOME.
BOOK="$(mktemp -d "$HOME/test-md-to-pdf.XXXXXX")"
cleanup() { rm -rf "$BOOK"; }

printf 'title: Testbuch\nlang: de\npages: 4\n' >"$BOOK/meta.yml"
# Chapter 1 quotes chapter 2's section title as a paragraph of its own, a page before that heading.
{
  printf '# Kapitel Eins\n\nIm zweiten Kapitel folgt ein Abschnitt.\n\nDer Weg der Anfrage\n\n## Erster Teil\n\n'
  for _ in {1..100}; do printf 'Der Dienst liest eine Zeile und schreibt sie in die Tabelle. '; done
  printf '\n'
} >"$BOOK/01-eins.md"
# Its last heading wraps, and Chromium's outline joins the two lines without a space.
printf '# Kapitel Zwei\n\nText.\n\n## Der Weg der Anfrage\n\nText.\n\n## %s\n\nText.\n' \
  'Ein Abschnitt, dessen Überschrift so lang ist, dass sie im Satzspiegel auf eine zweite Zeile umbricht' >"$BOOK/02-zwei.md"

code=0
out="$(bash "$SKILL/md-to-pdf.sh" "$BOOK" "$BOOK/book.pdf" 2>&1)" || code=$?
if [[ "$code" -ne 0 ]]; then
  fail "fixture book: expected exit 0, got $code ($out)"
  exit 1
fi
log "fixture book -> exit 0"

# Page 1 is the title, 2 the contents; chapter one runs from 3 onto 4, where chapter two follows it.
contents="$(pdftotext -f 2 -l 2 -layout "$BOOK/book.pdf" - | tr -s ' .' ' ')"
for line in "Kapitel Eins 3" "Erster Teil 3" "Kapitel Zwei 4" "Der Weg der Anfrage 4"; do
  if [[ "$contents" == *"$line"* ]]; then log "contents: $line"; else fail "contents lacks '$line': $contents"; fi
done

# A second book: a figure that no longer fits its page, one taller than a page, a glyph no font has.
RED="$BOOK/red"
mkdir "$RED"
printf 'title: Testbuch\nlang: de\npages: 9\n' >"$RED/meta.yml"
svg() { printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 605 %s"><rect width="605" height="%s" fill="#ccc"/></svg>\n' "$2" "$2" >"$RED/$1"; }
svg fits.svg 500
svg tall.svg 1100
{
  printf '# Kapitel Eins\n\n'
  for _ in {1..50}; do printf 'Der Dienst liest eine Zeile und schreibt sie in die Tabelle. '; done
  printf '\n\n![Die Abbildung passt erst auf die nächste Seite.](fits.svg)\n\nText.\n'
} >"$RED/01-eins.md"
printf '# Kapitel Zwei\n\n![Die Abbildung ist höher als eine Seite.](tall.svg)\n\nDas Zeichen \xee\x80\x80 hat keine Schrift.\n' \
  >"$RED/02-zwei.md"

code=0
out="$(bash "$SKILL/md-to-pdf.sh" "$RED" "$RED/book.pdf" 2>&1)" || code=$?
if [[ "$code" -eq 1 ]]; then log "red book -> exit 1"; else fail "red book: expected exit 1, got $code ($out)"; fi
for want in "page 3 ends over a third empty; page 4 opens on" "taller than a page: figure: Die Abbildung ist höher" \
  "02-zwei.md:5: no font prints U+E000"; do
  if [[ "$out" == *"$want"* ]]; then log "red book: $want"; else fail "red book lacks '$want': $out"; fi
done

# A single-file book: two columns, and a table the filter puts on a landscape page.
ONE="$BOOK/one"
mkdir "$ONE"
cat >"$ONE/extra.css" <<'EOF'
:root {
  --book-columns: 2;
}
@page wide {
  size: A4 landscape;
}
.landscape {
  page: wide;
  column-span: all;
}
@media screen {
  .landscape {
    width: 257mm;
  }
}
EOF
printf 'function Table(t) return pandoc.Div({ t }, pandoc.Attr("", { "landscape" })) end\n' >"$ONE/wide.lua"
{
  printf -- '---\nlang: de\n---\n\n# Einzelbuch\n\n## Kapitel Eins\n\n'
  for _ in {1..30}; do printf 'Der Dienst liest eine Zeile und schreibt sie in die Tabelle. '; done
  printf '\n\n## Kapitel Zwei\n\n| Spalte | Wert |\n| --- | --- |\n| Zeile | Eins |\n\nText.\n'
} >"$ONE/buch.md"

code=0
out="$(PAGES=4 CSS_EXTRA="$ONE/extra.css" FILTER="$ONE/wide.lua" bash "$SKILL/md-to-pdf.sh" "$ONE/buch.md" "$ONE/book.pdf" 2>&1)" \
  || code=$?
if [[ "$code" -eq 0 ]]; then log "single-file book -> exit 0"; else fail "single-file book: expected exit 0, got $code ($out)"; fi
if [[ "$out" != *"wider than the text"* ]]; then log "single-file book: landscape table not flagged"; else fail "landscape table flagged: $out"; fi

# Page 1 is the title, 2 the contents, 3 both chapters, 4 the landscape table.
title="$(pdftotext -f 1 -l 1 "$ONE/book.pdf" - | tr -s '\n' ' ')"
if [[ "$title" == *"Einzelbuch"* ]]; then log "single-file title: Einzelbuch"; else fail "title page lacks 'Einzelbuch': $title"; fi
contents="$(pdftotext -f 2 -l 2 -layout "$ONE/book.pdf" - | tr -s ' .' ' ')"
for line in "Kapitel Eins 3" "Kapitel Zwei 3"; do
  if [[ "$contents" == *"$line"* ]]; then log "single-file contents: $line"; else fail "single-file contents lacks '$line': $contents"; fi
done
size="$(pdfinfo -f 4 -l 4 "$ONE/book.pdf" | sed -nE 's/^Page +4 size: +([0-9]+)[.0-9]* x ([0-9]+).*/\1 \2/p')"
read -r width height <<<"$size"
if [[ "${width:-0}" -gt "${height:-0}" ]]; then log "single-file page 4: landscape"; else fail "page 4 is not landscape: '$size'"; fi

# A contents entry naming a page its heading does not print on fails, named.
printf '<nav id="TOC"><h2 id="toc-title">Inhalt</h2><ul><li><a href="#a">Der Weg der Anfrage<span class="toc-page">3</span></a></li></ul></nav>\n' \
  >"$FIX/wrong.html"
code=0
out="$(python3 "$SKILL/toc-pages.py" check "$FIX/wrong.html" "$BOOK/book.pdf" 2>&1)" || code=$?
if [[ "$code" -eq 1 && "$out" == *'contents entry "Der Weg der Anfrage" names 3, its heading prints on page 4'* ]]; then
  log "wrong contents page -> exit 1"
else
  fail "wrong contents page: exit $code ($out)"
fi
