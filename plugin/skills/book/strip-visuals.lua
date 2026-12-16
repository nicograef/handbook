-- strip-visuals.lua - Pandoc filter that removes what a narrator cannot speak.
--
-- Consumed by md-to-epub.sh beside it; see SKILL.md in the same skill directory.
--
-- It is a safety net, not a converter: it deletes unspeakable elements rather
-- than describing them. The prose has to carry the meaning already.
-- Every deletion or unwrap but a link's writes one line to stderr.

-- io.stderr, not pandoc.log: the log module needs pandoc 3.2.
local function report(message)
  io.stderr:write(message, "\n")
end

-- ── Code ──────────────────────────────────────────────────────────────────
-- Code blocks and inline code are dropped whole; the prose says them in words.

function CodeBlock(_)
  report("code block dropped - say what it does instead")
  return {}
end

function Code(_)
  report("inline code dropped - say it in words")
  return {}
end

-- ── Tables ────────────────────────────────────────────────────────────────
-- A read-aloud table is a wall of disconnected cells. Linearise it in prose
-- instead.

function Table(_)
  report("table dropped - linearise it in prose")
  return {}
end

-- ── Alerts ────────────────────────────────────────────────────────────────
-- GitHub alerts (> [!WARNING]) carry prose, so the box goes and the text
-- stays. The generated title ("Warning") is read as a lead-in.

local alerts = { "note", "tip", "important", "warning", "caution" }

function Div(el)
  for _, kind in ipairs(alerts) do
    if el.classes:includes(kind) then
      report(kind .. " alert unwrapped - check it reads as prose")
      return el.content
    end
  end
  return el
end

-- ── Images ────────────────────────────────────────────────────────────────
-- The picture stays visible in the reader, but its alt text and caption are
-- cleared so nothing spurious gets narrated.

function Image(el)
  if #el.caption > 0 or el.title ~= "" then
    report("image alt text cleared - say in the prose what it shows")
  end
  el.caption = {}
  el.title = ""
  return el
end

-- ── Links and raw markup ──────────────────────────────────────────────────
-- Link text is prose and stays; the URL is dropped. Raw HTML and LaTeX have
-- no spoken form.

function Link(el)
  return el.content
end

function RawBlock(el)
  report("raw " .. el.format .. " block dropped - write it as prose")
  return {}
end

function RawInline(el)
  report("raw " .. el.format .. " inline dropped - write it as prose")
  return {}
end

function Math(_)
  report("math dropped - write the formula in words")
  return {}
end

-- ── Footnotes ─────────────────────────────────────────────────────────────
-- A footnote interrupts the sentence it hangs off. Fold the content into the
-- main text instead; anything left here is dropped.

function Note(_)
  report("footnote dropped - fold it into the sentence")
  return {}
end

-- ── Bare URLs ─────────────────────────────────────────────────────────────
-- Autolinks survive as plain strings after the Link filter; strip them too.

function Str(el)
  if el.text:match("^https?://") or el.text:match("^www%.") then
    report("bare URL dropped - drop it or name the source")
    return {}
  end
  return el
end
