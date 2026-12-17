---
paths:
  - "scripts/**"
  - "templates/**"
  - "plugin/**/*.sh"
  - "install.sh"
  - "claude/*.sh"
---

# Script and template conventions

## Scripts

Executable scripts start with the header, then `set -euo pipefail`:

```bash
#!/usr/bin/env bash
# <script-name>.sh – one-line description
#
# Usage:
#   <how to run it>
#
# What it does:
#   1. ...
```

- A script an operator runs lists its steps under `What it does`; a test or lib keeps the one-line description. The header is the one exception to the global comment rule.
- A script that must survive a failing command says why in a comment.
- Sourced files under `scripts/lib/` carry the header only.
- After editing a Dockerfile, Caddyfile or dockerignore template, run `make test-dockerfiles`.
- After editing the book skill's `md-to-pdf.sh`, `toc-pages.py` or `book.css`, run `make test-md-to-pdf`.

- Idempotent; configurable values as env-var defaults at the top (`VAR="${VAR:-default}"`); pre-flight checks before anything destructive.
- File name lowercase with hyphens, verb first for a one-shot task (`backup-postgres.sh`), noun for a tool or hook (`git-guard.sh`); executable (`chmod +x`).

## Templates

- Functional as copied, after filling `<angle-bracket>` placeholders. Optional sections are commented out with one line saying when to enable them.
- Sensible defaults over empty values.
- Use the real file name (`docker-compose.yml`, `Makefile`, `Caddyfile`) and link the template from the guide that uses it.
- Variants of one file carry a suffix (`Dockerfile.python`, `Dockerfile.go`); the guide's copy step names the real target file (`<dir>/Dockerfile`).
