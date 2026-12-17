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
printf '# Kapitel Eins\n\nIm zweiten Kapitel folgt ein Abschnitt.\n\nDer Weg der Anfrage\n\n## Erster Teil\n\nText.\n' \
  >"$BOOK/01-eins.md"
printf '# Kapitel Zwei\n\nText.\n\n## Der Weg der Anfrage\n\nText.\n' >"$BOOK/02-zwei.md"

code=0
out="$(bash "$SKILL/md-to-pdf.sh" "$BOOK" "$BOOK/book.pdf" 2>&1)" || code=$?
if [[ "$code" -ne 0 ]]; then
  fail "fixture book: expected exit 0, got $code ($out)"
  exit 1
fi
log "fixture book -> exit 0"

# Page 1 is the title, 2 the contents, 3 and 4 the chapters.
contents="$(pdftotext -f 2 -l 2 -layout "$BOOK/book.pdf" - | tr -s ' .' ' ')"
for line in "Kapitel Eins 3" "Erster Teil 3" "Kapitel Zwei 4" "Der Weg der Anfrage 4"; do
  if [[ "$contents" == *"$line"* ]]; then log "contents: $line"; else fail "contents lacks '$line': $contents"; fi
done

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
