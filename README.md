# handbook

## Journeys

Gather a runbook's Prerequisites before step 1, so nothing is discovered mid-run.

| Journey            | Follow                                                                                                                                                                 | Done when                                                                    |
| ------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| New dev machine    | [dev-machine.md](guides/dev-machine.md)                                                                                                                                | [Verify](guides/dev-machine.md#verify) passes                                |
| New project        | [new-project.md](guides/new-project.md)                                                                                                                                | [Verify](guides/new-project.md#verify) passes                                |
| Fresh server       | [provision-server.md](guides/provision-server.md), which says where an IPv6-only box runs [ipv6-only-vps.md](guides/ipv6-only-vps.md)                                  | [Verify](guides/provision-server.md#verify) passes                           |
| Deploy             | [deploy.md](guides/deploy.md): deploy, then [Update](guides/deploy.md#update) or [Roll back](guides/deploy.md#roll-back)                                               | [Verify](guides/deploy.md#verify) passes                                     |
| Backup and restore | [backup-restore.md](guides/backup-restore.md): the [Daily backup](guides/backup-restore.md#daily-backup), and [Restore](guides/backup-restore.md#restore) on data loss | The quarterly [Restore drill](guides/backup-restore.md#restore-drill) passes |
| Postgres upgrade   | [postgres-upgrade.md](guides/postgres-upgrade.md)                                                                                                                      | The app runs on the new major version                                        |
| Maintenance        | [maintenance.md](guides/maintenance.md), every four weeks                                                                                                                       | Every check shows its expected result                                        |
| Monitoring         | [monitoring.md](guides/monitoring.md)                                                                                                                                  | [Verify](guides/monitoring.md#verify) passes                                 |

A web app on a fresh server chains Fresh server, Deploy (which schedules the backup), then Monitoring.

## Dev machine

| File                                                                                           | Description                                                                                                       |
| ---------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| [guides/dev-machine.md](guides/dev-machine.md)                                                 | Set up a dev machine with `setup-dev-machine.sh`                                                                  |
| [scripts/setup-dev-machine.sh](scripts/setup-dev-machine.sh)                                   | Check a dev machine against the handbook, then install, update and configure what differs; `--check` reports only |
| [install.sh](install.sh)                                                                       | Dotfiles entrypoint; runs `scripts/install-dotfiles.sh`                                                           |
| [scripts/install-dotfiles.sh](scripts/install-dotfiles.sh)                                     | Symlink shell and Claude config on a dev machine; `--check` lists the links, `--status` what a run would change   |
| [dotfiles/.bash_aliases](dotfiles/.bash_aliases)                                               | Shell aliases (git, make, pnpm), editor, history tuning, git prompt                                               |
| [dotfiles/.inputrc](dotfiles/.inputrc)                                                         | Readline: prefix history search on Up/Down, case-insensitive completion                                           |
| [dotfiles/gitignore-global](dotfiles/gitignore-global)                                         | Global git ignore: OS, editor and tooling junk, env files, logs, Claude runtime state                            |
| [dotfiles/.tmux.conf](dotfiles/.tmux.conf)                                                     | tmux defaults for remote work (mouse, scrollback, escape-time); Catppuccin Mocha colours                          |
| [dotfiles/nvim/init.lua](dotfiles/nvim/init.lua)                                               | Neovim config, described in [guides/neovim.md](guides/neovim.md)                                                  |
| [dotfiles/ptyxis/catppuccin-mocha-grey.palette](dotfiles/ptyxis/catppuccin-mocha-grey.palette) | Ptyxis palette: Catppuccin Mocha with a darker, less blue background, as in Neovim and tmux                       |
| [dotfiles/nvim/cheatsheet.md](dotfiles/nvim/cheatsheet.md)                                     | Keys being learned, shown in a Neovim side float                                                                  |
| [dotfiles/nvim/nvim-pack-lock.json](dotfiles/nvim/nvim-pack-lock.json)                         | Neovim plugin revisions `vim.pack` installs and pins                                                              |
| [dotfiles/nvim/parsers.txt](dotfiles/nvim/parsers.txt)                                         | Tree-sitter parsers init.lua and setup-dev-machine.sh install                                                     |
| [templates/ssh_config](templates/ssh_config)                                                   | `~/.ssh/config` defaults: agent, keep-alive, hashed known_hosts                                                   |
| [guides/neovim.md](guides/neovim.md)                                                           | Neovim for prose and code: plugins, language servers, keys                                                        |
| [scripts/report-repo-status.sh](scripts/report-repo-status.sh)                                 | Repos under `~/r` with unpushed, uncommitted or stashed work, leftover plans and lanes, template drift; `repo-status` |

## Project

| File                                                             | Description                                                                                             |
| ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| [guides/new-project.md](guides/new-project.md)                   | Set up a new project repository                                                                         |
| [reference/stack-conventions.md](reference/stack-conventions.md) | Node/TypeScript, React, Python, Go conventions                                                          |
| [templates/Makefile](templates/Makefile)                         | Full-stack Makefile (dev, prod, checks, release)                                                        |
| [templates/make-help.awk](templates/make-help.awk)               | Renders `make help` by target class; `scripts/make-help.awk`                                            |
| [templates/setup-dev-tools.sh](templates/setup-dev-tools.sh)     | Dev tool setup script skeleton (Go, Node/pnpm, Python/uv blocks)                                        |
| [templates/devcontainer.json](templates/devcontainer.json)       | Dev Container config with commented feature blocks per stack                                            |
| [templates/.editorconfig](templates/.editorconfig)               | EditorConfig for consistent formatting (Go tabs, JS/TS 2-space)                                         |
| [templates/.gitignore](templates/.gitignore)                     | Universal .gitignore (OS, IDE, env, build artifacts, logs, Claude local settings)                       |
| [templates/vscode-settings.json](templates/vscode-settings.json) | VS Code workspace settings for consistent formatting                                                    |
| [templates/claude-settings.json](templates/claude-settings.json) | Claude Code project settings: no Claude attribution, and a hook formats each edited Go or frontend file; `.claude/settings.json`   |
| [templates/docker-compose.yml](templates/docker-compose.yml)     | Compose starter (local dev, no TLS)                                                                     |
| [templates/Dockerfile.python](templates/Dockerfile.python)       | Python (uv) backend image with a HEALTHCHECK; copied as `backend/Dockerfile`                            |
| [templates/Dockerfile.go](templates/Dockerfile.go)               | Go backend image: static binary on Alpine with a HEALTHCHECK; copied as `backend/Dockerfile`            |
| [templates/.dockerignore](templates/.dockerignore)               | Build-context excludes: VCS, secrets, host toolchains, tests, docs                                      |
| [templates/.env.example](templates/.env.example)                 | Standard env vars for Docker Compose templates                                                          |
| [templates/ci.yml](templates/ci.yml)                             | GitHub Actions CI workflow (Go, Node, Python, integration, security scans, upgrade path, restore drill) |
| [templates/release.yml](templates/release.yml)                   | GitHub Actions release workflow: a vX.Y.Z tag pushes the app images to GHCR                             |
| [templates/golangci.yml](templates/golangci.yml)                 | golangci-lint v2 config: security linters, package-boundary guard, goimports                                       |
| [templates/pyproject-tools.toml](templates/pyproject-tools.toml) | Python lint, type, test and uv config; appended to `backend/pyproject.toml` |
| [templates/test_structure.py](templates/test_structure.py) | Python structure test: module line cap and name length; copied to `backend/tests/` |
| [templates/oxlintrc.json](templates/oxlintrc.json) | oxlint rule set: categories, type-aware rules, caps, shared-folder imports; copied to `frontend/.oxlintrc.json` |
| [templates/frontend-structure.test.ts](templates/frontend-structure.test.ts) | React structure test: no feature imports a sibling feature; copied to `frontend/src/test/` |
| [templates/pre-push.sh](templates/pre-push.sh) | git pre-push hook: runs `make check` before a push to main or a release branch, unless a clean-tree run stamped the commit; linked by `make hooks` |
| [templates/areas](templates/areas) | Path map of the check areas `make check` and CI read; `scripts/areas` |
| [templates/changed-areas.sh](templates/changed-areas.sh) | Prints the areas of `scripts/areas` a change touches; `scripts/changed-areas.sh` |
| [templates/dependabot.yml](templates/dependabot.yml)             | Dependabot config (monthly, one grouped PR per ecosystem)                                               |

## Server

| File                                                                     | Description                                                                                                                       |
| ------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------- |
| [guides/provision-server.md](guides/provision-server.md)                 | Provision & harden a new VPS                                                                                                      |
| [guides/ipv6-only-vps.md](guides/ipv6-only-vps.md)                       | IPv6-only VPS (DNS64/NAT64, Docker)                                                                                               |
| [guides/deploy.md](guides/deploy.md)                                     | Deploy a web app with TLS and a reverse proxy; update and roll back                                                               |
| [guides/backup-restore.md](guides/backup-restore.md)                     | PostgreSQL backup, restore and the quarterly restore drill                                                                        |
| [guides/postgres-upgrade.md](guides/postgres-upgrade.md)                 | PostgreSQL major upgrade onto a fresh volume                                                                                      |
| [guides/monitoring.md](guides/monitoring.md)                             | External monitoring (Better Stack)                                                                                                |
| [guides/host-report.md](guides/host-report.md)                           | Read-only host report over SSH: a forced-command key and one exact sudo rule                                                      |
| [guides/maintenance.md](guides/maintenance.md)                           | Server maintenance: four-weekly checklist, OOM diagnosis                                                                              |
| [reference/postgresql.md](reference/postgresql.md)                       | PostgreSQL: connecting through the container, golang-migrate migrations                                                           |
| [reference/linux-services.md](reference/linux-services.md)               | Linux services: command sharp edges and resource-usage thresholds                                                                 |
| [reference/netcup.md](reference/netcup.md)                               | netcup server API: auth, firewall model, endpoints, snapshots                                                            |
| [scripts/setup-server.sh](scripts/setup-server.sh)                       | Provision a fresh Debian/Ubuntu VPS (user, SSH, swap, sysstat, UFW, Docker); reruns on a set-up host                             |
| [templates/prod-init.sh](templates/prod-init.sh)                         | Production deploy and update: pin and downgrade guard, backup, health poll                                                        |
| [templates/backup-postgres.sh](templates/backup-postgres.sh)             | Verified, retained PostgreSQL backups for a Compose stack (cron)                                                                  |
| [scripts/host-audit.sh](scripts/host-audit.sh)                           | Read-only audit of the state `setup-server.sh` leaves: one ok/FAIL/note line per check                                            |
| [scripts/report-health.sh](scripts/report-health.sh)                     | Daily dead-man health ping: built-in and drop-in checks, `--check-only` prints one line per check                                |
| [scripts/netcup.sh](scripts/netcup.sh)                                   | netcup server API from the laptop: login, servers, firewall policies, snapshots                                                   |
| [templates/netcup-firewall-web.json](templates/netcup-firewall-web.json) | netcup firewall policy for a web server: inbound SSH, HTTP, HTTPS, HTTP/3, NTP and DNS64 replies                                  |
| [templates/netcup-firewall-ssh.json](templates/netcup-firewall-ssh.json) | netcup firewall policy for an SSH-only host: inbound SSH, NTP and DNS64 replies                                                   |
| [templates/docker-compose.prod.yml](templates/docker-compose.prod.yml)   | Production Compose with the Caddy edge image: automatic TLS, pinned registry images, healthchecks, resource limits                |
| [templates/Caddyfile](templates/Caddyfile)                               | Caddy site config: www redirect, security headers, API proxy, SPA fallback and cache headers; copied as `reverse-proxy/Caddyfile` |
| [templates/Dockerfile.edge](templates/Dockerfile.edge)                   | Edge image: Caddy with the Caddyfile and the pnpm-built SPA baked in, with a HEALTHCHECK; copied as `reverse-proxy/Dockerfile`    |
| [templates/edge.dockerignore](templates/edge.dockerignore)               | Allowlist for the edge image's repo-root build context; copied as `reverse-proxy/Dockerfile.dockerignore`                         |
| [templates/Dockerfile.migrate](templates/Dockerfile.migrate) | Release-tagged golang-migrate image with the project's migrations; copied as `database/Dockerfile` |

## Agents

| File                                                                             | Description                                                                                                       |
| -------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| [guides/unattended-agents.md](guides/unattended-agents.md)                       | Unattended agent runs                                                                                             |
| [claude/global.md](claude/global.md)                                             | Global Claude instructions, linked as `~/.claude/CLAUDE.md`                                                       |
| [claude/settings.json](claude/settings.json)                                     | Claude settings; enables the `nico` plugin                                                                        |
| [claude/statusline.sh](claude/statusline.sh)                                     | Status line script                                                                                                |
| [plugin/.claude-plugin/plugin.json](plugin/.claude-plugin/plugin.json)           | Manifest of the `nico` plugin: skills, agent, hooks and theme                                                     |
| [plugin/.claude-plugin/marketplace.json](plugin/.claude-plugin/marketplace.json) | Local marketplace listing the plugin, loaded in place                                                             |
| [plugin/hooks/hooks.json](plugin/hooks/hooks.json)                               | Plugin hooks: git guard, Python check, denial log                                     |
| [plugin/skills/](plugin/skills/)                                                 | Shared skills, one folder each, described by its frontmatter                                                      |
| [plugin/agents/web-researcher.md](plugin/agents/web-researcher.md)               | Web research agent, `nico:web-researcher`                                                                         |
| [plugin/agents/verifier.md](plugin/agents/verifier.md)                            | Sonnet agent for verify, refute and mechanical work, `nico:verifier`                     |
| [plugin/themes/catppuccin.json](plugin/themes/catppuccin.json)                   | Claude Code theme `custom:nico:catppuccin`: `dark-ansi` with a selection that keeps every palette colour readable |
| [plugin/scripts/git-guard.sh](plugin/scripts/git-guard.sh)                       | PreToolUse hook that blocks force pushes, skipped hooks, discarded work and commits without a gitleaks hook |
| [plugin/git-template/hooks/pre-commit](plugin/git-template/hooks/pre-commit) | Git pre-commit hook that scans the staged diff with gitleaks; `install.sh` sets its folder as `init.templateDir` |
| [plugin/scripts/py-check.sh](plugin/scripts/py-check.sh)                         | Hook that formats and checks Python with the project's ruff and ty after each Edit/Write, and checks dirty files when a turn ends |

## Handbook upkeep

| File                                                                     | Description                                                                                                                        |
| ------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------- |
| [AGENTS.md](AGENTS.md)                                                   | Repo agent rules                                                                                                                   |
| `.claude/rules/`                                                         | Per-directory conventions, loaded by path                                                                                          |
| [scripts/check-repo.sh](scripts/check-repo.sh)                           | Repo self-check; `make check-repo`; `make check` adds the changed areas' fixture tests, `make check-all` every test but `test-dockerfiles` and `test-md-to-pdf`                |
| [scripts/report-pins.sh](scripts/report-pins.sh) | Every pinned version against its latest release, action SHAs against their tags; `make pins` |
| [scripts/areas](scripts/areas) | The handbook's path map: which fixture tests `make check` and CI run for a change |
| [plugin/scripts/check-docs.sh](plugin/scripts/check-docs.sh)             | Sentence cap and history-word scan for Markdown paths; `check-repo.sh` calls it                                                      |
| [plugin/scripts/check-plan.sh](plugin/scripts/check-plan.sh) | Plan skeleton check for `docs/plans` files; `check-repo.sh` calls it. `--ticks <base>` holds a programme lane's range to its own box ticks |
| [scripts/test-changed-areas.sh](scripts/test-changed-areas.sh) | Fixture test for `changed-areas.sh` and the `areas` template |
| [scripts/test-check-docs.sh](scripts/test-check-docs.sh)                 | Fixture test for `check-docs.sh`                                                                                                   |
| [scripts/test-check-plan.sh](scripts/test-check-plan.sh) | Fixture test for `check-plan.sh` |
| [scripts/test-git-guard.sh](scripts/test-git-guard.sh)                   | Fixture test for `git-guard.sh` and the gitleaks pre-commit hook |
| [scripts/test-pre-push.sh](scripts/test-pre-push.sh) | Fixture test for the `pre-push.sh` template and the Makefile's check stamp |
| [scripts/test-py-check.sh](scripts/test-py-check.sh)                     | Fixture test for `py-check.sh`                                                                                                     |
| [scripts/test-check-prose.sh](scripts/test-check-prose.sh)               | Fixture test for the book skill's `check-prose.sh` and `check-terms.sh` and the deutsch skill's `check-deutsch.sh`                                                       |
| [scripts/test-report-health.sh](scripts/test-report-health.sh)           | Fixture test for `report-health.sh`                                                                                                |
| [scripts/test-report-repo-status.sh](scripts/test-report-repo-status.sh) | Fixture test for `report-repo-status.sh`                                                                                           |
| [scripts/test-setup-dev-machine.sh](scripts/test-setup-dev-machine.sh)   | Fixture test for `setup-dev-machine.sh`                                                                                            |
| [scripts/test-md-to-pdf.sh](scripts/test-md-to-pdf.sh) | Prints a fixture book and a single-file book with the book skill's `md-to-pdf.sh` and checks their contents pages; needs pandoc, Chromium and poppler-utils |
| [scripts/test-dockerfiles.sh](scripts/test-dockerfiles.sh)               | Builds the Dockerfile templates against stub apps until healthy, then probes the edge image's SPA routes; needs Docker and network |
| [scripts/lib/test-harness.sh](scripts/lib/test-harness.sh)               | Shared setup and verdict the fixture tests source                                                                                  |
| [scripts/lib/host-config.sh](scripts/lib/host-config.sh) | Recorded host Configuration: key patterns, parser and shared defaults; `setup-server.sh` and `host-audit.sh` source it |
| [scripts/lib/template-fill.sh](scripts/lib/template-fill.sh) | The new-project placeholder fill with stub values; `test-dockerfiles.sh` and the `rows` stage of `check-repo.sh` source it |

## License

MIT — see [LICENSE](LICENSE).
