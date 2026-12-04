# Plan: Code quality gates per stack

> Source PRD: n/a

## Goal

- Every scaffolded repo fails its own `make check` on complexity, size, boundary, suppression and annotation debt.
- Gates replace prose: `reference/stack-conventions.md` keeps rules no tool checks, and states no threshold.
- Landing order: after the rules and harness plans, beside scaffolding phase A, after ops' `guides/new-project.md` step-2 clause.

## Architectural decisions

- Caps: cyclomatic 15 and 50 statements per function in every stack. Python and TS cap files at 600 lines.
- Go adds `gocognit` 20 and no file cap. Numbers live only in templates and `templates/test_structure.py`.
- Python keeps `max-args = 7`; TS and Go get no parameter cap.
- New templates: `templates/pyproject-tools.toml`, `templates/oxlintrc.json`, `templates/test_structure.py`, `templates/pre-push.sh`.
- `templates/golangci.yml` gets no commented `new-from-merge-base`; its forbidigo block goes.
- `reportUnusedDisableDirectives` appears once, in `templates/oxlintrc.json`.
- The stack-conventions fetch sentence stays; no fetch lint.
- Python boundaries: import-linter `private_modules` and `acyclic_siblings`, active, no `layers`. The boundary sentence is stated once, page-wide.
- No template holds an oversize or shrink-only list.
- Suppression rules live in each stack's tool settings, not in prose.
- The pre-push hook is installed with `ln -sf`; `plugin/scripts/git-guard.sh` blocks `core.hooksPath`.
- `deadcode` runs on schedule only.
- `exclude-newer = "3 days"` sits in the fragment's `[tool.uv]` table.
- The per-phase gate is `make check test`, as CI runs it.
- Every phase edits `reference/stack-conventions.md`, `templates/Makefile`, `templates/ci.yml` or `guides/new-project.md`. These are choke files, so phases run as one chain.
- Each stack phase edits Makefile and ci.yml step lists in parallel. Phase 12 collapses CI onto make under SC-F1 (a).
- Sibling repos adopt the templates through their own ratchets; nothing here edits them.

## Inventory

- `reference/stack-conventions.md` — owned; every stack section shrinks to rules no gate checks.
- `templates/pyproject-tools.toml`, `templates/test_structure.py` (new) — Python lint, type, test, import config and structure test.
- `templates/oxlintrc.json` (new) — the one TS rule set.
- `templates/pre-push.sh` (new) — pre-push hook running `make push-gate`.
- `templates/golangci.yml` — Go linters, caps, boundary guard.
- `templates/Makefile` — `be`, `be-check`, `fe-check`, `check`, `CLASS_developer`.
- `templates/ci.yml` — stack jobs and `security-*` jobs.
- `templates/setup-dev-tools.sh`, `templates/devcontainer.json` — Go toolchain pin, uv sync mode.
- `templates/vscode-settings.json` — formatter blocks.
- `templates/Dockerfile.go`, `templates/Dockerfile.python` — link flags, sync mode, uvicorn target.
- `guides/new-project.md` (scaffolding owns) — stack-step clauses only. Steps "Copy the base files" 1, "Scaffold the stack" 2-3, "Set up the toolchain" 1-2, "Fill the templates" 2. Also the Prerequisites `<project-go-version>` input row.
- `README.md` (rules owns the row rule) — rows of files this plan adds or makes false; one row per line, no re-padding.
- `scripts/test-dockerfiles.sh — stub_python(), stub_edge()`, `templates/Dockerfile.edge` COPY line (scaffolding owns) — this plan's edits land first.
- Lands from the harness plan, before this plan: the gitleaks block in `templates/setup-dev-tools.sh` and the mounts in `templates/devcontainer.json`.
- Lands from scaffolding phase B, after this plan: non-stack blocks of `templates/Makefile`, `templates/ci.yml`, `templates/setup-dev-tools.sh`, both Dockerfiles.
- Lands from the rules plan, before this plan: `plugin/scripts/check-docs.sh`, which Phase 11 calls.

## Open questions / Risks

Owner forks gating this plan; all are answered before the plan starts.

- TS-F1: ship a React structure test against feature-to-feature imports?
  - (a) `templates/frontend-structure.test.ts` via `import.meta.glob`, copied to `src/test/structure.test.ts`; +25-35 lines, new template kind, misses dynamic `import()`.
  - (b) shared-folder overrides only; measured drift (13 imports over 4 pairs) stays possible.
  - Recommended: (a). Gates Phase 4.
- TS-F2: knip, after its TS 7 probe passes: gate step or on-demand script?
  - (a) gate in `fe-check` and `frontend-ci`; a false positive blocks until `knip.json`. No TS dead-code measurement backs it.
  - (b) script only; dead code waits for `/nico:cleanup`.
  - Recommended: (b). Gates Phase 6.
- GO-F: golangci-lint as prebuilt binary everywhere, or built from source everywhere?
  - (a) binary: `GO_TOOLCHAIN` goes; a new Go minor waits for a lint release.
  - (b) source: CI `install-mode: goinstall`; unsupported upstream, slower CI.
  - Recommended: (a). Gates Phases 9 and 12.
- SC-F1: do project CI jobs call their stack's make gate instead of repeating commands?
  - (a) yes: one command list, no drift; one UI step per gate, no lint annotations; −45 to −100 ci.yml lines.
  - (b) no: two lists, drift fixed by hand.
  - Recommended: (a). Gates Phase 12.
- CP-F1: do unchecked stack rules load via a path-scoped user rule file?
  - (a) `claude/rules/stack.md`, linked into `~/.claude/rules/` by scaffolding phase B after a probe; tokens in every matching session.
  - (b) stack-conventions stays on-demand.
  - Recommended: (b). Gates Phase 13.
- RG-F1: do the prose caps and history check gate every scaffolded project's docs?
  - (a) template `check` calls the shared script; teammates without the clone skip it; existing repos need a distill pass.
  - (b) handbook only.
  - Recommended: (a). Gates Phase 11.

A phase whose fork answer voids it is deleted before the run starts. Each fork-dependent criterion names one check per answer.

Risks and corrections against the current repo:

- The Python app rename moves into Phase 1. Without it, the new `ANN` and `ARG` rules fail the scaffold's `api.py`.
- The depguard `desc` texts hold no `<domain>`: Phase 10 adds `backend/.golangci.yml` to the guide's placeholder grep.
- `grep -c fetch-depth` cannot prove the diff-scoped block gone: three other jobs keep `fetch-depth: 0`. Phase 9 greps the deleted comment instead.
- `templates/vscode-settings.json` holds eight Prettier blocks; Phase 5 deletes every one.
- The architecture skill belongs to the skills plan. Phase 2 greps `reference` only.
- SC-F1 (a) runs `uv audit` inside `make be-check` beside the `security-python` job; the Makefile keeps `uv audit` by design.
- CP-F1 (a): the `claude/rules/stack.md` README row lands with the file in Phase 13 (README rule). `docs/plans/plan-scaffolding.md` phase 17 also adds it; that clause must drop first.
- The `exclude-newer` replay needs two runs at least 24 h apart; it is Phase 14, the last phase.
- ty and oxlint rule names come from vendor docs, not local runs. Both tools exit non-zero on warnings, so scaffold criteria catch an unknown name.
- Local golangci-lint is 2.14.0; the template pins v2.15.0. Go probes run the pinned release.

## Phase 1: Python tool config template

**Depends on**: none

### Context

- `reference/stack-conventions.md` — Python section: the ruff block, its four bullets, the pytest block.
- `guides/new-project.md` — "Set up the toolchain" step 2: the `printf '\n[tool.uv]...'` line and the "append the [tool.pytest] block" comment.
- `templates/Makefile — be`, `templates/Dockerfile.python` CMD: `<package>.api:app`.
- `scripts/test-dockerfiles.sh — stub_python()`: writes `src/stub/api.py`.
- `README.md` — template rows.

### What to build

- New `templates/pyproject-tools.toml`, appended to `backend/pyproject.toml`. At most one why-comment per table. Tables:
  - `[tool.uv]`: `required-version = ">=<uv-version>"`, `exclude-newer = "3 days"`.
  - `[tool.ruff]`: `line-length = 100`.
  - `[tool.ruff.lint]`: today's `extend-select` without `PLC2701`, plus the codes below. Keep the `extend-select` why-comment.
    - Added: `PLR0913`, `ANN001`, `ANN201`, `ANN202`, `ANN401`, `PGH003`, `PGH004`, `ARG`, `DTZ`, `SLF001`, `TID251`.
    - No `preview`, no `explicit-preview-rules`: `PLC2701` was the only preview rule, and it never fires inside one package.
  - `[tool.ruff.lint.mccabe] max-complexity = 15`; `[tool.ruff.lint.pylint] max-args = 7`. `max-statements` stays ruff's default 50, unstated.
  - `[tool.ruff.lint.per-file-ignores] "tests/**" = ["ANN", "ARG"]`. No `SLF001` exemption, so private access in tests fails.
  - `[tool.ruff.lint.flake8-tidy-imports.banned-api] "__future__.annotations".msg = "Python 3.14+ evaluates annotations lazily"`, comment: delete for a floor below 3.14.
  - `[tool.ty.rules]`: `blanket-ignore-comment`, `missing-type-argument`, `unsound-assignment`, `unsound-return`, `unsound-yield`, `dynamic-function-decorator-return` at `"error"`; `possibly-unresolved-reference = "warn"`.
  - `[tool.pytest]`: `testpaths = ["tests"]`, `strict = true`, `markers = ["<marker>: needs a real backend"]`, `addopts = ["-m", "not <marker>", "--import-mode=importlib"]`.
- Guide step 2:
  - Title sentence: "Append the Python tool config, and add uvicorn and its dev tools. Write the app factory, a smoke test and an integration test."
  - The `printf '[tool.uv]…'` line and the pytest comment become `cat "$HANDBOOK/templates/pyproject-tools.toml" >> backend/pyproject.toml && sed -i 's|<uv-version>|<uv-version>|; s|<marker>|<pytest-marker>|; s|<package>|backend|' backend/pyproject.toml`. The fill runs before `uv add`, which reads `required-version`.
  - Expected gains: `grep -c max-complexity backend/pyproject.toml` prints `1`.
  - The app moves to `backend/src/backend/_api.py`. Signatures are annotated with `collections.abc` types and no `Any`; the unused `receive` becomes `_receive`.
  - The step writes `backend/src/backend/__init__.py` as `from backend._api import app`, `__all__ = ["app", "main"]` and the annotated `main() -> None` that `uv init` wrote. The smoke test stays unchanged.
- `templates/Makefile — be` and `templates/Dockerfile.python` CMD start `uvicorn --factory <package>:app`.
- `scripts/test-dockerfiles.sh — stub_python()` writes `src/stub/_api.py` and the same `__init__.py` re-export.
- `reference/stack-conventions.md` Python section:
  - Delete the ruff intro line, the ruff block, the four bullets, the line "Configure pytest in `pyproject.toml`…" and the pytest block.
  - Add: "Lint, type and test config: `[pyproject-tools.toml](../templates/pyproject-tools.toml)`; `make check` runs it." and "Every Python repo appends the fragment, however small."
  - Add: "The fragment's `exclude-newer` holds back uploads younger than three days; `exclude-newer-package` exempts a named security fix."
  - Delete "`strict = true` turns unregistered markers and unknown config keys into errors."
  - The ty line becomes: "Type-check with ty, not mypy; ty does not report missing annotations, ruff `ANN` does."
- `README.md`: one row for `templates/pyproject-tools.toml`: "Python lint, type, test and uv config; appended to `backend/pyproject.toml`".
- Keep the Phase 1 scratch scaffold; Phase 14 replays its lock.

### Acceptance criteria

- [ ] `grep -c 'max-complexity = 15\|max-args = 7\|exclude-newer = "3 days"\|--import-mode=importlib' templates/pyproject-tools.toml` prints `4`, and `grep -c 'preview\|PLC2701' templates/pyproject-tools.toml` prints `0`.
- [ ] In a scratch dir, run the guide's Python lines of "Scaffold the stack" step 2 and "Set up the toolchain" step 2. Then `cd backend && uv run ruff check . && uv run ruff format --check . && uv run ty check . && uv run pytest` exits 0.
- [ ] In that scaffold, pipe a stdin file to `uv run ruff check --stdin-filename src/backend/x.py -`. It holds `from __future__ import annotations`, `import datetime`, `import os  # noqa` and `def f(x): return datetime.datetime.now()`. Ruff reports TID251, PGH004, ANN001, ANN201 and DTZ005.
- [ ] `grep -c 'max-complexity = 20\|exclude = \[\]\|paid provider\|unregistered markers' reference/stack-conventions.md` prints `0`.
- [ ] `grep -c 'exclude-newer-package' reference/stack-conventions.md` prints `1`.
- [ ] `make test-dockerfiles` passes.
- [ ] `make check test` passes.

## Phase 2: Import contracts and structure test

**Depends on**: 1

### Context

- `templates/pyproject-tools.toml` — ruff table and new `[tool.importlinter]`.
- `templates/Makefile — be-check`; `templates/ci.yml` — `backend-python-ci`.
- `guides/new-project.md` — "Set up the toolchain" step 2: `uv add --dev` line, test copy.
- `reference/stack-conventions.md` — Python lines "A project test under `tests/`…" with its two bullets, "A package's `__init__.py` is its public interface…", the dev-group line.
- `README.md` — template rows.

### What to build

- Probe first: a two-package fixture `a`, `b` under one root package, with both contracts configured. `b` importing `a._impl` and an `a`↔`b` cycle must each fail `lint-imports`.
  - Both fail as expected: land both contracts.
  - A contract type is unknown or does not fire: ship only the contract that passed. Keep the page's `_private` line only with `private_modules`; report the failing case.
- `templates/pyproject-tools.toml`:
  - `extend-select` gains `PLC0415`.
  - `[tool.importlinter] root_package = "<package>"` with the contracts the probe kept, from `private_modules` and `acyclic_siblings`; no `layers`.
- `uv run lint-imports` runs as a `be-check` line and as a `backend-python-ci` step after `Typecheck`.
- Guide step 2: the dev group line gains `import-linter`. The step copies `templates/test_structure.py` into `backend/tests/`.
- New `templates/test_structure.py`, one pytest file over `src` only, constants on top: `MAX_LINES = 600`, `MIN_NAME = 3`.
  - Two checks: module line cap; def and class name length. No oversize list, no init check, no test-file cap.
- `reference/stack-conventions.md`:
  - New section `## All stacks` above `## Node/TypeScript`: "Domain code imports no HTTP or database package; a feature imports only itself and shared code."
  - The structure-test line and its two bullets become: "`[test_structure.py](../templates/test_structure.py)` holds what ruff cannot check."
  - The `__init__.py`/`_private.py` paragraph becomes: "A package's `__init__.py` is its interface; `lint-imports` fails an import of another package's `_private` module."
  - The dev-group line lists `pytest`, `ruff`, `ty`, `import-linter`.
- `README.md`: one row for `templates/test_structure.py`: "Python structure test: module line cap and name length; copied to `backend/tests/`".

### Acceptance criteria

- [ ] `grep -c 'type = "private_modules"\|type = "acyclic_siblings"' templates/pyproject-tools.toml` equals the number of contracts the probe saw fire.
- [ ] In a fresh scaffold per the guide, `cd backend && uv run lint-imports` reports every contract kept.
- [ ] In that scaffold, `uv run pytest tests/test_structure.py` passes, and fails after adding a 601-line module under `src/backend/`.
- [ ] `grep -c 'lint-imports' templates/Makefile templates/ci.yml` prints `1` for each file.
- [ ] `grep -c 'PLC2701\|1,000\|at least 3 characters' reference/stack-conventions.md` prints `0`.
- [ ] `make check test` passes.

## Phase 3: Python lock, audit and page trims

**Depends on**: 2

### Context

- `templates/Dockerfile.python` — two `uv sync --frozen` lines, `ENV`.
- `templates/setup-dev-tools.sh` — python block: `uv sync --frozen` and its comment.
- `templates/ci.yml` — `backend-python-ci` `Audit` step, `security-go` as the job shape.
- `reference/stack-conventions.md` — Python sentences named below.

### What to build

- `templates/Dockerfile.python`: both syncs use `--locked`; `ENV` adds `UV_PYTHON_DOWNLOADS=never`.
- `templates/setup-dev-tools.sh`: `uv sync --locked`; comment "# --locked: the lockfile is the contract; a setup never rewrites it."
- `templates/ci.yml`: a `security-python` job inside the python stack markers.
  - It uses `security-go`'s `if:` with the backend output, setup-uv at the pinned SHA, and runs `uv audit --locked`.
  - The `Audit` step and its comment leave `backend-python-ci`; scheduled runs then audit Python too. The Makefile keeps `uv audit`.
- `reference/stack-conventions.md` Python section:
  - "Commit `uv.lock`…" paragraph becomes: "Commit `uv.lock`. CI and the image run `uv sync --locked`, which fails on a lock out of sync with `pyproject.toml`."
  - Delete "The `Dockerfile.python` base tag repeats the pin literally."
  - Delete "CI's setup-uv reads it with `resolution-strategy: lowest`, so CI runs the floor; the base tag repeats it."
  - Delete "CI runs pytest with `--durations=10`: the slowest tests show in every log, as a report, never a gate."
  - Delete "`uv audit` is a preview feature and prints an experimental warning; its output may change."
  - Add: "Modules pass frozen dataclasses; pydantic validates at the wire and on file input."

### Acceptance criteria

- [ ] `grep -c 'uv sync --frozen' templates/Dockerfile.python templates/setup-dev-tools.sh` prints `0` for each file.
- [ ] `make test-dockerfiles` passes.
- [ ] `actionlint templates/ci.yml` exits 0, and `sed -n '/^  backend-python-ci:/,/^  [a-z-]*:$/p' templates/ci.yml | grep -c 'uv audit'` prints `0`.
- [ ] `grep -c 'repeats the pin\|the base tag repeats it\|durations\|preview feature' reference/stack-conventions.md` prints `0`, and `grep -c 'frozen dataclasses' reference/stack-conventions.md` prints `1`.
- [ ] `make check test` passes.

## Phase 4: oxlint template

**Depends on**: 3

### Context

- Gated by TS-F1.
- `reference/stack-conventions.md` — Node/TypeScript lines "Lint with oxlint in type-aware mode…" through "…`--deny-warnings` makes a warning fail the gate."; Package scripts block; React line "Code leaves a feature folder only when…".
- `guides/new-project.md` — "Scaffold the stack" step 2 `pnpm create vite` line.
- `README.md` — template rows.

### What to build

- New `templates/oxlintrc.json`, copied to `frontend/.oxlintrc.json`:
  - `options`: `{"typeAware": true, "reportUnusedDisableDirectives": "error"}`.
  - `plugins`: `typescript`, `react`, `oxc`, `import`, `vitest`.
  - `categories`: `correctness` and `suspicious` at `error`.
  - Rules at `error`: `typescript/no-misused-promises`, `typescript/switch-exhaustiveness-check`, `typescript/no-explicit-any`, `typescript/no-non-null-assertion`, `typescript/no-unsafe-assignment`, `-return`, `-member-access`, `-call`, `-argument`, `typescript/only-throw-error`, `typescript/no-deprecated`, `typescript/ban-ts-comment`, `import/no-cycle`, `vitest/no-focused-tests`, `vitest/no-disabled-tests`, `react/rules-of-hooks`, `react/only-export-components`.
  - Caps at `error`, tests included: `complexity` 15, `max-statements` 50, `max-lines` 600 with `skipBlankLines: true`.
  - `no-restricted-imports` overrides: `src/components/**` forbids `@/features/*` and relative `features/` paths.
  - A separate `src/lib/**` override forbids those plus `@/components/*`, since an override replaces the rule entry.
- Guide: the `pnpm create vite` line appends `&& cp "$HANDBOOK/templates/oxlintrc.json" frontend/.oxlintrc.json`.
  - The same line rewrites `frontend/src/main.tsx` without create-vite's `getElementById('root')!`.
  - The rewrite binds the element, throws `new Error('no #root element')` when it is null, then calls `createRoot`.
- Package scripts block: `pnpm add -D typescript@~7.0 oxlint oxlint-tsgolint prettier vitest`; `scripts.lint="oxlint --deny-warnings"`.
  - If `options.typeAware` does not reach the CLI, the script keeps `--type-aware`.
- `reference/stack-conventions.md`:
  - The four lint paragraphs become: "Lint with oxlint from `[templates/oxlintrc.json](../templates/oxlintrc.json)`; a project adds or tunes rules and never switches a category off."
  - Delete "`build` stays `tsc -b && vite build`, as create-vite writes it."
  - "Code leaves a feature folder only when…" becomes: "A feature imports `components/`, `lib/` and itself. `components/` and `lib/` import no feature, and `lib/` imports no `components/`."
- TS-F1 (a): new `templates/frontend-structure.test.ts`, copied to `src/test/structure.test.ts` by the same guide line.
  - It reads `import.meta.glob('/src/features/**/*.{ts,tsx}', { query: '?raw', eager: true })` and fails on any sibling-feature import. One README row.
- TS-F1 (b): only the overrides ship.
- `README.md`: one row for `templates/oxlintrc.json`: "oxlint rule set: categories, type-aware rules, caps, shared-folder imports; copied to `frontend/.oxlintrc.json`".

### Acceptance criteria

- [ ] In a fresh React scaffold per the guide, `pnpm --dir frontend run lint` exits 0, and `grep -c "'root')!" frontend/src/main.tsx` prints `0`.
- [ ] Probe files make `pnpm --dir frontend run lint` exit non-zero, one at a time:
  - an `async () => {}` passed to `onClick`;
  - a `.only` test;
  - a 700-line `.ts` file;
  - `import x from '@/features/a/x'` in `src/lib/y.ts`.
- [ ] Under TS-F1 (a): a scaffold file in `src/features/b/` importing `../a/x` fails `pnpm --dir frontend test`. Under (b): `test ! -e templates/frontend-structure.test.ts` exits 0.
- [ ] `grep -c 'oxlint oxlint-tsgolint' reference/stack-conventions.md` prints `1`, and `grep -c 'vite build\|Code leaves a feature' reference/stack-conventions.md` prints `0`.
- [ ] `make check test` passes.

## Phase 5: TS follow-ups: tsconfig, tests, pnpm, editor

**Depends on**: 4

### Context

- `reference/stack-conventions.md` — Node/TypeScript: "Type stripping erases types…" paragraph, the tsconfig JSON block, "Node never type-checks…", "Pin TypeScript to `~7.0`…".
- `reference/stack-conventions.md` — "`vitest related --run`…", Package scripts `test` sentence and `scripts.test`, React lines on return types, shadcn/`cn()`, the two test paragraphs.
- `reference/stack-conventions.md` — "Pin pnpm with `packageManager`…", "Use pnpm and commit `pnpm-lock.yaml`…", "Format with Prettier, the formatter the editor settings template names."
- `guides/new-project.md` — "Set up the toolchain" step 1: the `printf 'pnpm-lock.yaml\n' > .prettierignore` line inside the `cd frontend` span.
- `templates/Dockerfile.edge` — `COPY frontend/package.json frontend/pnpm-lock.yaml ./`.
- `scripts/test-dockerfiles.sh — stub_edge()`.
- `templates/vscode-settings.json`, `templates/devcontainer.json` — commented Node extensions.

### What to build

- tsconfig and type stripping:
  - The type-stripping paragraph becomes: "Type stripping erases types and nothing else. Enums, runtime namespaces and parameter properties fail at load; `erasableSyntaxOnly` makes `tsc` reject them first. Decorators fail at load too, and no flag rejects them."
  - The tsconfig JSON block is replaced by: "A Vite app keeps create-vite's tsconfig files; a package Node runs directly starts from `tsc --init` and adds `erasableSyntaxOnly` ([Node's settings](https://nodejs.org/api/typescript.html))."
  - "Node never type-checks. `tsc -b` does, as its own gate step." gains: "; a file outside every tsconfig `include` is checked by nothing, so widen `include`."
  - "Its `tsc -b` builds project references as before" goes. The remaining sentence keeps the source: "Pin TypeScript to `~7.0`, the Go-native compiler ([TypeScript 7.0](https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/))."
- Guide step 1, frontend-relative clauses prepended to the `printf 'pnpm-lock.yaml\n' > .prettierignore` line, before `pnpm run format`:
  - `sed -i 's/"compilerOptions": {/&\n    "noUncheckedIndexedAccess": true,\n    "exactOptionalPropertyTypes": true,/' tsconfig.app.json`;
  - `printf "import { expect, test } from 'vitest'\nimport App from './App'\n\ntest('App is a component', () => expect(App).toBeTypeOf('function'))\n" > src/smoke.test.ts`;
  - `touch pnpm-workspace.yaml`.
- Guide step 1: delete "Several Node packages share one root `.node-version`."
- Tests and React rules:
  - `scripts.test="vitest run"`. Delete "`test` runs `vitest run --passWithNoTests`: plain `vitest` watches and never exits, and a new package holds no test yet."
  - Delete "`vitest related --run <files>` runs only the tests that import the changed files, the cheap local check."
  - "Prefer explicit return types on non-trivial functions." goes; "Validate data with Zod at API boundaries." stays.
  - The shadcn sentence ends: "…the `cn()` helper from the `cn` package to conditionally combine Tailwind classes, and TanStack Query for server state."
  - "Test components with **@testing-library/react**." and the paragraph "Tests fake the single API client…" become two sentences:
    - "A React package adds `pnpm add -D jsdom @testing-library/react @testing-library/user-event` and sets `test.environment: 'jsdom'` in `vite.config.ts`."
    - "Component tests query by role and accessible name, use a real TanStack Query client and fake only the API client."
- pnpm workspace file:
  - The two pnpm paragraphs become: "Pin an exact `pnpm@<version>` in `packageManager`. Commit `pnpm-lock.yaml` and `pnpm-workspace.yaml`, which holds pnpm's settings, not `.npmrc`; every install runs `--frozen-lockfile`."
  - `templates/Dockerfile.edge`: `COPY frontend/package.json frontend/pnpm-lock.yaml frontend/pnpm-workspace.yaml ./`.
  - `stub_edge()` writes `pnpm-workspace.yaml`.
- Editor formatter:
  - `templates/vscode-settings.json`: top-level `"editor.defaultFormatter": "esbenp.prettier-vscode"`. Every per-language Prettier block and `[css]` go; `[python]` and `[go]` stay.
  - Page: "Format with Prettier." drops "the formatter the editor settings template names".
  - Probe: `curl -fsSo /dev/null 'https://marketplace.visualstudio.com/items?itemName=TypeScriptTeam.native-preview'`.
  - Exit 0 adds `// "TypeScriptTeam.native-preview",` to the commented Node block of `templates/devcontainer.json`; otherwise nothing changes.

### Acceptance criteria

- [ ] In a fresh React scaffold, `cd frontend && npx tsc -p tsconfig.app.json --showConfig | grep -c 'noUncheckedIndexedAccess\|exactOptionalPropertyTypes'` prints `2`, and `pnpm run typecheck` exits 0.
- [ ] In that scaffold, `pnpm --dir frontend test` passes. After `find frontend/src -name '*.test.ts*' -delete`, it exits non-zero.
- [ ] With the jsdom line applied, a test calling `render(<App />)` and `screen.getByRole(...)` passes `pnpm --dir frontend test`.
- [ ] `make test-dockerfiles` passes with the new COPY line.
- [ ] `grep -c 'no flag rejects them\|outside every tsconfig\|TanStack Query for server state' reference/stack-conventions.md` prints `3`.
- [ ] `grep -c '"module": "nodenext"\|passWithNoTests\|vitest related\|explicit return types\|own modules' reference/stack-conventions.md` prints `0`.
- [ ] `grep -c 'css-language-features\|"\[typescript\]"' templates/vscode-settings.json` prints `0`, and `grep -c '"editor.defaultFormatter": "esbenp.prettier-vscode"' templates/vscode-settings.json` prints `1`.
- [ ] `grep -c 'root .node-version' guides/new-project.md` prints `0`.
- [ ] `grep -c 'native-preview' templates/devcontainer.json` prints `1` if the marketplace probe exited 0, else `0`.
- [ ] `make check test` passes.

## Phase 6: knip probe

**Depends on**: 5

### Context

- Gated by TS-F2.
- `reference/stack-conventions.md` — Package scripts block.
- `templates/Makefile — fe-check`, `templates/ci.yml` — `frontend-ci` (TS-F2 a only).

### What to build

- Probe first: `pnpm dlx knip` read-only on one sibling frontend on TS 7.
  - Real findings and no TS 7 false positives: add `knip` to the `pnpm add -D` line and `scripts.knip="knip"`. No `knip.json` until a false positive needs one.
  - False positives or a crash: knip stops here; report the output; nothing lands.
- TS-F2 (a), probe passed: `fe-check` gains `cd $(FRONTEND_DIR) && pnpm run knip`; `frontend-ci` gains a `Dead code` step running `pnpm run knip`.
- TS-F2 (b), probe passed: the script only.

### Acceptance criteria

- [ ] Probe passed: an unused export in a fresh scaffold makes `pnpm --dir frontend run knip` exit 1. Probe failed: `grep -c knip reference/stack-conventions.md` prints `0`.
- [ ] `grep -c 'pnpm run knip' templates/Makefile templates/ci.yml` prints `1` for each file under TS-F2 (a) with a passed probe, else `0`; `actionlint templates/ci.yml` exits 0.
- [ ] `make check test` passes.

## Phase 7: golangci config

**Depends on**: 6

### Context

- `templates/golangci.yml` — `linters.enable`, `forbidigo.forbid` block with its three comment lines, `output.sort-order`.
- `reference/stack-conventions.md` — Go layout tree, "Each domain package owns its handler, service and store…", "Lint with golangci-lint v2… Its forbidigo rule shows how to guard a layer boundary."
- `README.md` — `templates/golangci.yml` row ("security linters, layer guard, goimports").

### What to build

- `templates/golangci.yml`:
  - Delete the `forbidigo.forbid` block and its comments; `forbidigo` stays enabled, so the default print ban applies.
  - Enable `depguard`, `cyclop`, `gocognit`, `funlen`, `exhaustive`, `noctx`, `sqlclosecheck`, `rowserrcheck`, `containedctx`, `fatcontext`, `iface`, `modernize`, `gomoddirectives`, `godox`.
  - `depguard.rules.domain-core`: `list-mode: lax`; files `**/internal/*/*.go`, `!**/internal/app/**`, `!**/internal/config/**`.
  - Its deny list: `net/http` ("domain core: HTTP lives in the domain's httpapi package"), `github.com/jackc/pgx` and `database/sql` ("domain core: SQL lives in the domain's postgres package").
  - `cyclop.max-complexity: 15`; `gocognit.min-complexity: 20`; `funlen: {lines: -1, statements: 50}`; tests not skipped.
  - `nolintlint: {require-explanation: true, require-specific: true}`; `gosec.config.global.nosec: true`; `linters.exclusions.warn-unused: true`.
  - `exhaustive.default-signifies-exhaustive: false`, comment: "an ignored member stands as an explicit empty case".
  - `errcheck.check-type-assertions: true`; `iface.enable: [identical, unused, opaque]`.
  - `issues: {max-issues-per-linter: 0, max-same-issues: 0}`; delete `output.sort-order`.
- `reference/stack-conventions.md` Go section:
  - Layout tree becomes:
    ```
    backend/
      cmd/<name>/main.go   # config, pool, server, shutdown
      internal/
        app/app.go         # wiring: stores, services, handlers, router
        config/            # environment and config loading
        <domain>/          # core: types, rules, ports.go with the interfaces it consumes
          httpapi/         # HTTP handlers, request and response types
          postgres/        # store; sqlc output in postgres/internal/db
    ```
  - "Each domain package owns…" becomes: "In Go, depguard's `domain-core` rule enforces the All stacks boundary for each domain core. Interfaces are declared by their consumer, in the core's `ports.go`."
  - The lint line becomes: "Lint with golangci-lint v2 from `[templates/golangci.yml](../templates/golangci.yml)`."
- `README.md` row: "golangci-lint v2 config: security linters, package-boundary guard, goimports".

### Acceptance criteria

- [ ] `golangci-lint config verify -c templates/golangci.yml` exits 0 on the pinned v2.15.0.
- [ ] In a scratch module with the template as `.golangci.yml`, probe files make `golangci-lint run ./...` report each of:
  - `depguard` (`internal/order/order.go` importing `net/http`);
  - `cyclop` (16 branches), `funlen` (55 statements), `nolintlint` (bare `//nolint`);
  - `exhaustive` (an enum member missing behind `default`), `noctx` (`exec.Command`), `errcheck` (unchecked `x.(T)`);
  - `godox` (`// TODO`), `gomoddirectives` (a `replace` line).
- [ ] `grep -c 'forbidigo rule\|<Method>\|sort-order' reference/stack-conventions.md templates/golangci.yml` prints `0` for each file.
- [ ] `make check test` passes.

## Phase 8: Go layout prose and sqlc

**Depends on**: 7

### Context

- `guides/new-project.md` — "Scaffold the stack" step 3: the `sqlc.yaml` printf and the `go get -tool` subshell.
- `reference/stack-conventions.md` — "`service.go` depends on a store interface…", "Test by layer…", "Write migrations in the repo root's `database/migrations/`…".

### What to build

- Guide `sqlc.yaml` `gen` block: `go: {package: db, out: internal/meta/postgres/internal/db, sql_package: pgx/v5, emit_pointers_for_null_types: true}`. The `sql` entry gains `strict_function_checks: true`.
- The subshell adds `go get github.com/jackc/pgx/v5` before `go tool sqlc generate` and ends with `go mod tidy`.
- `reference/stack-conventions.md`:
  - The store-interface and test-by-layer sentences become: "Test by layer. The core's service runs against a stateful in-memory fake of its `ports.go` store interface; handler tests never double the service. Store code and SQL run against a real database only; a fake cannot catch a wrong query."
  - Add: "Integration tests never truncate: each runs in a transaction rolled back in `t.Cleanup` through one helper, or owns its rows. A repo that must reset state has one reset helper and runs `-p 1`."
  - Delete the migrations-and-queries path line.

### Acceptance criteria

- [ ] In a scratch dir after guide step 3, `cd backend && go tool sqlc diff && go build ./... && go mod tidy -diff` exits 0.
- [ ] In that scaffold with the template as `.golangci.yml`, `golangci-lint run ./...` exits 0.
- [ ] `grep -c 'handler tests never double\|never truncate' reference/stack-conventions.md` prints `2`, and `grep -c 'sqlc/queries/' reference/stack-conventions.md` prints `0`.
- [ ] `make check test` passes.

## Phase 9: Go gate commands and toolchain pins

**Depends on**: 8

### Context

- Gated by GO-F.
- `templates/Makefile` — Go `be-check` block, its "# # `sqlc diff` fails on stale generated code…" line, "# Each gate runs its stack's ci.yml checks, so a green `make check` predicts a green CI.", `CLASS_developer`.
- `templates/ci.yml` — `backend-ci`: the diff-scoped lint comment block, "Check generated code is current", "Check format", the `-race` comment on `Test`; `backend-integration-tests` Go step; `security-go`; `backend-golangci` action step.
- `templates/Dockerfile.go` — line "# Fill <go-minor>; the base tag below says what it repeats."; `-ldflags="-s -w"`.
- `templates/setup-dev-tools.sh` — go block: `GOLANGCI_LINT_VERSION`, `GO_TOOLCHAIN="go<project-go-version>"`, the "Built from source" comment, the `go install` call.
- `templates/devcontainer.json` — commented Go feature with `"version": "<project-go-version>"`.
- `reference/stack-conventions.md` — shuffle and `-race` sentences, build-tag paragraph, the `go` directive paragraph.
- `guides/new-project.md` — the `go get -tool` line; Prerequisites `<project-go-version>` row; "Fill the templates" step 2 `sed`.

### What to build

- Toolchain line: the first `be-check` recipe line becomes `cd $(BACKEND_DIR) && ! grep -q '^toolchain ' go.mod || { echo 'go.mod has a toolchain line: run go get toolchain@none'; exit 1; }`.
  - `backend-ci` runs the same check as its first step after checkout, before any `go` command.
  - It runs first because any `go` command with an unknown `toolchain` line fails on the download.
  - Delete the page's `go` directive paragraph. `templates/Dockerfile.go` line 3 becomes "# Fill <go-minor>."
- Shuffle: `be-check` runs `go test -shuffle=on -race ./...`. A commented `be-integration` target runs `go test -tags=integration -count=1 -shuffle=on -race ./...` and joins `CLASS_developer`.
- ci.yml integration step: `go test -tags=integration -count=1 -shuffle=on -v -race ./...`. Delete the `-race` comment on `Test`.
- Format, probe first: `golangci-lint run` on a module with a misformatted file and `goimports` under `formatters`.
  - Non-zero exit: delete the goimports `be-check` line and the ci.yml "Check format" step.
  - Zero exit: the `be-check` line becomes `cd $(BACKEND_DIR) && out=$$(go tool goimports -l .) && test -z "$$out"`; ci.yml stays.
  - Either way, delete "# Each gate runs its stack's ci.yml checks, so a green `make check` predicts a green CI."
- Build tags: `backend-ci` step "Check build tags" runs `"! git grep -n '^//go:build' -- '*.go' | grep -v ':1://go:build integration$'"`.
  - The page paragraph becomes: "Unit tests carry no build tag; only integration test files start with `//go:build integration`. gopls loads untagged files only ([gopls settings](https://go.dev/gopls/settings#buildFlags))."
- Generated code: the ci.yml step body becomes `run: go tool sqlc diff`; delete the Makefile `sqlc diff` comment line.
- Delete the commented diff-scoped lint `fetch-depth` block in `backend-ci`.
- deadcode: the guide's `go get -tool` line adds `golang.org/x/tools/cmd/deadcode`.
  - `security-go` gains a step with `if: github.event_name == 'schedule'` and `run: out=$(go tool deadcode -test ./...) && test -z "$out"`.
  - A deadcode crash fails the step; a negated pipe would read green.
- Delete the page's shuffle and `-race` sentences.
- Go version pins, both GO-F options:
  - The devcontainer Go feature becomes `{}`.
  - The guide's Prerequisites row for `<project-go-version>` names only the `go` directive of `go.mod` and the `Dockerfile.go` minor.
  - The Fill `sed` drops `s|<project-go-version>|$GOV|g`; `GOV` stays for `GOMINOR`.
  - `GOLANGCI_LINT_VERSION` stays the one pin; the CI version-read step stays.
- GO-F (a), binary:
  - setup-dev-tools.sh installs the pinned release through upstream's documented install script, read from the official docs.
  - `GO_TOOLCHAIN` and the "Built from source" reason go; the comment says CI's action installs the same binary.
- GO-F (b), source:
  - `GO_TOOLCHAIN="go$(awk '$1 == "go" {print $2}' backend/go.mod)"`.
  - The CI action gets `install-mode: goinstall`.
- `templates/Dockerfile.go`: `-ldflags="-s"`, since `-s` implies `-w`.

### Acceptance criteria

- [ ] `grep -c 'goimports' templates/Makefile` prints `0` if the format probe exited non-zero, else `1` with the `out=$$(` form.
- [ ] `grep -c 'shuffle=on' templates/Makefile templates/ci.yml` prints `2` for each file.
- [ ] `grep -c 'goimports -l . | (! grep .)\|predicts a green CI' templates/Makefile` prints `0`.
- [ ] In the Phase 8 scaffold, uncomment the Go blocks and add `toolchain go1.99.0` to `go.mod`. `make be-check` then fails with the toolchain message.
- [ ] A scratch file with `//go:build intergration`, `git add`ed, makes the "Check build tags" command exit non-zero.
- [ ] `grep -c 'diff-scoped lint\|git status --porcelain\|deadcode -test ./... | grep' templates/ci.yml` prints `0`, and `actionlint templates/ci.yml` exits 0.
- [ ] `grep -c 'shuffle\|2–20×\|GOTOOLCHAIN=local' reference/stack-conventions.md` prints `0`.
- [ ] `grep -rc '<project-go-version>' templates/` prints `0` for every file.
- [ ] Run the go block of `templates/setup-dev-tools.sh` with scratch `HOME` and `GOBIN`. The installed `golangci-lint version --short` prints `2.15.0`.
- [ ] `grep -c 'install-mode: goinstall' templates/ci.yml` prints `1` under GO-F (b), `0` under (a).
- [ ] `make test-dockerfiles` and `make check test` pass.

## Phase 10: Pre-push hook and placeholder grep

**Depends on**: 9

### Context

- `templates/Makefile` — `check`, `CLASS_developer`, `.PHONY`.
- `guides/new-project.md` — "Copy the base files" step 1; "Fill the templates" step 2 `FILES=`.
- `reference/stack-conventions.md` — `## All stacks` section from Phase 2.
- `README.md` — template rows.

### What to build

- New `templates/pre-push.sh`: the scripts.md header, `set -euo pipefail`, `exec make push-gate`. Mode 755, like every `templates/*.sh`.
- `templates/Makefile`, in the Code Quality section, both in `.PHONY` and `CLASS_developer`:
  - `push-gate: check` with help "Run before every push; a slow repo points it at its affected-modules target".
  - `hooks:` with help "Install the pre-push hook", running `ln -sf ../../scripts/pre-push.sh "$$(git rev-parse --git-common-dir)/hooks/pre-push"`. The common dir makes it work from a linked worktree.
- Guide "Copy the base files" step 1 copies `pre-push.sh` to `scripts/` and runs `make hooks`. Expected gains: `.git/hooks/pre-push` links to `scripts/pre-push.sh`.
- Guide `FILES=` adds `backend/.golangci.yml`.
- `## All stacks` gains: "Caps make an agent split a function before it absorbs a second concern; each stack's template holds them."
- `README.md`: one row for `templates/pre-push.sh`: "git pre-push hook: runs `make push-gate`; linked by `make hooks`".

### Acceptance criteria

- [ ] `git ls-files -s templates/pre-push.sh` shows mode `100755`.
- [ ] Build a scratch clone with a local bare remote, the template Makefile, `make-help.awk` and `pre-push.sh`. After `make hooks`, a failing `check` prerequisite makes `git push` exit non-zero with make's error.
- [ ] In that scratch repo, `make help` prints no UNCLASSIFIED line.
- [ ] `grep -c 'backend/.golangci.yml' guides/new-project.md` prints `2`.
- [ ] `grep -c 'Caps make an agent split' reference/stack-conventions.md` prints `1`.
- [ ] `make check test` passes (shellcheck covers `templates/*.sh`).

## Phase 11: Prose check in project checks

**Depends on**: 10

### Context

- Gated by RG-F1; lands after the rules plan's `check-docs.sh` extraction.
- `templates/Makefile` — `check`, `BACKEND_DIR` variables.
- `plugin/scripts/check-docs.sh` (rules plan) — takes paths, prints `file:line` violations, exits 1.
- `guides/new-project.md` — "Copy the base files" step 1.

### What to build

- RG-F1 (a):
  - `HANDBOOK` comes from the environment; the template sets no default path.
  - `check` gains one recipe line: run `$(HANDBOOK)/plugin/scripts/check-docs.sh` on `git ls-files '*.md'` when executable.
  - Otherwise it prints "check: no handbook clone at $(HANDBOOK); docs scan skipped". CI does not run it.
  - Guide "Copy the base files" step 1 gains: "`make check` also scans the Markdown prose when `HANDBOOK` names a handbook clone; without one it skips the scan."
- RG-F1 (b): delete this phase before the run starts.

### Acceptance criteria

- [ ] Build a scratch repo from the template with every stack block deleted. A 25-word sentence in a `git add`ed `README.md` makes `HANDBOOK=<clone> make check` exit non-zero.
- [ ] In that repo, `HANDBOOK=/nonexistent make check` prints the skip line and exits 0.
- [ ] `make check test` passes.

## Phase 12: CI jobs call the make gates

**Depends on**: 11

### Context

- Gated by SC-F1 and GO-F.
- `templates/ci.yml` — `changes` filters, `backend-python-ci`, `frontend-ci`, `backend-ci`, `backend-golangci`.
- `templates/Makefile` — Python `be-check` pytest line, Go `be-check`.

### What to build

- SC-F1 (a):
  - `backend-python-ci` runs checkout, setup-uv, then `make be-check` from the repo root.
  - `frontend-ci` runs checkout, pnpm setup, setup-node, then `make fe-check`.
  - `backend-ci` and `backend-golangci` merge into one Go job: checkout, setup-go, golangci-lint-action with `install-only: true`, then `make be-check`.
  - The lint version comes from setup-dev-tools.sh; GO-F (b) adds `install-mode: goinstall`.
  - The build-tag check moves into Go `be-check`, with `$` escaped for make. The toolchain check stays its first line.
  - `Makefile` joins the `backend` and `frontend` path filters.
  - Python `be-check` runs `uv run pytest --durations=10`.
  - Security, integration, upgrade and restore jobs stay as they are.
- SC-F1 (b): delete this phase before the run starts.

### Acceptance criteria

- [ ] `grep -c 'make be-check' templates/ci.yml` prints `2`, and `grep -c 'make fe-check' templates/ci.yml` prints `1`.
- [ ] `grep -c 'durations=10' templates/Makefile` prints `1`, and `grep -c 'durations=10' templates/ci.yml` prints `0`.
- [ ] `actionlint templates/ci.yml` exits 0.
- [ ] `make check test` passes.

## Phase 13: Path-scoped stack rules

**Depends on**: 12

### Context

- Gated by CP-F1.
- `claude/rules/stack.md` (new) — path-scoped user rule file.
- `reference/stack-conventions.md` — residue rules: All stacks boundary sentence, React and Go layout trees, Zod and frozen-dataclass boundary lines, Go `ports.go` and test-by-layer sentences.
- `README.md` — `claude/` rows.

### What to build

- CP-F1 (a):
  - Probe first: a temporary `~/.claude/rules/` file with `paths:` for `**/*.py` and a marker sentence. Remove it afterwards.
  - A subagent editing a `.py` file in a scratch repo reports whether it sees the marker.
  - Marker seen: create `claude/rules/stack.md` with `paths:` for `*.py`, `*.ts`, `*.tsx`, `*.go`. Move the residue rules into it; stack-conventions keeps toolchain rules and links the file.
  - Marker seen: one README row for `claude/rules/stack.md`. The installer link and machine.md line land in scaffolding phase B.
  - Marker not seen: stop and report; stack-conventions stays as is.
- CP-F1 (b): delete this phase before the run starts.

### Acceptance criteria

- [ ] Marker seen: `head -5 claude/rules/stack.md` shows the `paths:` frontmatter, and `grep -c 'ports.go' reference/stack-conventions.md` prints `0`. Marker not seen: `test ! -e claude/rules/stack.md` exits 0.
- [ ] `ls ~/.claude/rules/` lists no probe file.
- [ ] `make check test` passes.

## Phase 14: uv lock replay

**Depends on**: 13

### Context

- `templates/pyproject-tools.toml` — `[tool.uv] exclude-newer`.
- The Phase 1 scratch scaffold and its `backend/uv.lock`.

### What to build

- Starts at least 24 h after Phase 1's `uv lock`; the run waits inside its turn until then.
- On failure, drop `exclude-newer` from the fragment and the page, and report the uv error.

### Acceptance criteria

- [ ] In the Phase 1 scaffold, `cd backend && uv sync --locked` exits 0, or `grep -c exclude-newer templates/pyproject-tools.toml` prints `0`.
- [ ] `make check test` passes.
