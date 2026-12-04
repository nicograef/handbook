# In a recipe, $$ escapes the $ so the shell expands it, not make. A make variable
# holding shell output needs $(shell ...); `VAR := $$(cmd)` stores the literal text.

# Load .env variables (DB credentials etc.) for all targets.
# include .env
# export

BACKEND_DIR ?= backend
FRONTEND_DIR ?= frontend

# ── Local Development (one terminal per target) ──

# Each `# >>> stack: NAME` block belongs to one stack; a repo deletes the blocks of the stacks it lacks.
# A Go backend uncomments its blocks.

# >>> stack: database
.PHONY: db

db:            ## Start database container
	docker compose up postgres
# <<< stack: database

# >>> stack: python
.PHONY: be

be:            ## Start backend with reload on :8080
	cd $(BACKEND_DIR) && uv run uvicorn --factory <package>:app --reload --port 8080
# <<< stack: python

# >>> stack: go
# .PHONY: be
#
# be:            ## Start backend on :8080
# 	cd $(BACKEND_DIR) && go run ./cmd/<name>
# <<< stack: go

# >>> stack: frontend
.PHONY: fe

fe:            ## Start frontend dev server
	cd $(FRONTEND_DIR) && pnpm dev
# <<< stack: frontend

# ── Code Quality ──

# Each stack block adds its gate to `check`. Its audit target stays out of `check`: a new upstream
# advisory must not turn a gate red without a code change. CI's security-* jobs run the audits.
# The docs scan needs HANDBOOK, the path of a handbook clone, in the environment; CI runs the stack gates only.

.PHONY: check push-gate hooks

check:         ## Run all checks
	@if [ -x "$(HANDBOOK)/plugin/scripts/check-docs.sh" ]; then \
	  git ls-files -z '*.md' | xargs -0 -r "$(HANDBOOK)/plugin/scripts/check-docs.sh"; \
	else echo "check: no handbook clone at $(HANDBOOK); docs scan skipped"; fi

push-gate: check ## Run before every push; a slow repo points it at its affected-modules target

# --git-path resolves core.hooksPath and a linked worktree's shared hooks dir. Run it from the
# main checkout: the link is absolute, and a removed worktree would leave it dangling.
hooks:         ## Install the pre-push hook; refuses to replace a foreign one
	@hook="$$(git rev-parse --path-format=absolute --git-path hooks)/pre-push"; \
	src="$$(git rev-parse --show-toplevel)/scripts/pre-push.sh"; \
	case "$$(readlink "$$hook")" in \
	  */scripts/pre-push.sh) echo "hooks: $$hook already links to $$(readlink "$$hook")" ;; \
	  *) if [ -e "$$hook" ] || [ -L "$$hook" ]; then \
	       echo "hooks: $$hook is not ours; move it aside first" >&2; exit 1; \
	     fi; \
	     mkdir -p "$$(dirname "$$hook")" && ln -s "$$src" "$$hook" && echo "hooks: $$hook -> $$src" ;; \
	esac

# >>> stack: python
.PHONY: be-check be-audit
check: be-check

be-check:      ## Backend: uv gate (sync, lint, format, types, imports, tests)
	cd $(BACKEND_DIR) && uv sync --locked
	cd $(BACKEND_DIR) && uv run ruff check .
	cd $(BACKEND_DIR) && uv run ruff format --check .
	cd $(BACKEND_DIR) && uv run ty check .
	cd $(BACKEND_DIR) && uv run lint-imports
	cd $(BACKEND_DIR) && uv run pytest --durations=10

be-audit:      ## Backend: known vulnerabilities in uv.lock
	cd $(BACKEND_DIR) && uv audit --locked
# <<< stack: python

# >>> stack: go
# .PHONY: be-check be-audit be-integration
# check: be-check
#
# be-check:      ## Backend: Go gate (toolchain, build tags, modules, generated code, vet, lint and format, build, tests)
# 	cd $(BACKEND_DIR) && ! grep -q '^toolchain ' go.mod || { echo 'go.mod has a toolchain line: run go get toolchain@none'; exit 1; }
# # Only integration test files carry a build tag; a tag counts up to the package clause.
# 	cd $(BACKEND_DIR) && find . -name '*.go' -not -path './vendor/*' -exec awk '/^package /{nextfile} /^\/\/go:build/ && $$0 != "//go:build integration" {print FILENAME ": " $$0; bad = 1} END {exit bad}' {} +
# 	cd $(BACKEND_DIR) && go mod verify
# 	cd $(BACKEND_DIR) && go mod tidy -diff
# 	cd $(BACKEND_DIR) && go tool sqlc diff
# 	cd $(BACKEND_DIR) && go vet ./...
# 	cd $(BACKEND_DIR) && golangci-lint run
# 	cd $(BACKEND_DIR) && go build ./...
# 	cd $(BACKEND_DIR) && go test -shuffle=on -race ./...
#
# be-audit:      ## Backend: vulnerabilities the module's code can reach
# 	cd $(BACKEND_DIR) && go tool govulncheck ./...
#
# be-integration: ## Backend: Go integration tests against the running database (make db)
# 	cd $(BACKEND_DIR) && go test -tags=integration -count=1 -shuffle=on -race ./...
# <<< stack: go

# >>> stack: frontend
.PHONY: fe-check fe-audit
check: fe-check

# The package.json scripts named in reference/stack-conventions.md (Node/TypeScript).
fe-check:      ## Frontend: pnpm gate (install, format, lint, dead code, types, tests, build)
	cd $(FRONTEND_DIR) && pnpm install --frozen-lockfile
	cd $(FRONTEND_DIR) && pnpm run format:check
	cd $(FRONTEND_DIR) && pnpm run lint
	cd $(FRONTEND_DIR) && pnpm run knip
	cd $(FRONTEND_DIR) && pnpm run typecheck
	cd $(FRONTEND_DIR) && pnpm run test
	cd $(FRONTEND_DIR) && pnpm run build

# Reads pnpm-lock.yaml, so no install. Blocking from "high" upward.
fe-audit:      ## Frontend: known vulnerabilities in pnpm-lock.yaml
	cd $(FRONTEND_DIR) && pnpm audit --audit-level high
# <<< stack: frontend

# ── Local Stack (docker-compose.yml — no TLS) ──

.PHONY: up down logs

up:            ## Start all services locally
	docker compose up --build

down:          ## Stop local services
	docker compose down

logs:          ## Follow logs
	docker compose logs -f

# ── Production (docker-compose.prod.yml — HTTPS) ──

# The Compose files carry the project name (`name:`), so every target reaches the same stack.

.PHONY: prod-deploy prod-down prod-logs

prod-deploy:   ## First deploy or update to the pinned tags (cert, backup, downgrade guard, health poll)
	./scripts/prod-init.sh

prod-down:     ## Stop production stack
	docker compose -f docker-compose.prod.yml down

prod-logs:     ## Follow production logs
	docker compose -f docker-compose.prod.yml logs -f

# ── Release ──

.PHONY: prod-release

# The tag goes only on origin/main's tip with a green CI push run: release.yml runs no tests,
# and a tag push would otherwise upload unpushed commits CI never saw.
prod-release:  ## Push tag v$(VERSION); .github/workflows/release.yml builds the images (VERSION=X.Y.Z)
	@echo "$(VERSION)" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' \
	  || { echo "Error: set VERSION=X.Y.Z (got '$(VERSION)')" >&2; exit 1; }
	@BRANCH=$$(git rev-parse --abbrev-ref HEAD); \
	if [ "$$BRANCH" != "main" ]; then echo "Error: must be on main (currently on $$BRANCH)" >&2; exit 1; fi
	@git fetch --quiet origin main
	@SHA=$$(git rev-parse HEAD); \
	if [ "$$SHA" != "$$(git rev-parse origin/main)" ]; then echo "Error: main differs from origin/main; push or pull first" >&2; exit 1; fi; \
	CI=$$(gh run list --workflow ci.yml --branch main --event push --commit "$$SHA" --json conclusion --jq '.[0].conclusion'); \
	if [ "$$CI" != "success" ]; then echo "Error: CI on $$SHA is '$$CI', not success" >&2; exit 1; fi
	git tag -a v$(VERSION) -m "v$(VERSION)" && git push origin v$(VERSION)

# ── Utilities ──

# >>> stack: database
.PHONY: db-shell

db-shell:      ## Open psql shell in running PostgreSQL container (needs the .env include above)
	docker compose exec postgres psql -U $(POSTGRES_USER) -d $(POSTGRES_DB)
# <<< stack: database

# Enable once the server is provisioned.
# ssh-prod:    ## SSH into production server
# 	ssh <username>@<host>

# ── Help ──

# Every documented target stands in exactly one CLASS_* list, and `make help` prints the
# lists as its sections. A target in none prints under UNCLASSIFIED.
CLASS_developer := db be fe be-check be-audit be-integration fe-check fe-audit check push-gate hooks up down logs db-shell help
CLASS_production := prod-deploy prod-down prod-logs prod-release

HELP_WIDTH ?= 96

.PHONY: help

# `$(firstword $(MAKEFILE_LIST))`, not the whole list: `include .env` would put `.env` in it.
help:          ## Show every target, by class (HELP_WIDTH=<n> moves the wrap column)
	@grep -hE '^[a-zA-Z0-9_-]+:.*##' $(firstword $(MAKEFILE_LIST)) \
	  | awk -v width=$(HELP_WIDTH) \
	        -v developer='$(CLASS_developer)' -v production='$(CLASS_production)' \
	        -f scripts/make-help.awk

.DEFAULT_GOAL := help
