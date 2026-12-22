# Agents

Rules for maintaining this repo. Setting up a machine, project or server starts at the [README Journeys](README.md#journeys). Communication and working rules: [claude/global.md](claude/global.md).

- Read the target directory before editing and match its style. Per-directory conventions live in `.claude/rules/`.
- For external tools and specs, read the official docs, not memory.
- One source of truth: link to a template, script or doc instead of copying it.
- After renaming or deleting a file, `grep -r '<filename>' .` and fix every reference.
- When a tool version changes, grep the repo and update every occurrence.
- `make check` runs every self-check stage plus the changed areas' fixture tests. `make check-all` runs every test but `test-dockerfiles` and `test-md-to-pdf`. `make help` lists stages and single tests.
- English only. The Markdown exceptions are `LANG_ALLOW` in `scripts/check-repo.sh`.
- `claude/` and `plugin/` are live: `~/.claude` links into them and the plugin loads from this checkout. A broken edit breaks every session on this machine, so run `make check-repo` once your edits there are done. `.claude/` holds the repo rules.
- `scripts/install-dotfiles.sh --check` lists every link `install.sh` creates in `$HOME`.
- `ENABLE_CLAUDEAI_MCP_SERVERS` in `claude/settings.json` turns the claude.ai connectors off. `disableClaudeAiConnectors` stays unset: `claude-connect` could not undo it for one session.
- The broad `Bash(<cmd>:*)` allows in `claude/settings.json` stay; a bypass is fixed in the git guard or a deny rule.
- A change to `claude/`, `plugin/` or `.claude/rules/` ends with me running `/doctor prompt-audit`. Verify each finding; the default fix is a deletion.
