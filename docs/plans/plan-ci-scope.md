# Plan: Scoped checks and CI

> Source PRD: n/a

## Goal

- `make check` and CI run only the areas a change touches; `make check-all` and a weekly run cover everything.
- One path map per repository feeds both, so they cannot drift.
- Owner ruling 2026-12-04: gates, checks and CI stay specific and lean in every repository.

## Architectural decisions


**Path map.** Each repo with two or more areas keeps exactly one path map. CI and `make` both read it.
- Default form: `scripts/areas` plus `scripts/changed-areas.sh`, copied from the handbook's `templates/`. gyva is the exception: `scripts/local_gate.py` stays its map.
- `scripts/areas` format: one line per area, `name pattern...`. Patterns are bash globs, and `*` crosses `/`. `#` starts a comment.
- A path selects every area whose pattern matches it.
- `shared` names the build, CI, toolchain and selector files. A shared path selects every area.
- `none` selects nothing, and only applies when no real area matches.
- A path that no line matches selects every area, so an unmapped path is never silently skipped.
- `changed-areas.sh` takes `[--base SHA | --all | --list]` and prints one area per line.
  - It diffs with `--no-renames`, so both the old and the new path count.
  - Exit is non-zero on any git error. A caller then fails instead of running nothing.
- Local diff: from the merge-base of HEAD and `origin/<default>` to the working tree, plus untracked files. The default branch is read from `refs/remotes/origin/HEAD`, else `main`.
- CI diff: `--base` is `github.event.before` on push and the PR base SHA on pull_request. Schedule, dispatch and `workflow_call` pass `--all`.
- Base fallback: a zero or unreachable base falls back to the merge-base with `origin/<default>`. If that merge-base is HEAD (a push to the default branch), or the remote is missing, every area runs.

**Local gate.**
- `make check` runs the always-on checks, then `check-<area>` for each selected area. No change selected means no area runs.
- `make check-all` runs every area (`changed-areas.sh --list`) plus the audits. A missing `check-<area>` target fails loudly.
- `check-all` is the gate for critical changes, for releases, and for landing where no CI exists.
- The pre-push hook runs `make check`. It covers the unpushed commits and the dirty tree.
- Always-on: cross-file checks that take seconds. Each repo names them below with the reason.

**CI.**
- One CI workflow per repo. Its `changes` job runs `changed-areas.sh` and emits `<area>=true` outputs, which replaces `dorny/paths-filter`.
- Every area job is gated on `needs.changes.outputs.<area> == 'true'`.
- Always-on CI jobs: `changes`, `secrets` (gitleaks), and the repo's named seconds-scale cross-file checks. Prose and doc checks run only in the `docs` area. Workflow lint runs only in the `ci` area.
- Docs-only pushes run only the always-on jobs and `docs`. A comment-only code change still runs its area.
- Concurrency group `<wf>-${{ github.event_name }}-${{ github.ref }}`.
  - `cancel-in-progress` applies off the default branch only. On the default branch each push diffs against its own `before`, so a cancelled run would leave that push unchecked.
  - Deploy workflows never cancel, because an aborted rsync leaves a half-uploaded site.
- With a `pull_request` trigger (public repos only), `changes` and `secrets` skip PRs from the same repo. Their push run already covered the commit.
- A weekly `schedule` and `workflow_dispatch` run every area. Repos that already run daily (gyva) keep that schedule.
- A release must not rest on a scoped run. `release.yml` calls `ci.yml` via `workflow_call` with `all: true`, or gyva's unscoped release-branch run gates the release.
- Required checks: require only the aggregate job `ci-ok`. It has `if: always()` and needs every job, and fails on any `failure` or `cancelled`. Skipped jobs pass.
  - No repo has branch protection today. So `ci-ok` ships in the template only.
- Single-area repos whose gate takes under 10 s use trigger-level `on.push.paths` and no areas file. Their workflow `paths` list is the only map.
  - Those repos also add `workflow_dispatch` and `timeout-minutes`.
  - This form is valid only without required checks. A path-skipped workflow never reports, so a required check would wait forever.


## Phase 1: Scoped areas in the project templates

**Depends on**: none

### Context
- `templates/ci.yml` — `changes` uses dorny/paths-filter. It skips on schedule, and security jobs use `!cancelled()`.
- `templates/Makefile` — `check`, `push-gate`, `be-check`, `fe-check` and `prod-release`; `prod-release` checks for a green push run.
- `templates/pre-push.sh` — runs `make push-gate`.
- `templates/release.yml` — runs no tests and trusts the push run.
- `guides/new-project.md` lines 64-68, 126 and 151; `README.md` line 67 — name the files above.
- `scripts/check-repo.sh` — has no workflow lint.

### What to build
- New `templates/changed-areas.sh` and `templates/areas`, with the semantics in the standard.
  - Areas: `shared` (Makefile, scripts/areas, scripts/changed-areas.sh, .github/workflows/ci.yml, scripts/setup-dev-tools.sh), `none` (.gitignore, .editorconfig, LICENSE, .vscode/\*, .claude/\*, .devcontainer/\*), `docs *.md`, `ci .github/*`.
  - Stack areas sit in `# >>> stack:` blocks: `backend backend/*` (go and python blocks), `frontend frontend/*`, `database database/* docker-compose.prod.yml`.
- New `scripts/test-changed-areas.sh`. It builds a temp git fixture with an `origin` and covers:
  - docs-only, shared, unmapped and `none` paths;
  - an untracked file and a rename;
  - a zero base and an unreachable base, each on a branch and on the default branch;
  - `--list`, plus a non-zero exit on a git error.
- `templates/Makefile`:
  - Rename `be-check` to `check-backend` and `fe-check` to `check-frontend`.
  - Add `check-database: check-backend`, because sqlc diff reads the schema.
  - Add `check-docs`, holding the current HANDBOOK prose scan.
  - Add `check-ci`, running actionlint via `docker run` of `ACTIONLINT_IMAGE` (version plus sha256 digest, set once here).
  - Replace `check` with the scoped recipe. Run `scripts/changed-areas.sh` in the shell, never `$(shell)`, so a failure stops make.
  - Add `check-all`. Delete `push-gate`. Update `CLASS_developer`.
  - `prod-release`: drop the gh CI-run check, keep the pushed-to-`origin/main` check, and rewrite its comment.
- `templates/ci.yml`:
  - Add `workflow_dispatch` and `workflow_call: inputs: all: {type: boolean}`.
  - Schedule comment: the schedule now runs every area.
  - Set `cancel-in-progress: ${{ github.ref != format('refs/heads/{0}', github.event.repository.default_branch) }}`.
  - `changes` always runs with `fetch-depth: 0`. Its step has `shell: bash`, so pipefail applies. It picks `--all` or `--base`, then runs `scripts/changed-areas.sh … | sed 's/$/=true/' >> "$GITHUB_OUTPUT"`.
  - `changes` outputs `<area>: ${{ steps.areas.outputs.<area> == 'true' }}` for docs, ci, backend, frontend and database.
  - Add a same-repo `pull_request` guard on `changes` and `secrets`.
  - Stack jobs run `make check-<area>`. Security jobs drop the `schedule`/`!cancelled()` branches; deadcode stays schedule-only.
  - New `workflows` job (ci area): `make check-ci`.
  - New `ci-ok` aggregate job.
  - Rewrite the header comment.
- `templates/release.yml`: add job `ci: uses: ./.github/workflows/ci.yml` with `all: true`, set `image: needs: ci`, and rewrite the header.
- `templates/pre-push.sh`: `exec make check`, with a comment saying the scope covers unpushed commits and the dirty tree.
- `scripts/check-repo.sh`: new `workflows` stage. It runs `ACTIONLINT_IMAGE`, read from `templates/Makefile`, over `.github/workflows/*.yml`, `templates/ci.yml` and `templates/release.yml`. Without docker it skips with a notice, as `check_lint` does.
- `guides/new-project.md`:
  - Copy the two new files into `scripts/`.
  - Add `scripts/areas` to the stack-deletion `sed` list.
  - Step 151 becomes `make check-all`; line 68 names `check-docs`.
- `README.md`: index `templates/areas`, `templates/changed-areas.sh` and `scripts/test-changed-areas.sh`, and fix the pre-push row.

### Acceptance criteria
- [x] `make test-changed-areas` passes.
- [x] `make workflows` passes on `templates/ci.yml` and `templates/release.yml`.
- [x] `grep -c 'paths-filter\|push-gate\|be-check\|fe-check' templates/ci.yml templates/Makefile templates/pre-push.sh README.md guides/new-project.md` prints 0 for every file.
- [x] `make -C "$(mktemp -d)" -f "$PWD/templates/Makefile" help` lists `check`, `check-all` and `check-<area>` under DEVELOPER.
- [x] `make check-all` passes in the handbook.

## Phase 2: Scope the handbook's own CI and `make check`

**Depends on**: 1

### Context
- `.github/workflows/check.yml` — one job runs `make -k check test` (about 135 s) on every push, docs-only pushes included (about 78% of commits).
- `Makefile` — `TESTS`, `test` and `test-%`.
- `.claude/settings.json` — the Stop hook runs `scripts/check-repo.sh all` (about 3 s).
- `AGENTS.md` — the `make check` line.

### What to build
- New `scripts/areas`:
  - `shared`: Makefile, scripts/areas, templates/changed-areas.sh, .github/workflows/check.yml.
  - `tests`: scripts/\*, plugin/\*.sh, plugin/hooks/\*.
  - `setup`: scripts/setup-dev-machine.sh, scripts/install-dotfiles.sh, scripts/test-setup-dev-machine.sh, scripts/lib/\*, install.sh, claude/\*, dotfiles/\*, templates/ssh_config.
  - `none`: \*.md, docs/\*, guides/\*, reference/\*, templates/\*, .claude/\*, LICENSE, .gitignore, .editorconfig.
- Verify the `tests` and `setup` lists by grepping the `REPO_ROOT`/`HANDBOOK_DIR` reads in `scripts/test-*.sh`.
- The handbook calls `templates/changed-areas.sh` with `AREAS_FILE=scripts/areas`. One copy, dogfooded.
- `Makefile`:
  - `check-tests` runs `$(filter-out test-setup-dev-machine,$(TESTS))`; `check-setup` runs `test-setup-dev-machine`.
  - `check` runs `check-repo.sh all` (always-on), then the scoped `check-<area>`.
  - `check-all` runs `check-repo.sh all` plus `test`.
- All check-repo stages stay always-on: about 3 s together. links, readme, contracts and language span docs and code, so splitting them risks a missed contract.
- The Stop hook stays `check-repo.sh all`.
- `check.yml`:
  - Add `schedule: cron "0 4 * * 1"` and `workflow_dispatch`.
  - Group `check-${{ github.event_name }}-${{ github.ref }}`, with cancel off on `main`.
  - `changes` job as in the template, outputting `tests` and `setup`.
  - `check` job (no needs): `make check-repo` plus `make workflows`. Docker is present on the runner.
  - `test` job (if tests): `make -k check-tests`.
  - `test-setup` job (if setup): `make check-setup`, `timeout-minutes: 10`.
  - No `ci-ok`, because no protection exists. No pull_request trigger.
- `AGENTS.md`: `make check` runs every self-check stage plus the changed areas' fixture tests. `make check-all` runs every test.

### Acceptance criteria
- [x] `make check-all` passes.
- [x] `make workflows` passes on `.github/workflows/check.yml`.
- [x] With only a `.md` edit in the tree, `make check 2>&1 | grep -c 'scripts/test-'` prints 0.
- [x] `AREAS_FILE=scripts/areas templates/changed-areas.sh --base HEAD~1` on a `plugin/scripts/*.sh`-only commit prints `tests` only.
- [ ] On a docs-only push, `gh run view <id> --json jobs --jq '[.jobs[]|select(.conclusion=="skipped").name]'` prints `["test","test-setup"]`.

