#!/usr/bin/env bash
# md-to-pdf.sh – render Markdown chapters into an A4 print book and check the PDF itself
#
# Usage:
#   plugin/skills/book/md-to-pdf.sh <chapter-dir> <output.pdf>
#   CHROMIUM=google-chrome plugin/skills/book/md-to-pdf.sh book/ book/book.pdf
#
# Chapters are the NN-slug.md files in <chapter-dir>, in filename order. Other
# Markdown in that directory (PLAN.md, sources.md) is ignored. <chapter-dir>/meta.yml
# holds the title, creator, language and the page budget `pages`.
#
# What it does:
#   1. Runs check-prose.sh beside this script and fails before rendering on a finding.
#   2. Renders the chapters with pandoc into one HTML file styled by book.css:
#      title page, contents, then one chapter per H1.
#   3. Prints it to PDF with headless Chromium twice: toc-pages.py writes the page each
#      heading printed on into the contents, then fails on an entry the second print moved.
#   4. Fails on anything wider than the text, named by element: Chromium shrinks
#      every page to fit it.
#   5. Reads the PDF and fails on a page count over the budget, an empty page,
#      or body text printed far smaller than set.
#
# See plugin/skills/book/SKILL.md and print.md.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Configuration (env-var defaults) ─────────────────────────────────────────
CSS="${CSS:-$SCRIPT_DIR/book.css}"
CHROMIUM="${CHROMIUM:-chromium}"
BODY_MIN="${BODY_MIN:-9}" # pdftohtml reports 10.5 pt body text as 10 to 12 by font, a print shrunk to two thirds as 7 or 8

log() { printf '\033[1;34m▸ %s\033[0m\n' "$1"; }
fail() { printf '\033[1;31m✗ %s\033[0m\n' "$1" >&2; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$1" >&2; exit 2; }

SRC_DIR="${1:-}"
OUT_FILE="${2:-}"

# ── Pre-flight ───────────────────────────────────────────────────────────────
[[ -n "$SRC_DIR" && -n "$OUT_FILE" ]] || die "usage: $0 <chapter-dir> <output.pdf>"
[[ -d "$SRC_DIR" ]] || die "chapter directory not found: $SRC_DIR"
[[ -f "$SRC_DIR/meta.yml" ]] || die "no $SRC_DIR/meta.yml"
[[ -f "$CSS" ]] || die "stylesheet not found: $CSS (override with CSS=)"
for tool in pandoc "$CHROMIUM" python3 pdfinfo pdftotext pdftohtml pdfimages; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool is not installed"
done

BUDGET="$(sed -nE "s/^[[:space:]]*pages:[[:space:]]*[\"']?([0-9]+)[\"']?[[:space:]]*(#.*)?\$/\1/p" "$SRC_DIR/meta.yml" | head -1)"
[[ -n "$BUDGET" ]] || die "no whole-number 'pages:' in $SRC_DIR/meta.yml"

CHAPTERS=()
while IFS= read -r file; do
  CHAPTERS+=("$file")
done < <(find "$SRC_DIR" -maxdepth 1 -name '[0-9][0-9]-*.md' | sort)

[[ ${#CHAPTERS[@]} -gt 0 ]] || die "no NN-slug.md chapters in $SRC_DIR"

# ── 1. Prose ─────────────────────────────────────────────────────────────────
# Exit 1 is a prose finding; anything higher means the check could not run.
rc=0
"$SCRIPT_DIR/check-prose.sh" "$SRC_DIR" || rc=$?
[[ "$rc" -le 1 ]] || die "check-prose.sh could not run (exit $rc)"
[[ "$rc" -eq 0 ]] || { fail "the chapters are not clean: fix them and re-run"; exit 1; }

# ── 2. Render ────────────────────────────────────────────────────────────────
# The HTML stands beside the chapters: a snap-confined Chromium reads no /tmp, and the
# chapters' relative image paths resolve from there.
SRC_ABS="$(cd "$SRC_DIR" && pwd)"
OUT_ABS="$(cd "$(dirname "$OUT_FILE")" && pwd)/$(basename "$OUT_FILE")"
HTML="$SRC_ABS/.book.html"
PROBE="$SRC_ABS/.book-probe.html"
trap 'rm -f "$HTML" "$PROBE"' EXIT

# Marks the body with every element whose right edge passes the text width.
cat >"$PROBE" <<'EOF'
<script>
addEventListener("load", () => {
  const edge = document.body.getBoundingClientRect().right + 1;
  const wide = [...document.body.querySelectorAll("*")]
    .filter((el) => el.getBoundingClientRect().right > edge)
    .filter((el) => !(el.parentElement.getBoundingClientRect().right > edge) || el.parentElement === document.body)
    .map((el) => `${el.tagName.toLowerCase()}: ${el.textContent.trim().replace(/\s+/g, " ").slice(0, 40)}`);
  document.body.dataset.wide = wide.join(" | ");
});
</script>
EOF

log "Rendering ${#CHAPTERS[@]} chapter(s)"
pandoc "${CHAPTERS[@]}" \
  --from gfm \
  --to html5 \
  --standalone \
  --embed-resources \
  --resource-path "$SRC_ABS" \
  --metadata-file "$SRC_DIR/meta.yml" \
  --metadata toc-title=Inhalt \
  --css "$CSS" \
  --toc \
  --toc-depth=2 \
  --include-after-body "$PROBE" \
  --output "$HTML"

# print_pdf: the HTML to the PDF, with the outline toc-pages.py reads the headings' pages from.
print_pdf() {
  "$CHROMIUM" --headless --disable-gpu --no-pdf-header-footer --generate-pdf-document-outline \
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

# ── 4. The text width ────────────────────────────────────────────────────────
WIDE="$("$CHROMIUM" --headless --disable-gpu --virtual-time-budget=5000 --dump-dom "file://$HTML" 2>/dev/null \
  | sed -nE 's/.*<body[^>]* data-wide="([^"]*)".*/\1/p' | head -1)"
if [[ -n "$WIDE" ]]; then
  fail "wider than the text: $WIDE"
  ERRORS=$((ERRORS + 1))
fi

# ── 5. The PDF itself ────────────────────────────────────────────────────────
PAGES="$(pdfinfo "$OUT_ABS" | sed -nE 's/^Pages:[[:space:]]*([0-9]+)$/\1/p')"

if [[ "$PAGES" -gt "$BUDGET" ]]; then
  fail "book prints $PAGES pages, budget $BUDGET"
  ERRORS=$((ERRORS + 1))
fi

# An empty page holds at most its page number and no image. Page 1 is the title page.
IMAGE_PAGES="$(pdfimages -list "$OUT_ABS" | awk 'NR > 2 { print $1 }' | sort -un)"
for ((page = 2; page <= PAGES; page++)); do
  words="$(pdftotext -f "$page" -l "$page" "$OUT_ABS" - | wc -w)"
  if [[ "$words" -le 1 ]] && ! grep -qx "$page" <<<"$IMAGE_PAGES"; then
    fail "page $page is empty"
    ERRORS=$((ERRORS + 1))
  fi
done

# The type size most characters print in is the body's.
BODY="$(pdftohtml -xml -i -zoom 1 -stdout "$OUT_ABS" 2>/dev/null | awk '
  match($0, /<fontspec id="[0-9]+" size="[0-9]+"/) {
    spec = substr($0, RSTART, RLENGTH); split(spec, part, "\""); size[part[2]] = part[4]
  }
  match($0, /<text [^>]*font="[0-9]+"/) {
    tag = substr($0, RSTART, RLENGTH); sub(/.*font="/, "", tag); sub(/"/, "", tag)
    text = $0; gsub(/<[^>]+>/, "", text); chars[size[tag]] += length(text)
  }
  END { for (s in chars) if (chars[s] > most) { most = chars[s]; body = s }; print body + 0 }')"
if [[ "$BODY" -lt "$BODY_MIN" ]]; then
  fail "body text prints at size $BODY, under $BODY_MIN: the pages are shrunk"
  ERRORS=$((ERRORS + 1))
fi

if [[ "$ERRORS" -gt 0 ]]; then
  fail "$ERRORS print finding(s) in $OUT_FILE"
  exit 1
fi

log "Wrote $OUT_FILE ($PAGES pages, $(du -h "$OUT_ABS" | cut -f1))"
