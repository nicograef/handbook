#!/usr/bin/env bash
# test-py-check.sh – fixture test for plugin/scripts/py-check.sh.

set -euo pipefail

# shellcheck source=scripts/lib/test-harness.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/test-harness.sh"

HOOK="$REPO_ROOT/plugin/scripts/py-check.sh"
ROOT="$(realpath "$FIX")"
PROJ="$ROOT/proj"
mkdir -p "$PROJ/.venv/bin" "$PROJ/src/pkg" "$ROOT/loose"
touch "$PROJ/pyproject.toml"

stub() { # stub <bin dir> <name> <marker>: logs its argv; fails with "<name>: <marker>" when a file argument holds the marker
  cat > "$1/$2" <<STUB
#!/usr/bin/env bash
echo "\$(basename "\$0") \$*" >> "$ROOT/calls"
for f in "\$@"; do
  if [[ -f "\$f" ]] && grep -q $3 "\$f"; then echo "$2: $3 in \$f"; exit 1; fi
done
STUB
  chmod +x "$1/$2"
}
stub "$PROJ/.venv/bin" ruff LINT_FAIL
stub "$PROJ/.venv/bin" ty TYPE_FAIL

# check <name> <code> <payload> [stderr-substring]
check() {
  local code=0 err
  : > "$ROOT/calls"
  err="$(printf '%s' "$3" | bash "$HOOK" 2>&1 >/dev/null)" || code=$?
  if [[ "$code" -ne "$2" ]]; then fail "$1: expected exit $2, got $code ($err)"; return; fi
  if [[ -n "${4:-}" && "$err" != *"$4"* ]]; then fail "$1: stderr lacks '$4': $err"; return; fi
  log "$1 -> exit $code"
}

# expect <name> <code> <file> [stderr-substring]: an Edit payload
expect() {
  check "$1" "$2" "$(jq -nc --arg f "$3" '{tool_name: "Edit", tool_input: {file_path: $f}}')" "${4:-}"
}

# stop <name> <code> <cwd> <stop_hook_active> [stderr-substring]: a Stop payload
stop() {
  check "$1" "$2" "$(jq -nc --arg d "$3" --argjson a "$4" '{hook_event_name: "Stop", cwd: $d, stop_hook_active: $a}')" "${5:-}"
}

# calls <name> <expected log>
calls() {
  if [[ "$(cat "$ROOT/calls")" == "$2" ]]; then log "$1 -> tool calls match"; else fail "$1: tool calls: $(cat "$ROOT/calls")"; fi
}

echo LINT_FAIL > "$PROJ/notes.txt"
expect "non-.py file" 0 "$PROJ/notes.txt"

echo LINT_FAIL > "$ROOT/loose/x.py"
expect ".py without project venv" 0 "$ROOT/loose/x.py"

expect "missing .py file" 0 "$PROJ/src/pkg/gone.py"

F="$PROJ/src/pkg/clean.py"
echo 'x = 1' > "$F"
expect "clean file" 0 "$F"
calls "clean file" "ruff format --force-exclude --quiet $F
ruff check --force-exclude --quiet $F
ty check --force-exclude $F"

echo LINT_FAIL > "$PROJ/src/pkg/lint.py"
expect "lint failure" 2 "$PROJ/src/pkg/lint.py" "ruff: LINT_FAIL"

echo TYPE_FAIL > "$PROJ/src/pkg/types.py"
expect "type failure" 2 "$PROJ/src/pkg/types.py" "ty: TYPE_FAIL"

rm "$PROJ/.venv/bin/ty"
F="$PROJ/src/pkg/types.py"
expect "missing ty, type marker" 0 "$F"
calls "missing ty" "ruff format --force-exclude --quiet $F
ruff check --force-exclude --quiet $F"

# A workspace member without its own venv is checked with the root venv.
WS="$ROOT/ws"
mkdir -p "$WS/.venv/bin" "$WS/packages/m"
printf '[tool.uv.workspace]\nmembers = ["packages/*"]\n' > "$WS/pyproject.toml"
printf '[tool.ruff]\n' > "$WS/packages/m/pyproject.toml"
stub "$WS/.venv/bin" ruff LINT_FAIL
F="$WS/packages/m/x.py"
echo 'x = 1' > "$F"
expect "workspace member" 0 "$F"
calls "workspace member" "ruff format --force-exclude --quiet $F
ruff check --force-exclude --quiet $F"

# A fresh worktree has no venv: a pyproject.toml that names ruff blocks, one that does not skips.
mkdir -p "$ROOT/fresh" "$ROOT/plain"
printf '[tool.ruff]\n' > "$ROOT/fresh/pyproject.toml"
echo 'x = 1' > "$ROOT/fresh/x.py"
expect "fresh worktree, ruff project" 2 "$ROOT/fresh/x.py" "uv sync --locked"
printf '[project]\nname = "plain"\n' > "$ROOT/plain/pyproject.toml"
echo 'x = 1' > "$ROOT/plain/x.py"
expect "ruff-less project without venv" 0 "$ROOT/plain/x.py"

# A Stop payload checks the dirty .py files of the cwd's repo.
REPO="$ROOT/repo"
mkdir -p "$REPO/.venv/bin"
git -C "$REPO" init -q
touch "$REPO/pyproject.toml"
stub "$REPO/.venv/bin" ruff LINT_FAIL
echo LINT_FAIL > "$REPO/bad.py"
stop "stop, dirty failing file" 2 "$REPO" false "ruff: LINT_FAIL"
stop "stop again, dirty failing file" 0 "$REPO" true "ruff: LINT_FAIL"
rm "$REPO/bad.py"
echo 'x = 1' > "$REPO/good.py"
stop "stop, dirty clean file" 0 "$REPO" false
calls "stop, dirty clean file" "ruff check --force-exclude --quiet $REPO/good.py
ruff format --check --force-exclude --quiet $REPO/good.py"
