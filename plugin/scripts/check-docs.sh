#!/usr/bin/env bash
# check-docs.sh – prose caps and history-word scan for the Markdown files it is given
#
# Usage:
#   check-docs.sh <path>...
#
# What it does:
#   1. Reads only the paths given, so it runs in any repo.
#   2. Prints one "<file>:<line>: <violation>; <fix>" line per hit: a long sentence, a long
#      paragraph or a history word. Frontmatter, fenced code, HTML comments, table rows,
#      inline code and link URLs are not prose.
#   3. Exits 1 on any hit, 2 on a missing path or no path.

set -euo pipefail

# Prose caps; stated in claude/global.md.
PROSE_MAX_WORDS=20
PROSE_MAX_PARA_LINES=3

# History words; the rule is "current state only" in claude/global.md.
# A passive "is used to" describes a purpose, not a past, so the lookbehinds skip it.
HISTORY_RE='\b(previously|formerly|deprecated|no longer|(?<!is )(?<!are )(?<!be )(?<!been )(?<!being )used to)\b'

if (( $# == 0 )); then
  printf 'usage: %s <path>...\n' "$0" >&2
  exit 2
fi
for file; do
  if [[ ! -f "$file" ]]; then
    printf 'check-docs: no such file: %s\n' "$file" >&2
    exit 2
  fi
done

# prose_scan prints the cap violations of file $1.
prose_scan() {
  local file="$1"
  LC_ALL=C awk -v file="$file" -v maxwords="$PROSE_MAX_WORDS" -v maxpara="$PROSE_MAX_PARA_LINES" '
    function clean(s,   pre, mid, post) {
      gsub(/`[^`]*`/, " ", s)
      gsub(/!\[[^]]*\]\([^)]*\)/, " ", s)
      while (match(s, /\[[^]]*\]\([^)]*\)/)) {
        pre = substr(s, 1, RSTART - 1)
        mid = substr(s, RSTART, RLENGTH)
        post = substr(s, RSTART + RLENGTH)
        sub(/\]\([^)]*\)$/, "", mid)
        sub(/^\[/, "", mid)
        s = pre mid post
      }
      gsub(/<[^ <>]*>/, " ", s)
      gsub(/[*_]/, "", s)
      return s
    }

    # words counts whitespace-separated tokens holding at least one alphanumeric character.
    function words(s,   n, i, a, c) {
      n = split(s, a, /[ \t]+/)
      c = 0
      for (i = 1; i <= n; i++)
        if (a[i] ~ /[A-Za-z0-9]/) c++
      return c
    }

    # abbrev reports whether the sentence so far ends in a non-terminal abbreviation.
    function abbrev(s) {
      return (s ~ /(^|[ (])(e\.g|i\.e|etc|vs|cf|approx|resp|Dr|Mr|Ms|No)\.$/)
    }

    # sentences splits a joined block into a[1..n]; returns n. A period ends a sentence only
    # before a space, so `1.26` and `v2.1.197` never split; a digit-before-period guard would
    # merge a sentence end like "on PostgreSQL 17." into the next sentence.
    function sentences(s, a,   i, c, cur, n, nxt) {
      n = 0
      cur = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        cur = cur c
        if (c != "." && c != "!" && c != "?") continue
        nxt = substr(s, i + 1, 1)
        if (nxt != "" && nxt != " ") continue
        if (abbrev(cur)) continue
        a[++n] = cur
        cur = ""
      }
      if (cur ~ /[A-Za-z0-9]/) a[++n] = cur
      return n
    }

    function snippet(s,   n, i, a, out) {
      sub(/^[ \t]+/, "", s)
      n = split(s, a, /[ \t]+/)
      out = ""
      for (i = 1; i <= n && i <= 8; i++) out = (out == "") ? a[i] : out " " a[i]
      return (n > 8) ? out " ..." : out
    }

    # flushpara reports a finished paragraph run; run is "para", "quote", or "item" or "qlist"
    # (a list item, outside or inside a blockquote, never counted).
    function flushpara() {
      if (para > maxpara)
        printf "%s:%d: paragraph of %d lines (cap %d); split the paragraph\n", file, parastart, para, maxpara
      para = 0
      run = ""
    }

    # checkblock reports every over-long sentence in the accumulated block.
    function checkblock(   n, i, a, w) {
      if (block ~ /[A-Za-z]/) {
        n = sentences(block, a)
        for (i = 1; i <= n; i++) {
          w = words(a[i])
          if (w > maxwords)
            printf "%s:%d: sentence of %d words (cap %d): %s; split the sentence\n", file, blockline, w, maxwords, snippet(a[i])
        }
      }
      block = ""
    }

    BEGIN { fm = 0; fence = 0; comment = 0; para = 0; run = ""; parastart = 0; block = ""; blockline = 0 }

    { raw = $0 }

    NR == 1 && raw ~ /^---[ \t]*$/ { fm = 1; next }
    fm { if (raw ~ /^---[ \t]*$/) fm = 0; next }

    raw ~ /^[ \t]*(```|~~~)/ { flushpara(); checkblock(); fence = !fence; next }
    fence { next }

    # Inline code spans go first: a backticked `<!--` read as a comment opener would mute the
    # rest of the file. The `@` keeps a code-span-only line non-blank, as it renders, and adds
    # no word to any sentence count.
    { gsub(/`[^`]*`/, "@", raw) }

    {
      if (comment) {
        if (raw ~ /-->/) { sub(/^.*-->/, "", raw); comment = 0 }
        else next
      }
      gsub(/<!--.*-->/, " ", raw)
      if (index(raw, "<!--") > 0) {
        raw = substr(raw, 1, index(raw, "<!--") - 1)
        comment = 1
      }
    }

    raw ~ /^[ \t]*$/ { flushpara(); checkblock(); next }
    raw ~ /^#{1,6} / { flushpara(); checkblock(); next }
    raw ~ /^[ \t]*\|/ { flushpara(); checkblock(); next }
    raw ~ /^[ \t]*(-{3,}|\*{3,}|_{3,})[ \t]*$/ { flushpara(); checkblock(); next }

    {
      body = raw
      if (raw ~ /^[ \t]*>/) {
        type = "quote"
        sub(/^[ \t]*>[ \t]*/, "", body)
      } else if (raw ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/) {
        type = "bullet"
        sub(/^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/, "", body)
      } else if (raw ~ /^[ \t]/) {
        type = "cont"
      } else {
        type = "para"
      }

      text = clean(body)

      # Paragraph runs count rendered lines, so a line left wordless by stripping still
      # counts. Indented and lazy lines continue the paragraph or list item they follow.
      inrun = (run == "para" || run == "quote")
      inlist = (run == "item" || run == "qlist")
      qlist = (type == "quote" && body ~ /^([-*+]|[0-9]+[.)])[ \t]/)
      if (qlist || type == "quote" && (body == "" || body ~ /^#{1,6} / || body ~ /^\|/)) {
        flushpara(); checkblock()
        if (qlist) run = "qlist"
      } else if (type == "bullet") {
        flushpara(); checkblock(); run = "item"
      } else if (type == "cont" || type == "para" && (inrun || inlist) || type == "quote" && (run == "quote" || run == "qlist")) {
        if (inrun) para++
      } else {
        flushpara(); checkblock(); run = type; parastart = NR; para = 1
      }

      if (text !~ /[A-Za-z]/) next
      if (block == "") blockline = NR
      block = (block == "") ? text : block " " text
    }

    END { flushpara(); checkblock() }
  ' < "$file"
}

# history_scan prints the history words of file $1, code blanked so line numbers hold.
history_scan() {
  local hit
  awk '
    /^[[:space:]]*```/ { fence = !fence; print ""; next }
    fence { print ""; next }
    { gsub(/`[^`]*`/, ""); print }
  ' < "$1" | { grep -noiP "$HISTORY_RE" || true; } | while IFS= read -r hit; do
    printf '%s:%s: history word "%s"; state the current state\n' "$1" "${hit%%:*}" "${hit#*:}"
  done
}

out="$(for file; do prose_scan "$file"; history_scan "$file"; done)"
[[ -z "$out" ]] && exit 0
printf '%s\n' "$out"
exit 1
