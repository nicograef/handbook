#!/usr/bin/env python3
"""toc-pages.py – write the printed page of every contents entry into the book's HTML, or check it

Usage:
  toc-pages.py write <book.html>            # a placeholder number, so the contents takes its final room
  toc-pages.py write <book.html> <book.pdf> # the page each entry's heading prints on in that PDF
  toc-pages.py check <book.html> <book.pdf> # exit 1 naming every entry whose number differs

What it does:
  1. Reads the contents entries from the HTML's nav#TOC, in order.
  2. Reads the page of every heading from the PDF outline Chromium writes with
     --generate-pdf-document-outline, through `pdftohtml -xml`. The outline holds the
     headings themselves, so a page that only quotes a title in prose never matches.
  3. Pairs each entry with the next outline item of the same title, spaces aside, after the contents'
     own title; repeated titles such as "Quiz" pair in document order.
  4. write puts the number into a span.toc-page at the end of the entry's link; check compares.
"""

import html
import re
import subprocess
import sys

PLACEHOLDER = "000"
NAV = re.compile(r'(<nav id="TOC"[^>]*>)(.*?)(</nav>)', re.S)
ENTRY = re.compile(r'(<a href="#[^"]*"[^>]*>)(.*?)</a>', re.S)
PAGE_SPAN = re.compile(r'<span class="toc-page">([^<]*)</span>')
TOC_TITLE = re.compile(r'<h2 id="toc-title">(.*?)</h2>', re.S)
ITEM = re.compile(r'<item page="([0-9]+)">(.*?)</item>', re.S)


def die(message):
    print(f"toc-pages: {message}", file=sys.stderr)
    sys.exit(2)


def text(fragment):
    return " ".join(html.unescape(re.sub(r"<[^>]+>", "", fragment)).split())


def key(title):
    """Chromium's outline joins a wrapped heading's lines without a space, so titles match without spaces."""
    return "".join(title.split())


def outline_pages(pdf, toc_title):
    xml = subprocess.run(
        ["pdftohtml", "-xml", "-i", "-q", "-stdout", pdf], check=True, capture_output=True, text=True
    ).stdout
    items = [(text(title), int(page)) for page, title in ITEM.findall(xml)]
    if not items:
        die(f"{pdf} has no outline; print it with --generate-pdf-document-outline")
    titles = [key(title) for title, _ in items]
    start = titles.index(key(toc_title)) + 1 if key(toc_title) in titles else 0
    return items[start:]


def entry_pages(nav, items):
    """The page of each contents entry's heading, in contents order."""
    pages, at = [], 0
    for match in ENTRY.finditer(nav):
        title = text(PAGE_SPAN.sub("", match.group(2)))
        while at < len(items) and key(items[at][0]) != key(title):
            at += 1
        if at == len(items):
            die(f'no heading in the PDF outline for contents entry "{title}"')
        pages.append((title, items[at][1]))
        at += 1
    return pages


def main():
    if len(sys.argv) not in (3, 4) or sys.argv[1] not in ("write", "check"):
        die("usage: toc-pages.py write <book.html> [<book.pdf>] | check <book.html> <book.pdf>")
    mode, path = sys.argv[1], sys.argv[2]
    pdf = sys.argv[3] if len(sys.argv) == 4 else None
    if mode == "check" and pdf is None:
        die("check needs <book.pdf>")
    with open(path, encoding="utf-8") as f:
        page = f.read()
    nav = NAV.search(page)
    if nav is None:
        die(f"no nav#TOC in {path}")
    toc_title = TOC_TITLE.search(nav.group(2))
    numbers = []
    if pdf is not None:
        numbers = entry_pages(nav.group(2), outline_pages(pdf, text(toc_title.group(1)) if toc_title else ""))

    if mode == "check":
        wrong = 0
        for match, (title, actual) in zip(ENTRY.finditer(nav.group(2)), numbers):
            printed = PAGE_SPAN.search(match.group(2))
            if printed is None or printed.group(1) != str(actual):
                wrong += 1
                said = printed.group(1) if printed else "no page"
                print(f'contents entry "{title}" names {said}, its heading prints on page {actual}')
        sys.exit(1 if wrong else 0)

    pages = iter(numbers)

    def number(match):
        label = PAGE_SPAN.sub("", match.group(2))
        value = next(pages)[1] if pdf is not None else PLACEHOLDER
        return f'{match.group(1)}{label}<span class="toc-page">{value}</span></a>'

    filled = nav.group(1) + ENTRY.sub(number, nav.group(2)) + nav.group(3)
    with open(path, "w", encoding="utf-8") as f:
        f.write(page[: nav.start()] + filled + page[nav.end() :])


if __name__ == "__main__":
    main()
