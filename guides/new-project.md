# Set Up a New Project Repository

Take an empty directory to a repository whose `make check` passes.

## Prerequisites

- The dev machine passes [dev-machine.md#verify](dev-machine.md#verify).
- The backend lives in `backend/`, the frontend in `frontend/`, migrations in `database/`; the templates name these directories. Every backend runs Postgres.

| Input | Description | Example |
|-------|-------------|---------|
| `<project-name>` | Repo, directory and Compose project name (kebab-case) | `order-service` |
| `<github-owner>` | GitHub user or org that owns the repo | `nicograef` |
| `<visibility>` | Repo visibility | `public` or `private` |
| `<handbook>` | Path to your local handbook clone | `~/r/handbook` |
| `<database-name>` | Postgres database name | `orders` |
| `<project-go-version>` | Go release: the `go` directive of `go.mod`; its minor tags the `Dockerfile.go` base | `1.27.1` |
| `<project-python-version>` | Python minor: `uv init`, the `Dockerfile.python` base tag | `3.15` |
| `<uv-version>` | uv floor: `pyproject.toml`, the `Dockerfile.python` base tag, `setup-dev-tools.sh` | `0.13.10` |
| `<pytest-marker>` | Opt-in pytest marker for integration tests | `integration` |
| `<node-major>` | Node major: `.node-version`, the `Dockerfile.edge` build-stage tag, the devcontainer Node feature | `26` |
| `<domain>` | Production domain; the edge image bakes it into the Caddyfile | `orders.example.org` |

## Pick the stack

| Stack | Dockerfile templates | devcontainer features | Stack sections | `<other-stacks>` |
|-------|----------------------|-----------------------|----------------|------------------|
| Python + React | [`Dockerfile.python`](../templates/Dockerfile.python), [`Dockerfile.edge`](../templates/Dockerfile.edge) | Node, Docker-in-Docker | [Python](../reference/stack-conventions.md#python), [Node/TypeScript](../reference/stack-conventions.md#nodetypescript), [React](../reference/stack-conventions.md#react) | `go` |
| Python | [`Dockerfile.python`](../templates/Dockerfile.python), [`Dockerfile.edge`](../templates/Dockerfile.edge) | Docker-in-Docker | [Python](../reference/stack-conventions.md#python) | `go frontend` |
| Go + React | [`Dockerfile.go`](../templates/Dockerfile.go), [`Dockerfile.edge`](../templates/Dockerfile.edge) | Go, Node, Docker-in-Docker | [Go](../reference/stack-conventions.md#go), [Node/TypeScript](../reference/stack-conventions.md#nodetypescript), [React](../reference/stack-conventions.md#react) | `python` |
| Go | [`Dockerfile.go`](../templates/Dockerfile.go), [`Dockerfile.edge`](../templates/Dockerfile.edge) | Go, Docker-in-Docker | [Go](../reference/stack-conventions.md#go) | `python frontend` |
| React | — | Node | [Node/TypeScript](../reference/stack-conventions.md#nodetypescript), [React](../reference/stack-conventions.md#react) | `go python database prod` |
| Docs | — | — | — | `go python frontend database` |

A Docs repository runs [Create the repository](#create-the-repository), [Copy the base files](#copy-the-base-files) and [Set up the agent files](#set-up-the-agent-files). Of [Fill the templates](#fill-the-templates), it runs only the block deletion.
A React repository skips [Copy the production files](#copy-the-production-files): `prod-init.sh` does not deploy it. Its `dist/` goes to static hosting or an existing Caddy.

## Create the repository

1. Create the repository with `main` as its default branch and enter it. Expected: `git status` prints `On branch main`.
   ```bash
   gh repo create <github-owner>/<project-name> --<visibility> --clone && cd <project-name>
   # without a remote: git init -b main <project-name> && cd <project-name>
   ```
2. Require SHA-pinned actions, so a tag reference fails the run. Expected: the call prints nothing.
   ```bash
   gh api -X PUT /repos/{owner}/{repo}/actions/permissions -F enabled=true -F sha_pinning_required=true
   ```
3. Block force pushes and deletion of the default branch with a ruleset. Expected: the call prints `default-branch`.
   ```bash
   gh api -X POST /repos/{owner}/{repo}/rulesets -q .name --input - <<'EOF'
   {"name": "default-branch", "target": "branch", "enforcement": "active",
    "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
    "rules": [{"type": "non_fast_forward"}, {"type": "deletion"}]}
   EOF
   ```
   It requires no status checks, so a direct push to `main` still lands. A private repository needs GitHub Pro, Team or Enterprise for [rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets).

## Copy the base files

1. Copy the editor, Claude Code, git and make files, the path map, and install the pre-push hook. Expected: `make help` prints the DEVELOPER and PRODUCTION sections, and `.git/hooks/pre-push` links to `scripts/pre-push.sh`.
   ```bash
   export HANDBOOK=<handbook>
   cp "$HANDBOOK"/templates/{.editorconfig,.gitignore,Makefile} . && git -C "$HANDBOOK" rev-parse HEAD > .handbook-rev && mkdir -p .vscode .claude scripts
   cp "$HANDBOOK/templates/vscode-settings.json" .vscode/settings.json && cp "$HANDBOOK/templates/make-help.awk" scripts/ && cp "$HANDBOOK/templates/claude-settings.json" .claude/settings.json   # the hook formats each edited Go or frontend file
   cp "$HANDBOOK"/templates/{pre-push.sh,changed-areas.sh,areas} scripts/ && make hooks
   ```
   `.handbook-rev` lets `repo-status` report how far the templates moved since. `make check` runs the areas `scripts/areas` maps the change to. `make check-docs` scans the Markdown prose when `HANDBOOK` names a handbook clone; without one it skips the scan.

## Scaffold the stack

1. Copy the devcontainer, CI and Dependabot config, and uncomment your row's features. A backend row also copies the dev Compose file and the env template, and writes `.env` with a dev password. Expected: on a backend row, `make up` exits 0 and `make down` stops the database again.
   ```bash
   mkdir -p .devcontainer .github/workflows && cp "$HANDBOOK/templates/setup-dev-tools.sh" scripts/
   cp "$HANDBOOK/templates/devcontainer.json" .devcontainer/ && cp "$HANDBOOK/templates/ci.yml" .github/workflows/ && cp "$HANDBOOK/templates/dependabot.yml" .github/
   cp "$HANDBOOK"/templates/{docker-compose.yml,.env.example} . && sed 's|<your-db-password>|dev|; s|<your-database-name>|<database-name>|' .env.example > .env   # backend rows
   ```
2. Scaffold each tier your row names and copy the backend's Dockerfile template. A backend row writes the first migration, which CI applies. Expected: `backend/Dockerfile` and `database/migrations/000001_init.up.sql` on a backend row, `frontend/package.json` on a React row.
   ```bash
   uv init --package --python <project-python-version> backend && cp "$HANDBOOK/templates/Dockerfile.python" backend/Dockerfile && cp "$HANDBOOK/templates/.dockerignore" backend/   # Python
   (mkdir -p backend && cd backend && go mod init github.com/<github-owner>/<project-name> && go mod edit -go=<project-go-version>) && cp "$HANDBOOK/templates/Dockerfile.go" backend/Dockerfile && cp "$HANDBOOK/templates/.dockerignore" backend/   # Go
   pnpm create vite frontend --template react-ts --no-interactive && cp "$HANDBOOK/templates/oxlintrc.json" frontend/.oxlintrc.json && mkdir -p frontend/src/test && cp "$HANDBOOK/templates/frontend-structure.test.ts" frontend/src/test/structure.test.ts && printf "import { StrictMode } from 'react'\nimport { createRoot } from 'react-dom/client'\nimport './index.css'\nimport App from './App.tsx'\n\nconst root = document.getElementById('root')\nif (!root) throw new Error('no #root element')\ncreateRoot(root).render(\n  <StrictMode>\n    <App />\n  </StrictMode>,\n)\n" > frontend/src/main.tsx && printf "export default function App() {\n  return <h1>frontend</h1>\n}\n" > frontend/src/App.tsx && rm -r frontend/src/App.css frontend/src/assets   # React
   mkdir -p database/migrations && printf 'CREATE TABLE app_meta (key text PRIMARY KEY, value text NOT NULL);\n' > database/migrations/000001_init.up.sql   # Python or Go
   ```
3. A Go backend adds its health server, linter config, tools and first sqlc query, and uncomments the Makefile's Go blocks. Expected: `go tool sqlc diff` and `go build -o /dev/null ./cmd/<project-name>` in `backend/` exit 0.
   ```bash
   mkdir -p backend/cmd/<project-name> && printf 'package main\n\nimport (\n\t"log"\n\t"net/http"\n\t"time"\n)\n\nfunc main() {\n\tmux := http.NewServeMux()\n\tmux.HandleFunc("GET /api/health", func(w http.ResponseWriter, _ *http.Request) {\n\t\t_, _ = w.Write([]byte("ok"))\n\t})\n\tsrv := &http.Server{Addr: ":8080", Handler: mux, ReadHeaderTimeout: 5 * time.Second}\n\tlog.Fatal(srv.ListenAndServe())\n}\n' > backend/cmd/<project-name>/main.go
   cp "$HANDBOOK/templates/golangci.yml" backend/.golangci.yml && mkdir -p backend/sqlc/queries && printf -- '-- name: GetMeta :one\nSELECT value FROM app_meta WHERE key = $1;\n' > backend/sqlc/queries/meta.sql
   printf 'version: "2"\nsql:\n  - engine: postgresql\n    schema: ../database/migrations\n    queries: sqlc/queries\n    strict_function_checks: true\n    gen:\n      go: {package: db, out: internal/meta/postgres/internal/db, sql_package: pgx/v5, emit_pointers_for_null_types: true}\n' > backend/sqlc.yaml
   (cd backend && go get -tool golang.org/x/tools/cmd/goimports golang.org/x/tools/cmd/deadcode github.com/sqlc-dev/sqlc/cmd/sqlc golang.org/x/vuln/cmd/govulncheck && go get github.com/jackc/pgx/v5 && go tool sqlc generate && go mod tidy)
   sed -i '/^# >>> stack: go$/,/^# <<< stack: go$/{/stack: go$/!s/^# //}' Makefile
   ```

## Set up the toolchain

1. Pin Node and pnpm, then add the frontend checks: run the [Package scripts](../reference/stack-conventions.md#package-scripts) block where the comment marks it. Expected: `pnpm --dir frontend test` passes.
   ```bash
   echo <node-major> > frontend/.node-version && cd frontend && npm pkg set packageManager="pnpm@$(pnpm --version)"
   # run the Package scripts block from stack-conventions.md here
   sed -i 's/"compilerOptions": {/&\n    "noUncheckedIndexedAccess": true,\n    "exactOptionalPropertyTypes": true,/' tsconfig.app.json && { grep -q '"exactOptionalPropertyTypes": true' tsconfig.app.json || { echo 'tsconfig.app.json: no "compilerOptions": { line; add both flags by hand' >&2; false; }; } && touch pnpm-workspace.yaml
   printf 'pnpm-lock.yaml\n' > .prettierignore && pnpm run format && cd ..   # pnpm owns the lockfile format
   ```
2. Append the Python tool config, and add uvicorn and its dev tools. Write the app factory, a smoke test and an integration test. Expected: `backend/.python-version` holds `<project-python-version>`, `backend/uv.lock` names `psycopg`, `pytest` and `uvicorn`, and `grep -c max-complexity backend/pyproject.toml` prints `1`.
   ```bash
   cat "$HANDBOOK/templates/pyproject-tools.toml" >> backend/pyproject.toml && sed -i 's|<uv[-]version>|<uv-version>|; s|<marker>|<pytest-marker>|; s|<package>|backend|' backend/pyproject.toml
   uv add --directory backend uvicorn && uv add --directory backend --dev pytest ruff ty import-linter 'psycopg[binary]'
   printf 'from collections.abc import Awaitable, Callable, Mapping\n\ntype Message = Mapping[str, object]\ntype Receive = Callable[[], Awaitable[Message]]\ntype Send = Callable[[Message], Awaitable[None]]\ntype App = Callable[[Message, Receive, Send], Awaitable[None]]\n\n\ndef app() -> App:\n    async def asgi(scope: Message, _receive: Receive, send: Send) -> None:\n        if scope["type"] != "http":\n            return\n        status = 200 if scope["path"] == "/api/health" else 404\n        await send({"type": "http.response.start", "status": status, "headers": []})\n        await send({"type": "http.response.body", "body": b"ok"})\n\n    return asgi\n' > backend/src/backend/_api.py
   printf 'from backend._api import app\n\n__all__ = ["app", "main"]\n\n\ndef main() -> None:\n    print("Hello from backend!")\n' > backend/src/backend/__init__.py
   mkdir -p backend/tests && cp "$HANDBOOK/templates/test_structure.py" backend/tests/ && printf 'from backend import main\n\n\ndef test_main_prints(capsys):\n    main()\n    assert capsys.readouterr().out\n' > backend/tests/test_smoke.py
   printf 'import os\n\nimport psycopg\nimport pytest\n\n\n@pytest.mark.<pytest-marker>\ndef test_first_migration_applied():\n    env = os.environ\n    with psycopg.connect(\n        host=env["DB_HOST"],\n        user=env["POSTGRES_USER"],\n        password=env["POSTGRES_PASSWORD"],\n        dbname=env["POSTGRES_DB"],\n    ) as conn:\n        assert conn.execute("SELECT count(*) FROM app_meta").fetchone() == (0,)\n' > backend/tests/test_database.py
   ```

## Copy the production files

1. Copy the Caddy production stack, the deploy scripts and the release workflow, and set your domain. The edge image bakes in the Caddyfile and the SPA build. Expected: `grep -c example.com reverse-proxy/Caddyfile` prints `0`, and `docker compose -f docker-compose.prod.yml config --services` lists `postgres`, `migrate`, `backend` and `reverse-proxy`.
   ```bash
   cp "$HANDBOOK/templates/docker-compose.prod.yml" . && cp "$HANDBOOK"/templates/{prod-init.sh,backup-postgres.sh} scripts/ && cp "$HANDBOOK/templates/release.yml" .github/workflows/
   mkdir -p reverse-proxy && cp "$HANDBOOK/templates/Caddyfile" reverse-proxy/Caddyfile && sed -i 's/example\.com/<domain>/g' reverse-proxy/Caddyfile
   cp "$HANDBOOK/templates/Dockerfile.edge" reverse-proxy/Dockerfile && cp "$HANDBOOK/templates/edge.dockerignore" reverse-proxy/Dockerfile.dockerignore
   cp "$HANDBOOK/templates/Dockerfile.migrate" database/Dockerfile
   ```
   The production Compose template pins the app images at `v0.1.0`. Push that as the first release tag, or bump the pins to it first, as [deploy.md#update](deploy.md#update) does.

## Fill the templates

1. Delete the blocks of your row's `<other-stacks>`. Expected: `grep -c 'stack: go$' Makefile` prints `0` on a Python row.
   ```bash
   for s in <other-stacks>; do sed -i "/# >>> stack: $s\$/,/# <<< stack: $s\$/d" $(ls Makefile scripts/areas .github/workflows/ci.yml .github/dependabot.yml scripts/setup-dev-tools.sh reverse-proxy/Dockerfile reverse-proxy/Caddyfile 2>/dev/null); done
   ```
2. Fill the names and versions. Expected: the `grep` prints nothing.
   ```bash
   PROJECT=<project-name> OWNER=<github-owner> DB=<database-name> MARKER=<pytest-marker> GOV=<project-go-version> UV=<uv-version> PY=<project-python-version> NODE=<node-major>
   GOMINOR=${GOV%.*} FILES=$(ls Makefile docker-compose*.yml .devcontainer/* scripts/setup-dev-tools.sh .github/*.yml .github/workflows/*.yml */Dockerfile backend/.golangci.yml 2>/dev/null)
   sed -i -e "s|<owner>|$OWNER|g; s|<project>|$PROJECT|g; s|<name>|$PROJECT|g; s|<package>|backend|g; s|<database-name>|$DB|g; s|<marker>|$MARKER|g" \
     -e "s|<go-minor>|$GOMINOR|g; s|<uv-version>|$UV|g; s|<project-python-version>|$PY|g; s|<node-major>|$NODE|g; s|my-project-dev|$PROJECT-dev|" $FILES
   sed -i "s|^name: [a-z]*|name: $PROJECT|" docker-compose*.yml
   grep -n '^[^#]*<[a-z][a-z-]\+>' $FILES    # placeholders outside comments
   ```

## Set up the agent files

1. Import `AGENTS.md` from `CLAUDE.md`. Expected: `head -1 CLAUDE.md` prints `@AGENTS.md`.
   ```bash
   printf '@AGENTS.md\n' > CLAUDE.md
   ```
2. Write `AGENTS.md` with what the global [claude/global.md](../claude/global.md) cannot know: the project, its `make` targets, project-only rules. `/init` drafts it.
3. Create `docs/README.md`, one row per page with the question it answers, and `docs/decisions.md`, one line per decision from `D01`. A replaced line gets `replaced by DNN`.

## Verify

```bash
make help                                             # DEVELOPER and PRODUCTION sections list the targets
make check-all                                        # every check of the stack passes
docker compose -f docker-compose.prod.yml --env-file .env.example config --quiet && echo ok   # backend rows -> ok
```
