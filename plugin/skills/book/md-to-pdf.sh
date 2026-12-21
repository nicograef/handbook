#!/usr/bin/env bash
# md-to-pdf.sh – render Markdown chapters into an A4 print book and check the PDF itself
#
# Usage:
#   plugin/skills/book/md-to-pdf.sh <chapter-dir | file.md> <output.pdf>
#   CHROMIUM=google-chrome plugin/skills/book/md-to-pdf.sh book/ book/book.pdf
#   PAGES=12 CSS_EXTRA=print.css FILTER=links.lua plugin/skills/book/md-to-pdf.sh page.md page.pdf
#
# Folder mode: chapters are the NN-slug.md files in <chapter-dir>, in filename order.
# Other Markdown in that directory (PLAN.md, sources.md) is ignored. <chapter-dir>/meta.yml
# holds the title, creator, language and the page budget `pages`.
# File mode: the file's one `#` heading is the title, its `##` headings the chapters.
# Its metadata comes from the file or the filter; PAGES=<n> sets the budget, else none.
# CSS_EXTRA=<file> adds a stylesheet after book.css, FILTER=<file> a pandoc Lua filter.
# CHROMIUM_FLAGS=<flags> adds browser flags, split on spaces: --no-sandbox where the host bars it.
#
# What it does:
#   1. Runs check-prose.sh beside this script and fails before rendering on a finding.
#      File mode skips it: the prose check reads chapter folders.
#   2. Renders the chapters with pandoc into one HTML file styled by book.css:
#      title page, contents, then one chapter per H1. Warns when no `lang` is set.
#   3. Prints it to PDF with headless Chromium twice: toc-pages.py writes the page each
#      heading printed on into the contents, then fails on an entry the second print moved.
#   4. Fails on anything wider than the text, named by element: Chromium shrinks
#      every page to fit it. Fails on a figure taller than a page.
#   5. Reads the PDF and fails on a page count over the budget, an empty page, a
#      character no font printed, or body text printed far smaller than set.
#   6. Warns on a page that ends over a third empty before a page opening no chapter.
#
# See plugin/skills/book/SKILL.md and print.md.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Configuration (env-var defaults) ─────────────────────────────────────────
CSS="${CSS:-$SCRIPT_DIR/book.css}"
CSS_EXTRA="${CSS_EXTRA:-}"
FILTER="${FILTER:-}"
PAGES="${PAGES:-}"
CHROMIUM="${CHROMIUM:-chromium}"
read -r -a CHROMIUM_FLAGS <<<"${CHROMIUM_FLAGS:-}"
BODY_MIN="${BODY_MIN:-9}" # pdftohtml reports 10 pt body text as 10 to 11 by font, a print shrunk to two thirds as 7 or 8

log() { printf '\033[1;34m▸ %s\033[0m\n' "$1"; }
fail() { printf '\033[1;31m✗ %s\033[0m\n' "$1" >&2; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$1" >&2; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$1" >&2; exit 2; }

SRC="${1:-}"
OUT_FILE="${2:-}"

# ── Pre-flight ───────────────────────────────────────────────────────────────
[[ -n "$SRC" && -n "$OUT_FILE" ]] || die "usage: $0 <chapter-dir | file.md> <output.pdf>"
[[ -f "$CSS" ]] || die "stylesheet not found: $CSS (override with CSS=)"
[[ -z "$CSS_EXTRA" || -f "$CSS_EXTRA" ]] || die "stylesheet not found: $CSS_EXTRA (CSS_EXTRA=)"
[[ -z "$FILTER" || -f "$FILTER" ]] || die "filter not found: $FILTER (FILTER=)"
for tool in pandoc "$CHROMIUM" python3 pdfinfo pdftotext pdftohtml pdfimages; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool is not installed"
done

PANDOC_ARGS=()
if [[ -d "$SRC" ]]; then
  SRC_DIR="$SRC"
  [[ -f "$SRC_DIR/meta.yml" ]] || die "no $SRC_DIR/meta.yml"
  BUDGET="$(sed -nE "s/^[[:space:]]*pages:[[:space:]]*[\"']?([0-9]+)[\"']?[[:space:]]*(#.*)?\$/\1/p" "$SRC_DIR/meta.yml" | head -1)"
  [[ -n "$BUDGET" ]] || die "no whole-number 'pages:' in $SRC_DIR/meta.yml"

  CHAPTERS=()
  while IFS= read -r file; do
    CHAPTERS+=("$file")
  done < <(find "$SRC_DIR" -maxdepth 1 -name '[0-9][0-9]-*.md' | sort)
  [[ ${#CHAPTERS[@]} -gt 0 ]] || die "no NN-slug.md chapters in $SRC_DIR"
  PANDOC_ARGS+=(--metadata-file "$SRC_DIR/meta.yml")
elif [[ -f "$SRC" ]]; then
  SRC_DIR="$(dirname "$SRC")"
  CHAPTERS=("$SRC")
  BUDGET="$PAGES"
  [[ -z "$BUDGET" || "$BUDGET" =~ ^[0-9]+$ ]] || die "PAGES is not a whole number: $BUDGET"
  # Pandoc moves the one `#` heading into the title, which book.css sets as the title page.
  PANDOC_ARGS+=(--shift-heading-level-by=-1)
else
  die "neither a chapter directory nor a file: $SRC"
fi
# Absolute paths: --resource-path drops the working directory from pandoc's search.
[[ -z "$CSS_EXTRA" ]] || PANDOC_ARGS+=(--css "$(cd "$(dirname "$CSS_EXTRA")" && pwd)/$(basename "$CSS_EXTRA")")
[[ -z "$FILTER" ]] || PANDOC_ARGS+=(--lua-filter "$FILTER")

# ── 1. Prose ─────────────────────────────────────────────────────────────────
# Exit 1 is a prose finding; anything higher means the check could not run.
if [[ -d "$SRC" ]]; then
  rc=0
  "$SCRIPT_DIR/check-prose.sh" "$SRC_DIR" || rc=$?
  [[ "$rc" -le 1 ]] || die "check-prose.sh could not run (exit $rc)"
  [[ "$rc" -eq 0 ]] || { fail "the chapters are not clean: fix them and re-run"; exit 1; }
else
  log "File mode: check-prose.sh skipped, it reads chapter folders"
fi

# ── 2. Render ────────────────────────────────────────────────────────────────
# The HTML stands beside the chapters: a snap-confined Chromium reads no /tmp, and the
# chapters' relative image paths resolve from there.
SRC_ABS="$(cd "$SRC_DIR" && pwd)"
OUT_ABS="$(cd "$(dirname "$OUT_FILE")" && pwd)/$(basename "$OUT_FILE")"
HTML="$SRC_ABS/.book.html"
PROBE="$SRC_ABS/.book-probe.html"
trap 'rm -f "$HTML" "$PROBE"' EXIT

# Marks the body with every element whose right edge passes its text width, and every
# figure taller than the 271 mm of text book.css leaves on an A4 page. The text width is
# that of the nearest element on a named page, its own included, else the body's.
cat >"$PROBE" <<'EOF'
<script>
const label = (el) => `${el.tagName.toLowerCase()}: ${el.textContent.trim().replace(/\s+/g, " ").slice(0, 40)}`;
const block = (el) => {
  for (let at = el; at !== document.body; at = at.parentElement) if (getComputedStyle(at).page !== "auto") return at;
  return document.body;
};
const passes = (el) => el.getBoundingClientRect().right > block(el).getBoundingClientRect().right + 1;
addEventListener("load", () => {
  const wide = [...document.body.querySelectorAll("*")]
    .filter(passes)
    .filter((el) => !passes(el.parentElement) || el.parentElement === block(el));
  document.body.dataset.wide = wide.map(label).join(" | ");
  const tall = [...document.querySelectorAll("figure")].filter((el) => el.getBoundingClientRect().height > (271 * 96) / 25.4);
  document.body.dataset.tall = tall.map(label).join(" | ");
});
</script>
EOF

log "Rendering ${#CHAPTERS[@]} chapter(s)"
pandoc "${CHAPTERS[@]}" \
  --from gfm+implicit_figures \
  --to html5 \
  --standalone \
  --embed-resources \
  --resource-path "$SRC_ABS" \
  --metadata toc-title=Inhalt \
  --css "$CSS" \
  "${PANDOC_ARGS[@]}" \
  --toc \
  --toc-depth=2 \
  --mathml \
  --include-after-body "$PROBE" \
  --output "$HTML"

# Chromium hyphenates only a language it is told; justified lines without it open wide gaps.
grep -qE '<html[^>]* lang="[^"]+"' "$HTML" || warn "no lang in the metadata: nothing hyphenates, and justified lines gap"

# print_pdf: the HTML to the PDF, with the outline toc-pages.py reads the headings' pages from.
print_pdf() {
  "$CHROMIUM" "${CHROMIUM_FLAGS[@]}" --headless --disable-gpu --no-pdf-header-footer --generate-pdf-document-outline \
    --print-to-pdf="$OUT_ABS" "file://$HTML" >/dev/null 2>&1 \
    || die "$CHROMIUM could not print $HTML"
  [[ -s "$OUT_ABS" ]] || die "$CHROMIUM wrote no PDF"
}

# The first print takes placeholder numbers, so the contents holds the room the real ones need.
log "Printing $OUT_FILE"
"$SCRIPT_DIR/toc-pages.py" write "$HTML" || die "toc-pages.py could not write the contents"
print_pdf
"$SCRIPT_DIR/toc-pages.py" write "$HTML" "$OUT_ABS" || die "toc-pages.py could not write the contents"
print_pdf

# ── 3. The contents ──────────────────────────────────────────────────────────
ERRORS=0
rc=0
TOC="$("$SCRIPT_DIR/toc-pages.py" check "$HTML" "$OUT_ABS")" || rc=$?
[[ "$rc" -le 1 ]] || die "toc-pages.py could not check the contents (exit $rc)"
if [[ "$rc" -eq 1 ]]; then
  while IFS= read -r line; do fail "$line"; done <<<"$TOC"
  ERRORS=$((ERRORS + 1))
fi

# ── 4. The text block ────────────────────────────────────────────────────────
DOM="$("$CHROMIUM" "${CHROMIUM_FLAGS[@]}" --headless --disable-gpu --virtual-time-budget=5000 --dump-dom "file://$HTML" 2>/dev/null)"
WIDE="$(sed -nE 's/.*<body[^>]* data-wide="([^"]*)".*/\1/p' <<<"$DOM" | head -1)"
if [[ -n "$WIDE" ]]; then
  fail "wider than the text: $WIDE"
  ERRORS=$((ERRORS + 1))
fi
TALL="$(sed -nE 's/.*<body[^>]* data-tall="([^"]*)".*/\1/p' <<<"$DOM" | head -1)"
if [[ -n "$TALL" ]]; then
  fail "taller than a page: $TALL"
  ERRORS=$((ERRORS + 1))
fi

# ── 5. The PDF itself ────────────────────────────────────────────────────────
PRINTED="$(pdfinfo "$OUT_ABS" | sed -nE 's/^Pages:[[:space:]]*([0-9]+)$/\1/p')"

if [[ -z "$BUDGET" ]]; then
  log "No PAGES= set: the page budget is not checked"
elif [[ "$PRINTED" -gt "$BUDGET" ]]; then
  fail "book prints $PRINTED pages, budget $BUDGET"
  ERRORS=$((ERRORS + 1))
fi

# An empty page holds at most its page number and no image. Page 1 is the title page.
IMAGE_PAGES="$(pdfimages -list "$OUT_ABS" | awk 'NR > 2 { print $1 }' | sort -un)"
for ((page = 2; page <= PRINTED; page++)); do
  words="$(pdftotext -f "$page" -l "$page" "$OUT_ABS" - | wc -w)"
  if [[ "$words" -le 1 ]] && ! grep -qx "$page" <<<"$IMAGE_PAGES"; then
    fail "page $page is empty"
    ERRORS=$((ERRORS + 1))
  fi
done

# A character no font draws prints as nothing, or as a box with no text behind it.
MISSING="$(python3 - "$OUT_ABS" "${CHAPTERS[@]}" <<'EOF'
import subprocess, sys, unicodedata
printed = set(subprocess.run(["pdftotext", sys.argv[1], "-"], capture_output=True, text=True, check=True).stdout)
for path in sys.argv[2:]:
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            for c in sorted(set(line) - printed):
                if ord(c) > 127 and not c.isspace() and unicodedata.category(c) not in ("Cf", "Mn"):
                    print(f"{path}:{n}: no font prints U+{ord(c):04X} {c}")
EOF
)" || die "the glyph check could not run"
if [[ -n "$MISSING" ]]; then
  while IFS= read -r line; do fail "$line"; done <<<"$MISSING"
  ERRORS=$((ERRORS + 1))
fi

XML="$(pdftohtml -xml -i -zoom 1 -stdout "$OUT_ABS" 2>/dev/null)"

# The type size most characters print in is the body's.
BODY="$(awk '
  match($0, /<fontspec id="[0-9]+" size="[0-9]+"/) {
    spec = substr($0, RSTART, RLENGTH); split(spec, part, "\""); size[part[2]] = part[4]
  }
  match($0, /<text [^>]*font="[0-9]+"/) {
    tag = substr($0, RSTART, RLENGTH); sub(/.*font="/, "", tag); sub(/"/, "", tag)
    text = $0; gsub(/<[^>]+>/, "", text); chars[size[tag]] += length(text)
  }
  END { for (s in chars) if (chars[s] > most) { most = chars[s]; body = s }; print body + 0 }' <<<"$XML")"
if [[ "$BODY" -lt "$BODY_MIN" ]]; then
  fail "body text prints at size $BODY, under $BODY_MIN: the pages are shrunk"
  ERRORS=$((ERRORS + 1))
fi

# A page ending over a third empty before a page that opens no chapter: what opens that
# page did not fit. Points at zoom 1, where book.css sets the text from 34 to 801 of 841.
GAPS="$(awk '
  /<page number=/ { match($0, /number="[0-9]+"/); page = substr($0, RSTART + 8, RLENGTH - 9) + 0; last = page }
  match($0, /<text top="[0-9]+" left="[0-9]+" width="[0-9]+" height="[0-9]+"/) {
    split(substr($0, RSTART, RLENGTH), a, "\""); top = a[2] + 0
    if (top < 801) {
      if (top + a[8] > foot[page]) foot[page] = top + a[8]
      if (!(page in head) || top < head_top[page]) { head_top[page] = top; t = $0; gsub(/<[^>]+>/, "", t); head[page] = t }
    }
  }
  /<outline>/ { depth++ }
  /<\/outline>/ { depth-- }
  depth == 1 && match($0, /<item page="[0-9]+"/) { split(substr($0, RSTART, RLENGTH), b, "\""); chapter[b[2] + 0] = 1 }
  END {
    for (p = 2; p < last; p++) if (!((p + 1) in chapter) && foot[p] < 545)
      printf "page %d ends over a third empty; page %d opens on \"%s\"\n", p, p + 1, substr(head[p + 1], 1, 50)
  }' <<<"$XML")"
if [[ -n "$GAPS" ]]; then
  while IFS= read -r line; do warn "$line"; done <<<"$GAPS"
fi

if [[ "$ERRORS" -gt 0 ]]; then
  fail "$ERRORS print finding(s) in $OUT_FILE"
  exit 1
fi

log "Wrote $OUT_FILE ($PRINTED pages, $(du -h "$OUT_ABS" | cut -f1))"
