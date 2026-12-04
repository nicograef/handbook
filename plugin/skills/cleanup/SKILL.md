---
name: cleanup
description: "Finds and fixes bugs and removes outdated, stale, deprecated and unused code, comments, docs, config and dependencies. Triggers: cleanup, dead code, bug sweep."
argument-hint: "[paths | staged | last-commit]"
---

# Cleanup

Arguments: `$ARGUMENTS`: named paths, staged changes or the last commit; a whole repo is `/nico:architecture`. Without arguments: staged, else unstaged, else the last commit.

- Find bugs and fix them. Add a regression test only under the [global test rule](../../../claude/global.md#tests).
- Remove outdated, stale, deprecated and unused code, comments, docs, config, tests and dependencies. Remove the tests the global test rule says to delete.
- Before removing something as unused, rule out uses the grep misses: dynamic access, framework conventions, external consumers, persisted data.
- Apply the findings directly. Removals that touch external consumers or persisted data go to the user first.
- Run the project's gate for the touched modules after applying.
