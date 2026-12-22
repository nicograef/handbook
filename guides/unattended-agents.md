# Unattended Agent Runs

Set up Claude Code so a long session never stops on an unanswered prompt, and resumes after a limit.
Applies to an [implement-plan](../plugin/skills/implement-plan/SKILL.md) run, a distill or a migration.

## Prerequisites

- Claude Code v2.1.336 or later (`claude --version`).
- `~/.claude/settings.json` is this repo's [claude/settings.json](../claude/settings.json), which enables the `nico` plugin.
- A claude.ai subscription login, for automatic continue at a usage limit.

## Choose the posture

Source: [Permission modes](https://code.claude.com/docs/en/permission-modes).

| Posture | Mode | Stops on | Use for |
| --- | --- | --- | --- |
| Attended | `auto` | A classifier pause after 3 consecutive or 20 total blocks, both fixed | Normal interactive work |
| Unattended | `auto`, denying instead of prompting | 20 classifier blocks or safety-check refusals in a row, which end the turn | Whole-plan runs, migrations |
| Pipeline | `dontAsk` | Nothing: it denies what would prompt | CI, scripted runs |

- A `-p` run without `--permission-prompt-tool` never pauses; a blocked action does not run, and Claude keeps working.
- Denying instead of prompting also removes the question tool. Settle open forks with `/nico:decide` in an attended session first.

## Describe your infrastructure to the classifier

Fill `autoMode.environment` in [claude/settings.json](../claude/settings.json) with your source-control org, repo visibility, trusted hosts and sensitive paths.
Source: [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config).

- The classifier reads it from `~/.claude/settings.json`, managed settings and `--settings`, never from a repo's `.claude/settings.json`.
- Keep `"$defaults"` in the array; the built-in entries splice in at its position. Omitting it discards them.
- An `ask` rule prompts even in `auto` mode, and the classifier cannot approve a matching command.

Expected: `claude auto-mode config` lists your entries, as Verify checks.

## Start the run

Start the session from the repo on the host:

```bash
systemd-inhibit --what=idle:sleep env CLAUDE_CODE_RETRY_WATCHDOG=1 CLAUDE_CODE_RETRY_WATCHDOG_MAX_SUBAGENT_MODEL_LIMIT_WAIT_MS=3600000 claude --permission-mode auto --settings '{"permissions":{"denyInsteadOfPrompting":true}}'
```

Expected: Claude Code starts in auto mode. A command matching an `ask` rule returns a denial, never a prompt.

- `systemd-inhibit` keeps the machine awake; GNOME suspends after 30 idle minutes on battery.
- `CLAUDE_CODE_RETRY_WATCHDOG=1` retries `429` and `529` capacity errors indefinitely.
- It retries server errors, timeouts and dropped connections up to 300 times.
- It also waits out session and weekly usage limits. The second variable fails a subagent whose model limit resets over an hour away.
- A `429` for a spend limit or exhausted usage credits still fails at once. Source: [Environment variables](https://code.claude.com/docs/en/env-vars).
- Set it on the command line, not in settings, so attended sessions keep failing fast.
- Rules match the usual command form only: `Bash(git push *)` misses `git -C . push`.
- The plugin's git guard stops ordinary spellings of force pushes, skipped hooks and discarded work. Aliases, scripts and unusual spellings stay outside it.
- The secret scan is a git pre-commit hook, [plugin/git-template/hooks/pre-commit](../plugin/git-template/hooks/pre-commit). New repos and clones get it from `init.templateDir`; `git init --template` adds it to an existing repo and replaces no hook.
- The guard blocks a commit in a repo without that hook and names the install command. It only notes a repo hidden behind a variable.
- Git runs no pre-commit hook on a cherry-pick, rebase or clean merge.
- The backstop is push-time scanning: the `secrets` job of [templates/ci.yml](../templates/ci.yml) runs gitleaks on every push.
- The guard fails closed. While it is missing, every Bash call is blocked; while it crashes, every call that names git is.
- The settings turn off `includeGitInstructions`, which also drops the gitStatus snapshot from the session context.

## Let an open session wait out a usage limit

A claude.ai usage limit mid-task makes an open interactive session wait and continue after the reset.
Limits and exclusions: [Wait for a usage limit to reset](https://code.claude.com/docs/en/interactive-mode#wait-for-a-usage-limit-to-reset).

Leave the terminal open. Expected: the conversation records `Usage limit reset · Continuing automatically`.

## Verify

```bash
claude auto-mode config | jq -e '.environment | any(startswith("Source control"))'   # → true
jq -e '.autoMode.environment | index("$defaults") == 0' ~/.claude/settings.json      # → true
claude plugin list --json | jq -e 'any(.id == "nico@handbook" and .enabled)'        # → true
```

## Troubleshooting

Committed work survives every stop; the session does not. The messages are listed on [Errors](https://code.claude.com/docs/en/errors).

| Symptom | Recovery |
| --- | --- |
| `You've hit your session limit` or `weekly limit`, session still open | [Wait out the limit](#let-an-open-session-wait-out-a-usage-limit) |
| `Repeated 529 Overloaded errors` or `Request rejected (429)` ended the run | Restart it with `CLAUDE_CODE_RETRY_WATCHDOG=1`, then [resume from the last commit](../plugin/skills/implement-plan/SKILL.md#resume) |
| The run stalled on a denial | Read `~/.claude/denials.log`: the [`PermissionDenied`](https://code.claude.com/docs/en/hooks#permissiondenied) hook in [plugin/hooks/hooks.json](../plugin/hooks/hooks.json) appends one JSON line per classifier denial. Deny rules, denied `ask` rules and git-guard blocks show only in the conversation. Add a trusted repo or host to `autoMode.environment`; add a routine action to `autoMode.allow`, which keeps `"$defaults"` |
| Any other limit or API error stopped the run | [Respond per error kind](../plugin/skills/implement-plan/lead.md#failures), then [resume from the last commit](../plugin/skills/implement-plan/SKILL.md#resume) |
