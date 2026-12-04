# Plan: Project scaffolding, dev machine and dotfiles

> Source PRD: n/a

## Goal

- Close the release and production holes in the templates.
- Make the dev-machine script, guides and dotfiles say what is true.
- Add one per-row render check and a workflow lint, and trim template residue.
- Landing order: after rules (step 1). Phase A (phases 1-7) runs in step 3 beside code-gates, after harness. Phase B (phases 8-17) runs in step 4, after code-gates and ops land.

## Architectural decisions

- X9: probe P1 (step 0) routes the browser change. Success lands SC-C5 here and its `env` lines in harness. Failure drops phase 6; skills lands S-C3.
- X46: G-C14 merges into SC-C12, one `dotfiles/gitignore-global` edit. The 12 `**/.claude/` entries move, not copy.
- Consequence of X46: the repo `.gitignore` then holds only `.playwright-mcp/`, which the global file covers. The file is deleted.
- X57: SC-C11 lands after ops' OP-C1 and builds the migrate image too.
- X58: SC-C23 ships without a `*.py` format-hook arm; `py-check.sh` formats Python.
- SC-C13 needs one fill function: it moves into a new `scripts/lib/template-fill.sh`, sourced by `scripts/test-dockerfiles.sh` and the `rows` stage.

## Inventory

Owned files: `guides/new-project.md`, `guides/dev-machine.md`, `guides/neovim.md`, `templates/{docker-compose.yml,.env.example,Dockerfile.edge,dependabot.yml,.gitignore,make-help.awk,claude-settings.json,edge.dockerignore,.dockerignore,.editorconfig,ssh_config}`, `scripts/test-dockerfiles.sh`, `scripts/setup-dev-machine.sh` and its test, `scripts/report-repo-status.sh` and its test, `scripts/install-dotfiles.sh`, `dotfiles/**`, repo `.gitignore`.

Shared files this plan edits, each only as the allocation allows:

- `scripts/check-repo.sh` (rules): contract 8 deletion (phase 2), the `LANG_ALLOW` entry for the cheat sheet (phase 3), new `rows` stage (phase 14).
- `templates/Makefile`, `templates/ci.yml` (code-gates): non-stack blocks only, after code-gates.
- `templates/setup-dev-tools.sh` (code-gates): `warn` and `YELLOW` deletion, after code-gates.
- `templates/Dockerfile.go`, `templates/Dockerfile.python` (code-gates): line 1, and the Go download layer.
- `.github/workflows/check.yml` (rules): the pinned actionlint step, after rules' G-C2.
- `README.md` (rules): only rows of files a phase adds, deletes or makes false.
- `~/.claude/rules/machine.md` (rules): one line, line 4, only under CP-F1 (a).

Changes other plans make in owned files:

- `guides/new-project.md` — OP-C1 copy-step clause lands from ops.
- `guides/new-project.md` — stack-step clauses land from code-gates: PY-C1 (with SC-C17), PY-C4, PY-C12, TS-C1, TS-C3, TS-C7, TS-C9, TS-C19 (with SC-C8 part 3), GO-C8 (with SC-C16), GO-C9, GO-C21, CP-C3, CP-C14 `FILES` half, SC-C8 part 1, RG-C4 guide line (RG-F1 a).
- `scripts/install-dotfiles.sh` — the `agent-bus.sh` and `check-agents.sh` link lines land from orchestration (O-C7, O-C2).
- `scripts/test-dockerfiles.sh` — `stub_edge` (TS-C9) and `stub_python` (PY-C12) land from code-gates.
- `templates/Dockerfile.edge` — the frontend `COPY` line (TS-C9) lands from code-gates.
- `scripts/test-*.sh` headers and the EXIT-trap verdict land from rules (G-C26, RG-C19).

## Open questions / Risks

Owner forks:

| id | question | options and consequences | recommendation | waits |
| --- | --- | --- | --- | --- |
| SC-F2 (SC-C27) | Dev Compose template Postgres-only, deleting the `app` placeholder and `db` target? | (a) yes, about -30 lines; React rows lose `up`, `down`, `logs`; `make up` starts real Postgres. (b) keep the `sleep infinity` placeholder; every copying repo keeps rewriting it. | (a) | phase 10 |
| SC-F3 | Debian dev hosts on snaps too, deleting the tarball installers? | (a) one install path, about -370 lines; snapd on dev servers; needs a headless classic-snap probe. (b) keep tarballs with SC-C29's true reason. | (b) until a Debian dev host exists | phase 3 |
| CP-F1 (CP-C11) | Unchecked stack rules load via a path-scoped user rule file? | (a) `claude/rules/stack.md` linked into `~/.claude/rules/` after code-gates' probe; installer and machine.md change. (b) stack-conventions stays on demand; phase 17 is void. | (b) | phase 17 |
| SC-F1 | Project CI jobs call their stack's make gate? Decided before code-gates starts. | (a) one command list; ci.yml shrinks 45-100 lines. (b) two lists. Either way code-gates reshapes ci.yml before phase B. | (a) | phases 8, 13, 14 rebase on its ci.yml |

Before the run, phases 3, 6, 10 and 17 keep only the ruled branch's bullets and criteria. Under CP-F1 (b), phase 17 is deleted. An unticked branch would block the plan's deletion.

Probes:

- P1 (allocation step 0) gates phase 6. Phase 6 states both outcomes.
- The SC-C26 read-scope probe gates phase 5. Adding scopes needs a browser approval, so the owner runs it. Phase 5 commits either way.

Design risk:

- `scripts/test-dockerfiles.sh` serves the edge stub on `http://localhost`, so busybox `wget` meets no 308 there. The zombie assertion may then miss the leak. Phase 9's second criterion checks this; if the old probe stays clean, the stub needs a redirecting site address.

Change ids left out: none.

## Phase 1: Dotfiles and installer

**Depends on**: none (lands in step 3, after rules and harness)

### Context

- Ids: SC-C25, SC-C12 (absorbs G-C14), G-C29.
- `dotfiles/.bash_aliases` — the `alias update=` line.
- `dotfiles/gitignore-global` — holds `.env.local` and `**/.claude/.cc-writes/` only.
- `.gitignore` — the 12 `**/.claude/` entries and `.playwright-mcp/`.
- `scripts/install-dotfiles.sh` — header steps 1 and 2; the stale-link loop `for dest in "$HOME"/.claude/* "$HOME"/.agents/*`.
- Evidence: `settings.local.json` unignored in 5 of 7 repos; the sweep reads 2 of the 6 directories `LINKS` writes.

### What to build

- `update` becomes a function. When `/etc/handbook-role` reads `prod`, it prints "production: follow guides/maintenance.md" and returns 1. Elsewhere it runs the same four apt commands.
- `dotfiles/gitignore-global` gains `.env`, `.env.*`, `!.env.example`, `*.log`, `.playwright-mcp/` and the 12 `**/.claude/` entries from `.gitignore`. `.env.local` goes.
- The repo `.gitignore` is deleted.
- The stale-link sweep reads the parent directory of every `LINKS` destination. It still removes only links into this repo whose target is gone.
- Header step 1 ends "both plugin manifests carry a name". Header step 2's last sentence reads "Removes links in each link's directory that point into this repo at a file that is gone."
- No clone-path preflight.

### Acceptance criteria

- [ ] `bash -n dotfiles/.bash_aliases && grep -c handbook-role dotfiles/.bash_aliases` prints 1.
- [ ] `d=$(mktemp -d) && git -C "$d" init -q && git -C "$d" -c core.excludesFile="$PWD/dotfiles/gitignore-global" check-ignore --no-index .claude/settings.local.json .claude/worktrees/x .env a.log .playwright-mcp/` prints all 5 paths.
- [ ] The same call on `.env.example` exits 1.
- [ ] `test ! -e .gitignore && grep -c '^\*\*/\.claude/' dotfiles/gitignore-global` prints 13.
- [ ] `d=$(mktemp -d) && mkdir -p "$d/.local/bin" && ln -s "$PWD/scripts/gone.sh" "$d/.local/bin/gone" && HOME="$d" scripts/install-dotfiles.sh --status | grep -c 'stale link ~/.local/bin/gone'` prints 1.
- [ ] Gate: `make check test` passes.

## Phase 2: One Neovim install path

**Depends on**: none (lands in step 3, after rules and harness)

### Context

- Ids: SC-C21 (absorbs RG-C33).
- `guides/neovim.md` — the paragraph "On a dev machine, …", `## Prerequisites`, `## Steps` (Steps 1-4), the Go row of the server table.
- `scripts/setup-dev-machine.sh` — the comment "guides/neovim.md repeats these two lists for servers…", the comments "guides/neovim.md's install step…" and "guides/neovim.md's marksman step…", `ITEMS`.
- `scripts/test-setup-dev-machine.sh` — the fixed-machine scenarios.
- `scripts/check-repo.sh — check_contracts()` — item 8 "guides/neovim.md installs the servers and uv tools…". `LANG_ALLOW` keeps "guides/neovim.md" for the umlaut section.
- `dotfiles/nvim/init.lua` — line 1 "Install and use: guides/neovim.md."; the comment "Server binaries live outside Neovim (guides/neovim.md)".
- `guides/dev-machine.md` — `## Update`.
- `README.md` — the `guides/neovim.md` row's "the install steps for servers".
- Evidence: no step installs gopls; contract 8 held two equal lists that both missed it; about -45 guide lines.

### What to build

- `guides/neovim.md`: one line replaces the "On a dev machine" paragraph, Prerequisites and Steps 1-3:

  ```text
  `setup-dev-machine.sh` installs Neovim, the language servers, `xclip` and a Nerd Font: [dev-machine.md](dev-machine.md).
  ```

- Step 4 becomes the section `## Update plugins`, same text and commands.
- The server table's Go row reads `gopls`.
- The script gains `GO_TOOLS=(golang.org/x/tools/gopls)` and an item that runs `go install <tool>@latest` as the user.
- The three neovim.md comments in the script go or drop their neovim.md reference.
- Contract 8 goes; later contracts renumber in this commit. The `## contracts:` help line drops its neovim.md clause if rules' G-C32 left one.
- init.lua line 1 reads "Install: guides/dev-machine.md. Use: guides/neovim.md."
- The init.lua server comment points to `guides/dev-machine.md`.
- `guides/dev-machine.md` `## Update` gains: `The script keeps the Neovim plugins at the lockfile; [Update plugins](neovim.md#update-plugins) moves the lockfile.`
- README's neovim.md row drops "; the install steps for servers".

### Acceptance criteria

- [ ] `scripts/test-setup-dev-machine.sh` passes with the gopls item.
- [ ] `grep -c "neovim.md installs\|neovim.md's\|neovim.md repeats" scripts/check-repo.sh scripts/setup-dev-machine.sh` prints 0 for both files.
- [ ] `grep -c 'Install: guides/dev-machine.md' dotfiles/nvim/init.lua` prints 1.
- [ ] `grep -cE '^## (Prerequisites|Steps)$' guides/neovim.md` prints 0, and `grep -c '^## Update plugins$' guides/neovim.md` prints 1.
- [ ] `grep -c 'install steps for servers' README.md` prints 0.
- [ ] Gate: `make check test` passes.

## Phase 3: Dev-machine corrections

**Depends on**: 1, 2; SC-F3

### Context

- Ids: SC-C22 (items 1, 3, 4, 5, 6 and item 7's fixture half), SC-C29, SC-C33.
- `dotfiles/.bash_aliases` — the EDITOR line above the PATH loop.
- `guides/dev-machine.md` — `## Update` first sentence, the Verify comment "every line starts with ok", `## Troubleshooting`.
- `scripts/setup-dev-machine.sh` — header "Debian has no snap, so Node comes from…"; `check_aptnvim()` message "apt neovim duplicates the managed tarball nvim"; the comment "Removing a package the user may have installed asks, --yes included."
- `scripts/test-setup-dev-machine.sh` — the scenario list.
- `dotfiles/nvim/init.lua` — `vim.o.timeoutlen` comment "which-key opens after 300 ms instead of 1 s".
- `dotfiles/nvim/cheatsheet.md` — the `^`, `{`, `}` lines.
- `scripts/check-repo.sh` — `LANG_ALLOW`.
- Evidence: an SSH login on Debian gets nano (repro); snapd ships in Debian trixie; the 5 Troubleshooting rows each repeat a line the script prints.

### What to build

- The EDITOR line moves below the PATH loop.
- dev-machine.md Update, first sentence becomes: "Rerun the script to update the tools it installs. Unattended upgrades update the rest; Docker gets only their security fixes."
- dev-machine.md Verify comment expects "every item row starts with ok".
- dev-machine.md `## Troubleshooting` goes.
- The fix-loop comment becomes: "Removing an apt neovim or nodejs asks, --yes included; an apt gitleaks goes unasked once the release gitleaks runs."
- init.lua comment: "an ambiguous mapping resolves after 300 ms".
- The cheat sheet lists the keys `_`, O-umlaut, A-umlaut where it lists `^`, `{`, `}`.
- `scripts/check-repo.sh` `LANG_ALLOW` gains `"dotfiles/nvim/cheatsheet.md"` (umlaut key names), in the same commit.
- Under SC-F3 (b):
  - Header line: "Debian ships without snapd, so Node comes from the nodejs.org tarball…"; the rest stays.
  - `check_aptnvim()` drops "tarball" from its message on Ubuntu, where no tarball nvim exists.
  - The fixture gains two states: an installed apt neovim, and a node snap on another channel.
- Under SC-F3 (a): after a headless classic-snap probe on Debian, `ITEMS` holds `snaps` on both distros. The tarball items, manifest helpers, releaser keys, `.bash_aliases` Go-tarball PATH lines and fixture scenarios 9, 10 and 12 go. No new fixture states.

### Acceptance criteria

- [ ] `awk '/^for _p in/{p=NR} /EDITOR=nvim/{e=NR} END{exit !(e>p)}' dotfiles/.bash_aliases` exits 0.
- [ ] `grep -c '## Troubleshooting' guides/dev-machine.md` prints 0, and `grep -c 'every item row starts with ok' guides/dev-machine.md` prints 1.
- [ ] `grep -c 'which-key opens' dotfiles/nvim/init.lua` prints 0, and `LC_ALL=C.UTF-8 grep -cP '^- .(_|\x{D6}|\x{C4}).' dotfiles/nvim/cheatsheet.md` prints 3.
- [ ] `scripts/check-repo.sh language` exits 0.
- [ ] `grep -c 'apt gitleaks goes unasked' scripts/setup-dev-machine.sh` prints 1.
- [ ] Under (b): `grep -c 'Debian has no snap' scripts/setup-dev-machine.sh` prints 0, and `scripts/test-setup-dev-machine.sh` passes with both new states.
- [ ] Under (a): the Debian probe output is recorded in the commit body, and `scripts/test-setup-dev-machine.sh` passes.
- [ ] Gate: `make check test` passes.

## Phase 4: Neovim formats with the project's prettier

**Depends on**: 3

### Context

- Ids: SC-C23 (minus the `*.py` hook arm, X58).
- `dotfiles/nvim/init.lua — prettier()` — calls the bare `prettier` binary.
- `guides/neovim.md` — "Elsewhere prettier formats JSON, YAML, …".
- Evidence: a quiet save rewrites a team repo's file to the global prettier's style; one team repo runs no prettier.

### What to build

- `prettier()` resolves `node_modules/.bin/prettier` upward from the buffer's directory.
- A `package.json` above the buffer without that binary: the save formats nothing.
- No `package.json` above: the global prettier runs, unsaved buffers included.
- neovim.md replaces the "Elsewhere prettier formats" line with:

  ```text
  - Elsewhere the nearest `node_modules/.bin/prettier` formats JSON, YAML, Markdown, CSS, HTML, TypeScript and JavaScript.
  - A `package.json` without prettier above the file means no formatting. Outside any Node project, the global prettier runs, unsaved buffers included.
  ```

### Acceptance criteria

- [ ] `d=$(mktemp -d) && printf '{}\n' > "$d/package.json" && printf '{"a":1}\n' > "$d/x.json" && nvim --headless -u dotfiles/nvim/init.lua "$d/x.json" +w +q && cat "$d/x.json"` prints `{"a":1}`.
- [ ] `d=$(mktemp -d) && printf '{"a":1}\n' > "$d/x.json" && nvim --headless -u dotfiles/nvim/init.lua "$d/x.json" +w +q && cat "$d/x.json"` prints `{ "a": 1 }`.
- [ ] Gate: `make check test` passes.

## Phase 5: gh token drops the key-admin scopes

**Depends on**: 6 (shared script and test); the read-scope probe below

### Context

- Ids: SC-C26.
- `scripts/setup-dev-machine.sh` — `GH_KEY_SCOPES="admin:public_key,admin:ssh_signing_key"`, `missing_scopes()`, `fix_ghauth()`, `fix_ghkeys()`.
- `scripts/test-setup-dev-machine.sh` — scenarios 5 to 5d.
- Evidence: `--check` reports WRONG without the admin scopes, so they stay on the token for good.

### What to build

- Probe first, run by the owner: with a token holding only `read:public_key` and `read:ssh_signing_key`, run `gh ssh-key list` and `gh ssh-key list --type signing`.
- Probe passes:
  - The check requires only the two read scopes.
  - `fix_ghkeys()` adds the admin scopes, uploads the keys, then runs `gh auth refresh -h github.com --remove-scopes admin:public_key,admin:ssh_signing_key`.
  - The fixture gains a read-scope-only state reported `ok`.
- Probe fails: a comment above `GH_KEY_SCOPES` names the `read:public_key` call that failed, so the admin scopes stay.
- Either way, the phase's commit body holds both probe outputs.

### Acceptance criteria

- [ ] The commit body holds both `gh ssh-key list` outputs, and `grep -cE 'remove-scopes|read:public_key' scripts/setup-dev-machine.sh` prints at least 1.
- [ ] `scripts/test-setup-dev-machine.sh` passes; after a passed probe, its read-scope-only state reports `ok`.
- [ ] Gate: `make check test` passes.

## Phase 6: A browser for the web-researcher

**Depends on**: 3; probe P1

### Context

- Ids: SC-C5 (script half; its `env` lines land in harness).
- `scripts/setup-dev-machine.sh` — `SNAPS`, `check_snaps()`, `fix_snaps()` (passes `--classic` to every snap), `DESKTOP`.
- `scripts/test-setup-dev-machine.sh` — desktop and headless scenarios.
- Evidence: 817 `browser_navigate` calls; 152 "not found at /opt/google/chrome/chrome" failures in 55 files in 10 days.

### What to build

- Read the P1 outcome from the programme's step 0 record before any edit; do not rerun the probe.
- P1 passes:
  - On a host with `DESKTOP=true`, `SNAPS` gains `chromium latest/stable`.
  - `fix_snaps()` installs chromium without `--classic`; node, go and nvim keep `--classic`.
  - The fixture asserts chromium on the desktop path and its absence on the headless path.
- P1 fails: this phase makes no change. Skills lands S-C3 instead.

### Acceptance criteria

- [ ] P1 outcome is read from the programme's step 0 record before any edit; on failure the phase closes without a commit.
- [ ] On pass: `scripts/test-setup-dev-machine.sh` passes with the chromium desktop and headless assertions.
- [ ] On pass: `grep -c 'chromium latest/stable' scripts/setup-dev-machine.sh` prints 1, and `scripts/setup-dev-machine.sh --check` on this laptop prints `ok` on its `snaps` row.
- [ ] Gate: `make check test` passes.

## Phase 7: repo-status lists leftovers and template drift

**Depends on**: 2

### Context

- Ids: SC-C22 item 7 (report half), RG-C24, SC-C15 (script and test half).
- `scripts/report-repo-status.sh` — the `find "$ROOT" -maxdepth 4 -type d -name .git` loop, `report()`, the header.
- `scripts/test-report-repo-status.sh` — `pushed_repo()`, `run_status()`.
- `README.md` — the `scripts/report-repo-status.sh` row.
- Evidence: 3,373 doc lines sit in no repository; one 4.9 GB wave directory sat beside 0 worktrees; at least 10 repo fixes and 2 template corrections never crossed over.

### What to build

- Each top-level directory under the root without `.git`, except `*-wt`, prints as "not a repository".
- A leftovers section lists:
  - each `docs/plans/plan-*.md` with no `- [ ]` line;
  - each `*-wt` directory that holds no linked worktree of its repo.
- Not-a-repository and leftover lines count as unclean, so the clean message stays off.
- A repo with a `.handbook-rev` file prints `templates: N commits behind`. N is `git -C "$HANDBOOK" rev-list --count <rev>..HEAD -- templates/`.
- `HANDBOOK="${HANDBOOK:-<repo holding the resolved script>}"`, resolved through `readlink -f "$0"`. The drift line is informational and keeps the clean message.
- The header names the three new reports. README's row adds "leftover plans and lanes, template drift".

### Acceptance criteria

- [ ] `scripts/test-report-repo-status.sh` passes with four new fixtures: a non-repo directory, an orphan `x-wt` directory, a fully ticked plan, and a stamped repo printing `templates: 2 commits behind`.
- [ ] Gate: `make check test` passes.

## Phase 8: Every CI gate runs on main

**Depends on**: code-gates and ops landed (step 4)

### Context

- Ids: SC-C1.
- `templates/ci.yml` — the `changes` job's three `outputs:`; `cancel-in-progress: true`.
- Evidence: a cancelled or path-skipped run lets `make prod-release` tag untested code; two repos closed the hole independently.

### What to build

- Each `changes` output becomes `${{ github.ref == 'refs/heads/main' || steps.changes.outputs.<stack> }}` for backend, frontend and database.
- `cancel-in-progress: true` stays.

### Acceptance criteria

- [ ] `grep -c "github.ref == 'refs/heads/main' ||" templates/ci.yml` prints 3.
- [ ] `actionlint templates/ci.yml` exits 0.
- [ ] Gate: `make check test` passes.

## Phase 9: Edge image without zombies

**Depends on**: code-gates and ops landed (step 4)

### Context

- Ids: SC-C3, OP-C29.
- `templates/Dockerfile.edge` — the `HEALTHCHECK` with `wget -S -O /dev/null`, its comment "busybox wget ships in the Alpine base", `COPY reverse-proxy/Caddyfile /etc/caddy/Caddyfile`.
- `scripts/test-dockerfiles.sh` — `STACKS=(go python edge)`, `check_stack()`, `health()`.
- Evidence: a production edge went unhealthy after about 13 hours; busybox wget follows the 308 and leaves a helper Caddy never reaps.

### What to build

- The probe becomes `CMD printf 'GET / HTTP/1.0\r\n\r\n' | nc -w 2 127.0.0.1 80 | grep -qE '^HTTP/1.[01] [23][0-9][0-9]'`.
- The comment says busybox `nc` ships in the base, and `wget` would leave a TLS helper Caddy never reaps.
- `RUN caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile` follows the Caddyfile `COPY`.
- The test waits five probe intervals after healthy, then fails when `ps` in the edge container shows a `Z` process.
- A new `edge-nofrontend` stack deletes the `stack: frontend` blocks before its build.

### Acceptance criteria

- [ ] `make test-dockerfiles` ends with `all 4 images healthy: go python edge edge-nofrontend`.
- [ ] With only the old `wget` probe restored in a scratch copy, `make test-dockerfiles` fails the edge stack on a `Z` process.
- [ ] With a syntax error in a scratch copy of `templates/Caddyfile`, the edge build fails at `caddy validate`.
- [ ] Gate: `make check test` passes.

## Phase 10: Compose targets name their file

**Depends on**: code-gates and ops landed (step 4); SC-F2

### Context

- Ids: SC-C2 (shape per SC-F2), SC-C7 (fork b), SC-C32; SC-C27 under SC-F2 (a).
- `templates/Makefile` — the `include .env` block, `db`, `up`, `down`, `logs`, `prod-down`, `prod-logs`, `db-shell` "(needs the .env include above)", the help comment naming `include .env`, `CLASS_developer`.
- `templates/docker-compose.yml` — `app` with `command: sleep infinity`, the commented `postgres` service and volume, ports `3000` and `5432`.
- `templates/.env.example` — Compose section, Application and Secrets sections.
- `templates/dependabot.yml` — the `docker-compose` entry's `node` ignore.
- `guides/new-project.md` — Scaffold the stack step 1, Copy the production files `cp` line, the `<node-major>` input row.
- Evidence: on a host whose `.env` sets `COMPOSE_FILE`, `make down` acts on production; `include .env` exits 2 on a fresh clone; four repos built their own lane knobs.

### What to build

- `COMPOSE_DEV := docker compose -f docker-compose.yml` and `COMPOSE_PROD := docker compose -f docker-compose.prod.yml` serve every Compose recipe.
- `up` runs `$(COMPOSE_DEV) up -d --wait`; `logs` keeps following.
- The `include .env` block, its comments and the help comment that names `include .env` go.
- `db-shell` runs `$(COMPOSE_DEV) exec postgres sh -c 'psql -U "$$POSTGRES_USER" -d "$$POSTGRES_DB"'`; its description drops "(needs the .env include above)".
- The dev `postgres` service gets the `pg_isready -h 127.0.0.1` healthcheck CI uses.
- Ports read `${APP_PORT:-3000}` and `${DB_PORT:-5432}`; `name:` stays.
- `.env.example` Compose section documents `COMPOSE_PROJECT_NAME` and the port variables for a second checkout. The Application and Secrets sections go.
- Guide Scaffold step: a backend row copies `.env.example` and writes `.env` from it with a dev password. The production step's `cp` drops `.env.example`.
- SC-F2 (a):
  - `docker-compose.yml` holds only the live `postgres` service and its volume; `app` goes, and with it `APP_PORT`.
  - `db` goes; `up`, `down`, `logs` move into the `database` block. `CLASS_developer` drops `db`.
  - Backend rows copy the file; the React row does not. The `<node-major>` row drops "the dev Compose image".
  - Scaffold step 1 drops "uncomment Postgres". Its Expected is `make up` exiting 0 on backend rows; the React row has none.
  - The compose comment on the service name names only the `db-shell` target.
  - dependabot's `docker-compose` entry drops its `node` ignore.
- SC-F2 (b): `app` and its placeholder stay. `db` runs `$(COMPOSE_DEV) up -d --wait postgres`. The Scaffold Expected is `make db` exiting 0.
- No `worktree` targets.

### Acceptance criteria

- [ ] `grep -nE '^\s+docker compose ' templates/Makefile` prints nothing, and `grep -c 'include .env' templates/Makefile` prints 0.
- [ ] `grep -c 'JWT_SECRET\|APP_ENV' templates/.env.example` prints 0.
- [ ] Under (a): `COMPOSE_PROJECT_NAME=lane DB_PORT=5532 docker compose -f templates/docker-compose.yml --env-file templates/.env.example config | grep -cE 'name: lane|published: "5532"'` prints 2.
- [ ] Under (a): `grep -c 'sleep infinity' templates/docker-compose.yml` and `grep -c '^db:' templates/Makefile` print 0.
- [ ] Under (b): the same `config` call with `APP_PORT=3100` prints `name: lane` and `published: "3100"`.
- [ ] Gate: `make check test` passes, the `compose` stage included.

## Phase 11: Template headers, banners and the drift stamp

**Depends on**: 9, 10

### Context

- Ids: SC-C10 (banner cut limited to scaffolding-owned templates), SC-C15 (guide line).
- `templates/Dockerfile.edge`, `templates/Dockerfile.go`, `templates/Dockerfile.python`, `templates/.env.example` — line 1, `# Copy to …`.
- Banners `# ── … ──` in `templates/{dependabot.yml,.env.example,.gitignore,ssh_config,Dockerfile.edge,.dockerignore,edge.dockerignore}`.
- `guides/new-project.md` — Copy the base files, the `cp "$HANDBOOK"/templates/{.editorconfig,.gitignore,Makefile}` line.
- Lands after rules' RG-C19 deletes the banner sentence from `.claude/rules/scripts.md`.
- Evidence: one repo spent four commits over 25 files removing template residue; 33 banner lines sit in the seven owned files.

### What to build

- The four `# Copy to` lines go. The "Fill" lines stay.
- Every banner line in the seven owned files goes; a blank line separates the sections.
- Stack markers stay.
- The base-files `cp` line appends `&& git -C "$HANDBOOK" rev-parse HEAD > .handbook-rev`.

### Acceptance criteria

- [ ] `grep -l '^# Copy to' templates/Dockerfile.* templates/.env.example` prints nothing.
- [ ] `grep -c '# ──' templates/{dependabot.yml,.env.example,.gitignore,ssh_config,Dockerfile.edge,.dockerignore,edge.dockerignore}` prints 0 for each file.
- [ ] `grep -c 'handbook-rev' guides/new-project.md` prints 1.
- [ ] Gate: `make check test` passes.

## Phase 12: Production parts in a prod block

**Depends on**: 11

### Context

- Ids: SC-C9 (smaller version), SC-C30.
- `templates/Makefile` — the Production and Release targets, `CLASS_production`.
- `templates/dependabot.yml` — the `/reverse-proxy` docker entry.
- `guides/new-project.md` — the stack table's `<other-stacks>` column; the Docs table row and its sentence "A Docs repository runs …".
- Evidence: the React row yields four `prod-` targets with nothing behind them and a Dependabot entry for a missing directory. The Docs row yields a gate that checks nothing.

### What to build

- `# >>> stack: prod` / `# <<< stack: prod` wrap the production and release targets, `CLASS_production` and the `/reverse-proxy` Dependabot entry.
- The React row's `<other-stacks>` gains `prod`.
- The Docs row and the "A Docs repository runs" sentence go. The React sentence stays.
- The commented Go blocks, the Postgres service and the devcontainer features keep the uncomment mechanism.

### Acceptance criteria

- [ ] In a scratch copy, the guide's block-deletion loop with `go python database prod` leaves `grep -c '^prod-' Makefile` at 0 and `grep -c reverse-proxy dependabot.yml` at 0.
- [ ] The same loop with `go frontend` keeps all four `prod-` targets.
- [ ] `grep -c '^| Docs' guides/new-project.md` prints 0.
- [ ] Gate: `make check test` passes.

## Phase 13: CI builds every image

**Depends on**: 8, 12

### Context

- Ids: SC-C11 (build only; includes the migrate image, X57).
- `templates/ci.yml` — the `changes` filters; no `docker build` today.
- `templates/release.yml` — the matrix `include:` entries, with OP-C1's migrate image.
- Evidence: Dependabot's gomod group can raise `go` past the image minor; the release then fails after the tag is public.

### What to build

- A job `images` inside the `prod` block runs one `docker build -f <file> <context>` per release.yml matrix entry, without push.
- It runs when backend, frontend, database, `reverse-proxy/**` or a Dockerfile changed, and always on `main`.
- The paths filter gains `reverse-proxy/**`.

### Acceptance criteria

- [ ] `actionlint templates/ci.yml` exits 0.
- [ ] `for f in $(sed -n 's/^ *file: \(\.\/.*\)/\1/p' templates/release.yml); do grep -qF "$f" templates/ci.yml || echo "$f"; done` prints nothing.
- [ ] Gate: `make check test` passes.

## Phase 14: Per-row render stage and workflow lint

**Depends on**: 2, 7 (shared `scripts/check-repo.sh` and README), 13

### Context

- Ids: SC-C13 (absorbs CP-C14 check half), SC-C14.
- `scripts/check-repo.sh — check_compose()` — the only template content stage; stages use `## <name>:` lines.
- `scripts/test-dockerfiles.sh — fill()` — the placeholder `sed` and leftover grep.
- `guides/new-project.md` — the stack table and the Fill `sed`.
- `.github/workflows/check.yml` — one `make check test` step; header "ubuntu-latest ships every tool the targets call".
- `templates/ci.yml` — no workflow lint job.
- `README.md` — the `scripts/lib` rows.
- Evidence: the placeholder grep misses `<Method>`; actionlint exits 0 on both templates and five row variants.

### What to build

- New `scripts/lib/template-fill.sh` holds `fill`: every guide placeholder replaced by a dummy, then the leftover grep. `test-dockerfiles.sh` sources it.
- New stage `## rows: render every new-project stack row and lint the result`. Per table row it copies the templates, deletes the row's `<other-stacks>` blocks and runs `fill`. Then:
  - `actionlint` on ci.yml and release.yml; one skip line when actionlint is absent;
  - `python3 -c 'import yaml'` parse of dependabot.yml;
  - `bash -n` on setup-dev-tools.sh;
  - `make help` with no `UNCLASSIFIED` line;
  - the placeholder grep;
  - once, `golangci-lint config verify` on `templates/golangci.yml`, skipped when absent.
- `check.yml` installs actionlint at a pinned release with its sha256 before `make check test`, so CI never skips it. Its header comment names actionlint as the one installed tool.
- `templates/ci.yml` gains a `workflows` job, outside any stack block:
  - actionlint at a pinned release with its sha256, as gitleaks is;
  - zizmor through its SHA-pinned action, scoped to `.github/workflows`.
- No Makefile target; no machine or dev-tools install.
- README gains the `scripts/lib/template-fill.sh` row.

### Acceptance criteria

- [ ] `make help | grep -c '^rows:'` prints 1.
- [ ] With a stray `# <<< stack: go` appended to `templates/ci.yml` in a scratch worktree, `scripts/check-repo.sh rows` exits non-zero.
- [ ] `grep -c '^fill()' scripts/test-dockerfiles.sh` prints 0, and `make test-dockerfiles` passes.
- [ ] `awk '/^  workflows:/{on=1; next} /^  [a-z]/{on=0} on' templates/ci.yml | grep -cE 'actionlint|zizmor'` prints at least 2, and `actionlint templates/ci.yml` exits 0.
- [ ] `grep -c 'actionlint' .github/workflows/check.yml` prints at least 1, and `grep -c 'ships every tool' .github/workflows/check.yml` prints 0.
- [ ] Gate: `make check test` passes.

## Phase 15: Small template corrections

**Depends on**: 1 (shared `scripts/install-dotfiles.sh`), 14

### Context

- Ids: SC-C18, SC-C19 (fork b), SC-C20 (fork c), SC-C31, SC-C34.
- `templates/dependabot.yml` — every update entry; "A PR that bumps the tag raises that floor too."
- `templates/ci.yml` — header "A tag is mutable: whoever controls the upstream repository can repoint it…".
- `templates/make-help.awk` — 4-space indent against `templates/.editorconfig`'s 2.
- `templates/Dockerfile.go` — the "Dependencies alone…" `go mod download` layer.
- `templates/.gitignore` — the root-anchored `/vendor/` entry.
- `templates/Makefile` — the `$$` tutorial comment at the top.
- `templates/setup-dev-tools.sh` — `YELLOW` and `warn()`, 0 callers.
- `scripts/install-dotfiles.sh` — header step 8 and the closing `command -v gh` block.
- Evidence: 4 of 4 Dependabot subjects conform where the prefix is set; the download layer fetches the `go tool` module trees; release.yml sets no build cache.

### What to build

- Each Dependabot entry gains `commit-message: { prefix: "chore(deps)" }`. The "raises that floor" sentence goes. No `update-types` split.
- The ci.yml sentence becomes "An action tag is mutable: whoever controls the action's repository can repoint it, and every run picks that up silently."
- `make-help.awk` reindents to 2 spaces per level.
- Dockerfile.go: `COPY . .` follows `WORKDIR`. One comment line: a separate `go mod download` also fetches the module trees of the `go tool` directives.
- Deleted: `/vendor/`, the `$$` comment, `YELLOW` and `warn()`, the gh pointer with header step 8.

### Acceptance criteria

- [ ] `grep -c 'prefix: "chore(deps)"' templates/dependabot.yml` equals `grep -c 'package-ecosystem:' templates/dependabot.yml`, and `grep -c 'raises that floor' templates/dependabot.yml` prints 0.
- [ ] `grep -c 'An action tag is mutable' templates/ci.yml` prints 1.
- [ ] `grep -c '^  n = split(list' templates/make-help.awk` prints 1, and `grep -cE '^ {4}n = split\(list' templates/make-help.awk` prints 0.
- [ ] `grep -c 'COPY go.mod go.sum' templates/Dockerfile.go` prints 0, and `make test-dockerfiles` builds the Go image healthy.
- [ ] `grep -c '/vendor/' templates/.gitignore`, `grep -c 'warn()' templates/setup-dev-tools.sh` and `grep -c 'gh missing' scripts/install-dotfiles.sh` each print 0.
- [ ] Gate: `make check test` passes.

## Phase 16: Runbook corrections

**Depends on**: 14

### Context

- Ids: SC-C8 part 2, SC-C6 (absorbs RG-C2 guide half).
- `guides/new-project.md` — the comment "# without a remote: git init -b main …"; "A private repository needs GitHub Pro, Team or Enterprise for rulesets"; Set up the agent files steps 2 and 3.
- Evidence: the docs index and decision ledger exist in 0 of 5 repos.

### What to build

- The no-remote comment ends ", then skip steps 2 and 3".
- The ruleset note reads: "A free private repository skips this step: rulesets need GitHub Pro, Team or Enterprise."
- Agent files step 2 reads: "Write `AGENTS.md` with what the global claude/global.md cannot know: the project and its project-only rules. `/init` drafts it." The existing link on claude/global.md stays.
- Agent files step 3 goes.

### Acceptance criteria

- [ ] `grep -c 'skip steps 2 and 3' guides/new-project.md` prints 1.
- [ ] `grep -c 'decisions.md' guides/new-project.md` prints 0.
- [ ] Gate: `make check test` passes, the `rows` stage included.

## Phase 17: Stack rule file link

**Depends on**: 15, 16; CP-F1 (a) and code-gates' `claude/rules/stack.md`

### Context

- Ids: the scaffolding half of CP-F1 (a).
- `scripts/install-dotfiles.sh` — `LINKS`.
- `README.md` — the `scripts/install-dotfiles.sh` row.
- `~/.claude/rules/machine.md` — line 4 "the handbook installer … never touches `~/.claude/rules/`"; lands after rules' G-C11.
- Evidence: the path-scoped file reaches 8 repos.

### What to build

- Under CP-F1 (a): `LINKS` gains `claude/rules/stack.md .claude/rules/stack.md`. The `claude/rules/stack.md` README row lands with the file in code-gates Phase 13; edit the `scripts/install-dotfiles.sh` row only if the new link makes its text false. machine.md line 4 says the installer links only `stack.md` into `~/.claude/rules/`.
- Under CP-F1 (b): no change; the phase closes void.

### Acceptance criteria

- [ ] Under (a): `scripts/install-dotfiles.sh --check | grep -c 'claude/rules/stack.md'` prints 1.
- [ ] Under (a): `grep -c 'never touches' ~/.claude/rules/machine.md` prints 0, and `grep -c 'stack.md' ~/.claude/rules/machine.md` prints at least 1.
- [ ] Gate: `make check test` passes.
