# Stages are the check_<stage> functions in scripts/check-repo.sh; `make help` prints their ## lines.
STAGES := $(shell sed -n 's/^check_\([a-z0-9_]*\)() {$$/\1/p' scripts/check-repo.sh)
TESTS := $(filter-out test-dockerfiles test-md-to-pdf,$(basename $(notdir $(wildcard scripts/test-*.sh))))

# The areas live in scripts/areas; the selector is the template's, so the handbook runs the copy it ships.
CHANGED_AREAS := AREAS_FILE=scripts/areas templates/changed-areas.sh

MAKEFLAGS += -j$(shell nproc) --output-sync=target

.PHONY: check check-all check-repo check-tests check-setup test pins help $(STAGES)

# The selector runs in the recipe, not in $(shell): its failure then stops make.
## check: run every repo self-check stage, then the fixture tests of the areas changed against origin/main
check: check-repo
	@areas="$$($(CHANGED_AREAS))" || exit 1; \
	targets="$$(for a in $$areas; do printf 'check-%s ' "$$a"; done)"; \
	echo "check: $${targets:-no area changed}"; \
	[ -z "$$areas" ] || $(MAKE) --no-print-directory $$targets

## check-all: run every repo self-check stage and every fixture test except test-dockerfiles and test-md-to-pdf; the gate for critical changes
check-all: check-repo test

## check-repo: run every repo self-check stage listed below
check-repo:
	@scripts/check-repo.sh all

## check-tests: run every fixture test but test-setup-dev-machine, test-dockerfiles and test-md-to-pdf
check-tests: $(filter-out test-setup-dev-machine,$(TESTS))

## check-setup: run test-setup-dev-machine
check-setup: test-setup-dev-machine

$(STAGES):
	@scripts/check-repo.sh $@

## test: run every scripts/test-*.sh fixture test except test-dockerfiles and test-md-to-pdf
test: $(TESTS)

## test-<name>: run scripts/test-<name>.sh alone; test-dockerfiles builds the Dockerfile templates (needs Docker and network); test-md-to-pdf prints a book (needs pandoc, Chromium and poppler-utils)
test-%:
	@scripts/$@.sh

## pins: compare every pinned version with its latest release; needs gh and network, changes nothing
pins:
	@scripts/report-pins.sh

## help: list available targets
help:
	@grep -hE '^## ' $(MAKEFILE_LIST) scripts/check-repo.sh | sed 's/^## //'
