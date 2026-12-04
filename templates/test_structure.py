"""Structure rules ruff cannot check, over the package source under src/."""

import ast
from pathlib import Path

import pytest

MAX_LINES = 600
MIN_NAME = 3

SRC = Path(__file__).resolve().parent.parent / "src"
MODULES = sorted(SRC.rglob("*.py"))


@pytest.mark.parametrize("module", MODULES, ids=lambda m: str(m.relative_to(SRC)))
def test_module_line_cap(module: Path) -> None:
    lines = len(module.read_text().splitlines())
    assert lines <= MAX_LINES, f"{lines} lines; split the module"


@pytest.mark.parametrize("module", MODULES, ids=lambda m: str(m.relative_to(SRC)))
def test_name_length(module: Path) -> None:
    tree = ast.parse(module.read_text())
    defs = (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)
    short = [n.name for n in ast.walk(tree) if isinstance(n, defs) and len(n.name) < MIN_NAME]
    assert not short, f"names shorter than {MIN_NAME} characters: {short}"
