# Plan: Project scaffolding, dev machine and dotfiles

> Source PRD: n/a

## Goal

- Close the release and production holes in the templates.
- Make the dev-machine script, guides and dotfiles say what is true.
- Add one per-row render check and a workflow lint, and trim template residue.
- Landing order: after rules (step 1). Phase A (phases 1-7) runs in step 3 beside code-gates, after harness. Phase B (phases 8-15) runs in step 4, after code-gates and ops land.

## Architectural decisions

- SC-F3: snaps on Debian too. The owner's probe on `gyva-staging` (Debian 13.8, 2026-12-04, plain SSH) installed snapd 2.68.3 and core, then node 26.13.1, go 1.27.4 and nvim 0.12.7 as classic snaps; all three ran from `/snap/bin`. Phase 7 deletes the tarball installers.
- X9: probe P1 (step 0) routes the browser change. Success lands SC-C5 in phase 4 and its `env` lines in harness. Failure deletes phase 4 and its Depends-on entries; skills lands S-C3.
- X46: SC-C12 and G-C14 are one `dotfiles/gitignore-global` edit. The 12 `**/.claude/` entries move, not copy, and the repo `.gitignore` is deleted.
- X57: SC-C11 lands after ops' OP-C1 and builds the migrate image too.
- X58: SC-C23 ships without a `*.py` format-hook arm; `py-check.sh` formats Python.
- SC-C13 needs one fill function: it moves into a new `scripts/lib/template-fill.sh`, sourced by `scripts/test-dockerfiles.sh` and the `rows` stage.
- SC-F1: (a) template CI jobs call each stack's make gate; code-gates reshapes `templates/ci.yml` before phase B.
- SC-F2: (a) the dev Compose template is Postgres-only.
- CP-F1: (b) stack rules stay on demand; this plan links no rule file.

## Inventory

Owned files: `guides/new-project.md`, `guides/dev-machine.md`, `guides/neovim.md`, `templates/{docker-compose.yml,.env.example,Dockerfile.edge,dependabot.yml,.gitignore,make-help.awk,claude-settings.json,edge.dockerignore,.dockerignore,.editorconfig,ssh_config}`, `scripts/test-dockerfiles.sh`, `scripts/setup-dev-machine.sh` and its test, `scripts/report-repo-status.sh` and its test, `scripts/install-dotfiles.sh`, `dotfiles/**`, repo `.gitignore`.

Shared files this plan edits, each only as the allocation allows:

- `scripts/check-repo.sh` (rules): contract 8 deletion (phase 2), the `LANG_ALLOW` entry for the cheat sheet (phase 3), new `rows` stage (phase 13).
- `templates/Makefile`, `templates/ci.yml` (code-gates): non-stack blocks only, after code-gates.
- `templates/setup-dev-tools.sh` (code-gates): `warn` and `YELLOW` deletion, after code-gates.
- `templates/Dockerfile.go`, `templates/Dockerfile.python` (code-gates): line 1, and the Go download layer.
- `.github/workflows/check.yml` (rules): the pinned actionlint step, after rules' G-C2.
- `README.md` (rules): only rows of files a phase adds, deletes or makes false.

Changes other plans make in owned files:

- `guides/new-project.md` — OP-C1 copy-step clause lands from ops.
- `guides/new-project.md` — stack-step clauses land from code-gates: PY-C1, PY-C4, PY-C12, TS-C1, TS-C3, TS-C7, TS-C9, TS-C19, GO-C8, GO-C9, GO-C21, CP-C3, CP-C14 `FILES` half, SC-C8 parts 1 and 3, RG-C4 guide line.
- `scripts/install-dotfiles.sh` — orchestration deletes the `agent-bus.sh` and `check-agents.sh` link lines (O-C2, O-C7).
- `scripts/test-dockerfiles.sh` — `stub_edge` (TS-C9) and `stub_python` (PY-C12) land from code-gates.
- `templates/Dockerfile.edge` — the frontend `COPY` line (TS-C9) lands from code-gates.
- `scripts/test-*.sh` headers and the EXIT-trap verdict land from rules (G-C26, RG-C19).

## Open questions / Risks

- P1 (allocation step 0) gates phase 4.
- `scripts/test-dockerfiles.sh` serves the edge stub on `http://localhost`, so busybox `wget` meets no 308 there. The zombie assertion may then miss the leak. Phase 9's second criterion checks this; if the old probe stays clean, the stub needs a redirecting site address.

## Phase 1: Dotfiles and installer

**Depends on**: none (lands in step 3, after rules and harness)

### Context

- Ids: SC-C25, SC-C12, G-C14, G-C29.
- `dotfiles/.bash_aliases` — the `alias update=` line.
- `dotfiles/gitignore-global` — holds `.env.local` and `**/.claude/.cc-writes/` only.
- `.gitignore` — the 12 `**/.claude/` entries and `.playwright-mcp/`.
- `scripts/install-dotfiles.sh` — header steps 1 and 2; the stale-link loop `for dest in "$HOME"/.claude/* "$HOME"/.agents/*`.

### What to build

- `update` becomes a function. When `/etc/handbook-role` reads `prod`, it prints "production: follow guides/maintenance.md" and returns 1. Elsewhere it runs the same four apt commands.
- `dotfiles/gitignore-global` gains `.env`, `.env.*`, `!.env.example`, `*.log`, `.playwright-mcp/` and the 12 `**/.claude/` entries from `.gitignore`. `.env.local` goes.
- The repo `.gitignore` is deleted.
- The stale-link sweep reads the parent directory of every `LINKS` destination. It still removes only links into this repo whose target is gone.
- Header step 1 ends "both plugin manifests carry a name". Header step 2's last sentence reads "Removes links in each link's directory that point into this repo at a file that is gone."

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

- Ids: SC-C21, RG-C33.
- `guides/neovim.md` — the paragraph "On a dev machine, …", `## Prerequisites`, `## Steps` (Steps 1-4), the Go row of the server table.
- `scripts/setup-dev-machine.sh` — the comment "guides/neovim.md repeats these two lists for servers…", the comments "guides/neovim.md's install step…" and "guides/neovim.md's marksman step…", `ITEMS`.
- `scripts/test-setup-dev-machine.sh` — the fixed-machine scenarios.
- `scripts/check-repo.sh — check_contracts()` — item 8 "guides/neovim.md installs the servers and uv tools…". `LANG_ALLOW` keeps "guides/neovim.md" for the umlaut section.
- `dotfiles/nvim/init.lua` — line 1 "Install and use: guides/neovim.md."; the comment "Server binaries live outside Neovim (guides/neovim.md)".
- `guides/dev-machine.md` — `## Update`.
- `README.md` — the `guides/neovim.md` row's "the install steps for servers".

### What to build

- `guides/neovim.md`: one line replaces the "On a dev machine" paragraph, Prerequisites and Steps 1-3:

  ```text
  `setup-dev-machine.sh` installs Neovim, the language servers, `xclip` and a Nerd Font: [dev-machine.md](dev-machine.md).
  ```

- Step 4 becomes the section `## Update plugins`, same text and commands.
- The server table's Go row reads `gopls`.
- The script gains `GO_TOOLS=(golang.org/x/tools/gopls)` and an item that runs `go install <tool>@latest` as the user.
- The three neovim.md comments in the script go or drop their neovim.md reference.
- Contract 8 goes; later contracts renumber in this commit.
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

## Phase 3: Dev-machine corrections and the project's prettier

**Depends on**: 1, 2

### Context

- Ids: SC-C22 (items 1, 3, 4, 5, 6 and item 7's fixture half), SC-C29, SC-C33, SC-C23.
- `dotfiles/.bash_aliases` — the EDITOR line above the PATH loop.
- `guides/dev-machine.md` — `## Update` first sentence, the Verify comment "every line starts with ok", `## Troubleshooting`.
- `scripts/setup-dev-machine.sh` — the comment "Removing a package the user may have installed asks, --yes included." Phase 7 owns the header and the tarball code.
- `scripts/test-setup-dev-machine.sh` — the scenario list.
- `dotfiles/nvim/init.lua` — `vim.o.timeoutlen` comment "which-key opens after 300 ms instead of 1 s"; `prettier()` calls the bare `prettier` binary.
- `dotfiles/nvim/cheatsheet.md` — the `^`, `{`, `}` lines.
- `guides/neovim.md` — "Elsewhere prettier formats JSON, YAML, …".
- `scripts/check-repo.sh` — `LANG_ALLOW`.

### What to build

- The EDITOR line moves below the PATH loop.
- dev-machine.md Update, first sentence becomes: "Rerun the script to update the tools it installs. Unattended upgrades update the rest; Docker gets only their security fixes."
- dev-machine.md Verify comment expects "every item row starts with ok".
- dev-machine.md `## Troubleshooting` goes.
- The fix-loop comment becomes: "Removing an apt neovim or nodejs asks, --yes included; an apt gitleaks goes unasked once the release gitleaks runs."
- The fixture gains two states: an installed apt neovim, and a node snap on another channel.
- init.lua comment: "an ambiguous mapping resolves after 300 ms".
- The cheat sheet lists the keys `_`, O-umlaut, A-umlaut where it lists `^`, `{`, `}`.
- `scripts/check-repo.sh` `LANG_ALLOW` gains `"dotfiles/nvim/cheatsheet.md"` (umlaut key names), in the same commit.
- `prettier()` resolves `node_modules/.bin/prettier` upward from the buffer's directory.
- A `package.json` above the buffer without that binary: the save formats nothing.
- No `package.json` above: the global prettier runs, unsaved buffers included.
- neovim.md replaces the "Elsewhere prettier formats" line with:

  ```text
  - Elsewhere the nearest `node_modules/.bin/prettier` formats JSON, YAML, Markdown, CSS, HTML, TypeScript and JavaScript.
  - A `package.json` without prettier above the file means no formatting. Outside any Node project, the global prettier runs, unsaved buffers included.
  ```

### Acceptance criteria

- [ ] `awk '/^for _p in/{p=NR} /EDITOR=nvim/{e=NR} END{exit !(e>p)}' dotfiles/.bash_aliases` exits 0.
- [ ] `grep -c '## Troubleshooting' guides/dev-machine.md` prints 0, and `grep -c 'every item row starts with ok' guides/dev-machine.md` prints 1.
- [ ] `grep -c 'which-key opens' dotfiles/nvim/init.lua` prints 0, and `LC_ALL=C.UTF-8 grep -cP '^- .(_|\x{D6}|\x{C4}).' dotfiles/nvim/cheatsheet.md` prints 3.
- [ ] `scripts/check-repo.sh language` exits 0.
- [ ] `grep -c 'apt gitleaks goes unasked' scripts/setup-dev-machine.sh` prints 1.
- [ ] `scripts/test-setup-dev-machine.sh` passes with both new states.
- [ ] `d=$(mktemp -d) && printf '{}\n' > "$d/package.json" && printf '{"a":1}\n' > "$d/x.json" && nvim --headless -u dotfiles/nvim/init.lua "$d/x.json" +w +q && cat "$d/x.json"` prints `{"a":1}`.
- [ ] `d=$(mktemp -d) && printf '{"a":1}\n' > "$d/x.json" && nvim --headless -u dotfiles/nvim/init.lua "$d/x.json" +w +q && cat "$d/x.json"` prints `{ "a": 1 }`.
- [ ] Gate: `make check test` passes.

## Phase 4: A browser for the web-researcher

**Depends on**: 3; P1 success

### Context

- Ids: SC-C5 (script half).
- `scripts/setup-dev-machine.sh` — `SNAPS`, `check_snaps()`, `fix_snaps()` (passes `--classic` to every snap), `DESKTOP`.
- `scripts/test-setup-dev-machine.sh` — desktop and headless scenarios.

### What to build

- On a host with `DESKTOP=true`, `SNAPS` gains `chromium latest/stable`.
- `fix_snaps()` installs chromium without `--classic`; node, go and nvim keep `--classic`.
- The fixture asserts chromium on the desktop path and its absence on the headless path.

### Acceptance criteria

- [ ] `scripts/test-setup-dev-machine.sh` passes with the chromium desktop and headless assertions.
- [ ] `grep -c 'chromium latest/stable' scripts/setup-dev-machine.sh` prints 1, and `scripts/setup-dev-machine.sh --check` on this laptop prints `ok` on its `snaps` row.
- [ ] Gate: `make check test` passes.

## Phase 5: gh token drops the key-admin scopes

**Depends on**: 3, 4 (shared script and test)

### Context

- Ids: SC-C26.
- `scripts/setup-dev-machine.sh` — `GH_KEY_SCOPES="admin:public_key,admin:ssh_signing_key"`, `missing_scopes()`, `fix_ghauth()`, `fix_ghkeys()`.
- `scripts/test-setup-dev-machine.sh` — scenarios 5 to 5d.
- GitHub REST docs, read 2026-12-04 (API version 2026-03-10), classic tokens: `GET /user/keys` needs `read:public_key`, `GET /user/ssh_signing_keys` needs `read:ssh_signing_key`; `POST` to either needs `write:public_key` or `write:ssh_signing_key`; only `DELETE` needs `admin:`.

### What to build

- The check requires only `read:public_key` and `read:ssh_signing_key`; a `write:` or `admin:` scope of the same family satisfies it, so today's admin token stays `ok`.
- `fix_ghkeys()` adds `write:public_key,write:ssh_signing_key`, uploads the keys, then runs `gh auth refresh -h github.com --remove-scopes write:public_key,write:ssh_signing_key`.
- The fixture gains a read-scope-only state reported `ok`.

### Acceptance criteria

- [ ] `grep -c 'admin:public_key\|admin:ssh_signing_key' scripts/setup-dev-machine.sh` prints 0, and `grep -c 'remove-scopes write:public_key,write:ssh_signing_key' scripts/setup-dev-machine.sh` prints 1.
- [ ] `scripts/test-setup-dev-machine.sh` passes and holds a read-scope-only `ok` state.
- [ ] Gate: `make check test` passes.

## Phase 6: repo-status lists leftovers and template drift

**Depends on**: 2

### Context

- Ids: SC-C22 item 7 (report half), RG-C24, SC-C15 (script and test half).
- `scripts/report-repo-status.sh` — the `find "$ROOT" -maxdepth 4 -type d -name .git` loop, `report()`, the header.
- `scripts/test-report-repo-status.sh` — `pushed_repo()`, `run_status()`.
- `README.md` — the `scripts/report-repo-status.sh` row.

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

## Phase 7: Debian dev hosts take the snaps

**Depends on**: 1, 3

### Context

- Ids: SC-F3 (ruled: snaps), SC-C29 (void: the tarball reason goes with the tarballs), SC-C22 item 7's Debian fixtures.
- `scripts/setup-dev-machine.sh` — header lines "Node, Go and Neovim: snaps on Ubuntu. Debian has no snap…"; `NODE_CHANNEL`'s "on Debian, its major picks the tarball"; `GO_ROOT`, `NODE_PREFIX`, `NODE_MANIFEST`; the Debian half of `read_releases`; `node_units`, `node_version`, the sha256 verification, the managed tarball nvim; `check_aptnvim()` "apt neovim duplicates the managed tarball nvim"; the apt-nodejs message "the nodejs.org tarball replaces them".
- `scripts/test-setup-dev-machine.sh` — the Debian tarball scenarios.
- `dotfiles/.bash_aliases` — "# Go from go.dev's tarball, as on Debian." and the `/usr/local/go/bin` PATH line.
- `guides/neovim.md` — "It takes Neovim from the snap on Ubuntu and Step 1's tarball on Debian." The server steps below it stay.
- `guides/dev-machine.md` — any Debian-specific tarball line.
- Evidence: the allocation sized the tarball path at about 370 lines across the script and its test.

### What to build

- On Debian the script installs the `snapd` apt package, runs `snap wait system seed.loaded`, installs `core`, then the `SNAPS` entries, as on Ubuntu. Without `snap wait` the first `snap install core` failed "context canceled" in the probe.
- The tarball install, verification, manifest and removal code for Node, Go and Neovim goes, with its variables and the Debian half of `read_releases`.
- A leftover tarball install (`/usr/local/go`, a Node under `/usr/local/bin`, a managed nvim under `~/.local`) is flagged WRONG with the exact removal command; the script removes nothing itself.
- The header names snaps on both distros. `check_aptnvim()` and the apt-nodejs message name the snap.
- The `.bash_aliases` Go-tarball comment and PATH line go; `guides/neovim.md` line 40 names the snap on both distros.
- The fixture's Debian scenarios become: snapd absent (reported, fixed by apt), snaps present (`ok`), a leftover `/usr/local/go` (WRONG with its command).

### Acceptance criteria

- [x] The probe output from the named host reaches the lead, and the lead has re-presented SC-F3 with it.
- [ ] `grep -c 'NODE_PREFIX\|GO_ROOT\|NODE_MANIFEST\|node_units\|nodejs.org' scripts/setup-dev-machine.sh` prints 0, and `grep -c 'seed.loaded' scripts/setup-dev-machine.sh` prints 1.
- [ ] `git diff --numstat <base> -- scripts/setup-dev-machine.sh scripts/test-setup-dev-machine.sh | awk '{a+=$1; d+=$2} END{exit !(d-a>=250)}'` exits 0.
- [ ] `grep -c 'usr/local/go' dotfiles/.bash_aliases` prints 0, and `grep -c "tarball on Debian" guides/neovim.md` prints 0.
- [ ] `scripts/test-setup-dev-machine.sh` passes with the three Debian states.
- [ ] `scp -q scripts/setup-dev-machine.sh gyva-staging:/tmp/ && ssh gyva-staging bash /tmp/setup-dev-machine.sh --check` shows `ok` on the node, go and nvim snap rows.
- [ ] Gate: `make check test` passes.

## Phase 8: Every CI gate runs on main

**Depends on**: code-gates and ops landed (step 4)

### Context

- Ids: SC-C1.
- `templates/ci.yml` — the `changes` job's three `outputs:`; `cancel-in-progress: true`.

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
- Busybox wget follows Caddy's 308 and leaves a helper process Caddy never reaps.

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

**Depends on**: code-gates and ops landed (step 4)

### Context

- Ids: SC-C2, SC-C7, SC-C27, SC-C32.
- `templates/Makefile` — the `include .env` block, `db`, `up`, `down`, `logs`, `prod-down`, `prod-logs`, `db-shell` "(needs the .env include above)", the help comment naming `include .env`, `CLASS_developer`.
- `templates/docker-compose.yml` — `app` with `command: sleep infinity`, the commented `postgres` service and volume, ports `3000` and `5432`.
- `templates/.env.example` — Compose section, Application and Secrets sections.
- `templates/dependabot.yml` — the `docker-compose` entry's `node` ignore.
- `guides/new-project.md` — Scaffold the stack step 1, Copy the production files `cp` line, the `<node-major>` input row.

### What to build

- `COMPOSE_DEV := docker compose -f docker-compose.yml` and `COMPOSE_PROD := docker compose -f docker-compose.prod.yml` serve every Compose recipe.
- `up` runs `$(COMPOSE_DEV) up -d --wait`; `logs` keeps following.
- The `include .env` block, its comments and the help comment that names `include .env` go.
- `db-shell` runs `$(COMPOSE_DEV) exec postgres sh -c 'psql -U "$$POSTGRES_USER" -d "$$POSTGRES_DB"'`; its description drops "(needs the .env include above)".
- `docker-compose.yml` holds only the live `postgres` service and its volume; `app` goes.
- The dev `postgres` service gets the `pg_isready -h 127.0.0.1` healthcheck CI uses.
- Its port reads `${DB_PORT:-5432}`; `name:` stays.
- The compose comment on the service name names only the `db-shell` target.
- `db` goes; `up`, `down`, `logs` move into the `database` block. `CLASS_developer` drops `db`.
- `.env.example` Compose section documents `COMPOSE_PROJECT_NAME` and `DB_PORT` for a second checkout. The Application and Secrets sections go.
- Guide Scaffold step: a backend row copies `docker-compose.yml` and `.env.example` and writes `.env` from it with a dev password; the React row copies neither. The production step's `cp` drops `.env.example`.
- Scaffold step 1 drops "uncomment Postgres". Its Expected is `make up` exiting 0 on backend rows; the React row has none.
- The `<node-major>` row drops "the dev Compose image".
- dependabot's `docker-compose` entry drops its `node` ignore.

### Acceptance criteria

- [ ] `grep -nE '^\s+docker compose ' templates/Makefile` prints nothing, and `grep -c 'include .env' templates/Makefile` prints 0.
- [ ] `grep -c 'JWT_SECRET\|APP_ENV' templates/.env.example` prints 0.
- [ ] `COMPOSE_PROJECT_NAME=lane DB_PORT=5532 docker compose -f templates/docker-compose.yml --env-file templates/.env.example config | grep -cE 'name: lane|published: "5532"'` prints 2.
- [ ] `grep -c 'sleep infinity' templates/docker-compose.yml` and `grep -c '^db:' templates/Makefile` print 0.
- [ ] Gate: `make check test` passes, the `compose` stage included.

## Phase 11: Template headers, the drift stamp and a prod block

**Depends on**: 9, 10

### Context

- Ids: SC-C10, SC-C15 (guide line), SC-C9, SC-C30.
- `templates/Dockerfile.edge`, `templates/Dockerfile.go`, `templates/Dockerfile.python`, `templates/.env.example` — line 1, `# Copy to …`.
- Banners `# ── … ──` in `templates/{dependabot.yml,.env.example,.gitignore,ssh_config,Dockerfile.edge,.dockerignore,edge.dockerignore}`.
- `templates/Makefile` — the Production and Release targets, `CLASS_production`.
- `templates/dependabot.yml` — the `/reverse-proxy` docker entry.
- `guides/new-project.md` — Copy the base files, the `cp "$HANDBOOK"/templates/{.editorconfig,.gitignore,Makefile}` line; the stack table's `<other-stacks>` column; the Docs table row and its sentence "A Docs repository runs …".
- Lands after rules' RG-C19 deletes the banner sentence from `.claude/rules/scripts.md`.

### What to build

- The four `# Copy to` lines go. The "Fill" lines stay.
- Every banner line in the seven owned files goes; a blank line separates the sections.
- Stack markers stay.
- The base-files `cp` line appends `&& git -C "$HANDBOOK" rev-parse HEAD > .handbook-rev`.
- `# >>> stack: prod` / `# <<< stack: prod` wrap the production and release targets, `CLASS_production` and the `/reverse-proxy` Dependabot entry.
- The React row's `<other-stacks>` gains `prod`.
- The Docs row and the "A Docs repository runs" sentence go. The React sentence stays.
- The commented Go blocks and the devcontainer features keep the uncomment mechanism.

### Acceptance criteria

- [ ] `grep -l '^# Copy to' templates/Dockerfile.* templates/.env.example` prints nothing.
- [ ] `grep -c '# ──' templates/{dependabot.yml,.env.example,.gitignore,ssh_config,Dockerfile.edge,.dockerignore,edge.dockerignore}` prints 0 for each file.
- [ ] `grep -c 'handbook-rev' guides/new-project.md` prints 1.
- [ ] In a scratch copy, the guide's block-deletion loop with `go python database prod` leaves `grep -c '^prod-' Makefile` at 0 and `grep -c reverse-proxy dependabot.yml` at 0.
- [ ] The same loop with `go frontend` keeps all four `prod-` targets.
- [ ] `grep -c '^| Docs' guides/new-project.md` prints 0.
- [ ] Gate: `make check test` passes.

## Phase 12: CI builds every image

**Depends on**: 8, 11

### Context

- Ids: SC-C11.
- `templates/ci.yml` — the `changes` filters; no `docker build` today.
- `templates/release.yml` — the matrix `include:` entries, with OP-C1's migrate image.

### What to build

- A job `images` inside the `prod` block runs one `docker build -f <file> <context>` per release.yml matrix entry, without push.
- It runs when backend, frontend, database, `reverse-proxy/**` or a Dockerfile changed, and always on `main`.
- The paths filter gains `reverse-proxy/**`.

### Acceptance criteria

- [ ] `actionlint templates/ci.yml` exits 0.
- [ ] `for f in $(sed -n 's/^ *file: \(\.\/.*\)/\1/p' templates/release.yml); do grep -qF "$f" templates/ci.yml || echo "$f"; done` prints nothing.
- [ ] Gate: `make check test` passes.

## Phase 13: Per-row render stage and workflow lint

**Depends on**: 2, 6 (shared `scripts/check-repo.sh` and README), 12

### Context

- Ids: SC-C13, CP-C14 check half, SC-C14.
- `scripts/check-repo.sh — check_compose()` — the only template content stage; stages use `## <name>:` lines.
- `scripts/test-dockerfiles.sh — fill()` — the placeholder `sed` and leftover grep.
- `guides/new-project.md` — the stack table and the Fill `sed`.
- `.github/workflows/check.yml` — one `make check test` step; header "ubuntu-latest ships every tool the targets call".
- `templates/ci.yml` — no workflow lint job.
- `README.md` — the `scripts/lib` rows.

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
- README gains the `scripts/lib/template-fill.sh` row.

### Acceptance criteria

- [ ] `make help | grep -c '^rows:'` prints 1.
- [ ] With a stray `# <<< stack: go` appended to `templates/ci.yml` in a scratch worktree, `scripts/check-repo.sh rows` exits non-zero.
- [ ] `grep -c '^fill()' scripts/test-dockerfiles.sh` prints 0, and `make test-dockerfiles` passes.
- [ ] `awk '/^  workflows:/{on=1; next} /^  [a-z]/{on=0} on' templates/ci.yml | grep -cE 'actionlint|zizmor'` prints at least 2, and `actionlint templates/ci.yml` exits 0.
- [ ] `grep -c 'actionlint' .github/workflows/check.yml` prints at least 1, and `grep -c 'ships every tool' .github/workflows/check.yml` prints 0.
- [ ] Gate: `make check test` passes.

## Phase 14: Small template corrections

**Depends on**: 1 (shared `scripts/install-dotfiles.sh`), 13

### Context

- Ids: SC-C18, SC-C19, SC-C20, SC-C31, SC-C34.
- `templates/dependabot.yml` — every update entry; "A PR that bumps the tag raises that floor too."
- `templates/ci.yml` — header "A tag is mutable: whoever controls the upstream repository can repoint it…".
- `templates/make-help.awk` — 4-space indent against `templates/.editorconfig`'s 2.
- `templates/Dockerfile.go` — the "Dependencies alone…" `go mod download` layer.
- `templates/.gitignore` — the root-anchored `/vendor/` entry.
- `templates/Makefile` — the `$$` tutorial comment at the top.
- `templates/setup-dev-tools.sh` — `YELLOW` and `warn()`, 0 callers.
- `scripts/install-dotfiles.sh` — header step 8 and the closing `command -v gh` block.

### What to build

- Each Dependabot entry gains `commit-message: { prefix: "chore(deps)" }`. The "raises that floor" sentence goes.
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

## Phase 15: Runbook corrections

**Depends on**: 13

### Context

- Ids: SC-C8 part 2, SC-C6, RG-C2 guide half.
- `guides/new-project.md` — the comment "# without a remote: git init -b main …"; "A private repository needs GitHub Pro, Team or Enterprise for rulesets"; Set up the agent files steps 2 and 3.

### What to build

- The no-remote comment ends ", then skip steps 2 and 3".
- The ruleset note reads: "A free private repository skips this step: rulesets need GitHub Pro, Team or Enterprise."
- Agent files step 2 reads: "Write `AGENTS.md` with what the global claude/global.md cannot know: the project and its project-only rules. `/init` drafts it." The existing link on claude/global.md stays.
- Agent files step 3 goes.

### Acceptance criteria

- [ ] `grep -c 'skip steps 2 and 3' guides/new-project.md` prints 1.
- [ ] `grep -c 'decisions.md' guides/new-project.md` prints 0.
- [ ] Gate: `make check test` passes, the `rows` stage included.
