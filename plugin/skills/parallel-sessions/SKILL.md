---
name: parallel-sessions
description: "Coordinates concurrent Claude Code sessions in one repo: finds peers, messages them with SendMessage. Use when another session shares the repo, and before a rebase, fold or landing."
allowed-tools: Bash(git *), SendMessage, ListAgents, Read, Grep, Glob
---

# Parallel Sessions

Goal: concurrent sessions in one repo land without clobbering each other. Messages go through SendMessage, addressed by the ListAgents name.

A peer on another host appears in ListAgents only while Remote Control is connected there. A container session cannot reach a host session; the pushed commit carries the handoff.

## Hard rules

- Act only on your own branch. Ask before touching a peer's branch or worktree.
- Stage paths by name while a peer shares the checkout. `git add -A` sweeps their half-written file into your commit.
- Send a conflict in a file a peer owns to that peer; do not resolve it.
- Where the repo has a landing queue, every session lands through it. A push beside it makes queued landings re-check.

## Steps

1. `ListAgents`. Alone, work normally.
2. Message the peer as soon as you learn what changes its next action, never through the user. That includes a shared port, container or fixture. Open each message with its kind: `note`, `ask`, `answer`, `conflict`, `correction`, `block`, `landed`. `landed` names the sha and every changed signature, schema or contract.
3. Collision: if both must write one file, one session owns it for the whole run.
4. Answer every incoming message before ending your turn. Wait on a peer with `notify_when_idle`, never by polling.
