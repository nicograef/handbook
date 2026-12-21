# Lead

This file serves a single-plan run, a [programme](programme.md) and any other lead. The status file is the plan of a single-plan run, or `docs/plans/programme.md`.

## Upkeep

- Before the first dispatch of a run with a writer agent, arm one fixed-interval scheduled job. A self-paced loop is not restored on resume.
- Check-in, every 30 minutes: read workflow runs, ListAgents, detached units and the base log. Act only on what changes an agent's next step; otherwise print nothing.
- The job prompt names the scratchpad and the status file by path, so a fire needs no context.
- A job fires only while the session is idle and cannot answer a permission prompt.
- The scratchpad `../<repo>-wt/lead-<slug>.md` holds what git does not: agent ids, job id, workflow `scriptPath` and `runId`, verify command, failure strings, open owner items. Its first line is the resume action; it is current before each wave, and the last landing deletes it.
- At each check-in, hold every scratchpad row against its source and rewrite the row that lies.

## Failures

Record the harness message verbatim in the handoff. Match it by kind, not by wording.

- Session or weekly usage limit: it stops the lead too and spans all models. At the reset, `TaskStop` what must not rerun and resume the rest with `resumeFromRunId`.
- Model-specific limit: it stops that model's workers. Write the handoff to the scratchpad and name the reset time; a worker never changes model.
- Subagent ended by an API error: its `agent()` returned `null`, and its branch keeps its commits. Re-dispatch from `git log <branch>`, never from scratch.

## Dispatch and review

- In a plan run, cap writers at 4. A lane has one writer and one worktree, with its own install and fold; no sub-writers or scratch clones.
- Writers whose files are disjoint may share one worktree. Then the lead gates and commits, and no writer runs the full gate. Read-only scouts and reviewers run at the runtime's cap.
- Read-only fan-out is welcome: split independent scouting and review across several workflows instead of queueing it in one. Writers stay capped.
- Set a tier per phase before dispatch. Redoable work gets the gate plus one batched review. Paid or slow reruns get one probe first. A second agent challenges a paid run's preflight. Prototype or local-tool work skips review agents, security review and the upkeep job. A look at the running result and any fast gate replace them.
- Irreversible work follows the [global irreversible-work rule](../../../claude/global.md#models-and-subagents).
- Per criterion, run the one targeted check the plan names. The full gate runs only after a critical change; other changes run the project's lint stage.
- A critical path is one the project's instruction file names, else any executable code, build, CI or settings file.
- A gate reruns only after a fold, rebase or unseen edit. Gate agents run at low effort.
- A gate agent or phase reviewer meant for Sonnet is a direct `nico:verifier` Agent call. A workflow stage runs on the workflow model.
- Gates take no shared lock. Only a step that shares a host resource runs under one: Docker images, ports, a database.
- Review a finished phase or lane once, over its whole diff. The reviewer reruns the evidence the report claims and tests cases of its own choosing. Auth, input handling, shell, SQL or dependency manifests add `/security-review`.
- The phase reviewer gets the plan path. It reports criteria missing, partial or built wrong, and unrequested behaviour, apart from code-quality findings.
  It lists each new test against the [global test rule](../../../claude/global.md#tests); a missing test is a finding only under that rule.
- A defect goes back to the owning agent via SendMessage, with one re-review per fix round.
  The re-review covers only the fix commits and the given findings; a new finding outside them goes to the scratchpad.
  After two rounds the lead rules on what stays open. Carry its class into that agent's next prompt.

## Landing

One protocol for a run branch and a programme lane alike.

1. Pin the base, dry-run with `git merge-tree --write-tree`, and rebase the branch onto the pin. It signals a conflict by exit 1, not by its output.
2. Re-gate. A rebase that brings a critical change needs the full gate; any other runs the lint stage. Where the repository runs CI on branch pushes, push the rebased branch and land the commit CI passed. A branch pushed before the rebase pushes under a new name. That run replaces the local re-gate. A programme lane's range passes `check-plan.sh --ticks <pin>`.
3. Apply the review's confirmed findings.
4. Push `<branch>:<base>` from the branch's worktree, then SendMessage `landed` to each live peer. The main checkout follows with `pull --ff-only` when no peer shares it.
5. A rejected push means the base moved: re-pin, rebase, re-gate, retry once, then stop.
6. Remove the worktree with plain `worktree remove`. Delete the branch with `-d`. If it refuses and `git cherry <base> <branch>` prints no `+` line, note the sha and use `-D`. Refused cleanup goes to the owner as a `! <command>` line in the handoff. The last landing deletes the job.

## Git hazards

`git-guard.sh` blocks force-push, skipped hooks, discarding uncommitted work and hook or autostash overrides. Its header lists every form; its message names the alternative. A checkout or restore passes only on plain paths below the cwd. A commit passes where the guard can place it: the cwd, a literal `git -C <path>`, or literal `cd` steps earlier in its `&&` chain. [claude/settings.json](../../../claude/settings.json) denies the plain spelling of force-push, `push --no-verify` and `reset --hard`. It also denies `checkout -- .`, `restore .`, `clean -fd`, mutating `stash` and the rows below. `git -C`, reordered flags and other spellings pass those rules, so use the alternative in any spelling:

| Denied | Use instead |
| --- | --- |
| `gc --prune=now` | plain `gc` |
| `update-ref refs/heads/<b>` | rebase and `merge --ff-only` |
| `rebase --update-refs` | land one branch at a time |
| `branch -D main` | `branch -d`; note the sha first |

- Never clear another session's worktree or `index.lock`; staleness cannot be proven. Report and stop.
- `git reflog show <branch>` is the undo ledger.
