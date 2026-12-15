#!/usr/bin/env bash
# check-deutsch.sh – flag translated-sounding German in Markdown by a pattern list
#
# Usage:
#   plugin/skills/deutsch/check-deutsch.sh <file-or-dir>...
#   PATTERNS="calques-de.txt project-calques.txt" plugin/skills/deutsch/check-deutsch.sh docs/
#
# What it does:
#   1. Reads each pattern file in PATTERNS: one "<category><TAB><PCRE>" per line.
#   2. Matches every pattern case-insensitively per paragraph of each Markdown file,
#      so a pattern spans a hard wrap.
#   3. Prints one "file:line: category: match" per hit to stdout.
#
# Exit: 0 clean, 1 on a hit, 2 on a usage error or an invalid pattern.
# See plugin/skills/deutsch/SKILL.md.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Configuration (env-var defaults) ─────────────────────────────────────────
PATTERNS="${PATTERNS:-$SCRIPT_DIR/calques-de.txt}" # space-separated pattern files

export LC_ALL=C.UTF-8

die() { printf '\033[1;31mERROR: %s\033[0m\n' "$1" >&2; exit 2; }

[[ $# -gt 0 ]] || die "usage: $0 <file-or-dir>..."

FILES=()
for target in "$@"; do
  if [[ -d "$target" ]]; then
    while IFS= read -r file; do FILES+=("$file"); done < <(find "$target" -name '*.md' | sort)
  elif [[ -f "$target" ]]; then
    FILES+=("$target")
  else
    die "not a file or directory: $target"
  fi
done
[[ ${#FILES[@]} -gt 0 ]] || die "no Markdown file in: $*"

# Each paragraph is matched as one line; a hit reports the physical line where it starts.
# Prints "file:line:match"; exits 2 on an invalid pattern, 3 on an unreadable file.
# shellcheck disable=SC2016 # Perl source, not shell
MATCH='
  my ($regex, @files) = @ARGV;
  my $rx = eval { qr/$regex/im } or exit 2;
  for my $file (@files) {
    open my $fh, "<", $file or do { print STDERR "$file: $!\n"; exit 3 };
    my $text = do { local $/; <$fh> };
    (my $flat = $text) =~ s/(?<!\n)\n(?![ \t]*\n)/ /g;
    (my $name = $file) =~ s{.*/}{};
    while ($flat =~ /$rx/g) {
      next unless length $&;
      my $line = 1 + (substr($text, 0, $-[0]) =~ tr/\n//);
      (my $match = $&) =~ tr/\n/ /;
      print "$name:$line:$match\n";
    }
  }
'

HITS=0
for patterns in $PATTERNS; do
  [[ -f "$patterns" ]] || die "pattern file not found: $patterns (override with PATTERNS=)"
  while IFS=$'\t' read -r category regex; do
    [[ -z "${category// /}" || "$category" == \#* ]] && continue
    [[ -n "$regex" ]] || die "pattern line without a tab-separated regex: $category"
    rc=0
    hits="$(perl -CSDA -e "$MATCH" -- "$regex" "${FILES[@]}")" || rc=$?
    [[ "$rc" -ne 2 ]] || die "invalid pattern in $patterns: $regex"
    [[ "$rc" -eq 0 ]] || die "pattern scan failed (exit $rc)"
    while IFS=: read -r name line match; do
      [[ -n "$name" ]] || continue
      printf '%s:%s: %s: %s\n' "$name" "$line" "$category" "$match"
      HITS=$((HITS + 1))
    done <<<"$hits"
  done <"$patterns"
done

[[ "$HITS" -eq 0 ]] || exit 1
