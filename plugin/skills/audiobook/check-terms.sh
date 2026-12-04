#!/usr/bin/env bash
# check-terms.sh – verify no audiobook term is used before it is explained
#
# Usage:
#   plugin/skills/audiobook/check-terms.sh <chapter-dir>
#
# What it does:
#   1. Reads <chapter-dir>/terms.yml — one `term: chapter-file.md` per line.
#   2. Walks the NN-slug.md chapters in filename order, finds each first use.
#   3. Fails when a term appears before the chapter that explains it.
#   4. Fails when the declaring chapter does not contain the term at all.
#   5. Fails when a term appears in no chapter.
#
# Matching is exact-form and case-insensitive, bounded by non-word characters:
# "API" matches "api", not "Kapitel" or "APIs"; "C++" and ".NET" match as written.
# See plugin/skills/audiobook/SKILL.md.

set -euo pipefail

log() { printf '\033[1;34m▸ %s\033[0m\n' "$1"; }
fail() { printf '\033[1;31m✗ %s\033[0m\n' "$1" >&2; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$1" >&2; exit 2; }

SRC_DIR="${1:-}"
[[ -n "$SRC_DIR" ]] || die "usage: $0 <chapter-dir>"
[[ -d "$SRC_DIR" ]] || die "chapter directory not found: $SRC_DIR"

TERMS_FILE="$SRC_DIR/terms.yml"
[[ -f "$TERMS_FILE" ]] || die "no $TERMS_FILE — the skill writes it while building PLAN.md"

# Chapters in reading order; array index + 1 is the reading position.
CHAPTERS=()
while IFS= read -r file; do
  CHAPTERS+=("$(basename "$file")")
done < <(find "$SRC_DIR" -maxdepth 1 -name '[0-9][0-9]-*.md' | sort)

[[ ${#CHAPTERS[@]} -gt 0 ]] || die "no NN-slug.md chapters in $SRC_DIR"

# position <chapter-file> → 1-based reading position, 0 when unknown.
position() {
  local want="$1" i=1 chapter
  for chapter in "${CHAPTERS[@]}"; do
    if [[ "$chapter" == "$want" ]]; then
      printf '%s' "$i"
      return
    fi
    i=$((i + 1))
  done
  printf '0'
}

log "Checking terms from $TERMS_FILE against ${#CHAPTERS[@]} chapter(s)"

ERRORS=0
CHECKED=0

while IFS= read -r line; do
  [[ -z "${line// /}" ]] && continue
  [[ "$line" =~ ^[[:space:]]*# ]] && continue
  [[ "$line" =~ ^[[:space:]]*---[[:space:]]*$ ]] && continue
  [[ "$line" == *:* ]] || continue

  term="${line%%:*}"
  declared="${line#*:}"
  term="$(printf '%s' "$term" | sed -E 's/^[[:space:]]*"?//; s/"?[[:space:]]*$//')"
  declared="$(printf '%s' "$declared" | sed -E 's/^[[:space:]]*"?//; s/"?[[:space:]]*$//')"
  [[ -n "$term" && -n "$declared" ]] || continue
  CHECKED=$((CHECKED + 1))

  declared_pos="$(position "$declared")"
  if [[ "$declared_pos" == "0" ]]; then
    fail "$term: terms.yml points at a missing chapter: $declared"
    ERRORS=$((ERRORS + 1))
    continue
  fi

  # A literal \E would end the \Q quoting early; split it into \E\\E\Q.
  quoted="${term//\\E/\\E\\\\E\\Q}"
  first_pos=0
  first_file=""
  i=1
  for chapter in "${CHAPTERS[@]}"; do
    if grep -qiP -- "(?<!\w)\Q${quoted}\E(?!\w)" "$SRC_DIR/$chapter"; then
      first_pos="$i"
      first_file="$chapter"
      break
    fi
    i=$((i + 1))
  done

  if [[ "$first_pos" == "0" ]]; then
    fail "$term: never used in any chapter"
    ERRORS=$((ERRORS + 1))
  elif [[ "$first_pos" -lt "$declared_pos" ]]; then
    fail "$term: used in $first_file but explained in $declared"
    ERRORS=$((ERRORS + 1))
  elif [[ "$first_pos" -gt "$declared_pos" ]]; then
    fail "$term: $declared claims the explanation but never mentions the term"
    ERRORS=$((ERRORS + 1))
  fi
done < "$TERMS_FILE"

[[ "$CHECKED" -gt 0 ]] || die "no 'term: chapter.md' entries parsed from $TERMS_FILE"

if [[ "$ERRORS" -gt 0 ]]; then
  fail "$CHECKED term(s) checked, $ERRORS error(s)"
  exit 1
fi

log "$CHECKED term(s) checked, no exact term form used before it is explained"
