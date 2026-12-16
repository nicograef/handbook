#!/usr/bin/env bash
# test-check-prose.sh – fixture test for the book skill's check-prose.sh and check-terms.sh
# and the deutsch skill's check-deutsch.sh.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

SKILL="$REPO_ROOT/plugin/skills/book"

# book <dir> <minutes> <chapter text>...: one NN-test.md per text, budget in meta.yml
book() {
  local dir="$FIX/$1" minutes="$2" n=1
  shift 2
  mkdir -p "$dir"
  printf 'title: Test\nminutes: %s\n' "$minutes" >"$dir/meta.yml"
  for text in "$@"; do
    printf '%s\n' "$text" >"$dir/$(printf '%02d' "$n")-test.md"
    n=$((n + 1))
  done
}

# terms <dir> <line>...: terms.yml in a book dir, one `term: chapter-file.md` per line
terms() {
  local dir="$FIX/$1"
  shift
  printf '%s\n' "$@" >"$dir/terms.yml"
}

# expect <name> <script> <code> <dir> [output-substring], at 100 characters per minute
expect() {
  local code=0 out
  out="$(CPM=100 CHAPTER_MAX=3 bash "$SKILL/$2" "$FIX/$4" 2>&1)" || code=$?
  if [[ "$code" -ne "$3" ]]; then fail "$1: expected exit $3, got $code ($out)"; return; fi
  if [[ -n "${5:-}" && "$out" != *"$5"* ]]; then fail "$1: output lacks '$5': $out"; return; fi
  log "$1 -> exit $code"
}

CLEAN="# Überblick

Der Cache weiß nichts vom Lock. Übrigens schreibt der Job zweihundert Zeilen pro Sekunde."
LONG="$(printf 'Der Job schreibt eine Zeile. %.0s' {1..12})"

book clean 2 "$CLEAN"
expect "clean book in budget" check-prose.sh 0 clean "Within budget"

book over 1 "$CLEAN" "$CLEAN"
expect "book over budget" check-prose.sh 1 over "budget 1 min"

book quoted "'1'  # Hörzeit" "$CLEAN" "$CLEAN"
expect "quoted budget with comment" check-prose.sh 1 quoted "budget 1 min"

book nobudget "" "$CLEAN"
sed -i '/^minutes:/d' "$FIX/nobudget/meta.yml"
expect "missing budget" check-prose.sh 1 nobudget "no whole-number 'minutes:'"

book cap 9 "$LONG"
expect "chapter over cap" check-prose.sh 1 cap "01-test.md: over the 3-minute chapter cap"

book slop 9 "Abschließend ist das Rückgrat des Systems spannend.
Die Antwort kommt nach 200 ms, z. B. beim Login (meistens). Zudem spielt dabei eine zentrale Rolle der Cache."
expect "closer, frame, mannered and tts hits" check-prose.sh 1 slop "8 pattern hit(s)"
expect "hit names chapter, line and category" check-prose.sh 1 slop "01-test.md:2: tts: 200 ms"

book print 9 "$LONG" "Die Antwort kommt nach 200 ms, z. B. beim Login."
sed -i 's/^minutes:.*/pages: 2/' "$FIX/print/meta.yml"
expect "print book: no listening cap, no tts hits" check-prose.sh 0 print "Within budget"

book printslop 9 "Abschließend ist das Rückgrat des Systems spannend."
sed -i 's/^minutes:.*/pages: 2/' "$FIX/printslop/meta.yml"
expect "print book keeps the other patterns" check-prose.sh 1 printslop "pattern hit(s)"

book wrapped 9 "Das ist nicht nur schnell,
sondern auch billig."
expect "wrapped frame" check-prose.sh 1 wrapped "frame"

book opener 9 "# Titel

Zusammenfassend ist das gut."
expect "closer opens a paragraph" check-prose.sh 1 opener "01-test.md:3: closer: Zusammenfassend"

book terms 9 "Der Cache hält den Lock." "Der Cache ist ein Speicher."
terms terms "Cache: 01-test.md" "Lock: 01-test.md"
expect "clean terms" check-terms.sh 0 terms "no exact term form used before it is explained"

book cpp 9 "Der Kern ist in C++ geschrieben." "C++ ist eine Sprache."
terms cpp "C++: 02-test.md"
expect "C++ used before its chapter" check-terms.sh 1 cpp "used in 01-test.md but explained in 02-test.md"

book dotnet 9 "Der Dienst läuft auf .NET." ".NET ist eine Laufzeit."
terms dotnet ".NET: 02-test.md"
expect ".NET used before its chapter" check-terms.sh 1 dotnet "used in 01-test.md but explained in 02-test.md"

book unused 9 "Der Cache hält den Lock."
terms unused "Cache: 01-test.md" "Queue: 01-test.md"
expect "unused term" check-terms.sh 1 unused "never used in any chapter"

printf 'frame\t(unclosed\n' >"$FIX/bad.txt"
code=0
PATTERNS="$FIX/bad.txt" bash "$SKILL/check-prose.sh" "$FIX/clean" >/dev/null 2>&1 || code=$?
if [[ "$code" -eq 2 ]]; then log "invalid pattern -> exit 2"; else fail "invalid pattern: expected exit 2, got $code"; fi

DEUTSCH="$REPO_ROOT/plugin/skills/deutsch/check-deutsch.sh"
printf 'Der Core ruft\ndie API. Das macht Sinn.\n' >"$FIX/calque.md"
code=0
out="$(bash "$DEUTSCH" "$FIX/calque.md" 2>&1)" || code=$?
if [[ "$code" -eq 1 && "$out" == *"calque.md:1: calque -> callt: ruft die API"* && "$out" == *"phrase -> ergibt Sinn"* ]]; then
  log "calque across a wrap and a phrase -> exit 1"
else
  fail "calque hits: exit $code ($out)"
fi
printf 'Der Core callt die API. Das ergibt Sinn.\n' >"$FIX/native.md"
if bash "$DEUTSCH" "$FIX/native.md" >/dev/null 2>&1; then log "native German -> exit 0"; else fail "native German flagged"; fi
