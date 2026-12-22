# Stack Conventions

## All stacks

Domain code imports no HTTP or database package; a feature imports only itself and shared code.

Caps make an agent split a function before it absorbs a second concern; each stack's template holds them.

## Node/TypeScript

Run the current Active LTS, and move within a month of a new LTS. Node executes `.ts` files directly:
[type stripping](https://nodejs.org/api/typescript.html) is on by default.

Pin the Node major in `.node-version`. CI reads it through `node-version-file`, and the image's `node:` tag repeats it.
A repo with several Node packages may use one root `.node-version` that every package and CI reads.

Type stripping erases types and nothing else. Enums, runtime namespaces and parameter properties fail at load; `erasableSyntaxOnly` makes `tsc` reject them first. Decorators fail at load too, and no flag rejects them.

A Vite app keeps create-vite's tsconfig files; a package Node runs directly starts from `tsc --init` and adds `erasableSyntaxOnly` ([Node's settings](https://nodejs.org/api/typescript.html)).

Node never type-checks. `tsc -b` does, as its own gate step; a file outside every tsconfig `include` is checked by nothing, so widen `include`.
Plain `tsc` checks nothing under Vite's solution-style tsconfig.

Pin TypeScript to `~7.1`, the Go-native compiler ([TypeScript 7.1](https://devblogs.microsoft.com/typescript/announcing-typescript-7-1/)).
An Astro site stays on TypeScript 6: `astro check` refuses TypeScript 7, and its replacement [`@astrojs/ts-content-mapper`](https://github.com/withastro/astro/tree/main/packages/language-tools/ts-content-mapper#usage) is experimental.

Lint with oxlint from [templates/oxlintrc.json](../templates/oxlintrc.json); a project adds or tunes rules and never switches a category off.

Format with Prettier. `.prettierignore` lists
`pnpm-lock.yaml`: pnpm rewrites it in its own format, which would fail `format:check`.

Pin an exact `pnpm@<version>` in `packageManager`. Commit `pnpm-lock.yaml` and `pnpm-workspace.yaml`, which holds pnpm's settings, not `.npmrc`; every install runs `--frozen-lockfile`.

Test with Vitest: it runs TypeScript without a build step.

### Package scripts

Every package carries these dev tools and scripts; the Makefile and CI call the scripts by name.

```bash
pnpm add -D typescript@~7.1 oxlint oxlint-tsgolint prettier vitest knip     # writes pnpm-lock.yaml
npm pkg set scripts.format="prettier --write ." "scripts.format:check=prettier --check ." scripts.lint="oxlint --deny-warnings" scripts.typecheck="tsc -b" scripts.test="vitest run" scripts.knip="knip"
```

## React

Organise by feature, not by type:

```
src/
  features/
    <name>/      # components, hooks, API calls and tests of one feature
  components/    # shared UI, used by two or more features
  lib/           # shared utilities, API client, formatters
  test/          # shared test setup and utilities
```

A feature imports `components/`, `lib/` and itself. `components/` and `lib/` import no feature, and `lib/` imports no `components/`.

Validate data with Zod at API boundaries.

Default for new projects; a project's AGENTS.md may override. Use **shadcn/ui** for complex interactive
components, and the `cn()` helper from the `cn` package to conditionally combine Tailwind classes.
Use TanStack Query for server state.

Components call their feature's API functions; no raw `fetch` in components or hooks.

The scaffold has no component test. The first one adds `pnpm add -D jsdom @testing-library/react @testing-library/user-event` and sets `test: { environment: 'jsdom', globals: true }` in `vite.config.ts`.
That file imports `defineConfig` from `vitest/config`, which types the `test` key for `tsc -b`.
Without `globals`, Testing Library does not unmount between tests.

Component tests query by role and accessible name, use a real TanStack Query client and fake only the API client.

## Python

Start every project with `uv init --package --python <version>`. It writes `pyproject.toml`,
`.python-version` and the `src/<package>/` layout, so no layout is invented by hand.

`.python-version` is the interpreter pin; uv reads it locally and in CI. `requires-python` is the floor.

Set a uv floor with `[tool.uv] required-version = ">=<version>"` in `pyproject.toml`. uv refuses to run below it.
Keep the floor at or below the uv [Dependabot bundles](https://github.com/dependabot/dependabot-core/blob/main/uv/helpers/requirements.txt); above it, every uv update PR fails.

Commit `uv.lock`. CI and the image run `uv sync --locked`, which fails on a lock out of sync with `pyproject.toml`.

Dev tools live in the `dev` dependency group: `pytest`, `ruff`, `ty`, `import-linter`. Nothing is installed globally,
so a fresh checkout and CI run the same versions.

Lint, type and test config: [pyproject-tools.toml](../templates/pyproject-tools.toml); `make check` runs it.
Every Python repo appends the fragment, however small.

The fragment's `exclude-newer` holds back uploads younger than three days; `exclude-newer-package` exempts a named security fix.

[test_structure.py](../templates/test_structure.py) holds what ruff cannot check.

A package's `__init__.py` is its interface; `lint-imports` fails an import of another package's `_private` module.

Tests follow the [global test rule](../claude/global.md#tests).

Modules pass frozen dataclasses; pydantic validates at the wire and on file input.

Type-check with ty, not mypy; ty does not report missing annotations, ruff `ANN` does.

`uv.lock` pins pytest, so new strictness options arrive only with a bump.

`addopts` deselects the opt-in marker, so the gate stays offline by default.

## Go

Organise new projects by domain, not by layer; an existing repo with a documented layered layout keeps it:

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

In Go, depguard's `domain-core` rule enforces the All stacks boundary for each domain core.
Interfaces are declared by their consumer, in the core's `ports.go`.

Test by layer. The core's service runs against a stateful in-memory fake of its `ports.go` store interface; handler tests never double the service.
Store code and SQL run against a real database only; a fake cannot catch a wrong query.

Integration tests never truncate: each runs in a transaction rolled back in `t.Cleanup` through one helper, or owns its rows.
A repo that must reset state has one reset helper and runs `-p 1`.

Unit tests carry no build tag; only integration test files start with `//go:build integration`.
gopls loads untagged files by default ([gopls settings](https://go.dev/gopls/settings#buildFlags)).

Lint with golangci-lint v2 from [templates/golangci.yml](../templates/golangci.yml).
