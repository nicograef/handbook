BACKEND_DIR ?= backend
FRONTEND_DIR ?= frontend

# ── Local Development (one terminal per target) ──

# Each `# >>> stack: NAME` block belongs to one stack; a repo deletes the blocks of the stacks it lacks.
# A Go backend uncomments its blocks.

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

# `check` runs `check-<area>` for each area scripts/changed-areas.sh selects from scripts/areas.
# `check-all` runs every area plus the audits. A stack block adds its area's target and audit.
# The audits stay out of `check`: a new advisory must not turn a gate red without a code change.
# The docs scan runs a handbook clone's script; CI checks one out and passes its path.
HANDBOOK ?= $(HOME)/r/handbook

# The digest is the image index of the release; update it together with the version.
ACTIONLINT_IMAGE := rhysd/actionlint:1.7.12@sha256:b1934ee5f1c509618f2508e6eb47ee0d3520686341fec936f3b79331f9315667

.PHONY: check check-all check-docs check-ci hooks

# The selector runs in the recipe, not in $(shell): its failure then stops make.
# A green run on a clean tree stamps HEAD; scripts/pre-push.sh then pushes that commit ungated.
# It stamps only the HEAD it started on. `make -n` runs these recipes too, as they name $(MAKE), and must not stamp.
CLEAN_HEAD = $$([ -n "$$(git status --porcelain)" ] || git rev-parse HEAD)
DRY_RUN_FLAG = $(findstring n,$(firstword -$(MAKEFLAGS)))
STAMP_CHECK = [ -n "$(DRY_RUN_FLAG)" ] || [ -z "$$head" ] || [ "$$head" != "$(CLEAN_HEAD)" ] || \
	  echo "$$head" > "$$(git rev-parse --git-path check-stamp)"
check:         ## Run the checks of the areas changed since origin/main, dirty tree and untracked files included
	@head="$(CLEAN_HEAD)"; \
	areas="$$(scripts/changed-areas.sh)" || exit 1; \
	targets="$$(for a in $$areas; do printf 'check-%s ' "$$a"; done)"; \
	echo "check: $${targets:-no area changed}"; \
	if [ -n "$$areas" ]; then $(MAKE) --no-print-directory $$targets || exit 1; fi; \
	$(STAMP_CHECK)

check-all:     ## Run the checks of every area; the gate for critical changes and releases
	@head="$(CLEAN_HEAD)"; \
	areas="$$(scripts/changed-areas.sh --list)" || exit 1; \
	$(MAKE) --no-print-directory $$(for a in $$areas; do printf 'check-%s ' "$$a"; done) || exit 1; \
	$(STAMP_CHECK)

check-docs:    ## Docs: prose caps and history words of every Markdown file (needs a handbook clone)
	@if [ -x "$(HANDBOOK)/plugin/scripts/check-docs.sh" ]; then \
	  git ls-files -z '*.md' | xargs -0 -r "$(HANDBOOK)/plugin/scripts/check-docs.sh"; \
	else echo "check-docs: no handbook clone at $(HANDBOOK); docs scan skipped"; fi

check-ci:      ## CI: actionlint over .github/workflows (needs Docker)
	docker run --rm --network none --user "$$(id -u):$$(id -g)" -v "$$PWD:/repo:ro" -w /repo $(ACTIONLINT_IMAGE) -color

# --git-path resolves core.hooksPath and a linked worktree's shared hooks dir. Run it from the
# main checkout: the link is absolute, and a removed worktree would leave it dangling.
# A dangling link of ours, say into a removed worktree, is re-linked.
hooks:         ## Install the pre-push hook; refuses to replace a foreign one
	@hook="$$(git rev-parse --path-format=absolute --git-path hooks)/pre-push"; \
	src="$$(git rev-parse --show-toplevel)/scripts/pre-push.sh"; \
	case "$$(readlink "$$hook")" in \
	  */scripts/pre-push.sh) if [ -e "$$hook" ]; then \
	       echo "hooks: $$hook already links to $$(readlink "$$hook")"; \
	     else \
	       ln -sfn "$$src" "$$hook" && echo "hooks: $$hook dangled; now -> $$src"; \
	     fi ;; \
	  *) if [ -e "$$hook" ] || [ -L "$$hook" ]; then \
	       echo "hooks: $$hook is not ours; move it aside first" >&2; exit 1; \
	     fi; \
	     mkdir -p "$$(dirname "$$hook")" && ln -s "$$src" "$$hook" && echo "hooks: $$hook -> $$src" ;; \
	esac

# >>> stack: python
.PHONY: check-backend be-audit
check-all: be-audit

check-backend: ## Backend: uv gate (sync, lint, format, types, imports, tests)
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
# .PHONY: check-backend be-audit be-integration
# check-all: be-audit
# # sqlc diff reads the schema, so a migration runs the Go gate, as backend-ci does in CI.
# check-database: check-backend
#
# check-backend: ## Backend: Go gate (toolchain, build tags, modules, generated code, vet, lint and format, build, tests)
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
# # The scan runs on the Go release go.mod names: a newer local one hides its standard-library advisories.
# be-audit:      ## Backend: vulnerabilities the module's code can reach
# 	cd $(BACKEND_DIR) && GOTOOLCHAIN="go$$(go list -m -f '{{.GoVersion}}')" go tool govulncheck ./...
#
# be-integration: ## Backend: Go integration tests against the running database (make up)
# 	cd $(BACKEND_DIR) && go test -tags=integration -count=1 -shuffle=on -race ./...
# <<< stack: go

# >>> stack: database
.PHONY: check-database

# Migrations need Postgres: CI's backend-integration-tests and upgrade-path jobs apply them.
check-database: ## Database: the Go gate on a Go backend; migrations run in CI
	@echo "check-database: CI's backend-integration-tests and upgrade-path jobs apply the migrations"
# <<< stack: database

# >>> stack: frontend
.PHONY: check-frontend fe-audit
check-all: fe-audit

# The package.json scripts named in reference/stack-conventions.md (Node/TypeScript).
check-frontend: ## Frontend: pnpm gate (install, format, lint, dead code, types, tests, build)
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

# >>> stack: database
# ── Local Stack (docker-compose.yml: the dev database) ──

# Compose reads .env itself, so the recipes need no include of it.
COMPOSE_DEV := docker compose -f docker-compose.yml

.PHONY: up down logs

up:            ## Start the dev database and wait until it is healthy
	$(COMPOSE_DEV) up -d --wait

down:          ## Stop the dev database
	$(COMPOSE_DEV) down

logs:          ## Follow the dev database logs
	$(COMPOSE_DEV) logs -f
# <<< stack: database

# >>> stack: prod
# ── Production (docker-compose.prod.yml — HTTPS) ──

# The Compose files carry the project name (`name:`), so every target reaches the same stack.
COMPOSE_PROD := docker compose -f docker-compose.prod.yml

.PHONY: prod-deploy prod-down prod-logs

prod-deploy:   ## First deploy or update to the pinned tags (cert, backup, downgrade guard, health poll)
	./scripts/prod-init.sh

prod-down:     ## Stop production stack
	$(COMPOSE_PROD) down

prod-logs:     ## Follow production logs
	$(COMPOSE_PROD) logs -f

# ── Release ──

.PHONY: check-images

# release.yml's matrix is the image list. RELEASE_IMAGES prints "<file> <context>" per include
# entry, values quoted or not and in either order; it exits 1 on a half entry or on none.
define RELEASE_IMAGES
function flush() {
  if (f != "" && c != "") { print f, c; n++ } else if (f != "" || c != "") bad = 1
  f = c = ""
}
/^ *include:/ { ind = index($$0, "i"); on = 1; next }
on && !/^ *(#|$$)/ {
  if (match($$0, /[^ ]/) <= ind) { flush(); on = 0; next }
  if ($$0 ~ /^ *- /) { flush(); sub(/- /, "  ") }
  if ($$0 ~ /^ *(context|file):/) {
    k = $$0; sub(/^ */, "", k); sub(/:.*/, "", k)
    v = $$0; sub(/^[^:]*: */, "", v); sub(/ +#.*/, "", v); gsub("^[\"" q "]|[\"" q "]$$", "", v)
    if (k == "file") f = v; else c = v
  }
}
END { flush(); exit bad || n == 0 }
endef
export RELEASE_IMAGES

check-images:  ## Prod: build every image release.yml pushes, without pushing (needs Docker)
	@pairs="$$(awk -v q="'" "$$RELEASE_IMAGES" .github/workflows/release.yml)" \
	  || { echo "check-images: no complete image entry in .github/workflows/release.yml" >&2; exit 1; }; \
	set -- $$pairs; \
	while [ $$# -ge 2 ]; do \
	  echo "docker build -f $$1 $$2"; docker build -q -f "$$1" "$$2" >/dev/null || exit 1; shift 2; \
	done

.PHONY: prod-release

# The tag goes only on origin/main's tip: release.yml then checks every area of a commit others can see,
# and builds the images only when that passes.
prod-release:  ## Push tag v$(VERSION); .github/workflows/release.yml checks and builds the images (VERSION=X.Y.Z)
	@echo "$(VERSION)" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' \
	  || { echo "Error: set VERSION=X.Y.Z (got '$(VERSION)')" >&2; exit 1; }
	@BRANCH=$$(git rev-parse --abbrev-ref HEAD); \
	if [ "$$BRANCH" != "main" ]; then echo "Error: must be on main (currently on $$BRANCH)" >&2; exit 1; fi
	@git fetch --quiet origin main
	@if [ "$$(git rev-parse HEAD)" != "$$(git rev-parse origin/main)" ]; then \
	  echo "Error: main differs from origin/main; push or pull first" >&2; exit 1; fi
	git tag -a v$(VERSION) -m "v$(VERSION)" && git push origin v$(VERSION)
# <<< stack: prod

# ── Utilities ──

# >>> stack: database
.PHONY: db-shell

db-shell:      ## Open a psql shell in the running dev database
	$(COMPOSE_DEV) exec postgres sh -c 'psql -U "$$POSTGRES_USER" -d "$$POSTGRES_DB"'
# <<< stack: database

# Enable once the server is provisioned.
# ssh-prod:    ## SSH into production server
# 	ssh <username>@<host>

# ── Help ──

# Every documented target stands in exactly one CLASS_* list, and `make help` prints the
# lists as its sections. A target in none prints under UNCLASSIFIED.
CLASS_developer := be fe check check-all check-docs check-ci check-backend check-frontend check-database check-images be-audit be-integration fe-audit hooks up down logs db-shell help
# >>> stack: prod
CLASS_production := prod-deploy prod-down prod-logs prod-release
# <<< stack: prod

HELP_WIDTH ?= 96

.PHONY: help

# The awk file sits in a project's scripts/, and beside this file in the handbook's templates/.
HELP_AWK := $(firstword $(wildcard $(addprefix $(dir $(firstword $(MAKEFILE_LIST))),scripts/make-help.awk make-help.awk)))

help:          ## Show every target, by class (HELP_WIDTH=<n> moves the wrap column)
	@grep -hE '^[a-zA-Z0-9_-]+:.*##' $(firstword $(MAKEFILE_LIST)) \
	  | awk -v width=$(HELP_WIDTH) \
	        -v developer='$(CLASS_developer)' -v production='$(CLASS_production)' \
	        -f $(HELP_AWK)

.DEFAULT_GOAL := help
