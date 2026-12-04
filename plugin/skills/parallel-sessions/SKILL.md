---
name: parallel-sessions
description: "Coordinates concurrent Claude Code sessions in one repo: finds peers, messages them with SendMessage. Use when another session shares the repo, and before a rebase, fold or landing."
allowed-tools: Bash(git *), SendMessage, ListAgents, Read, Grep, Glob
---

# Parallel Sessions

Goal: concurrent sessions in one repo land without clobbering each other. Messages go through SendMessage, addressed by the ListAgents name.

## Hard rules

- Act only on your own branch. Ask before touching a peer's branch, worktree or the base branch.
- Stage paths by name while a peer shares the checkout. `git add -A` sweeps their half-written file into your commit.
- A foreign `index.lock` or worktree is a [hazard](../implement-plan/lead.md#git-hazards): report and stop.
- Send a conflict in a file a peer has claimed to that peer; do not resolve it.

## Steps

1. `ListAgents`. Alone, work normally.
2. Message the peer as soon as you learn what changes its next action, never through the user. That includes a shared port, container or fixture. Open each message with its kind: `note`, `ask`, `answer`, `claim`, `conflict`, `correction`, `block`, `landed`.
3. Collision: the session closer to landing keeps its base; the other rebases (tie-break: fewer commits ahead). If both must write one file, one session owns it for the whole run.
4. Before landing, send `claim` on the base branch. Peers commit to the base only after your `landed`, then rebase.
5. Answer every incoming message before ending your turn. Wait on a peer with `notify_when_idle`, never by polling.
